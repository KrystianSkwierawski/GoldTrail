local _, A = ...
local empty = {}

local function copy(record)
    local result = {}
    for key, value in pairs(record) do result[key] = value end
    return result
end

local classicCache, classicData
local function classicItems(id)
    if not A.mobClassicLoot or not A.mobClassicLoot[id] then return empty end
    if classicData ~= A.mobClassicLoot then classicData, classicCache = A.mobClassicLoot, {} end
    if not classicCache[id] then
        local drops = {}
        for itemID, percent, qty in classicData[id]:gmatch("(%d+)/([%d.]+)/([%d.]+)") do
            drops[#drops + 1] = {id = tonumber(itemID), chance = tonumber(percent) / 100,
                qty = tonumber(qty), source = A.mobClassicLootSource or "Classic 1.12 / VMaNGOS estimate"}
        end
        classicCache[id] = drops
    end
    return classicCache[id]
end

local function referenceConflict(chance, trials, window)
    -- Among representative opened bodies a per-kill rate should be at least as high
    -- after conditioning on loot. Use the upper 99% Wilson endpoint when windows exist.
    if window and window.sample and window.sample >= 20 then
        local n, p, z = window.sample, window.chance, 2.576
        local upper = (p + z^2 / (2 * n) + z * math.sqrt((p * (1 - p) + z^2 / (4 * n)) / n)) / (1 + z^2 / n)
        if chance > upper then return true end
    end
    -- No recorded item in this complete solo bucket. Only flag historical chances for
    -- which a run of this many opened bodies without the item would occur <1% of the time.
    local opened = trials and trials.opened or 0
    return opened >= 20 and (1 - chance)^opened < 0.01
end

-- One priced row per item. Window-only evidence stays visible beside independent per-kill estimates.
function A.MobEvidence(id, questie, route)
    local record = A.mobLoot and A.mobLoot[id] or empty
    local excluded = A.mobQuestItems or empty
    local reset = A.mobLootResets and A.mobLootResets[id]
    local outputs, priced, windows = {}, {}, {}
    for _, row in ipairs(record.outputs or empty) do
        if not excluded[row.id] and not (reset and row.perLootWindow) then
            local drop = copy(row)
            drop.source = drop.source or record.source
            if drop.perLootWindow then
                windows[drop.id] = drop
            else
                drop.observed, drop.trials = true, record.trials
                priced[drop.id] = drop
            end
            outputs[#outputs + 1] = drop
        end
    end
    local coin
    if record.coin then
        coin = copy(record.coin)
        coin.observed, coin.trials = true, record.trials
    end

    local function addReferences(rows, source, conditional)
        for _, row in ipairs(rows or empty) do
            if not excluded[row.id] then
                local perWindow = conditional or row.perLootWindow
                local previous = priced[row.id]
                if not perWindow and previous and previous.observed then
                    previous.classicChance = previous.classicChance or row.chance
                elseif (perWindow and not windows[row.id]) or (not perWindow and not previous) then
                    local drop = copy(row)
                    drop.source = drop.source or source
                    if perWindow then
                        drop.perLootWindow, windows[row.id] = true, drop
                    else
                        drop.referenceConflict = referenceConflict(drop.chance, record.trials, windows[row.id])
                        priced[row.id] = drop
                    end
                    outputs[#outputs + 1] = drop
                end
            end
        end
    end
    if not reset then
        addReferences(classicItems(id))
        addReferences(questie)
        local skinning = A.skinningRoutes and A.skinningRoutes[id]
        if skinning then
            addReferences(skinning.killLoot, "Classic Era drop-rate model (ItemTree).")
        elseif route then
            addReferences(route.outputs, route.source, route.windowLoot)
        end
    end
    local source = ("Loot records for NPC #%d are matched by item ID and pooled across locations. The pace applies to this camp."):format(id)
    if record.windowZero then
        source = source .. (" Everloot reported no item entries in %d opened loot windows from %d reporters."):format(
            record.windowZero.sample, record.windowZero.reporters)
    end
    return {outputs = outputs, coin = coin, lootReset = reset, source = source, lootUnknown = #outputs == 0 and not coin}
end

local builtIns = {}
function A.ResearchMobRoute(route, sharedEvidence)
    if not route.targetId then return route end
    local cached = builtIns[route]
    if cached and cached.forever == A.mobLoot and cached.classic == A.mobClassicLoot
        and cached.resets == A.mobLootResets and cached.quests == A.mobQuestItems
        and cached.evidence == sharedEvidence then return cached.route end
    local enriched = copy(route)
    local evidence = sharedEvidence or A.MobEvidence(route.targetId, nil, route)
    enriched.outputs, enriched.coin = evidence.outputs, evidence.coin
    enriched.lootUnknown, enriched.lootReset = evidence.lootUnknown, evidence.lootReset
    enriched.measureCamp = route.measureCamp or A.mobCampMeasurements[route.targetId]
        or "The built-in route marks places to search. Time full loops to measure the targets available on your layer."
    enriched.source = evidence.source .. " Route notes: " .. route.source
    builtIns[route] = {route = enriched, forever = A.mobLoot, classic = A.mobClassicLoot,
        resets = A.mobLootResets, quests = A.mobQuestItems, evidence = sharedEvidence}
    return enriched
end
