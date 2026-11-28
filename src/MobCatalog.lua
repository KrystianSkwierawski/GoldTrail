local _, A = ...
local fmt = string.format
local min, max = math.min, math.max
local empty = {}
local classicSource = "QuestieDB / Wowhead Classic Era"

-- UiMapIDs from QuestieDB's Forever zone mapping. Territory designations:
-- https://warcraft.wiki.gg/wiki/Classic_zones. Other zones can also contain hostile outposts.
local territory = {
    [1426] = "Alliance", [1429] = "Alliance", [1432] = "Alliance", [1436] = "Alliance",
    [1438] = "Alliance", [1439] = "Alliance",
    [1453] = "Alliance", [1455] = "Alliance", [1457] = "Alliance",
    [1411] = "Horde", [1412] = "Horde", [1413] = "Horde", [1420] = "Horde",
    [1421] = "Horde", [1454] = "Horde", [1456] = "Horde", [1458] = "Horde",
}
local ranks = {
    [1] = "Elite. Check whether your character can defeat it safely.",
    [2] = "Rare elite. Expect a tough fight and a long respawn.",
    [3] = "Boss. May require a group and have a long respawn.",
    [4] = "Rare mob. Expect a long respawn.",
}

local catalog, lastQuery

local function readMapIDs(mapping, result)
    if type(mapping) == "table" then
        for key, value in pairs(mapping) do result[key] = value end
    elseif type(mapping) == "string" then
        for key, value in mapping:gmatch("%[(%d+)%]%s*=%s*(%d+)") do
            result[tonumber(key)] = tonumber(value)
        end
    end
end

