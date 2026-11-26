local _, A = ...
local fmt = string.format
local min, max, floor = math.min, math.max, math.floor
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
    [1] = "Elita. Sprawdź, czy postać może ją bezpiecznie pokonać.",
    [2] = "Rzadka elita. Licz się z trudną walką i długim oczekiwaniem na odrodzenie.",
    [3] = "Boss. Może wymagać grupy i mieć długi czas odrodzenia.",
    [4] = "Rzadki mob. Licz się z długim oczekiwaniem na odrodzenie.",
}

local catalog, lastQuery
local importedClassicCache, importedClassicSource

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
            for npcID, percent in block:gmatch("%[(%d+)%]%s*=%s*([%d.]+)%s*,") do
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
    local mapIDs, instanceAreas, byLevel = {}, {}, {}
    readMapIDs(zone.areaIdToUiMapId, mapIDs)
    readMapIDs(zone.areaIdToUiMapIdOverride, mapIDs)
    for id, instance in pairs(zone.dungeons or empty) do
        instanceAreas[id] = true
        for _, alias in ipairs(instance[2] or empty) do instanceAreas[alias] = true end
    end
    local npc = db.Npc
    for _, id in ipairs(npc.GetAllIds()) do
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
    return {db = db, zone = zone, maps = mapIDs, instances = instanceAreas, levels = byLevel,
        classic = readClassicLoot(dropData and dropData.wowheadData)}
end

local function belongsToMap(map)
    if not (C_Map and C_Map.GetMapInfo) then return true end
    local info = C_Map.GetMapInfo(map)
    if not info then return false end
    local mapTypes = Enum and Enum.UIMapType
    return not (mapTypes and info.mapType ~= mapTypes.Zone), info.name
end

-- Guide around one group of nearby points. Markers elsewhere in the zone need a separate route.
local function spawnCell(x, y)
    return floor(x / 10) * 11 + floor(y / 10)
end

