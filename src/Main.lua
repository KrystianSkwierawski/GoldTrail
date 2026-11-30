local addonName, A = ...
local events = CreateFrame("Frame")
local pending, needsScan, loginReady = false, false, false
local scanRetries = 0
local cooldownBatch
local auctionPriceListener

local function bounded(value, minimum, maximum, default)
    value = tonumber(value)
    if value and value >= minimum and value <= maximum and value % 1 == 0 then return value end
    return default
end

local function message(s)
    print("|cffffd36aGold Trail|r  " .. s)
end
A.Message = message

function A.FarmSettings(row)
    local rates, camps = A.charDB.pace, A.charDB.camps
    if row.sameLegacySite and row.paceKey then
        if rates and rates[row.id] ~= nil then
            if rates[row.paceKey] == nil then rates[row.paceKey] = rates[row.id] end
            rates[row.id] = nil
        end
        if camps and camps[row.id] then
            camps[row.campKey] = camps[row.campKey] or camps[row.id]
            camps[row.id] = nil
        end
    end
    local pace = rates and rates[row.paceKey or row.id]
    local camp = row.campKey and camps and camps[row.campKey]
    return pace, camp
end

local function setPace(row, pace)
    A.charDB.pace = A.charDB.pace or {}
    A.charDB.pace[row.paceKey or row.id] = pace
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

local CAMP_RANGE = "Enter 0 to 2,000 targets and a loop time of 0.01 to 1,440 minutes."

function A.SaveFarmSettings(row, paceText, countText, minutesText)
    local pace = bounded(paceText, 0, 2000)
    if paceText:find("%S") and pace == nil then
        return false, "Enter a whole number from 0 to 2,000 per hour."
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
        return "Select a mob or skinning route in the ranking."
    end
    if arg == "auto" then
        setCamp(row, nil)
        A.Refresh()
        return row.name .. " — camp limit cleared."
    end
    local count, minutes = arg:match("^(%d+)%s+(%d+[.,]?%d*)$")
    local camp = count and parseCamp(count, minutes)
    if not camp then return CAMP_RANGE .. " Example: /goldtrail camp 4 10. Use /goldtrail camp auto to clear the limit." end
    setCamp(row, camp)
    A.Refresh()
    return string.format("%s — camp limit: %.2f targets/hour. A custom rate set with /goldtrail rate takes precedence.", row.name, camp.count * 60 / camp.minutes)
end

function A.Refresh(recheckCatalog)
    if recheckCatalog then A.InvalidateCatalogRequirements() end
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
local craftMarketEvents = {
    AUCTION_HOUSE_SHOW = true, AUCTION_HOUSE_CLOSED = true, AUCTION_ITEM_LIST_UPDATE = true,
    ITEM_SEARCH_RESULTS_UPDATED = true, ITEM_SEARCH_RESULTS_ADDED = true,
    COMMODITY_SEARCH_RESULTS_UPDATED = true, COMMODITY_SEARCH_RESULTS_ADDED = true,
    MAIL_SHOW = true, MAIL_CLOSED = true, MAIL_INBOX_UPDATE = true,
}

local function itemMetadataReady(id)
    queue(A.IsPendingRecipeItem(id))
