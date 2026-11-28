local _, A = ...
local floor, min, max = math.floor, math.min, math.max

-- Drop Tables uses 50 columns of 50 rows. Adjacent cells can belong to one camp.
local function cellID(x, y)
    return min(49, floor(x / 2)) * 50 + min(49, floor(y / 2))
end

local function isNearby(cell, anchor)
    return math.abs(floor(cell / 50) - floor(anchor / 50)) <= 1
        and math.abs(cell % 50 - anchor % 50) <= 1
end

local function collectPoints(spawns, sightings)
    local cells, points, seen = {}, {}, {}
    local legacyCounts, legacyCell, legacyBest = {}, nil, 0
    local function add(x, y)
        if type(x) ~= "number" or type(y) ~= "number" or not (x >= 0 and x <= 100 and y >= 0 and y <= 100)
            or (x == 0 and y == 0) then return end
        local xx, yy = floor(x * 100 + 0.5), floor(y * 100 + 0.5)
        local key = xx * 10001 + yy
        if seen[key] then return end
        seen[key] = true
        x, y = xx / 100, yy / 100
        local cell = cellID(x, y)
        cells[cell] = (cells[cell] or 0) + 1
        points[#points + 1] = {x = x / 100, y = y / 100, cell = cell, oldCell = floor(x / 10) * 11 + floor(y / 10)}
    end
    for _, point in ipairs(spawns or {}) do
        local x, y = point[1], point[2]
        add(x, y)
        -- Reproduce the old area's winning tile only to identify an existing measurement.
        if type(x) == "number" and type(y) == "number" and x >= 0 and x <= 100 and y >= 0 and y <= 100 then
            local key = floor(x / 10) * 11 + floor(y / 10)
            legacyCounts[key] = (legacyCounts[key] or 0) + 1
            if legacyCounts[key] > legacyBest then legacyCell, legacyBest = key, legacyCounts[key] end
        end
    end
    local reportedOnly = #points == 0
    local reported = {}
    if sightings then
        for cell, count in sightings:gmatch("(%d+)/(%d+)") do
            cell = tonumber(cell)
            if cell < 2500 and tonumber(count) > 0 then
                reported[cell] = true
                if reportedOnly then add(floor(cell / 50) * 2 + 1, (cell % 50) * 2 + 1) end
            end
        end
    end
    return cells, points, reported, reportedOnly, legacyCell
end

local function sharedCluster(points, reported, spot)
    local count, witnesses, matched = 0, 0, {}
    for _, point in ipairs(points) do
        for _, stop in ipairs(spot.points) do
            if (point.x - stop.x)^2 + (point.y - stop.y)^2 <= 0.04^2 then
                count = count + 1
                if reported[point.cell] and not matched[point.cell] then
                    witnesses = witnesses + 1
                    matched[point.cell] = true
                end
                break
            end
        end
    end
    return count, witnesses
end

local function bestCluster(cells, reported)
    local best, bestCount, bestWitnesses, bestTier
    for anchor in pairs(cells) do
        local count, witnesses = 0, 0
        local col, row = floor(anchor / 50), anchor % 50
        for x = max(0, col - 1), min(49, col + 1) do
            for y = max(0, row - 1), min(49, row + 1) do
                local cell = x * 50 + y
                if cells[cell] then
                    count = count + cells[cell]
                    if reported[cell] then witnesses = witnesses + 1 end
                end
            end
        end
        -- Prefer a farmable group, then one seen in Forever. Reports never add spawns or pace.
        local tier = (count > 1 and 2 or 0) + (witnesses > 0 and 1 or 0)
        if not best or tier > bestTier or (tier == bestTier and (count > bestCount
            or (count == bestCount and (witnesses > bestWitnesses
            or (witnesses == bestWitnesses and anchor < best))))) then
            best, bestCount, bestWitnesses, bestTier = anchor, count, witnesses, tier
        end
    end
    return best, bestCount, bestWitnesses
end

function A.MobLocation(spawns, sightings, sharedSpot)
    local cells, points, reported, reportedOnly, legacyCell = collectPoints(spawns, sightings)
    if #points == 0 then return end
    if sharedSpot and not reportedOnly then
        local count, witnesses = sharedCluster(points, reported, sharedSpot)
        if count > 0 then
            return {points = sharedSpot.points, count = count, witnesses = witnesses, shared = true}
        end
    end
    local anchor, count, witnesses = bestCluster(cells, reported)
    local cluster, sameLegacySite = {}, not reportedOnly
    for _, point in ipairs(points) do
        local selected = isNearby(point.cell, anchor)
        if selected then cluster[#cluster + 1] = point end
        if (point.oldCell == legacyCell) ~= selected then sameLegacySite = false end
    end
    table.sort(cluster, function(a, b)
        if a.x == b.x then return a.y < b.y end
        return a.x < b.x
    end)
    local stops = {}
    local limit = min(12, count)
    for i = 1, limit do
        local index = limit == 1 and 1 or 1 + floor((i - 1) * (count - 1) / (limit - 1))
        stops[i] = {x = cluster[index].x, y = cluster[index].y}
    end
    return {points = stops, count = reportedOnly and 0 or count, witnesses = witnesses, reportedOnly = reportedOnly,
        anchor = anchor, sameLegacySite = sameLegacySite}
end
