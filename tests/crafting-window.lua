-- Run from the addon directory with: lua tests/crafting-window.lua
local frames, copiedURL, highlight, rankCalls = {}, nil, false, 0
local timers, marketText, sourceText, sourceReads = {}, "Initial market data", "Loading recipe source", 0
local noOp = function() end
local methods = {}
local frameType = {__index = function(_, key) return methods[key] or noOp end}

local function frame(kind)
    local object = setmetatable({kind = kind, scripts = {}, shown = true}, frameType)
    frames[#frames + 1] = object
    return object
end

function methods:SetScript(key, callback) self.scripts[key] = callback end
function methods:SetText(label) self.label = label end
function methods:SetDefaultText(label) self.label = label end
function methods:IsShown() return self.shown end
function methods:SetShown(shown)
    if self.shown == shown then return end
    self.shown = shown
    local callback = self.scripts[shown and "OnShow" or "OnHide"]
    if callback then callback(self) end
end
function methods:Show() self:SetShown(true) end
function methods:Hide() self:SetShown(false) end
function methods:GetStringHeight() return 14 end
function methods:CreateFontString() return frame("FontString") end
function methods:CreateTexture() return frame("Texture") end
function methods:SetupMenu(populate) self.populate = populate end
function methods:GenerateMenu()
    local choices = {}
    self.choices = choices
    self:populate({
        CreateRadio = function(_, label, selected, action) choices[label] = {selected = selected, action = action} end,
        CreateButton = function(_, label, action) choices[label] = {action = action} end,
    })
end

CreateFrame, UIParent = frame, frame("Frame")
C_Timer = {After = function(_, callback) timers[#timers + 1] = callback end}
UISpecialFrames, StaticPopupDialogs = {}, {}
tinsert, unpack = table.insert, table.unpack or unpack
StaticPopup_Show = function(key)
    StaticPopupDialogs[key].OnShow({EditBox = {
        SetText = function(_, url) copiedURL = url end,
        SetFocus = noOp,
        HighlightText = function() highlight = true end,
    }})
end
StaticPopup_Hide = noOp

local rows = {{id = "mob-1", kind = "mob", name = "Test farm"}}
local recipeURL = "https://www.wowhead.com/forever/spell=123"
local patternURL = "https://www.wowhead.com/forever/item=456/pattern-test"
local marketURL = "https://auctionhouse.tk.gg/m/eu-2-111/789"
for index = 1, 32 do
    local tailor = index <= 30
    local row = {id = "craft-" .. index, kind = "craft", name = "Test recipe " .. index,
        professionID = tailor and 197 or 171, professionOwned = tailor, professionRequirementsMet = index == 1,
        recipeURL = recipeURL, details = {"Recipe: " .. recipeURL, "Pattern (" .. patternURL .. ")."},
        marketItem = {id = 789, name = "Test product", tradeable = true, channel = "AH"}}
    if index == 2 then row.professionRequirementsMet = nil end
    if index == 1 then
        row.details = nil
        row.loadDetails = function()
            sourceReads = sourceReads + 1
            return {sourceText, "Pattern (" .. patternURL .. ")."}
        end
    end
    rows[#rows + 1] = row
end

local A = {
    charDB = {mobBuffer = 4}, ProfileText = function() return "" end,
    Rank = function() rankCalls = rankCalls + 1; return {}, rows, "" end,
    GetProfessionName = function(id) return id == 197 and "Tailoring" or "Alchemy" end,
    FarmSpot = noOp, CraftMarketText = function() return marketText end,
    CraftMarketURL = function() return marketURL end,
}
assert(loadfile("src/Window.lua"))("GoldTrail", A)

local function labeled(label)
    for _, object in ipairs(frames) do
        if rawget(object, "label") == label then return object end
    end
    error("Missing label: " .. label)
end

local function click(label)
    local button = labeled(label)
    button.scripts.OnClick(button)
end

local function choose(dropdown, label)
    dropdown:GenerateMenu()
    local option = assert(dropdown.choices[label])
    option.action()
    if option.selected then assert(option.selected()) end
end

local function results(count, page, pages)
    assert(labeled(("%d results  •  page %d/%d"):format(count, page, pages)))
end

local function detailContains(fragment)
    for _, object in ipairs(frames) do
        local value = rawget(object, "label")
        if value and value:find(fragment, 1, true) then return true end
    end
end

A.ToggleWindow()
results(33, 1, 2)
click("Crafting")
click(">")
results(32, 2, 2)
local menus = {}
for _, object in ipairs(frames) do
    if object.kind == "DropdownButton" then menus[#menus + 1] = object end
end
choose(menus[1], "Tailoring")
results(30, 1, 1)
choose(menus[2], "Untrained professions")
results(0, 1, 1)
assert(not labeled("Copy link"):IsShown())
choose(menus[2], "My professions")
choose(menus[3], "Skill requirements unmet")
results(28, 1, 1)
choose(menus[3], "Skill requirements met")
results(1, 1, 1)
assert(labeled("Copy link"):IsShown())
local reads = sourceReads
marketText = "Updated market data"
A.RefreshCraftDetails(false, 100)
assert(#timers == 0)
A.RefreshCraftDetails(false, 789)
A.RefreshCraftDetails(false, 789)
assert(#timers == 1)
table.remove(timers, 1)()
assert(detailContains(marketText) and sourceReads == reads and rankCalls == 1)
sourceText = "Newly loaded recipe vendor"
A.RefreshCraftDetails(true)
A.RefreshCraftDetails(true)
assert(#timers == 1)
table.remove(timers, 1)()
assert(detailContains(sourceText) and not detailContains("Loading recipe source"))
assert(sourceReads == reads + 1 and rankCalls == 1)
labeled("Copy link"):GenerateMenu()
local links = labeled("Copy link").choices
local count = 0
for _ in pairs(links) do count = count + 1 end
assert(count == 3)
choose(labeled("Copy link"), "www.wowhead.com/forever/item=456/pattern-test")
assert(copiedURL == patternURL and highlight)
choose(labeled("Copy link"), "auctionhouse.tk.gg/m/eu-2-111/789")
assert(copiedURL == marketURL)
click("Mobs")
results(1, 1, 1)
A.RefreshCraftDetails(true)
assert(#timers == 0)
click("All")
results(33, 1, 2)
click("Crafting")
results(1, 1, 1)
assert(rankCalls == 1 and sourceReads == reads + 2)
print("Passed crafting window filters, pagination, and copy links.")
