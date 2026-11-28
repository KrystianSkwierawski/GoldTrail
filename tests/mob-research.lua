-- Run from the addon root. Uses the shipped loot and population snapshots with simulated client prices.
local A = {}
CreateFrame = function() return {RegisterEvent = function() end, SetScript = function() end} end
SlashCmdList = {}
for _, name in ipairs({"Routes", "FarmSpots", "MobLoot", "MobClassicLoot", "MobEvidence", "MobLocations", "MobCatalog", "Market", "Ranking", "Main"}) do
    assert(loadfile("src/" .. name .. ".lua"))("GoldTrail", A)
end
local npcCount, measured, windows = 0, 0, 0
for _, npc in pairs(A.mobLoot) do
    npcCount = npcCount + 1
    local priced = {}
    for _, output in ipairs(npc.outputs) do
        assert(not A.mobQuestItems[output.id] and output.chance > 0 and output.chance <= 1 and output.qty >= 1)
        if output.perLootWindow then
            windows = windows + 1
            assert(output.sample >= 20 and output.reporters >= 3)
        else
            measured = measured + 1
            assert(not priced[output.id] and output.drops <= npc.trials.opened
                and npc.trials.opened <= npc.trials.lootable and npc.trials.lootable <= npc.trials.kills)
            priced[output.id] = true
        end
    end
end
assert(npcCount > 0 and measured > 0 and windows > 0)

-- Actual QuestieDB 1.1.4 positions for the four reported species. Prices here deliberately favor air.
local targets = {
    [9377]  = {"Swirling Vortex", 33, 34, 400, {{82.2,62.71},{71.58,90.45},{75.34,52.83},{71.19,57.3},{71.94,66.07},{77.33,71.36}}},
    [11576] = {"Whirlwind Ripper", 32, 34, 405, {{41.99,29.13},{44.63,20.34},{62.24,27.26},{45.18,38.98}}},
    [11577] = {"Whirlwind Stormwalker", 35, 37, 405, {{43.32,62.37},{42.49,54.13},{41.1,51.04},{42.59,61.35}}},
    [11578] = {"Whirlwind Shredder", 32, 34, 405, {{62.58,79.24},{61.90,76.8},{61.65,80.06},{61.26,76.91}}},
}
local zone = {private = {areaIdToUiMapId = {[400] = 1441, [405] = 1443}, uiMapIdToAreaId = {[1441] = 400, [1443] = 405}}}
LibQuestieDB = {Support = {Get = function(name) if name == "ZoneDB" then return zone end end},
    Npc = {
        GetAllIds = function() return {9377, 11576, 11577, 11578} end,
        minLevel = function(id) return targets[id][2] end, maxLevel = function(id) return targets[id][3] end,
        spawns = function(id) return {[targets[id][4]] = targets[id][5]} end, name = function(id) return targets[id][1] end,
        rank = function() return 0 end, friendlyToFaction = function() end,
    }}
Enum = {UIMapType = {Zone = 3}}
C_Map = {GetMapInfo = function(map) return {mapType = 3, name = map == 1441 and "Thousand Needles" or "Desolace"} end}
C_Item = {GetItemInfo = function(id)
    return "Item " .. id, nil, nil, nil, nil, nil, nil, nil, nil, nil, id == 7069 and 100000 or 100, nil, nil, 0
end}
A.charDB = {mobBuffer = 4, sellThrough = 70, vendorOnly = true}
A.GetProfile = function() return {level = 35, faction = "Horde", skills = {}} end
A.Refresh = function() end
A.GetRecipes = function() return {} end
GetMoney, GetServerTime = function() return 0 end, function() return 0 end
local function mobRows()
    local _, ranked = A.Rank()
    local rows = {}
    for _, row in ipairs(ranked) do if row.kind == "mob" then rows[row.id] = row end end
    return rows