end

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
        if type(GoldTrailCharDB) ~= "table" then GoldTrailCharDB = {} end
        A.charDB = GoldTrailCharDB
        migrateSharedCamps(A.charDB.camps)
        A.charDB.batch = bounded(A.charDB.batch, 1, 50, 5)
        A.charDB.sellThrough = bounded(A.charDB.sellThrough, 0, 100, 70)
        A.charDB.mobBuffer = bounded(A.charDB.mobBuffer, 2, 4, 4)
        events:UnregisterEvent(event)
    elseif event == "PLAYER_LOGIN" then
        loginReady = true
        A.InitLauncher()
        for name in pairs(professionEvents) do subscribe(name) end
        for name in pairs(craftMarketEvents) do subscribe(name) end
        for _, name in ipairs({"PLAYER_ENTERING_WORLD", "PLAYER_LEVEL_UP", "PLAYER_MONEY", "BAG_UPDATE_DELAYED",
                "TRAINER_SHOW", "TRAINER_UPDATE", "TRAINER_CLOSED", "MERCHANT_SHOW", "MERCHANT_UPDATE",
                "GET_ITEM_INFO_RECEIVED", "ITEM_DATA_LOAD_RESULT", "TRADE_SKILL_ITEM_CRAFTED_RESULT"}) do
            subscribe(name)
        end
        if not events.RegisterUnitEvent or not pcall(events.RegisterUnitEvent, events, "UNIT_SPELLCAST_SUCCEEDED", "player") then
            subscribe("UNIT_SPELLCAST_SUCCEEDED")
        end
        local api = A.AuctionAPI()
        if api and api.RegisterForDBUpdate then
            auctionPriceListener = pcall(api.RegisterForDBUpdate, addonName, function() queue(false) end)
        end
        local recipes = SkillUpForever and SkillUpForever.API
        if recipes and type(recipes.Subscribe) == "function" then
            pcall(recipes.Subscribe, function(changes)
                if changes.professions then
                    A.InvalidateCatalogRequirements()
                    if A.CatalogWaitingForData() then queue(false) end
                    A.RefreshCraftDetails(true)
                end
            end)
        end
        queue(true)
    elseif craftMarketEvents[event] then
        local changed, itemID = A.ObserveCraftMarket(event, arg)
        if changed then A.RefreshCraftDetails(false, itemID) end
        if event == "AUCTION_HOUSE_CLOSED" and not auctionPriceListener and A.AuctionAPI() then queue(false) end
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
    elseif event == "TRAINER_SHOW" or event == "TRAINER_UPDATE" or event == "TRAINER_CLOSED" then
        A.InvalidateCatalogRequirements()
        if A.WindowVisible() then queue(false) end
    elseif event == "GET_ITEM_INFO_RECEIVED" or event == "ITEM_DATA_LOAD_RESULT" then
        A.ReceivedItemMetadata(arg, success, itemMetadataReady)
    elseif event == "MERCHANT_SHOW" or event == "MERCHANT_UPDATE" then
        A.ReadMerchant()
        queue(false)
    else
        if event == "BAG_UPDATE_DELAYED" and ProfessionsFrame and ProfessionsFrame:IsShown() then
            queue(true)
        elseif A.WindowVisible() then queue(false) end
    end
end)

SLASH_GOLDTRAIL1 = "/goldtrail"
SLASH_GOLDTRAIL2 = "/gt"
SlashCmdList.GOLDTRAIL = function(input)
    local cmd, arg = (input or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
    if cmd == "" then A.ToggleWindow() return end
    if cmd == "batch" then
        local batch = bounded(arg, 1, 50)
        if batch then A.charDB.batch = batch; A.Refresh() end
        message("Crafts per batch: " .. A.charDB.batch .. ". Change with /goldtrail batch 1–50.")
    elseif cmd == "sellthrough" then
        local share = bounded(arg, 0, 100)
        if share then A.charDB.sellThrough = share; A.Refresh() end
        message("Assumed auction house sell-through: " .. A.charDB.sellThrough .. "%. Change with /goldtrail sellthrough 0–100.")
    elseif cmd == "camp" then
        message(setCampCommand(arg))
    elseif cmd == "level" then
        A.SetMobBuffer(arg)
        message("Maximum mob level above yours: +" .. A.charDB.mobBuffer .. ". Change with /goldtrail level 2, 3, or 4.")
    elseif cmd == "rate" then
        if not A.WindowVisible() or not A.selectedFarm then
            message("Open the ranking and select a mob or gathering route.")
            return
        end
        local rate = bounded(arg, 0, 2000)
        if not rate and arg ~= "auto" then
            message("Enter 0 to 2,000 kills or successful gathers per hour, for example /goldtrail rate 40. Use /goldtrail rate auto to restore the estimated rate and apply any camp limit.")
            return
        end
        local row = A.selectedFarm
        setPace(row, rate)
        message(row.name .. " — " .. (rate and (rate .. " per hour.") or "estimated rate with any camp limit applied."))
        A.Refresh()
    else
        message("/goldtrail or /gt — toggle ranking. /goldtrail level 4 — include mobs up to 4 levels above you. /goldtrail batch 5 — limit crafts per batch. /goldtrail sellthrough 70 — assume 70% of listed items sell. /goldtrail rate 40 — set the selected route to 40 per hour. /goldtrail camp 4 10 — set 4 available targets every 10 minutes. /goldtrail help — show these commands.")
    end
end
