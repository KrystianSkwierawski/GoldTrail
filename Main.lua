local addonName, A = ...
local events = CreateFrame("Frame")
local pending, needsScan, loginReady = false, false, false
local scanRetries = 0
local cooldownBatch

local function bounded(value, minimum, maximum, default)
    value = tonumber(value)
    if value and value >= minimum and value <= maximum and value % 1 == 0 then return value end
    return default
end

local function message(s)
    print("|cffffd36aSzlak Złota|r  " .. s)
end
A.Message = message

function A.FarmSettings(row)
    local pace = A.charDB.pace and A.charDB.pace[row.id]
    local camp = row.campKey and A.charDB.camps and A.charDB.camps[row.campKey]
    return pace, camp
end

local function setPace(row, pace)
    A.charDB.pace = A.charDB.pace or {}
    A.charDB.pace[row.id] = pace
end

local function setCamp(row, camp)
    A.charDB.camps = A.charDB.camps or {}
    A.charDB.camps[row.campKey] = camp
end

local function migrateSharedCamps(camps)
    if not camps then return end
    for oldKey, campKey in pairs(A.sharedFarmCamps) do
        camps[campKey] = camps[campKey] or camps[oldKey]
        camps[oldKey] = nil
    end
end

local function parseCamp(count, minutes)
    count = bounded(count, 0, 2000)
    minutes = tonumber((minutes:gsub(",", ".")))
    if count and minutes and minutes >= 0.01 and minutes <= 1440 then
        return {count = count, minutes = minutes}
    end
end

local CAMP_RANGE = "Podaj od 0 do 2000 celów i czas od 0,01 do 1440 minut."

function A.SaveFarmSettings(row, paceText, countText, minutesText)
    local pace = bounded(paceText, 0, 2000)
    if paceText:find("%S") and pace == nil then
        return false, "Podaj całkowite tempo od 0 do 2000 na godzinę."
    end
    local camp
    if row.campKey and (countText:find("%S") or minutesText:find("%S")) then
        camp = parseCamp(countText, minutesText)
        if not camp then return false, CAMP_RANGE end
    end
    setPace(row, pace)
    if row.campKey then setCamp(row, camp) end
    A.Refresh()
    return true
end

function A.ResetFarmSettings()
    A.charDB.pace = nil
    A.charDB.camps = nil
    A.Refresh()
end

local function setCampCommand(arg)
    local row = A.selectedFarm
    if not A.WindowVisible() or not row or not row.campKey then
        return "Wybierz w rankingu trasę zabijania lub skórowania mobów."
    end
    if arg == "auto" then
        setCamp(row, nil)
        A.Refresh()
        return row.name .. " — usunięto limit obozu."
    end
    local count, minutes = arg:match("^(%d+)%s+(%d+[.,]?%d*)$")
    local camp = count and parseCamp(count, minutes)
    if not camp then return CAMP_RANGE .. " Przykład: /szlak oboz 4 10. /szlak oboz auto usuwa zapis." end
    setCamp(row, camp)
    A.Refresh()
    return string.format("%s — limit obozu: %.2f celów/h. Własne /szlak tempo ma pierwszeństwo.", row.name, camp.count * 60 / camp.minutes)
end

function A.Refresh()
    if A.charDB and A.WindowVisible() then A.Render() end
end

function A.SetMobBuffer(value)
    local buffer = bounded(value, 2, 4)
    if buffer then
        A.charDB.mobBuffer = buffer
        A.Refresh()
    end
end

-- Profession data and item metadata arrive asynchronously, sometimes multiple times per frame.
local function queue(scan)
    needsScan = needsScan or scan
    if pending or not loginReady then return end
    pending = true
    C_Timer.After(0.25, function()
        local scanNow = needsScan
        pending, needsScan = false, false
        if scanNow then
            local _, status = A.ScanRecipes()
            if status == "loading" and scanRetries < 4 then
                scanRetries = scanRetries + 1
                queue(true)
            end
        end
        A.Refresh()
    end)
end

local professionEvents = {
    TRADE_SKILL_SHOW = true, TRADE_SKILL_LIST_UPDATE = true, TRADE_SKILL_DATA_SOURCE_CHANGED = true,
    NEW_RECIPE_LEARNED = true, TRADE_SKILL_DETAILS_UPDATE = true, SKILL_LINES_CHANGED = true,
}
local function subscribe(event)
    -- Some optional profession events differ between client builds.
    pcall(events.RegisterEvent, events, event)
end

local function checkCraftCooldowns(recipeID)
    if not cooldownBatch then
        cooldownBatch = {craftedIDs = {}, sharedSkills = {}}
        C_Timer.After(0.25, function()
            local batch = cooldownBatch
            cooldownBatch = nil
            if A.RefreshRecipeCooldowns(batch.craftedIDs, batch.sharedSkills) then A.Refresh() end
        end)
    end
    if recipeID then cooldownBatch.craftedIDs[recipeID] = true end
    if A.RefreshRecipeCooldowns(cooldownBatch.craftedIDs, cooldownBatch.sharedSkills) then A.Refresh() end
end