end
local rows = mobRows()
local function near(a, b) assert(math.abs(a-b) < 0.0001) end
for id, npc in pairs(targets) do
    local key = ("mob-%d-%d"):format(id, npc[4])
    local row = assert(rows[key])
    assert(row.value == nil and row.score == nil and row.label == "Measure mob availability", npc[1])
    assert(table.concat(row.loadDetails(), "\n"):find("Estimated loot value per attempt", 1, true))
    assert(A.SaveFarmSettings(row, "", "1", "10"))
    local six = mobRows()[key]
    assert(six.paceSource == "camp" and six.value > 0)
    assert(A.SaveFarmSettings(six, "12", "", ""))
    near(mobRows()[key].value, 2 * six.value)
    assert(A.SaveFarmSettings(six, "", "0", "10"))
    assert(mobRows()[key].value == 0)
    assert(A.SaveFarmSettings(six, "", "", ""))
    assert(mobRows()[key].score == nil)
end

local points = {{9.9,50},{10.1,50},{9.9,50},{80.1,50},{80.2,50},{80.3,50}}
local selectLeft = "275/1"
local left = A.MobLocation(points, selectLeft)
assert(left.count == 2 and left.witnesses == 1 and #left.points == 2)
local reversed = {}
for i = #points, 1, -1 do reversed[#reversed + 1] = points[i] end
assert(A.MobLocation(reversed, selectLeft).anchor == left.anchor)
local right = A.MobLocation(points)
assert(right.count == 3 and right.anchor ~= left.anchor and right.sameLegacySite)
local guide = {points = {{x = 0.5, y = 0.5}}}
assert(not A.MobLocation(points, nil, guide).shared)
local observedOnly = A.MobLocation(nil, "0/1 1/3 2499/2")
assert(observedOnly.count == 0 and observedOnly.witnesses == 2 and observedOnly.reportedOnly)
local legacy = "mob-123-405"
local old = {id = legacy, paceKey = legacy .. "@" .. right.anchor, campKey = legacy .. "@" .. right.anchor, sameLegacySite = true}
local relocated = {id = legacy, paceKey = legacy .. "@" .. left.anchor, campKey = legacy .. "@" .. left.anchor}
A.charDB.pace[legacy], A.charDB.camps[legacy] = 0, {count = 1, minutes = 12}
assert(A.FarmSettings(relocated) == nil)
local pace, camp = A.FarmSettings(old)
assert(pace == 0 and camp.minutes == 12 and A.charDB.pace[legacy] == nil)
assert(A.FarmSettings(relocated) == nil)

-- Source disagreement, partial priceable Classic coverage and reset propagation.
A.mobLoot = {[1] = {trials = {kills = 200, opened = 100, lootable = 150},
    outputs = {{id = 10, chance = 0.15, qty = 2, drops = 20}, {id = 11, chance = 0.01, qty = 1, sample = 1000, perLootWindow = true}}}}
A.mobQuestItems, A.mobClassicLoot = {[99] = true}, {[1] = "10/40/1 11/50/1 12/50/1 99/25/1"}
local function inspect()
    local known, conditional = {}, {}
    local evidence = A.MobEvidence(1, {{id=10,chance=0.2,qty=1},{id=20,chance=0.01,qty=1}})
    for _, line in ipairs(evidence.outputs) do
        local group = line.perLootWindow and conditional or known
        assert(not group[line.id])
        group[line.id] = line
    end
    return known, conditional
end
local known, conditional = inspect()
assert(known[10].classicChance == 0.4 and known[10].trials.kills == 200 and known[10].qty == 2)
assert(known[11].referenceConflict and conditional[11] and known[12].referenceConflict)
assert(known[20] and not known[20].referenceConflict and not known[99])
A.mobLootResets = {[1] = "2026-11-25"}
known = inspect()
assert(known[10].observed and known[10].classicChance == nil and not known[11] and not known[20])
print(("Passed the four elemental routes, supply measurements, spatial matching, and source checks on %d NPCs, %d solo rows and %d window rows."):format(npcCount, measured, windows))
