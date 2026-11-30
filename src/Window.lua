local _, A = ...

local window, listChild, detailChild, profileText, detailText, vendorButton, listScroll, detailScroll
local mapButton, settingsButton, detailsTitle
local listTitle, previousPage, nextPage, bufferButton
local craftFilterBar, listPanel, detailPanel, professionMenu, copyLinksMenu
local settings, settingsRow
local filterButtons, rowButtons = {}, {}
local currentFilter, selectedID = "all", nil
local currentRows = {}
local page, pageSize = 1, 30
local cachedProfile, cachedRows, cachedSummary
local selectedRow, detailRefreshPending
local learningRevision = 0
local craftFilters = {}
local craftProfessions = {}
local copyLinks, copyLinksKey, pendingURL
local draw
local FONT = "Fonts\\ARIALN.TTF"

local function text(parent, size, color)
    local f = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    local fallback = f:GetFont()
    if not f:SetFont(FONT, size, "") and fallback then f:SetFont(fallback, size, "") end
    f:SetTextColor(unpack(color or { 0.92, 0.91, 0.86 }))
    f:SetJustifyH("LEFT")
    f:SetJustifyV("TOP")
    return f
end

local function panel(parent, r, g, b, a)
    local frame = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    frame:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    frame:SetBackdropColor(r, g, b, a)
    frame:SetBackdropBorderColor(0.28, 0.27, 0.23, 1)
    return frame
end

local function button(parent, label, width, action)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width, 25)
    b:SetText(label)
    b:SetScript("OnClick", action)
    return b
end