local function localSpawns(spawns, sharedSpot)
    local cells, valid = {}, {}
    local best, bestCount
    for _, point in ipairs(spawns) do
        local x, y = point[1], point[2]
        if x and y and x >= 0 and x <= 100 and y >= 0 and y <= 100 then
            local cell = spawnCell(x, y)
            local count = (cells[cell] or 0) + 1
            cells[cell] = count
            valid[#valid + 1] = {x = x / 100, y = y / 100, cell = cell}
            if not bestCount or count > bestCount then best, bestCount = cell, count end
        end
    end
    if not best then return end
    if sharedSpot then
        local count, seen = 0, {}
        for _, point in ipairs(sharedSpot.points) do
            local cell = spawnCell(point.x * 100, point.y * 100)
            if not seen[cell] then
                count = count + (cells[cell] or 0)
                seen[cell] = true
            end
        end
        return sharedSpot.points, count
    end
    local points = {}
    for _, point in ipairs(valid) do
        if point.cell == best then
            points[#points + 1] = {x = point.x, y = point.y}
            if #points == 12 then break end
        end
    end
    return points, bestCount
end

local function classicImportFor(id)
    if importedClassicSource ~= A.mobClassicLoot then
        importedClassicCache, importedClassicSource = {}, A.mobClassicLoot
    end
    local data = importedClassicSource and importedClassicSource[id]
    if not data then return end
    local drops = importedClassicCache[id]
    if not drops then
        local source = A.mobClassicLootSource or "Zewnętrzne dane Classic"
        drops = {}
        for itemID, percent, quantity in data:gmatch("(%d+)/([%d.]+)/([%d.]+)") do
            drops[#drops + 1] = {id = tonumber(itemID), chance = tonumber(percent) / 100,
                qty = tonumber(quantity), source = source}
        end
        importedClassicCache[id] = drops
    end
    if #drops > 0 then return drops end
end

local function addRoutes(routes, profile, low, entry, state, upper, mapInfo)
    local npc, id, high = state.db.Npc, entry.id, entry.high
    local side = profile.faction == "Alliance" and "A" or profile.faction == "Horde" and "H"
    local friendly = npc.friendlyToFaction(id)
    if friendly == "AH" or (side and friendly == side) then return end
    local spawns = npc.spawns(id)
    if not spawns then return end

    local name = npc.name(id) or ("NPC #" .. id)
    local rank = npc.rank(id)
    local imported = A.mobLoot and A.mobLoot[id]
    local reference = classicImportFor(id)
    local source
    if reference then
        source = A.mobClassicLootSource or "Zewnętrzne dane Classic. Szanse przybliżone dla Forever."
    elseif state.classic[id] then
        reference = state.classic[id]
        source = classicSource .. ". Szanse przybliżone dla Forever. Przyjęto 1 sztukę przy trafieniu."
    end
    local outputs = reference or empty
    if imported and imported.outputs and #imported.outputs > 0 then
        local observed = {}
        outputs = {}
        for _, output in ipairs(imported.outputs) do
            local measured = {}
            for key, value in pairs(output) do measured[key] = value end
            measured.observed = not measured.perLootWindow
            measured.source = measured.source or imported.source
            outputs[#outputs + 1] = measured
            if measured.observed then observed[output.id] = true end
        end
        for _, output in ipairs(reference or empty) do
            if not observed[output.id] then outputs[#outputs + 1] = output end
        end
        local importSource = "Pomiary Forever opisane przy poszczególnych przedmiotach."
        source = #outputs > #imported.outputs and importSource .. " Dane do wyceny uzupełnia " .. source or importSource
    end
    source = source or "QuestieDB (Forever). Brak danych o szansach na łup."

    for area, coordinates in pairs(spawns) do
        local map = state.maps[area]
        if map and map > 0 and not state.instances[area] then
            local info = mapInfo[map]
            if not info then
                local outdoor, nameByMap = belongsToMap(map)
                info = {outdoor = outdoor, name = nameByMap}
                mapInfo[map] = info
            end
            local points, count
            local routeID = fmt("mob-%d-%d", id, area)
            local campKey = A.sharedFarmCamps[routeID]
            local sharedSpot = campKey and A.farmSpots[campKey]
            if info.outdoor then points, count = localSpawns(coordinates, sharedSpot) end
            if points then
                local risk = {}
                local owner = territory[map]
                local foreign = owner and profile.faction and owner ~= profile.faction
                if foreign then
                    risk[#risk + 1] = "Teren drugiej frakcji. Uważaj na straże i zagrożenie PvP zależne od zasad serwera."
                elseif friendly == "A" or friendly == "H" then
                    risk[#risk + 1] = "Cel sprzyja drugiej frakcji. Uważaj na pobliskie straże i reakcję NPC."
                end
                if high > upper then
                    risk[#risk + 1] = fmt("W tym miejscu cel występuje do poz. %d. Do oszacowania tempa wybieraj cele do poz. %d.", high, upper)
                elseif high > profile.level then
                    risk[#risk + 1] = fmt("Cele z tej trasy mogą być do %d poz. wyżej od postaci.", high - profile.level)
                end
                if ranks[rank] then risk[#risk + 1] = ranks[rank] end
                risk[#risk + 1] = "Tempo zależy od odrodzeń, rozstawienia mobów i konkurencji."
                local measure = A.mobCampMeasurements[id]
                if not measure and (rank == 2 or rank == 3 or rank == 4 or count <= 1) then
                    measure = "Wynik godzinowy wymaga pomiaru tempa lub dostępności celów."
                end
                routes[#routes + 1] = {
                    id = routeID, npcId = id, areaId = area, kind = "mob", campKey = campKey,
                    name = name, min = low, mobLow = low, mobHigh = high, territory = owner,
                    mobRank = rank, spawnCount = count, paceMobLevel = min(high, upper),
                    pace = min(60, 24 + 4 * count) * (rank == 1 and 0.5 or 1),
                    place = info.name or ("Obszar #" .. area),
                    action = "Użyj „Pokaż na mapie”, żeby sprawdzić skupisko punktów występowania celu.",
                    requirements = fmt("Punkty występowania w tym skupisku według QuestieDB dla WoW Forever: %d.", count),
                    measureCamp = measure, risk = table.concat(risk, " "), source = source,
                    outputs = outputs, lootUnknown = #outputs == 0, spot = {map = map, points = points},
                }
            end
        end
    end
end

function A.GetMobRoutes(profile, buffer)
    local db = LibQuestieDB
    local support = db and db.Support and db.Support.Get and db.Support.Get("ZoneDB")
    local zone = support and support.private
    local npc = db and db.Npc
    if not (zone and npc and npc.GetAllIds and npc.minLevel and npc.maxLevel and npc.spawns
        and npc.friendlyToFaction and npc.name and npc.rank) then
        return nil, "Włącz QuestieDB dla WoW Forever. Pokazano zapisane trasy."
    end
    if not catalog or catalog.db ~= db or catalog.zone ~= zone then
        catalog, lastQuery = buildCatalog(db, zone), nil
    end
    buffer = buffer or 4
    if lastQuery and lastQuery.level == profile.level and lastQuery.buffer == buffer
        and lastQuery.faction == profile.faction and lastQuery.loot == A.mobLoot
        and lastQuery.classic == A.mobClassicLoot
        and lastQuery.updated == A.mobLootUpdated then
        return lastQuery.routes, lastQuery.status
    end

    local routes, mapInfo = {}, {}
    local lower = max(1, profile.level - 4)
    local upper = profile.level + buffer
    for low = 1, upper do
        for _, entry in ipairs(catalog.levels[low] or empty) do
            if entry.high >= lower then addRoutes(routes, profile, low, entry, catalog, upper, mapInfo) end
        end
    end
    local coverage = A.mobLootUpdated and ("łupy z " .. A.mobLootUpdated) or "łupy Classic Era"
    local status = fmt("QuestieDB · zakres %d–%d · %s", lower, upper, coverage)
    lastQuery = {level = profile.level, buffer = buffer, faction = profile.faction,
        loot = A.mobLoot, classic = A.mobClassicLoot, updated = A.mobLootUpdated, routes = routes, status = status}
    return routes, status
end