local function readClassicLoot(data)
    local byNPC = {}
    local function record(itemID, npcID, percent)
        if not percent or percent <= 0 or percent > 100 then return end
        local drops = byNPC[npcID]
        if not drops then
            drops = {}
            byNPC[npcID] = drops
        end
        drops[#drops + 1] = {id = itemID, chance = percent / 100, qty = 1, source = classicSource}
    end
    if type(data) == "table" then
        for itemID, drops in pairs(data) do
            for npcID, percent in pairs(drops) do record(itemID, npcID, percent) end
        end
    elseif type(data) == "string" then
        for itemID, block in data:gmatch("%[(%d+)%]%s*=%s*{([^}]*)}") do
            itemID = tonumber(itemID)
            for npcID, percent in block:gmatch("%[(%d+)%]%s*=%s*([%d.]+)") do
                record(itemID, tonumber(npcID), tonumber(percent))
            end
        end
    end
    for _, drops in pairs(byNPC) do
        table.sort(drops, function(a, b) return a.id < b.id end)
    end
    return byNPC
end

local function buildCatalog(db, zone)
    local mapIDs, areaByMap, instanceAreas, byLevel, skinningNPCs = {}, {}, {}, {}, {}
    readMapIDs(zone.areaIdToUiMapId, mapIDs)
    readMapIDs(zone.areaIdToUiMapIdOverride, mapIDs)
    readMapIDs(zone.uiMapIdToAreaId, areaByMap)
    readMapIDs(zone.uiMapIdToAreaIdOverride, areaByMap)
    for id, instance in pairs(zone.dungeons or empty) do
        instanceAreas[id] = true
        for _, alias in ipairs(instance[2] or empty) do instanceAreas[alias] = true end
    end
    local npc = db.Npc
    for _, id in ipairs(npc.GetAllIds()) do
        if A.skinningRoutes[id] then skinningNPCs[id] = true end
        local low = npc.minLevel(id)
        local high = npc.maxLevel(id)
        if low and low > 0 then
            high = high and high >= low and high or low
            local bucket = byLevel[low]
            if not bucket then
                bucket = {}
                byLevel[low] = bucket
            end
            bucket[#bucket + 1] = {id = id, high = high}
        end
    end
    local dropData = db.Support.Get("QuestieClassicItemDrops")
    return {db = db, zone = zone, maps = mapIDs, areaByMap = areaByMap, instances = instanceAreas, levels = byLevel,
        skinningNPCs = skinningNPCs,
        classic = readClassicLoot(dropData and dropData.wowheadData)}
end

local function belongsToMap(map)
    if not (C_Map and C_Map.GetMapInfo) then return true end
    local info = C_Map.GetMapInfo(map)
    if not info then return false end
    local mapTypes = Enum and Enum.UIMapType
    return not (mapTypes and info.mapType ~= mapTypes.Zone), info.name
end

local function campSupply(id, rank, location, hasPatrol)
    local pop = A.mobClassicPopulation and A.mobClassicPopulation[id]
    local reason = A.mobCampMeasurements[id]
    if not reason then
        if location.reportedOnly then
            reason = "These map cells record sightings. Time a loop to measure the available targets."
        elseif rank == 2 or rank == 3 or rank == 4 or location.count <= 1 or (pop and pop[1] <= 1) then
            reason = "This target is rare, a boss, or known from only one nearby spawn. Time a full loop."
        elseif not pop or pop[2] <= 0 then
            reason = "The local respawn cycle is unknown. Time a full loop before using an hourly estimate."
        elseif pop[3] then
            reason = "The Classic 1.12 spawn records include restricted or alternate spawns. Measure how many of this target are available in Forever."
        elseif (hasPatrol or pop[4]) and location.count <= 3 then
            reason = "A patrol can pass several map positions. Count distinct targets over full loops."
        end
    end
    if reason or not pop then return reason end
    -- Only local Questie positions contribute to supply. The historical world total is a ceiling.
    return nil, min(location.count, pop[1]), pop[2]
end

local function campLocation(state, area, map, coordinates, sightings, shared, mapInfo)
    if not map or map <= 0 or state.instances[area] then return end
    local info = mapInfo[map]
    if not info then
        local outdoor, mapName = belongsToMap(map)
        info = {outdoor = outdoor, name = mapName}
        mapInfo[map] = info
    end
    if not info.outdoor then return end
    return A.MobLocation(coordinates, sightings[map], shared and shared.map == map and shared), info
end

local function skinningCamps(state, mapInfo)
    local camps, npc = {}, state.db.Npc
    for routeID, campKey in pairs(A.sharedFarmCamps) do
        local id, area = routeID:match("^mob%-(%d+)%-(%d+)$")
        id, area = tonumber(id), tonumber(area)
        if A.skinningRoutes[id] then
            local camp = {evidence = A.MobEvidence(id, state.classic[id]),
                measureCamp = "Time a full loop on this skinning route to establish how many beasts you can claim."}
            camps[id] = camp
            local shared = A.farmSpots[campKey]
            if state.skinningNPCs[id] and shared then
                local spawns = npc.spawns(id) or empty
                local record = A.mobLoot and A.mobLoot[id] or empty
                local location = campLocation(state, area, state.maps[area], spawns[area], record.spots or empty, shared, mapInfo)
                if location and location.shared then
                    local waypoints = npc.waypoints and npc.waypoints(id) or empty
                    camp.measureCamp, camp.spawnSlots, camp.respawnSeconds = campSupply(id, npc.rank(id), location,
                        waypoints[area] and next(waypoints[area]))
                end
            end
        end
    end
    return camps
end

local function addRoutes(routes, profile, low, entry, state, upper, mapInfo, camps)
    local npc, id, high = state.db.Npc, entry.id, entry.high
    local side = profile.faction == "Alliance" and "A" or profile.faction == "Horde" and "H"
    local friendly = npc.friendlyToFaction(id)
    if friendly == "AH" or (side and friendly == side) then return end
    local spawns = npc.spawns(id) or empty
    local record = A.mobLoot and A.mobLoot[id] or empty
    local sightings = record.spots or empty
    if not next(spawns) and not next(sightings) then return end
    local name = npc.name(id) or ("NPC #" .. id)
    local rank = npc.rank(id)
    local waypoints = npc.waypoints and npc.waypoints(id) or empty
    local evidence, usedMaps

    local function addArea(area, coordinates, map)
        local routeID = fmt("mob-%d-%d", id, area)
        local campKey = A.sharedFarmCamps[routeID]
        local shared = campKey and A.farmSpots[campKey]
        local location, info = campLocation(state, area, map, coordinates, sightings, shared, mapInfo)
        if not location then return end
        evidence = evidence or (camps[id] and camps[id].evidence) or A.MobEvidence(id, state.classic[id])
        local risk = {}
        local owner = territory[map]
        if owner and profile.faction and owner ~= profile.faction then
            risk[#risk + 1] = "Enemy faction territory. Watch out for guards and PvP based on your realm rules."
        elseif friendly == "A" or friendly == "H" then
            risk[#risk + 1] = "The target is friendly to the other faction. Watch for nearby guards and NPCs that may assist it."
        end
        if high > upper then
            risk[#risk + 1] = fmt("This target spawns up to level %d here. The pace estimate assumes targets up to level %d.", high, upper)
        elseif high > profile.level then
            risk[#risk + 1] = fmt("Targets on this route can be up to %d levels above your character.", high - profile.level)
        end
        if ranks[rank] then risk[#risk + 1] = ranks[rank] end
        risk[#risk + 1] = "Patrols, respawns, and other players on your layer affect availability."
        local requirements
        if location.reportedOnly then
            requirements = fmt("Forever location reports cover %d nearby map cells. QuestieDB has no usable spawn points for this area.", location.witnesses)
        else
            requirements = fmt("QuestieDB lists %d distinct spawn positions in this cluster.", location.count)
            if location.witnesses > 0 then
                requirements = requirements .. fmt(" Forever sightings overlap %d of its map cells.", location.witnesses)
            else
                requirements = requirements .. " No imported Forever sightings overlap these positions."
            end
        end
        if location.witnesses > 0 and record.spotSource then requirements = requirements .. " " .. record.spotSource end
        local measure, slots, respawn
        if location.shared and camps[id] then
            local camp = camps[id]
            measure, slots, respawn = camp.measureCamp, camp.spawnSlots, camp.respawnSeconds
        else
            measure, slots, respawn = campSupply(id, rank, location, waypoints[area] and next(waypoints[area]))
        end
        local siteKey = location.anchor and (routeID .. "@" .. location.anchor)
        routes[#routes + 1] = {
            id = routeID, npcId = id, areaId = area, kind = "mob", paceKey = siteKey,
            campKey = location.shared and campKey or siteKey, sameLegacySite = location.sameLegacySite and not shared,
            name = name, min = low, mobLow = low, mobHigh = high, territory = owner,
            mobRank = rank, spawnCount = location.count, paceMobLevel = min(high, upper),
            pace = rank == 1 and 30 or 60, spawnSlots = slots, respawnSeconds = respawn,
            place = info.name or ("Area #" .. area),
            action = "Select Show on Map to see the farming area.",
            requirements = requirements, measureCamp = measure, risk = table.concat(risk, " "),
            source = evidence.source, outputs = evidence.outputs, coin = evidence.coin, lootReset = evidence.lootReset,
            lootUnknown = evidence.lootUnknown, spot = {map = map, points = location.points},
        }
        return true
    end
    for area, coordinates in pairs(spawns) do
        local map = state.maps[area]
        if addArea(area, coordinates, map) then
            usedMaps = usedMaps or {}
            usedMaps[map] = true
        end
    end
    for map in pairs(sightings) do
        local area = state.areaByMap[map]
        if area and not (usedMaps and usedMaps[map]) then addArea(area, nil, map) end
    end
end

function A.GetMobRoutes(profile, buffer)
    local db = LibQuestieDB
    local support = db and db.Support and db.Support.Get and db.Support.Get("ZoneDB")
    local zone = support and support.private
    local npc = db and db.Npc
    if not (zone and npc and npc.GetAllIds and npc.minLevel and npc.maxLevel and npc.spawns
        and npc.friendlyToFaction and npc.name and npc.rank) then
        return nil, "Enable QuestieDB for WoW Forever to see dynamic routes. Showing built-in routes."
    end
    if not catalog or catalog.db ~= db or catalog.zone ~= zone then
        catalog, lastQuery = buildCatalog(db, zone), nil
    end
    buffer = buffer or 4
    if lastQuery and lastQuery.level == profile.level and lastQuery.buffer == buffer
        and lastQuery.faction == profile.faction and lastQuery.loot == A.mobLoot
        and lastQuery.classic == A.mobClassicLoot and lastQuery.population == A.mobClassicPopulation
        and lastQuery.resets == A.mobLootResets and lastQuery.questItems == A.mobQuestItems
        and lastQuery.updated == A.mobLootUpdated then
        return lastQuery.routes, lastQuery.status, lastQuery.camps
    end

    local routes, mapInfo = {}, {}
    local camps = skinningCamps(catalog, mapInfo)
    local lower = max(1, profile.level - 4)
    local upper = profile.level + buffer
    for low = 1, upper do
        for _, entry in ipairs(catalog.levels[low] or empty) do
            if entry.high >= lower then addRoutes(routes, profile, low, entry, catalog, upper, mapInfo, camps) end
        end
    end
    local coverage = A.mobLootUpdated and ("loot data from " .. A.mobLootUpdated) or "Classic Era loot"
    local status = fmt("QuestieDB · levels %d–%d · %s", lower, upper, coverage)
    lastQuery = {level = profile.level, buffer = buffer, faction = profile.faction,
        loot = A.mobLoot, classic = A.mobClassicLoot, population = A.mobClassicPopulation,
        resets = A.mobLootResets, questItems = A.mobQuestItems, updated = A.mobLootUpdated, routes = routes, status = status,
        camps = camps}
    return routes, status, camps
end