local function dropdown(parent, width, populate)
    local menu = CreateFrame("DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
    menu:SetWidth(width)
    menu:SetupMenu(function(_, root) populate(root) end)
    return menu
end

local function resetResults()
    if settings then settings:Hide() end
    page, selectedID = 1, nil
    listScroll:SetVerticalScroll(0)
    detailScroll:SetVerticalScroll(0)
    draw()
end

local function craftOption(root, field, label, value)
    root:CreateRadio(label, function() return craftFilters[field] == value end, function()
        craftFilters[field] = value
        resetResults()
    end)
end

local function matchesCraftFilters(row)
    for field, value in pairs(craftFilters) do
        if row[field] ~= value then return false end
    end
    return true
end

local function settingsInput(parent, label, x, y, width)
    local caption = text(parent, 13)
    caption:SetPoint("TOPLEFT", x, y)
    caption:SetText(label)
    local field = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    field:SetPoint("TOPLEFT", caption, "BOTTOMLEFT", 4, -5)
    field:SetSize(width, 23)
    field:SetAutoFocus(false)
    field:SetMaxLetters(16)
    field:SetScript("OnEscapePressed", function() parent:Hide() end)
    return field, caption
end

local function openSettings(row)
    if not settings then
        settings = panel(window, 0.08, 0.08, 0.08, 1)
        settings:SetFrameStrata("FULLSCREEN_DIALOG")
        settings:SetSize(445, 264)
        settings:SetPoint("CENTER")
        settings:EnableMouse(true)
        settings.title = text(settings, 16, { 1, 0.82, 0.38 })
        settings.title:SetPoint("TOPLEFT", 20, -16)
        settings.title:SetWidth(400)
        settings.pace = settingsInput(settings, "Custom hourly rate", 20, -61, 160)
        settings.count, settings.countLabel = settingsInput(settings, "Targets per loop", 20, -117, 160)
        settings.minutes, settings.minutesLabel = settingsInput(settings, "Loop time (minutes)", 216, -117, 160)
        settings.hint = text(settings, 12, { 0.78, 0.77, 0.73 })
        settings.hint:SetPoint("TOPLEFT", 20, -171)
        settings.hint:SetWidth(400)
        settings.hint:SetWordWrap(true)
        settings.error = text(settings, 12, { 1, 0.48, 0.4 })
        settings.error:SetPoint("TOPLEFT", 20, -204)
        settings.error:SetWidth(400)
        local save = button(settings, "Save", 90, function()
            local ok, errorText = A.SaveFarmSettings(settingsRow, settings.pace:GetText(),
                settings.count:GetText(), settings.minutes:GetText())
            if ok then settings:Hide() else settings.error:SetText(errorText) end
        end)
        save:SetPoint("BOTTOMRIGHT", -20, 14)
        local cancel = button(settings, "Cancel", 90, function() settings:Hide() end)
        cancel:SetPoint("RIGHT", save, "LEFT", -8, 0)
        local reset = button(settings, "Restore defaults", 150, function()
            settings.pace:SetText("")
            settings.count:SetText("")
            settings.minutes:SetText("")
            settings.error:SetText("")
        end)
        reset:SetPoint("BOTTOMLEFT", 20, 14)
        settings:SetScript("OnHide", function(self)
            self.pace:ClearFocus()
            self.count:ClearFocus()
            self.minutes:ClearFocus()
        end)
    end
    settingsRow = row
    local pace, camp = A.FarmSettings(row)
    local hasCamp = row.campKey ~= nil
    settings.title:SetText(row.name)
    settings.pace:SetText(pace and tostring(pace) or "")
    settings.count:SetText(camp and tostring(camp.count) or "")
    settings.minutes:SetText(camp and tostring(camp.minutes) or "")
    settings.count:SetShown(hasCamp)
    settings.countLabel:SetShown(hasCamp)
    settings.minutes:SetShown(hasCamp)
    settings.minutesLabel:SetShown(hasCamp)
    settings.hint:SetText(hasCamp and "Leave fields blank to use automatic estimates. Routes at the same camp share its availability measurement."
        or "Leave the field blank to use the estimated rate.")
    settings.error:SetText("")
    settings:Show()
end

local function showSelectedMap()
    if A.ShowFarmMap(A.selectedFarm) then window:Hide() end
end

local function scroll(parent, width, height)
    local s = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
    s:SetSize(width, height)
    local child = CreateFrame("Frame", nil, s)
    child:SetSize(width, 1)
    s:SetScrollChild(child)
    s:EnableMouseWheel(true)
    s:SetScript("OnMouseWheel", function(self, delta)
        self:SetVerticalScroll(math.max(0, math.min(self:GetVerticalScrollRange(), self:GetVerticalScroll() - delta * 48)))
    end)
    return s, child
end

local function fitWindow()
    if not window then return end
    local width, height = UIParent:GetWidth(), UIParent:GetHeight()
    if width and height and width > 0 and height > 0 then
        window:SetScale(math.min(1, (width - 20) / 900, (height - 20) / 620))
    end
end

local function updateCopyLinks(recipeURL, marketURL, paragraphs)
    local urls, seen = {}, {}
    local function add(url)
        if not seen[url] then
            urls[#urls + 1], seen[url] = url, true
        end
    end
    if recipeURL then add(recipeURL) end
    if marketURL then add(marketURL) end
    for _, paragraph in ipairs(paragraphs) do
        for url in paragraph:gmatch("https?://[^%s|<>]+") do
            add((url:gsub("[.,)%]]+$", "")))
        end
    end
    local key = table.concat(urls, "\n")
    if copyLinksKey ~= key then
        copyLinks, copyLinksKey = urls, key
        copyLinksMenu:GenerateMenu()
    end
    copyLinksMenu:SetShown(#urls > 0)
end

local function updateDetails(row, summary)
    local paragraphs = {}
    local marketURL
    if row then
        paragraphs[#paragraphs + 1] = "|cffffd36a" .. (row.name or "") .. "|r"
        if row.subtitle and row.subtitle ~= "" then paragraphs[#paragraphs + 1] = row.subtitle end
        if row.score ~= nil then
            local label = row.provisional and "Provisional score" or "Recommendation score"
            local average = (row.partial and "Priced average" or "Average") .. ": " .. A.Money(row.value)
            paragraphs[#paragraphs + 1] = label .. ": " .. A.Money(row.score) .. "  ·  " .. average .. " / 60 min"
        elseif row.value ~= nil and row.kind ~= "mob" then
            local label = row.potential and "Potential profit: " or "Estimated value: "
            paragraphs[#paragraphs + 1] = label .. A.Money(row.value) .. (row.kind == "craft" and " / batch" or " / 60 min")
        elseif row.label then
            paragraphs[#paragraphs + 1] = row.label
        end
        if row.marketItem and A.CraftMarketText then
            local item = row.marketItem
            paragraphs[#paragraphs + 1] = A.CraftMarketText(item.id, item.name, item.tradeable, item.channel)
            if item.tradeable and A.CraftMarketURL then marketURL = A.CraftMarketURL(item.id) end
        end
        if row.loadDetails and (not row.details or (row.kind == "craft" and row.learningRevision ~= learningRevision)) then
            row.details = row.loadDetails()
            if row.kind == "craft" then row.learningRevision = learningRevision end
        end
        for _, paragraph in ipairs(row.details or {}) do
            paragraphs[#paragraphs + 1] = paragraph
        end
    else
        paragraphs[#paragraphs + 1] = "No results for this filter."
    end
    updateCopyLinks(row and row.recipeURL, marketURL, paragraphs)
    if summary and summary ~= "" then paragraphs[#paragraphs + 1] = summary end
    detailText:SetText(table.concat(paragraphs, "\n\n"))
    detailChild:SetHeight(math.max(1, detailText:GetStringHeight() + 20))
end

function A.RefreshCraftDetails(sourcesChanged, itemID)
    if sourcesChanged then learningRevision = learningRevision + 1 end
    local item = selectedRow and selectedRow.marketItem
    if not item or not window:IsShown() or (itemID and item.id ~= itemID)
        or (sourcesChanged and not selectedRow.loadDetails) or detailRefreshPending then return end
    detailRefreshPending = true
    C_Timer.After(0, function()
        detailRefreshPending = false
        if window:IsShown() and selectedRow and selectedRow.marketItem then
            updateDetails(selectedRow, cachedSummary)
        end
    end)
end

local function rowValueText(row)
    if row.value == nil then return row.label or "No estimate" end
    local estimate = (row.partial and "from " or "") .. A.Money(row.value)
    if row.score ~= nil then
        return (row.provisional and "Provisional " or "Score ") .. A.Money(row.score) .. " · Avg " .. estimate .. " / h"
    end
    if row.potential then return "Potential " .. estimate .. " / batch" end
    return estimate .. (row.kind == "craft" and " / batch" or " / 60 min")
end

local function makeRow(index)
    local row = CreateFrame("Button", nil, listChild)
    row:SetSize(324, 64)
    row:SetPoint("TOPLEFT", 0, -(index - 1) * 66)
    row.bg = row:CreateTexture(nil, "BACKGROUND")
    row.bg:SetAllPoints()
    row.highlight = row:CreateTexture(nil, "HIGHLIGHT")
    row.highlight:SetAllPoints()
    row.highlight:SetColorTexture(1, 1, 1, 0.08)
    row.name = text(row, 14)
    row.name:SetPoint("TOPLEFT", 10, -7)
    row.name:SetPoint("RIGHT", row, "RIGHT", -10, 0)
    row.name:SetHeight(18)
    row.name:SetWordWrap(false)
    row.value = text(row, 12, { 1, 0.82, 0.38 })
    row.value:SetPoint("TOPLEFT", 10, -26)
    row.value:SetPoint("RIGHT", row, "RIGHT", -10, 0)
    row.value:SetHeight(15)
    row.value:SetWordWrap(false)
    row.subtitle = text(row, 11, { 0.68, 0.68, 0.65 })
    row.subtitle:SetPoint("TOPLEFT", 10, -44)
    row.subtitle:SetPoint("RIGHT", row, "RIGHT", -10, 0)
    row.subtitle:SetHeight(15)
    row.subtitle:SetWordWrap(false)
    row:SetScript("OnClick", function(self)
        if settings then settings:Hide() end
        selectedID = self.data.id
        detailScroll:SetVerticalScroll(0)
        draw()
    end)
    return row
end

local function buildWindow()
    if window then return end
    window = CreateFrame("Frame", "GoldTrailWindow", UIParent, "BackdropTemplate")
    window:SetSize(900, 620)
    window:SetPoint("CENTER")
    window:SetFrameStrata("DIALOG")
    window:SetClampedToScreen(true)
    window:SetMovable(true)
    window:EnableMouse(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", window.StartMoving)
    window:SetScript("OnDragStop", window.StopMovingOrSizing)
    window:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border", tile = true, tileSize = 32, edgeSize = 32, insets = { left = 8, right = 8, top = 8, bottom = 8 } })
    window:Hide()
    tinsert(UISpecialFrames, "GoldTrailWindow")
    local title = text(window, 20, { 1, 0.82, 0.38 })
    title:SetPoint("TOPLEFT", 25, -20)
    title:SetText("Gold Trail")
    local close = CreateFrame("Button", nil, window, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -7, -7)
    profileText = text(window, 12, { 0.77, 0.77, 0.73 })
    profileText:SetPoint("TOPLEFT", 26, -51)
    profileText:SetSize(840, 32)
    profileText:SetWordWrap(true)

    local defs = { { "all", "All", 86 }, { "mob", "Mobs", 78 }, { "gather", "Gathering", 78 }, { "craft", "Crafting", 86 } }
    local x = 24
    for _, def in ipairs(defs) do
        local key = def[1]
        local b = button(window, def[2], def[3], function()
            currentFilter = key
            resetResults()
        end)
        b:SetPoint("TOPLEFT", x, -92)
        filterButtons[key] = b
        x = x + def[3] + 4
    end
    bufferButton = button(window, "", 58, function()
        page, selectedID = 1, nil
        listScroll:SetVerticalScroll(0)
        detailScroll:SetVerticalScroll(0)
        A.SetMobBuffer(A.charDB.mobBuffer == 4 and 2 or A.charDB.mobBuffer + 1)
    end)
    bufferButton:SetPoint("TOPLEFT", x + 2, -92)
    bufferButton:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Maximum mob level above your level")
        GameTooltip:AddLine("Click to cycle through +2, +3, and +4.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    bufferButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
    StaticPopupDialogs.GOLDTRAIL_RESET_FARMS = {
        text = "Restore automatic estimates for all routes on this character? This clears saved rates and camp measurements.",
        button1 = "Reset routes",
        button2 = "Cancel",
        OnAccept = function()
            if settings then settings:Hide() end
            A.ResetFarmSettings()
        end,
        timeout = 0,
        hideOnEscape = true,
        whileDead = true,
    }
    local reset = button(window, "Reset all routes", 148, function()
        if settings then settings:Hide() end
        StaticPopup_Show("GOLDTRAIL_RESET_FARMS")
    end)
    reset:SetPoint("TOPLEFT", 432, -92)
    vendorButton = button(window, "", 182, function()
        A.charDB.vendorOnly = not A.charDB.vendorOnly
        A.Refresh()
    end)
    vendorButton:SetPoint("TOPRIGHT", -112, -92)
    vendorButton:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("How you sell items")
        GameTooltip:AddLine("Vendor mode sells everything to NPC vendors. Crafting materials can still come from the auction house.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    vendorButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
    local refresh = button(window, "Refresh", 78, function() A.Refresh(true) end)
    refresh:SetPoint("TOPRIGHT", -26, -92)

    craftFilterBar = CreateFrame("Frame", nil, window)
    craftFilterBar:SetPoint("TOPLEFT", 24, -127)
    craftFilterBar:SetSize(852, 31)
    craftFilterBar:Hide()
    professionMenu = dropdown(craftFilterBar, 162, function(root)
        craftOption(root, "professionID", "All professions")
        for _, profession in ipairs(craftProfessions) do
            craftOption(root, "professionID", profession.name, profession.id)
        end
    end)
    professionMenu:SetPoint("LEFT", 0, 0)
    local ownershipMenu = dropdown(craftFilterBar, 188, function(root)
        craftOption(root, "professionOwned", "Any ownership")
        craftOption(root, "professionOwned", "My professions", true)
        craftOption(root, "professionOwned", "Untrained professions", false)
    end)
    ownershipMenu:SetPoint("LEFT", professionMenu, "RIGHT", 8, 0)
    local requirementsMenu = dropdown(craftFilterBar, 218, function(root)
        craftOption(root, "professionRequirementsMet", "Any skill requirements")
        craftOption(root, "professionRequirementsMet", "Skill requirements met", true)
        craftOption(root, "professionRequirementsMet", "Skill requirements unmet", false)
    end)
    requirementsMenu:SetPoint("LEFT", ownershipMenu, "RIGHT", 8, 0)

    local left = panel(window, 0.04, 0.04, 0.04, 0.75)
    left:SetPoint("TOPLEFT", 24, -127)
    left:SetSize(354, 465)
    local right = panel(window, 0.04, 0.04, 0.04, 0.75)
    right:SetPoint("TOPLEFT", 388, -127)
    right:SetSize(488, 465)
    listPanel, detailPanel = left, right
    listTitle = text(left, 13, { 0.90, 0.76, 0.44 })
    listTitle:SetPoint("TOPLEFT", 10, -10)
    local function movePage(direction)
        if settings then settings:Hide() end
        page, selectedID = page + direction, nil
        listScroll:SetVerticalScroll(0)
        detailScroll:SetVerticalScroll(0)
        draw()
    end
    previousPage = button(left, "<", 28, function() movePage(-1) end)
    previousPage:SetPoint("TOPRIGHT", -38, -4)
    nextPage = button(left, ">", 28, function() movePage(1) end)
    nextPage:SetPoint("TOPRIGHT", -7, -4)
    detailsTitle = text(right, 13, { 0.90, 0.76, 0.44 })
    detailsTitle:SetPoint("TOPLEFT", 10, -10)
    detailsTitle:SetText("DETAILS AND TIPS")
    StaticPopupDialogs.GOLDTRAIL_COPY_URL = {
        text = "Press Ctrl+C to copy this link.",
        button1 = CLOSE or "Close",
        hasEditBox = true,
        editBoxWidth = 320,
        timeout = 0,
        whileDead = true,
        hideOnEscape = true,
        OnShow = function(self)
            local field = self.EditBox or self.editBox
            field:SetText(pendingURL)
            field:SetFocus()
            field:HighlightText()
        end,
        EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
    }
    copyLinksMenu = dropdown(right, 118, function(root)
        for _, url in ipairs(copyLinks or {}) do
            root:CreateButton(url:gsub("^https?://", ""), function()
                pendingURL = url
                StaticPopup_Show("GOLDTRAIL_COPY_URL")
            end)
        end
    end)
    copyLinksMenu:SetDefaultText("Copy link")
    copyLinksMenu:SetPoint("TOPRIGHT", -12, -4)
    copyLinksMenu:Hide()
    settingsButton = button(right, "Route Settings", 126, function() openSettings(A.selectedFarm) end)
    settingsButton:SetPoint("TOPLEFT", 10, -4)
    mapButton = button(right, "Show on Map", 124, showSelectedMap)
    mapButton:SetPoint("LEFT", settingsButton, "RIGHT", 7, 0)
    listScroll, listChild = scroll(left, 324, 426)
    listScroll:SetPoint("TOPLEFT", 5, -32)
    detailScroll, detailChild = scroll(right, 458, 426)
    detailScroll:SetPoint("TOPLEFT", 5, -32)
    detailText = text(detailChild, 14)
    detailText:SetPoint("TOPLEFT", 8, -5)
    detailText:SetWidth(440)
    detailText:SetWordWrap(true)
    window:SetScript("OnShow", function() fitWindow(); A.Render() end)
    window:SetScript("OnHide", function()
        if settings then settings:Hide() end
        StaticPopup_Hide("GOLDTRAIL_COPY_URL")
    end)
    window:RegisterEvent("DISPLAY_SIZE_CHANGED")
    window:SetScript("OnEvent", fitWindow)
end

draw = function()
    profileText:SetText(A.ProfileText(cachedProfile))
    bufferButton:SetText("Lv. +" .. A.charDB.mobBuffer)
    vendorButton:SetText(A.charDB.vendorOnly and "Sales: Vendor" or "Sales: Market")
    for key, b in pairs(filterButtons) do
        if key == currentFilter then b:Disable() else b:Enable() end
    end
    local crafting = currentFilter == "craft"
    if craftFilterBar:IsShown() ~= crafting then
        local offset = crafting and 35 or 0
        craftFilterBar:SetShown(crafting)
        listPanel:SetPoint("TOPLEFT", 24, -127 - offset)
        detailPanel:SetPoint("TOPLEFT", 388, -127 - offset)
        listPanel:SetHeight(465 - offset)
        detailPanel:SetHeight(465 - offset)
        listScroll:SetHeight(426 - offset)
        detailScroll:SetHeight(426 - offset)
    end
    currentRows = {}
    local selected, selectedPosition
    for _, row in ipairs(cachedRows or {}) do
        if currentFilter == "all" or (row.kind == currentFilter and (not crafting or matchesCraftFilters(row))) then
            currentRows[#currentRows + 1] = row
            if row.id == selectedID then
                selected, selectedPosition = row, #currentRows
            end
        end
    end
    local pageCount = math.max(1, math.ceil(#currentRows / pageSize))
    local previous = page
    page = math.max(1, math.min(page, pageCount))
    local first = (page - 1) * pageSize + 1
    local visible = math.min(pageSize, #currentRows - first + 1)
    listTitle:SetText(string.format("%d results  •  page %d/%d", #currentRows, page, pageCount))
    previousPage:SetEnabled(page > 1)
    nextPage:SetEnabled(page < pageCount)
    if not selectedPosition or selectedPosition < first or selectedPosition >= first + visible then
        selected = currentRows[first]
        if selectedID ~= (selected and selected.id) then detailScroll:SetVerticalScroll(0) end
        selectedID = selected and selected.id or nil
    end
    selectedRow = selected
    A.selectedFarm = selected and selected.kind ~= "craft" and selected or nil
    local hasSpot = A.FarmSpot(A.selectedFarm) ~= nil
    detailsTitle:SetShown(A.selectedFarm == nil)
    settingsButton:SetShown(A.selectedFarm ~= nil)
    mapButton:SetShown(hasSpot)
    for i = 1, visible do
        local position = first + i - 1
        local row = currentRows[position]
        local b = rowButtons[i] or makeRow(i)
        rowButtons[i] = b
        b.data = row
        b.name:SetText(position .. ". " .. (row.name or ""))
        b.value:SetText(rowValueText(row))
        b.subtitle:SetText(row.subtitle or "")
        if row.id == selectedID then b.bg:SetColorTexture(0.38, 0.29, 0.12, 0.85)
        elseif i % 2 == 0 then b.bg:SetColorTexture(1, 1, 1, 0.035)
        else b.bg:SetColorTexture(0, 0, 0, 0) end
        b:Show()
    end
    for i = visible + 1, #rowButtons do rowButtons[i]:Hide() end
    listChild:SetHeight(math.max(1, visible * 66))
    if page ~= previous then listScroll:SetVerticalScroll(0) end
    updateDetails(selected, cachedSummary)
end

function A.Render()
    if not window or not window:IsShown() then return end
    cachedProfile, cachedRows, cachedSummary = A.Rank()
    local professions, ids = {}, {}
    local function addProfession(id)
        if id and not ids[id] then
            ids[id] = true
            professions[#professions + 1] = {id = id, name = A.GetProfessionName(id) or ("Profession #" .. id)}
        end
    end
    addProfession(craftFilters.professionID)
    for _, row in ipairs(cachedRows) do addProfession(row.professionID) end
    table.sort(professions, function(left, right) return left.name < right.name end)
    local changed = #professions ~= #craftProfessions
    for index, profession in ipairs(professions) do
        if not craftProfessions[index] or profession.id ~= craftProfessions[index].id then changed = true end
    end
    if changed then
        craftProfessions = professions
        professionMenu:GenerateMenu()
    end
    draw()
end

function A.ToggleWindow()
    buildWindow()
    if window:IsShown() then window:Hide() else window:Show() end
end

function A.WindowVisible()
    return window and window:IsShown() or false
end

function A.InitLauncher()
    if A.launcher or not Minimap then return end
    local b = CreateFrame("Button", "GoldTrailMinimapButton", Minimap)
    A.launcher = b
    b:SetSize(32, 32)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(Minimap:GetFrameLevel() + 8)
    local icon = b:CreateTexture(nil, "BACKGROUND")
    icon:SetSize(20, 20)
    icon:SetPoint("CENTER")
    icon:SetTexture("Interface\\Icons\\INV_Misc_Coin_01")
    local border = b:CreateTexture(nil, "OVERLAY")
    border:SetSize(54, 54)
    border:SetPoint("TOPLEFT")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    local function position()
        local angle = math.rad(tonumber(A.charDB.minimapAngle) or 220)
        local radius = math.min(Minimap:GetWidth(), Minimap:GetHeight()) / 2 + 5
        b:ClearAllPoints()
        b:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
    end
    position()
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function()
            local x, y = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            local cx, cy = Minimap:GetCenter()
            if not cx or not cy then return end
            A.charDB.minimapAngle = math.deg(math.atan2(y / scale - cy, x / scale - cx))
            position()
        end)
    end)
    b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    b:SetScript("OnClick", function() A.ToggleWindow() end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText("Gold Trail", 1, 0.82, 0.38)
        GameTooltip:AddLine("Click to open the ranking.", 1, 1, 1)
        GameTooltip:AddLine("Drag to move the button.", 0.75, 0.75, 0.75)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
end