events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(_, event, arg, success, spellID)
    if event == "ADDON_LOADED" then
        if arg ~= addonName then return end
        if type(SzlakZlotaCharDB) ~= "table" then SzlakZlotaCharDB = {} end
        A.charDB = SzlakZlotaCharDB
        migrateSharedCamps(A.charDB.camps)
        A.charDB.batch = bounded(A.charDB.batch, 1, 50, 5)
        A.charDB.sellThrough = bounded(A.charDB.sellThrough, 0, 100, 70)
        A.charDB.mobBuffer = bounded(A.charDB.mobBuffer, 2, 4, 4)
        events:UnregisterEvent(event)
    elseif event == "PLAYER_LOGIN" then
        loginReady = true
        A.InitLauncher()
        for name in pairs(professionEvents) do subscribe(name) end
        for _, name in ipairs({"PLAYER_ENTERING_WORLD", "PLAYER_LEVEL_UP", "PLAYER_MONEY", "BAG_UPDATE_DELAYED",
                "AUCTION_HOUSE_CLOSED", "MERCHANT_SHOW", "MERCHANT_UPDATE", "GET_ITEM_INFO_RECEIVED", "ITEM_DATA_LOAD_RESULT",
                "TRADE_SKILL_ITEM_CRAFTED_RESULT"}) do
            subscribe(name)
        end
        if not events.RegisterUnitEvent or not pcall(events.RegisterUnitEvent, events, "UNIT_SPELLCAST_SUCCEEDED", "player") then
            subscribe("UNIT_SPELLCAST_SUCCEEDED")
        end
        local api = A.AuctionAPI()
        if api and api.RegisterForDBUpdate then
            pcall(api.RegisterForDBUpdate, addonName, function() queue(false) end)
        end
        queue(true)
    elseif event == "TRADE_SKILL_ITEM_CRAFTED_RESULT" then
        -- The result describes an item award. Its item and operation IDs are not recipe spell IDs.
        checkCraftCooldowns()
        scanRetries = 0
        queue(true)
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        if arg == "player" and A.IsCachedRecipe(spellID) then checkCraftCooldowns(spellID) end
    elseif professionEvents[event] then
        scanRetries = 0
        queue(true)
    elseif event == "GET_ITEM_INFO_RECEIVED" or event == "ITEM_DATA_LOAD_RESULT" then
        local needed = A.ReceivedMarketItem(arg)
        local recipe = A.IsPendingRecipeItem(arg)
        if success ~= false and (needed or recipe) then queue(recipe) end
    elseif event == "MERCHANT_SHOW" or event == "MERCHANT_UPDATE" then
        A.ReadMerchant()
        queue(false)
    else
        if event == "BAG_UPDATE_DELAYED" and ProfessionsFrame and ProfessionsFrame:IsShown() then
            queue(true)
        elseif A.WindowVisible() then queue(false) end
    end
end)

SLASH_SZLAKZLOTA1 = "/szlak"
SLASH_SZLAKZLOTA2 = "/szlakzlota"
SlashCmdList.SZLAKZLOTA = function(input)
    local cmd, arg = (input or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
    if cmd == "" then A.ToggleWindow() return end
    if cmd == "partia" then
        local batch = bounded(arg, 1, 50)
        if batch then A.charDB.batch = batch; A.Refresh() end
        message("Limit wykonań w partii: " .. A.charDB.batch .. ". Zmiana: /szlak partia 1–50.")
    elseif cmd == "zbyt" then
        local share = bounded(arg, 0, 100)
        if share then A.charDB.sellThrough = share; A.Refresh() end
        message("Założony udział sprzedaży na AH: " .. A.charDB.sellThrough .. "%. Zmiana: /szlak zbyt 0–100.")
    elseif cmd == "oboz" then
        message(setCampCommand(arg))
    elseif cmd == "bufor" then
        A.SetMobBuffer(arg)
        message("Górny bufor poziomu potworów: +" .. A.charDB.mobBuffer .. ". Zmiana: /szlak bufor 2, 3 lub 4.")
    elseif cmd == "tempo" then
        if not A.WindowVisible() or not A.selectedFarm then
            message("Otwórz ranking i wybierz trasę potworów lub zbierania.")
            return
        end
        local rate = bounded(arg, 0, 2000)
        if not rate and arg ~= "auto" then
            message("Podaj od 0 do 2000 zabitych mobów lub udanych zbiorów na godzinę, np. /szlak tempo 40. /szlak tempo auto przywraca tempo katalogowe z uwzględnieniem limitu obozu.")
            return
        end
        local row = A.selectedFarm
        setPace(row, rate)
        message(row.name .. " — " .. (rate and (rate .. " na godzinę.") or "tempo katalogowe z uwzględnieniem limitu obozu."))
        A.Refresh()
    else
        message("/szlak — otwórz ranking. /szlak bufor 4 — szukaj mobów do 4 poziomów wyżej. /szlak partia 5 — limit wykonań. /szlak zbyt 70 — procent sprzedany na aukcji. /szlak tempo 40 — własne tempo wybranej trasy. /szlak oboz 4 10 — 4 dostępne cele co 10 min.")
    end
end
