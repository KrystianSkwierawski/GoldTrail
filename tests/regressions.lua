-- Run from the addon directory with: lua tests/regressions.lua
local A, timers, events = {}, {}, {}
local missing, professionOpen, now = {}, false, 100000
local noOp = function() end
CreateFrame = function()
    return {RegisterEvent = noOp, RegisterUnitEvent = noOp, UnregisterEvent = noOp,
        SetScript = function(_, key, fn) events[key] = fn end}
end
C_Timer = {After = function(_, fn) timers[#timers + 1] = fn end}
SlashCmdList = {}
GetMoney = function() return 10000 end
GetServerTime = function() return now end
C_Item = {GetItemInfo = function(id)
    if missing[id] then return end
    return "item " .. id, "item:" .. id, nil, nil, nil, nil, nil, nil, nil, nil, 100, 7, nil, 0
end}
ProfessionsFrame = {IsShown = function() return professionOpen end}
local function recipe(id, hasCooldown)
    return {id = id, name = "recipe " .. id, skill = 171, output = id + 5000,
        quantity = 1, inputs = {}, hasCooldown = hasCooldown}
end
local recipes = {[501] = recipe(501, false), [502] = recipe(502, false), [503] = recipe(503, true),
    [504] = recipe(504, false)}
GoldTrailCharDB = {vendorOnly = true, recipes = {[171] = recipes}, camps = {
    ["mob-1400-11"] = {count = 3, minutes = 10},
    ["mob-8600-139"] = {count = 2, minutes = 10},
    ["epl-bats"] = {count = 5, minutes = 10},
}}
for _, module in ipairs({"Routes", "FarmSpots", "MobEvidence", "MobLocations", "MobCatalog", "RecipeSources",
        "RecipeCatalogMetadata", "RecipeCatalog", "Character", "Market", "AuctionEvidence", "Ranking", "FarmMap", "Main"}) do
    assert(loadfile("src/" .. module .. ".lua"))("GoldTrail", A)
end
local profile = {level = 60, faction = "Alliance", skillsReady = true, skills = {
    [393] = {name = "Skinning", rank = 300}, [171] = {name = "Alchemy", rank = 300}}}
A.GetProfile = function() return profile end
A.WindowVisible = function() return true end
A.InitLauncher, A.Render = noOp, noOp
local function fire(event, ...) events.OnEvent(nil, event, ...) end
local function flush()
    while #timers > 0 do table.remove(timers, 1)() end
end
local function row(id)
    local _, rows = A.Rank()
    for _, r in ipairs(rows) do if r.id == id then return r end end
    error("Missing ranking row " .. id)
end
local function near(actual, expected)
    assert(type(actual) == "number" and math.abs(actual - expected) < 1e-6,
        "Expected " .. tostring(expected) .. ", got " .. tostring(actual))
end
fire("ADDON_LOADED", "GoldTrail")
assert(A.charDB.camps["wetlands-crocolisk"].count == 3 and not A.charDB.camps["mob-1400-11"])
assert(A.charDB.camps["epl-bats"].count == 5 and not A.charDB.camps["mob-8600-139"])
A.ResetFarmSettings()
local catalogUpdates
SkillUpForever = {API = {Subscribe = function(callback) catalogUpdates = callback end}}
local sourceUpdates, marketUpdates, marketItem = 0, 0, nil
A.RefreshCraftDetails = function(sources, id)
    if sources then sourceUpdates = sourceUpdates + 1
    else marketUpdates, marketItem = marketUpdates + 1, id end
end
fire("PLAYER_LOGIN")
flush()
assert(catalogUpdates)
catalogUpdates({shopping = true})
assert(sourceUpdates == 0 and #timers == 0)
catalogUpdates({professions = true, shopping = true})
assert(sourceUpdates == 1 and #timers == 0)
SkillUpForever.API.Recipes = function() return nil, "loading" end
A.GetCatalogRecipes()
SkillUpForever.API.Recipes = function() return {18560} end
catalogUpdates({professions = true, shopping = true})
assert(sourceUpdates == 2 and #timers == 1)
A.GetCatalogRecipes()
flush()
fire("TRAINER_SHOW")
fire("TRAINER_UPDATE")
fire("TRAINER_CLOSED")
assert(#timers == 1)
flush()

do
    C_AuctionHouse = {GetCommoditySearchResultsQuantity = function() return 7 end}
    fire("AUCTION_HOUSE_SHOW")
    fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2589)
    assert(marketUpdates == 1 and marketItem == 2589 and #timers == 0)
    fire("AUCTION_HOUSE_CLOSED")
    fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2589)
    assert(marketUpdates == 1 and #timers == 0)
    GetInboxNumItems = function() return 0 end
    GetInboxInvoiceInfo = noOp
    fire("MAIL_SHOW")
    fire("MAIL_INBOX_UPDATE")
    fire("MAIL_CLOSED")
    assert(marketUpdates == 2 and marketItem == nil and #timers == 0)
    C_AuctionHouse, GetInboxNumItems, GetInboxInvoiceInfo = nil, nil, nil
end

-- Item metadata can briefly disappear again before the queued ranking refresh.
do
    local id, failedID, lateID = 999999, 999998, 999997
    local requests, renders, auction = {}, 0, 500
    local originalRender = A.Render
    C_Item.RequestLoadItemDataByID = function(requested)
        requests[requested] = (requests[requested] or 0) + 1
    end
    Auctionator = {API = {v1 = {
        GetAuctionPriceByItemID = function() return auction end,
        GetAuctionAgeByItemID = function() return 0 end,
    }}}
    missing[id] = true
    assert(A.Quote({}, id).sell == nil)
    fire("GET_ITEM_INFO_RECEIVED", id, true)
    fire("ITEM_DATA_LOAD_RESULT", id, true)
    assert(#timers == 1 and A.Quote({}, id).sell == nil and requests[id] == 1)
    missing[id] = nil
    table.remove(timers, 1)()
    missing[id] = true
    assert(#timers == 1)
    A.Render = function()
        renders = renders + 1
        local quote = A.Quote({}, id)
        assert(quote.name == "item " .. id and quote.sell == 100 and quote.auction == 500)
    end
    flush()
    fire("GET_ITEM_INFO_RECEIVED", id, true)
    assert(#timers == 0 and renders == 1 and requests[id] == 1)
    missing[failedID] = true
    assert(A.Quote({}, failedID).sell == nil)
    fire("ITEM_DATA_LOAD_RESULT", failedID, false)
    assert(#timers == 0 and A.Quote({}, failedID).sell == nil and requests[failedID] == 2)
    fire("GET_ITEM_INFO_RECEIVED", failedID, false)
    missing[failedID] = nil
    fire("ITEM_DATA_LOAD_RESULT", failedID, true)
    flush()
    assert(renders == 2 and A.Quote({}, failedID).sell == 100)

    missing[lateID] = true
    assert(A.Quote({}, lateID).sell == nil)
    fire("ITEM_DATA_LOAD_RESULT", lateID, true)
    for _ = 1, 5 do if #timers > 0 then table.remove(timers, 1)() end end
    assert(#timers == 0 and renders == 2 and requests[lateID] == 1)
    fire("GET_ITEM_INFO_RECEIVED", lateID, true)
    assert(#timers == 0)
    missing[lateID] = nil
    fire("GET_ITEM_INFO_RECEIVED", lateID, true)
    flush()
    assert(renders == 3 and A.Quote({}, lateID).sell == 100)
    auction = 700
    assert(A.Quote({}, id).auction == 700)
    A.Render, Auctionator, C_Item.RequestLoadItemDataByID = originalRender, nil, nil
    missing[id] = nil
end

local spellbinder = "wpl-crusader"
A.selectedFarm = row(spellbinder)
assert(A.selectedFarm.value == nil and row("felwood-water").value == nil)
local slash = SlashCmdList.GOLDTRAIL
assert(SLASH_GOLDTRAIL1 == "/goldtrail" and SLASH_GOLDTRAIL2 == "/gt")
local toggled = false
A.ToggleWindow = function() toggled = true end
slash("")
assert(toggled)
slash("batch 3")
assert(A.charDB.batch == 3)
slash("batch 5")
slash("sellthrough 50")
assert(A.charDB.sellThrough == 50)
slash("sellthrough 70")
slash("camp 4 10")
near(row(spellbinder).value, 24 * 0.346 * 2 * 100)
slash("rate 30")
near(row(spellbinder).value, 30 * 0.346 * 2 * 100)
slash("rate auto")
slash("camp 1 120")
near(row(spellbinder).value, 0.5 * 0.346 * 2 * 100)
slash("camp 0 10")
missing[14047] = true
near(row(spellbinder).value, 0)
slash("camp auto")
slash("rate 0")
near(row(spellbinder).value, 0)
slash("rate auto")
assert(row(spellbinder).value == nil)
missing[14047] = nil

local skin = "wetlands-crocolisk-skin"
local killLoot, skinLoot = (0.594 + 0.551) * 100, (0.507 + 0.419 + 0.049 + 0.024) * 100
assert(row(skin).label == "Measure mob availability")
A.selectedFarm = row(skin)
slash("camp 4 10")
near(row(skin).value, 24 * (killLoot + skinLoot))
near(row("wetlands-crocolisk").value, 24 * killLoot)
missing[3667] = true
assert(not row(skin).partial and not row("wetlands-crocolisk").partial)
near(row(skin).value, 24 * (killLoot + skinLoot))
near(row("wetlands-crocolisk").value, 24 * killLoot)
missing[3667] = nil
local sharedCampKeys = {}
for _, campKey in pairs(A.sharedFarmCamps) do sharedCampKeys[campKey] = true end
for _, route in ipairs(A.routes) do
    if route.skill == 393 then
        assert(route.killLoot and #route.killLoot > 0, route.id)
        assert(sharedCampKeys[route.campKey or route.id], route.id)
    end
    if route.kind == "mob" or route.skill == 393 then
        local spot = assert(A.FarmSpot(route), route.id)
        assert(spot.map > 0 and #spot.points > 0, route.id)
        for _, point in ipairs(spot.points) do
            assert(point.x > 0 and point.x < 1 and point.y > 0 and point.y < 1, route.id)
        end
    else
        assert(not A.FarmSpot(route), route.id)
    end
end

local skinRow = row(skin)
assert(not A.SaveFarmSettings(skinRow, "30", "4", "0"))
assert(A.FarmSettings(skinRow) == nil)
near(row(skin).value, 24 * (killLoot + skinLoot))
assert(A.SaveFarmSettings(skinRow, "0", "4", "12,5"))
assert(A.FarmSettings(skinRow) == 0)
near(row(skin).value, 0)
near(row("wetlands-crocolisk").value, 19.2 * killLoot)
assert(A.SaveFarmSettings(skinRow, "", "", ""))
assert(row(skin).label == "Measure mob availability" and row("wetlands-crocolisk").label == "Measure mob availability")
assert(A.SaveFarmSettings(skinRow, "30", "4", "10"))
assert(A.SaveFarmSettings(row(spellbinder), "20", "", ""))
A.ResetFarmSettings()
assert(row(skin).label == "Measure mob availability" and row("wetlands-crocolisk").label == "Measure mob availability")
assert(row(spellbinder).value == nil)
assert(GoldTrailCharDB.recipes[171] == recipes)

local combat, visitedMap, visible = false, nil, false
local pins, navigation, activeStop = {}, {}, nil
local map = {
    AddDataProvider = function(self, provider) self.provider = provider; provider.map = self end,
    IsShown = function() return visible end,
    GetMapID = function() return visitedMap end,
    RemoveAllPinsByTemplate = function() pins = {} end,
    AcquirePin = function(_, template, stop) assert(template == "GoldTrailFarmPinTemplate"); pins[#pins + 1] = stop end,
}
C_Map = {
    OpenWorldMap = function(id) visitedMap, visible = id, true end,
    GetMapInfo = function(id) return {name = "Map " .. id} end,
    GetBestMapForUnit = function() return 1429 end,
    GetPlayerMapPosition = function() return {GetXY = function() return 0.29, 0.73 end} end,
}
WorldMapFrame = map
InCombatLockdown = function() return combat end
securecallfunction = function(fn, ...) return fn(...) end
Mixin = function(target, ...)
    for i = 1, select("#", ...) do
        for k, v in pairs(select(i, ...)) do target[k] = v end
    end
    return target
end
CreateFromMixins = function(...) return Mixin({}, ...) end
MapCanvasPinMixin = {}
MapCanvasDataProviderMixin = {GetMap = function(self) return self.map end}
ShortestPathForever = {API = {
    NavigateRoute = function(owner, stops)
        assert(owner == "GoldTrail")
        navigation[#navigation + 1] = stops
        activeStop = 1
        return true
    end,
    CurrentStop = function(owner) assert(owner == "GoldTrail"); return activeStop end,
}}
local wolves = row("elwynn-wolf")
assert(A.ShowFarmMap(wolves))
assert(visitedMap == 1429 and #pins == 3 and #navigation == 1)
near(navigation[1][1].x, 0.29)
near(navigation[1][2].x, 0.35)
near(navigation[1][3].x, 0.37)
activeStop = 2
C_Map.GetPlayerMapPosition = function() return {GetXY = function() return 0.37, 0.63 end} end
assert(A.ShowFarmMap(wolves) and #navigation == 1)
near(pins[1].x, 0.29)
combat = true
assert(not A.ShowFarmMap(wolves) and #navigation == 1)
combat = false
ShortestPathForever.API.NavigateRoute = function() return false end
assert(A.ShowFarmMap(row(spellbinder)))
assert(visitedMap == 1422 and #pins == 1)
ShortestPathForever = nil
assert(A.ShowFarmMap(wolves) and #pins == 3)
visitedMap = 1426
map.provider:OnMapChanged()
assert(#pins == 0)
C_Map.OpenWorldMap = noOp
assert(not A.ShowFarmMap(wolves) and visitedMap == 1426)

local reagent, merchant, entry = 9000, nil, nil
UnitName = function() return merchant end
GetZoneText = function() return "Town" end
GetSubZoneText = function() return "" end
GetMerchantNumItems = function() return 1 end
GetMerchantItemID = function() return reagent end
C_MerchantFrame = {GetItemInfo = function() return entry end}
local function visit(name, pack, price)
    merchant = name
    entry = {numAvailable = -1, hasExtendedCost = false, stackCount = pack, price = price}
    fire("MERCHANT_SHOW")
end
local function quote() return A.Quote({}, reagent) end
A.charDB.merchants = {[reagent] = {where = "Old – Town", pack = 1, unit = 10}}
visit("Expensive", 1, 12)
near(A.Purchase(quote()), 10)
visit("Old", 1, 15)
near(A.Purchase(quote()), 12)
visit("Three", 3, 8)
visit("Five", 5, 12)
local spend, consumed, locations = A.ShoppingLine(quote(), 8, 0, true)
near(spend, 20)
near(consumed, 20)
assert(locations:find("Three", 1, true) and locations:find("Five", 1, true))
local withAuction = quote()
withAuction.auction = 3
near(A.ShoppingLine(withAuction, 7, 1), 15) -- 5 from a vendor and 1 from the AH

local stockSize = 0
GetMerchantNumItems = function() return stockSize end
GetMerchantItemID = function(i) if i == 1 then return reagent + 1 end end
-- An empty window and a partially loaded list cannot invalidate previous stock.
fire("MERCHANT_SHOW")
near(A.Purchase(quote()), 12 / 5)
stockSize = 2
fire("MERCHANT_UPDATE")
near(A.Purchase(quote()), 12 / 5)
assert(A.charDB.merchants[reagent + 1] == nil)
-- Five now stocks a different item. Three's offer still applies to the original item.
stockSize = 1
fire("MERCHANT_UPDATE")
near(A.Purchase(quote()), 8 / 3)
near(A.Purchase(A.Quote({}, reagent + 1)), 12 / 5)

local remaining = {}
C_TradeSkillUI = {
    GetRecipeCooldown = function(id) if professionOpen then return remaining[id] end end,
    GetBaseProfessionInfo = noOp, GetAllRecipeIDs = noOp, GetRecipeInfo = noOp, GetRecipeSchematic = noOp,
}
professionOpen = true
remaining[501] = 3600
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast1", 501)
fire("TRADE_SKILL_ITEM_CRAFTED_RESULT", {itemID = 9501})
near(recipes[501].cooldownUntil, now + 3600)
assert(not recipes[502].hasCooldown and not recipes[502].cooldownUntil)
professionOpen = false
-- The shared cooldown becomes observable for recipe 502 only after both immediate checks.
GetTime = function() return 10 end
C_Spell = {GetSpellCooldown = function(id)
    if id == 502 then return {startTime = 10, duration = 3600} end
end}
flush()
C_Spell, GetTime = nil, nil
for _, id in ipairs({501, 502}) do
    near(recipes[id].cooldownUntil, now + 3600)
    assert(row("craft-" .. id).value == nil)
end
assert(row("craft-504").value == 500)
fire("UNIT_SPELLCAST_SUCCEEDED", "party1", "cast2", 503)
assert(not recipes[503].cooldownNeedsCheck)
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast3", 503)
flush()
assert(recipes[503].cooldownNeedsCheck and row("craft-503").value == nil)
now = now + 3601
near(row("craft-501").value, 100)

-- A recipe from a profession the character has never trained can be priced before opening its window.
local mooncloth, felcloth = 18560, 14256
A.charDB.merchants[felcloth] = {where = "Test vendor", unit = 10}
local candidate = row("craft-" .. mooncloth)
near(candidate.value, 80)
assert(candidate.potential and candidate.subtitle:find("Profession required", 1, true))
assert(candidate.professionID == 197 and candidate.professionOwned == false and candidate.professionRequirementsMet == false)
profile.skillsReady = false
local loading = row("craft-" .. mooncloth)
assert(loading.professionOwned == nil and loading.professionRequirementsMet == nil)
profile.skillsReady = true
local description = table.concat(candidate.loadDetails(), "\n")
assert(description:find("|cffff6666Tailoring untrained · requires 230|r", 1, true))
assert(description:find("one craft every 95 h", 1, true) and description:find("Qia in Everlook", 1, true))

-- The live scan keeps unlearned recipes and replaces the catalog schematic when available.
local learned, missingSchematic, atMoonwell, recraft = false, false, false, false
local hasSpecialization = true
profile.skills[197] = {name = "Tailoring", rank = 225, max = 300}
Enum = {CraftingReagentType = {Basic = 0}, RecipeRequirementType = {SpellFocus = 0}}
C_TradeSkillUI.GetBaseProfessionInfo = function() return {professionID = 197} end
C_TradeSkillUI.GetAllRecipeIDs = function() return {mooncloth, 505} end
C_TradeSkillUI.GetRecipeInfo = function(id)
    return {name = id == mooncloth and "Mooncloth" or "Native recipe", learned = id == mooncloth and learned, hasCooldown = id == mooncloth}
end
C_TradeSkillUI.GetRecipeSchematic = function(id)
    if not missingSchematic then
        return {outputItemID = id == mooncloth and 14342 or 19500, quantityMin = 1, isRecraft = recraft and id == mooncloth,
            reagentSlotSchematics = {{reagentType = 0, quantityRequired = 2, reagents = {{itemID = felcloth}}}}}
    end
end
C_TradeSkillUI.GetRecipeRequirements = function(id)
    return id == mooncloth and {{type = 0, name = "Moonwell", met = atMoonwell},
        {type = 3, name = "Sample specialization", met = hasSpecialization}} or {}
end
C_TradeSkillUI.GetRecipeSourceText = function(id)
    if id == 505 then return "Train with a tailor in Test City." end
end
professionOpen = true
missing[19500] = true
assert(A.ScanRecipes())
assert(not A.IsCachedRecipe(mooncloth))
candidate = row("craft-" .. mooncloth)
assert(candidate.professionOwned and candidate.professionRequirementsMet == false)
description = table.concat(candidate.loadDetails(), "\n")
assert(description:find("|cffff6666Tailoring 225/300 · requires 230|r", 1, true))
assert(description:find("|cffff6666Station or location — Moonwell|r", 1, true))
for _, craft in ipairs(A.GetRecipes()) do assert(craft.id ~= 505) end
fire("ITEM_DATA_LOAD_RESULT", 19500, true)
fire("GET_ITEM_INFO_RECEIVED", 19500, true)
assert(#timers == 1)
missing[19500] = nil
table.remove(timers, 1)()
missing[19500] = true
flush()
assert(table.concat(row("craft-505").loadDetails()):find("Train with a tailor in Test City.", 1, true))
assert(row("craft-505").professionRequirementsMet == nil)
missing[19500] = nil
profile.skills[197].rank = 230
candidate = row("craft-" .. mooncloth)
-- Matching the skill requirements is independent of learning the recipe or standing at the Moonwell.
assert(candidate.potential and candidate.professionRequirementsMet)

-- Learning is reflected even when an item or schematic is temporarily unavailable.
learned, missingSchematic, atMoonwell = true, true, true
remaining[mooncloth] = 0
assert(A.ScanRecipes() and A.IsCachedRecipe(mooncloth))
candidate = row("craft-" .. mooncloth)
assert(not candidate.potential and not candidate.loadDetails)
near(candidate.value, 80)
missingSchematic = false
remaining[mooncloth] = 7200
assert(A.ScanRecipes())
candidate = row("craft-" .. mooncloth)
assert(candidate.value == nil and table.concat(candidate.details):find("|cffff6666On cooldown for about 2 h.|r", 1, true))
assert(candidate.professionRequirementsMet)
now = now + 7201
near(row("craft-" .. mooncloth).value, 80)

-- A sampled durable requirement stays red when closing the profession. Location checks are live.
hasSpecialization, atMoonwell = false, false
assert(A.ScanRecipes())
professionOpen = false
candidate = row("craft-" .. mooncloth)
assert(candidate.potential and table.concat(candidate.details):find("|cffff6666Requirement — Sample specialization|r", 1, true))
assert(candidate.professionRequirementsMet == false)
assert(not table.concat(candidate.details):find("|cffff6666Station or location", 1, true))

-- A catalog record cannot restore a schematic that the live client rejected.
professionOpen, atMoonwell, hasSpecialization, recraft = true, true, true, true
assert(A.ScanRecipes())
for _, craft in ipairs(A.GetRecipes()) do assert(craft.id ~= mooncloth) end
recraft = false
remaining[mooncloth] = 0
assert(A.ScanRecipes())
near(row("craft-" .. mooncloth).value, 80)

-- With a 5% cut the quoted AH sale nets 190, versus 100 from a vendor.
-- Materials cost 120, so the minimum profitable share rounds up to 22.3%.
A.charDB.vendorOnly = false
A.charDB.merchants[felcloth].unit = 60
Auctionator = {API = {v1 = {
    GetAuctionPriceByItemID = function(_, id) if id == 14342 then return 200 end end,
    GetAuctionAgeByItemID = function() return 0 end,
}}}
candidate = row("craft-" .. mooncloth)
near(candidate.value, 43)
assert(table.concat(candidate.details):find("sell at least 22.3% of output", 1, true))
A.charDB.merchants[felcloth].unit = 96
assert(table.concat(row("craft-" .. mooncloth).details):find("even selling every unit", 1, true))
A.charDB.merchants[felcloth].unit, A.charDB.vendorOnly, Auctionator = 10, true, nil

-- The spellbook corrects a cached learned flag after the character loses a recipe.
IsPlayerSpell = function(id) if id == mooncloth then return false end end
professionOpen = false
candidate = row("craft-" .. mooncloth)
assert(candidate.potential and candidate.loadDetails)
near(candidate.value, 80)
IsPlayerSpell = nil

professionOpen, profile.skills[197], Enum = false, nil, nil

-- Only SkillUp is installed. Check the skill filter and the text against the same evidence.
do
    local originalProvider = SkillUpForever
    local hammer, bracers, seasonal, newRecipe, estimate = 16973, 9201, 430397, 1987654, 3915
    local skills = {[hammer] = 164, [bracers] = 165, [seasonal] = 164, [newRecipe] = 164, [estimate] = 197}
    local ranks = {[hammer] = 255, [bracers] = 155, [newRecipe] = 10, [estimate] = 1}
    SkillUpForever = {API = {
        Recipes = function() return {hammer, bracers, seasonal, newRecipe, estimate} end,
        Recipe = function(id) return {skillLineID = skills[id], output = {itemID = 14342, quantity = 1},
            reagents = {{itemID = felcloth, quantity = 1}}} end,
        RecipeRequirement = function(id) return {skill = ranks[id], source = (id == bracers or id == estimate) and "trainer" or "item"} end,
    }}
    profile.skills[164] = {name = "Blacksmithing", rank = 255, max = 300}
    profile.skills[165] = {name = "Leatherworking", rank = 155, max = 300}
    local master, learnedSeasonal = false, false
    IsPlayerSpell = function(id)
        if id == 17040 then return master end
        if id == seasonal then return learnedSeasonal end
        return false
    end
    assert(row("craft-" .. hammer).professionRequirementsMet == false)
    master = true
    assert(row("craft-" .. hammer).professionRequirementsMet)
    assert(row("craft-" .. newRecipe).professionRequirementsMet == nil)
    local below = row("craft-" .. bracers)
    local detail = table.concat(below.loadDetails(), "\n")
    assert(below.professionRequirementsMet == false and detail:find("requires 160 (Forever trainer)", 1, true))
    assert(not detail:find("requires 155", 1, true) and table.concat(below.loadDetails(), "\n") == detail)
    profile.skills[165].rank = 160
    assert(row("craft-" .. bracers).professionRequirementsMet)
    assert(table.concat(row("craft-" .. estimate).loadDetails(), "\n"):find("may use Classic Era data", 1, true))

    -- Refresh updated requirements even if the provider and its recipe tables stayed in place.
    ranks[hammer] = 260
    A.Refresh(true)
    assert(row("craft-" .. hammer).professionRequirementsMet == false)
    ranks[hammer] = 255
    fire("TRAINER_UPDATE")
    flush()
    assert(row("craft-" .. hammer).professionRequirementsMet)

    -- Older profession scans can contain an unlearned seasonal spell. A known live recipe still wins.
    A.charDB.recipes[164] = {[seasonal] = {id = seasonal, skill = 164, name = "Saved recipe",
        output = 14342, quantity = 1, learned = false, inputs = {}}}
    for _, r in ipairs(A.GetRecipes()) do assert(r.id ~= seasonal) end
    learnedSeasonal = true
    assert(not row("craft-" .. seasonal).potential)
    A.charDB.recipes[164] = nil
    profile.skills[164], profile.skills[165] = nil, nil
    SkillUpForever, IsPlayerSpell = originalProvider, nil
end

local npcs = {
    [1400] = {low = 23, high = 24},
    [4494] = {low = 54, high = 55},
    [7132] = {low = 53, high = 54},
    [101000] = {low = 24, high = 24},
    [101001] = {low = 22, high = 22},
    [101002] = {low = 25, high = 25},
    [101003] = {low = 15, high = 15},
    [101004] = {low = 20, high = 20, side = "H"},
    [101005] = {low = 20, high = 20},
    [101006] = {low = 20, high = 20},
}
local zoneDB = {private = {areaIdToUiMapId = {[11] = 1437, [12] = 1429, [99] = 9900}}}
LibQuestieDB = {
    Npc = {
        GetAllIds = function() return {1400, 4494, 7132, 101000, 101001, 101002, 101003, 101004, 101005, 101006} end,
        minLevel = function(id) return npcs[id].low end,
        maxLevel = function(id) return npcs[id].high end,
        friendlyToFaction = function(id) return npcs[id].side end,
        spawns = function(id)
            if id == 1400 then return {[11] = {{38, 31}, {39, 31}, {19, 59}, {19, 58}, {18, 57}}} end
            return {[id == 101006 and 99 or 12] = {{41, 52}, {43, 55}}}
        end,
        name = function(id) return "NPC " .. id end,
        rank = function() return 0 end,
    },
    Support = {Get = function(name)
        if name == "ZoneDB" then return zoneDB end
        if name == "QuestieClassicItemDrops" then
            return {wowheadData = {[9003] = {[101001] = 25, [1400] = 10}, [9006] = {[1400] = 25}}}
        end
    end},
}
Enum = {UIMapType = {Zone = 3}}
C_Map.GetMapInfo = function(map)
    if map == 1429 then return {name = "Elwynn Forest", mapType = 3} end
    if map == 1437 then return {name = "Wetlands", mapType = 3} end
end
A.mobLootUpdated = "2026-11-25T19:41:00Z"
A.mobLoot = {[101000] = {source = "Test observations", outputs = {
    {id = 9001, chance = 0.5, qty = 2, sample = 40}, {id = 9002, chance = 0.2, qty = 1},
    {id = 9004, chance = 0.8, qty = 1, perLootWindow = true, source = "Test conditionnel"},
    {id = 9005, chance = 0.05, qty = 1, perLootWindow = true, source = "Test conditionnel"},
}}, [1400] = {trials = {kills = 100, opened = 100, lootable = 100},
    coin = {chance = 0.5, qty = 20, drops = 50, source = "Test coin"},
    outputs = {{id = 3667, chance = 0.4, qty = 2, drops = 40, source = "Test Forever"},
        {id = 9007, chance = 0.25, qty = 1, perLootWindow = true}},
}, [101005] = {outputs = {
    {id = 9005, chance = 0.05, qty = 1, perLootWindow = true, source = "Test conditionnel"},
}}}
A.mobClassicLoot = {[1400] = "9003/50/1", [4494] = "9003/20/1", [7132] = "9003/10/1",
    [101000] = "9001/90/1 9004/10/1", [101006] = "9004/90/1"}
A.mobClassicLootSource = "Test Classic"
A.mobClassicPopulation = {[101000] = {12, 300}, [101001] = {8, 300}, [1400] = {10, 300}}
profile.level, profile.faction = 20, "Horde"
local function mobRows()
    local _, ranked = A.Rank()
    local mobs = {}
    for _, entry in ipairs(ranked) do if entry.kind == "mob" then mobs[entry.id] = entry end end
    return mobs
end
missing[9002] = true
local partialForeign = assert(mobRows()["mob-101000-12"])
assert(partialForeign.partial)
missing[9002] = nil
local mobs = mobRows()
local foreign = assert(mobs["mob-101000-12"])
assert(foreign.subtitle:find("opposing faction territory", 1, true))
assert(A.FarmSpot(foreign).map == 1429)
-- Two local positions, a 300-second respawn and a level-adjusted combat ceiling of 27.
local supplyRate = 2 * 3600 / (300 + 3600 / 27)
near(foreign.value, supplyRate * 130)
local details = table.concat(foreign.loadDetails(), "\n")
assert(details:find("40 loot windows", 1, true))
assert(details:find("Test observations", 1, true))
assert(details:find("Test Classic", 1, true))
assert(details:find("80.00% in opened loot windows", 1, true))
assert(details:find("item 9004 — 10.00% drop chance", 1, true))
assert(details:find("no per-kill drop rate", 1, true))
assert(mobs["mob-101001-12"].value > 0)
assert(mobs["mob-101005-12"].value == nil)
assert(mobs["mob-101005-12"].label == "No per-kill drop rate")
local conditionalDetails = table.concat(mobs["mob-101005-12"].loadDetails(), "\n")
assert(not conditionalDetails:find("items/hour", 1, true))
assert(not conditionalDetails:find("independent attempts", 1, true))
assert(not mobs["mob-101002-12"] and not mobs["mob-101003-12"] and not mobs["mob-101004-12"])
assert(not mobs["mob-101006-99"])
assert(not mobs["elwynn-bandit"])
missing[9002] = true
foreign = mobRows()["mob-101000-12"]
assert(not foreign.partial)
near(foreign.value, supplyRate * 130)
near(partialForeign.value, supplyRate * 110)
missing[9002] = nil
slash("level 2")
mobs = mobRows()
assert(A.charDB.mobBuffer == 2 and not mobs["mob-101000-12"] and mobs["mob-101001-12"])
profile.level = 23
mobs = mobRows()
assert(mobs["mob-101000-12"] and mobs["mob-101002-12"])
profile.level = 24
local hunt = "mob-1400-11"
local dynamicCrocolisk = row(hunt)
assert(dynamicCrocolisk.campKey == row(skin).campKey)
assert(A.FarmSpot(dynamicCrocolisk).points == A.FarmSpot(row(skin)).points)
A.selectedFarm = dynamicCrocolisk
slash("camp 4 10")
local regularLoot = 80 + 50 + 25 + 55.1 + 10 -- Forever, VMaNGOS, Questie, ItemTree and coin.
near(row(hunt).value, 24 * regularLoot)
near(row(skin).value, 24 * (regularLoot + skinLoot))
local skinDetails = table.concat(row(skin).loadDetails(), "\n")
assert(skinDetails:find("Test Forever", 1, true) and skinDetails:find("Test coin", 1, true))
assert(skinDetails:find("25.00% in opened loot windows", 1, true))
missing[3667] = true
near(row(hunt).value, 24 * regularLoot)
near(row(skin).value, 24 * (regularLoot + skinLoot))
missing[3667] = nil
assert(not mobRows()["wetlands-crocolisk"])
A.selectedFarm = row(skin)
slash("camp 2 10")
near(row(hunt).value, 12 * regularLoot)
slash("camp auto")
near(row(hunt).value, 20 * regularLoot)
local skinRate = 2 * 3600 / (300 + 3600 / 47)
near(row(skin).value, skinRate * (regularLoot + skinLoot))
profile.level = 60
assert(not mobRows()[hunt])
local highLevelSkin = row(skin)
assert(highLevelSkin.paceSource == "estimate")
near(highLevelSkin.value, skinRate * (regularLoot + skinLoot))

local observed = A.mobLoot
A.mobLoot, A.mobLootResets = {}, {[1400] = "2026-11-25"}
local resetSkin = row(skin)
assert(resetSkin.partial)
near(resetSkin.value, skinRate * skinLoot)
local resetDetails = table.concat(resetSkin.loadDetails(), "\n")
assert(resetDetails:find("No per-kill item rates", 1, true) and resetDetails:find("Forever loot changed on", 1, true))
A.mobLoot, A.mobLootResets = observed, nil
profile.level = 8
A.charDB.pace = {["elwynn-bandit"] = 30}
local legacy = assert(mobRows()["elwynn-bandit"])
assert(legacy.subtitle:find("your measured pace", 1, true))
assert(legacy.value == nil and legacy.label == "No per-kill drop rate")
assert(A.charDB.pace["elwynn-bandit"] == 30)

profile.level = 55
mobs = mobRows()
local dynamicSpellbinder, dynamicHorror = mobs["mob-4494-12"], mobs["mob-7132-12"]
assert(dynamicSpellbinder.label == "Measure mob availability" and dynamicSpellbinder.value == nil)
assert(dynamicHorror.label == "Measure mob availability" and dynamicHorror.value == nil)
A.selectedFarm = dynamicSpellbinder
slash("camp 4 10")
near(mobRows()["mob-4494-12"].value, 24 * 0.2 * 100)
A.selectedFarm = dynamicHorror
slash("rate 20")
near(mobRows()["mob-7132-12"].value, 20 * 0.1 * 100)

local frames = {}
local function frame()
    local control = {shown = true, scripts = {}, height = 620}
    function control:SetSize(_, height) self.height = height end
    function control:GetHeight() return self.height end
    function control:GetWidth() return 900 end
    function control:GetStringHeight() return 20 end
    function control:SetText(value) self.label = value end
    function control:SetScript(event, handler) self.scripts[event] = handler end
    function control:Show()
        self.shown = true
        if self.scripts.OnShow then self.scripts.OnShow(self) end
    end
    function control:Hide() self.shown = false end
    function control:IsShown() return self.shown end
    control.CreateFontString, control.CreateTexture = frame, frame
    frames[#frames + 1] = control
    return setmetatable(control, {__index = function() return noOp end})
end
CreateFrame, UIParent, UISpecialFrames, StaticPopupDialogs = frame, frame(), {}, {}
unpack, tinsert = unpack or table.unpack, table.insert
assert(loadfile("src/Window.lua"))("GoldTrail", A)
local ranked = {}
for i = 1, 61 do ranked[i] = {id = tostring(i), kind = "mob"} end
A.Rank = function() return profile, ranked, "" end
A.ToggleWindow()
assert(A.selectedFarm.id == "1")
table.insert(ranked, table.remove(ranked, 1))
A.Render()
assert(A.selectedFarm.id == "2")
local function controlWithLabel(label)
    for _, control in ipairs(frames) do
        if control.label == label then return control end
    end
    error("Missing control " .. label)
end
assert(controlWithLabel("61 results  •  page 1/3"))
local nextPage = controlWithLabel(">")
nextPage.scripts.OnClick(nextPage)
assert(A.selectedFarm.id == "32")
assert(controlWithLabel("61 results  •  page 2/3"))
ranked[31], ranked[32] = ranked[32], ranked[31]
A.Render()
assert(A.selectedFarm.id == "32")
assert(controlWithLabel("61 results  •  page 2/3"))
for i = 61, 30, -1 do ranked[i] = nil end
A.Render()
assert(controlWithLabel("29 results  •  page 1/1"))
print("Passed farm settings, maps, dynamic mob ranking, loot pricing, pagination, merchant packs and crafting cooldown regressions.")
