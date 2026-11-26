local _, A = ...
local fmt, floor = string.format, math.floor
local unpack = unpack or table.unpack

function A.ProfileText(profile)
    local names = {}
    for _, skill in pairs(profile.skills) do
        names[#names + 1] = fmt("%s %d/%d", skill.name, skill.rank, skill.max or skill.rank)
    end
    table.sort(names)
    return fmt("Level %d  •  %s", profile.level, #names > 0 and table.concat(names, "  ·  ") or "No professions loaded")
end

local function saleAssumptions()
    if A.charDB.vendorOnly then return "Items are sold at the price each NPC vendor pays." end
    return fmt("Sales model: %d%% of items listed on the AH sell with a 5%% fee. The rest go to a vendor. Use /goldtrail sellthrough 70 to change the assumed percentage. Estimates exclude lost auction deposits.", A.charDB.sellThrough)
end

local function prices(q)
    return "AH " .. A.AuctionText(q) .. "  ·  vendor price " .. A.Money(q.sell)
end

local function paceText(rate)
    return (fmt("%.2f", rate):gsub("0+$", ""):gsub("%.$", ""))
end

local function routePace(route, profile, row, details)
    local personal, supply = A.FarmSettings(row)
    local campKey = row.campKey
    if route.measureCamp then details[#details + 1] = route.measureCamp end
    local cap
    if supply then
        cap = supply.count * 60 / supply.minutes
        details[#details + 1] = fmt("Your %s-minute loop had %d available targets. The camp limit is %s/hour. Measure again when your layer or the competition changes.", paceText(supply.minutes), supply.count, paceText(cap))
    end
    local unit = route.killLoot and "beasts killed and skinned" or (campKey and "kills" or "successful gathers")
    if personal ~= nil then
        details[#details + 1] = fmt("Your measured rate: %s %s per hour, including travel and waiting. Use /goldtrail rate auto to restore the estimate.", paceText(personal), unit)
        return personal
    end
    if route.measureCamp and not cap then
        details[#details + 1] = "Measure a full loop, including time spent waiting for respawns. For 4 available targets every 10 minutes, enter /goldtrail camp 4 10. To enter your actual kills per hour, use /goldtrail rate."
        return nil
    end
    local diff = (route.paceMobLevel or route.mobHigh or route.min) - profile.level
    local factor = 1
    local combat = route.kind == "mob" or route.killLoot
    if diff >= 4 and combat then factor = 0.45 elseif diff >= 3 then factor = 0.60
    elseif diff == 2 and combat then factor = 0.70 elseif diff >= 1 then factor = 0.80
    elseif diff <= -5 and route.kind == "mob" and cap then factor = 1.15 end
    local rate = math.max(1, floor(route.pace * factor + 0.5))
    if cap then rate = math.min(rate, cap) end
    details[#details + 1] = fmt("Estimated rate: %s %s/hour (base %d, level multiplier ×%.2f).", paceText(rate), unit, route.pace, factor)
    if campKey and not cap then
        details[#details + 1] = "The estimate assumes an uncontested route. To account for search and respawn time, count the available targets in a full loop and use /goldtrail camp 4 10, for example. Set your actual rate with /goldtrail rate."
    end
    return rate
end

local function lootValue(outputs, rate, quotes, details)
    local expected, vendor, priced, observedValue, observedPriced = 0, 0, 0, 0, 0
    local conditional = 0
    local lines = details and {}
    for _, output in ipairs(outputs) do
        if output.perLootWindow then conditional = conditional + 1 end
        if lines or not output.perLootWindow then
            local q = A.Quote(quotes, output.id)
            local value, channel = A.Sale(q)
            local contribution
            if not output.perLootWindow then
                local perAction = output.chance * output.qty
                if value ~= nil then
                    contribution = perAction * value
                    expected = expected + contribution
                    priced = priced + 1
                    if output.observed then
                        observedValue = observedValue + contribution
                        observedPriced = observedPriced + 1
                    end
                end
                vendor = vendor + perAction * (q.sell or 0)
            end
            if lines then
                lines[#lines + 1] = {output = output, quote = q, channel = channel, contribution = contribution}
            end
        end
    end
    if lines then
        table.sort(lines, function(a, b)
            local left, right = a.contribution or -1, b.contribution or -1
            if left ~= right then return left > right end
            return a.output.id < b.output.id
        end)
        for _, line in ipairs(lines) do
            local output, q = line.output, line.quote
            local hourly = rate and not output.perLootWindow and fmt(" → %.1f items/hour", rate * output.chance * output.qty) or ""
            local contribution = line.contribution and (" Value per attempt: " .. A.Money(line.contribution) .. ".") or ""
            local scope = output.perLootWindow and " in opened loot windows" or ""
            details[#details + 1] = fmt("%s — %.2f%%%s drop chance, %.2f items per drop%s. %s. Sold via: %s.%s",
                q.name, 100 * output.chance, scope, output.qty, hourly, prices(q), line.channel, contribution)
            if output.perLootWindow then
                details[#details + 1] = "This observation is excluded from the estimate because it has no per-kill drop rate."
            end
            if output.sample and output.sample > 0 then
                local chance, sample = output.chance, output.sample
                local zSquared = 1.96^2
                local denominator = 1 + zSquared / sample
                local center = (chance + zSquared / (2 * sample)) / denominator
                local margin = 1.96 * math.sqrt((chance * (1 - chance) + zSquared / (4 * sample)) / sample) / denominator
                local unit = output.sampleUnit == "killed" and "kills" or "loot windows"
                details[#details + 1] = fmt("Sample: %d %s. 95%% confidence interval: %.1f–%.1f%%.", sample, unit,
                    100 * math.max(0, center - margin), 100 * math.min(1, center + margin))
            end
            if output.source then details[#details + 1] = output.source end
            if not output.perLootWindow and rate and rate >= 1 and output.chance < 0.1 then
                local attempts = floor(rate)
                details[#details + 1] = fmt("After %d independent attempts, the chance of getting no %s is about %.0f%%.", attempts, q.name, 100 * (1 - output.chance)^attempts)
            end
        end
    end
    return expected, vendor, priced, observedValue, observedPriced, conditional
end

local function routeRow(route, profile, quotes, includeDetails, estimates)
    local skill = profile.skills[route.skill]
    local combat = route.kind == "mob" or route.killLoot
    local buffer = combat and (A.charDB.mobBuffer or 4) or 0
    if profile.level + buffer < route.min
        or (route.skill and (not skill or (skill.effectiveRank or skill.rank) < route.rank)) then return end
    local required = combat and "Rate depends on the level difference" or fmt("Character level %d+", route.min)
    if route.skill then required = required .. fmt(" · %s %d (you have %d)", skill.name, route.rank, skill.effectiveRank or skill.rank) end
    if route.mobLow and route.mobHigh then required = required .. fmt(" · mob levels %d–%d", route.mobLow, route.mobHigh) end
    local campKey = combat and (route.campKey or route.id) or nil
    local row = {id = route.id, kind = route.kind, name = route.name, subtitle = route.place, campKey = campKey, spot = route.spot}
    if route.territory and route.territory ~= "Contested" and route.territory ~= profile.faction and profile.faction then
        row.subtitle = row.subtitle .. " · opposing faction territory"
    end
    local risk = route.risk
    if route.faction and route.faction ~= profile.faction then
        risk = risk .. " Watch for guards and hostile settlements along the way."
    end
    if combat and not route.npcId and route.mobHigh and route.mobHigh > profile.level then
        risk = risk .. " The target can be above your level."
    end
    local d = {route.action, "Where: " .. route.place, "Requirements: " .. required .. ". " .. route.requirements,
        "Risk: " .. risk}
    local rate = routePace(route, profile, row, d)
    local killValue, killVendor, killPriced, killCount = 0, 0, 0, 0
    if route.killLoot then
        d[#d + 1] = "Kill loot"
        killCount = #route.killLoot
        killValue, killVendor, killPriced = lootValue(route.killLoot, rate, quotes, includeDetails and d)
        d[#d + 1] = "Skinning loot"
    end
    local estimate = estimates and estimates[route.outputs]
    if not estimate then
        estimate = {lootValue(route.outputs, rate, quotes, includeDetails and d)}
        if estimates then estimates[route.outputs] = estimate end
    end
    local value, vendor, priced, observedValue, observedPriced, conditional = unpack(estimate)
    local count = #route.outputs - conditional
    local complete = priced + killPriced == count + killCount
    if rate == 0 then
        row.value = 0
        d[#d + 1] = "A rate of zero gives an estimated 0c per hour."
    elseif route.lootUnknown then
        row.label = "No loot data"
    elseif count + killCount == 0 then
        row.label = "No per-kill drop rate"
    elseif rate == nil then
        row.label = "Measure mob availability"
        if complete or priced > 0 then
            d[#d + 1] = "Estimated loot value per attempt: " .. A.Money(value + killValue) .. "."
        end
    elseif complete or (route.npcId and priced > 0) then
        row.value = rate * (value + killValue)
        row.partial = not complete
        d[#d + 1] = "Loot value per hour: " .. A.Money(row.value) .. ". Vendor value: " .. A.Money(rate * (vendor + killVendor)) .. ". The estimate excludes travel and repairs."
        if combat then d[#d + 1] = "Estimated loot value per attempt: " .. A.Money(value + killValue) .. "." end
        if observedPriced > 0 then
            d[#d + 1] = "Items measured in Forever contribute " .. A.Money(rate * observedValue) .. " / 60 min."
        end
        if not complete then
            d[#d + 1] = fmt("Partial estimate: prices are available for %d of %d loot entries.", priced, count)
        end
    else
        row.label = "No loot data"
    end
    if includeDetails then
        d[#d + 1] = "Estimate source: " .. route.source
        d[#d + 1] = saleAssumptions()
        row.details = d
    else
        row.loadDetails = function() return routeRow(route, profile, quotes, true).details end
    end
    return row
end

local function bagCount(id, inventory)
    if inventory[id] == nil then
        local getCount = C_Item and C_Item.GetItemCount or GetItemCount
        inventory[id] = getCount and getCount(id, false, false, false) or 0
    end
    return inventory[id]
end

local function shoppingCost(inputs, batch, details)
    local outlay, cost = 0, 0
    for _, input in ipairs(inputs) do
        local spend, consumed, source = A.ShoppingLine(input.quote, input.qty * batch, input.have, details ~= nil)
        cost = cost + consumed
        outlay = outlay + spend
        if details then
            details[#details + 1] = fmt("%s ×%d per craft · in bags %d · %s.", input.quote.name, input.qty, input.have, source)
        end
    end
    return math.ceil(outlay), cost / batch
end

local function affordableBatch(items, limit, purse)
    if shoppingCost(items, limit) <= purse then return limit end
    local low, high = 0, limit - 1
    while low < high do
        local mid = math.ceil((low + high) / 2)
        if shoppingCost(items, mid) <= purse then low = mid else high = mid - 1 end
    end
    return low
end

local function craftRow(r, profile, quotes, inventory, purse, now)
    local skill = profile.skills[r.skill]
    if not skill then return end
    local out = A.Quote(quotes, r.output)
    local proceeds, channel = A.Sale(out)
    local row = {id = "craft-" .. r.id, kind = "craft", name = r.name, subtitle = skill.name}
    local d = {fmt("Craft %s from the %s window. The estimate uses %s items per craft.", r.name, skill.name, r.quantity),
        fmt("Requirements: known recipe · %s %d/%d. %s", skill.name, skill.rank, skill.max or skill.rank, r.requirements or ""),
        "Output: " .. out.name .. ". " .. prices(out) .. ". Sold via: " .. channel .. "."}
    row.details = d
    local unknown, items = {}, {}
    for _, input in ipairs(r.inputs) do
        local q = A.Quote(quotes, input.id)
        local price, source = A.Purchase(q)
        local have = bagCount(input.id, inventory)
        items[#items + 1] = {qty = input.qty, have = have, quote = q}
        if not price then unknown[#unknown + 1] = q.name .. " (" .. source .. ")" end
    end
    local batch = A.charDB.batch
    if r.cooldownUntil and r.cooldownUntil > now then
        row.label = "On cooldown"
        d[#d + 1] = fmt("This recipe will be ready in about %d minutes. Reopen the profession window to check its cooldown.", math.ceil((r.cooldownUntil - now) / 60))
    elseif r.cooldownNeedsCheck then
        row.label = "Check cooldown"
        d[#d + 1] = "The game did not report a cooldown after the last craft. Reopen the profession window to check whether the recipe is ready."
    elseif #unknown > 0 then
        row.label = "Missing material price"
        d[#d + 1] = "Missing purchase price for: " .. table.concat(unknown, ", ") .. ". Scan the AH or visit a vendor that sells the material."
    elseif proceeds == nil then
        row.label = "No output item data"
    else
        if r.hasCooldown or r.cooldownUnknown then
            batch = 1
            d[#d + 1] = r.cooldownUnknown and "Cooldown data is unavailable. The plan covers one craft." or "This recipe has a cooldown. The plan covers one craft."
        end
        batch = affordableBatch(items, batch, purse)
        local cash, cost = shoppingCost(items, math.max(1, batch), d)
        local margin = proceeds * r.quantity - cost
        d[#d + 1] = fmt("Per craft: %s revenue, %s material cost, %s profit. Materials in your bags are valued at their replacement cost.", A.Money(proceeds * r.quantity), A.Money(cost), A.Money(margin))
        if batch == 0 then
            row.label = "Insufficient gold"
            d[#d + 1] = fmt("The first craft requires spending %s. You have %s on hand.", A.Money(cash), A.Money(purse))
        else
            row.value = batch * margin
            d[#d + 1] = fmt("Plan: %d crafts per batch. Spend %s after using materials in your bags. Estimated profit for the batch: %s. Set the limit with /goldtrail batch 5, for example.", batch, A.Money(cash), A.Money(row.value))
        end
    end
    if row.label and row.label ~= "Insufficient gold" then
        for _, item in ipairs(items) do
            d[#d + 1] = fmt("%s ×%d per craft · in bags %d.", item.quote.name, item.qty, item.have)
        end
    end
    d[#d + 1] = "Risk: check availability and stack sizes on the AH. The estimate assumes you can buy the required quantity at the quoted price. The ranking compares one crafting batch with an hour of farming. Auction proceeds may arrive later."
    d[#d + 1] = saleAssumptions()
    return row
end

function A.Rank()
    local profile = A.GetProfile()
    local rows, quotes, inventory, estimates = {}, {}, {}, {}
    local mobs, mobStatus = A.GetMobRoutes(profile, A.charDB.mobBuffer or 4)
    local sharedCamps = {}
    for _, route in ipairs(mobs or {}) do
        local row = routeRow(route, profile, quotes, false, estimates)
        if row then
            rows[#rows + 1] = row
            if route.campKey then sharedCamps[route.campKey] = true end
        end
    end
    for _, route in ipairs(A.routes) do
        local measured
        if mobs and route.kind == "mob" and route.mobHigh >= profile.level - 4 then
            local campKey = route.campKey or route.id
            local pace, camp = A.FarmSettings({id = route.id, campKey = campKey})
            measured = pace ~= nil or (camp ~= nil and not sharedCamps[campKey])
        end
        if route.kind ~= "mob" or not mobs or measured then
            local row = routeRow(route, profile, quotes, true)
            if row then
                if measured then row.subtitle = row.subtitle .. " · measured rate" end
                rows[#rows + 1] = row
            end
        end
    end
    local recipes = A.GetRecipes(profile)
    local purse, now = GetMoney(), GetServerTime()
    for _, recipe in ipairs(recipes) do
        local row = craftRow(recipe, profile, quotes, inventory, purse, now)
        if row then rows[#rows + 1] = row end
    end
    table.sort(rows, function(a, b)
        if a.value ~= b.value then
            if a.value == nil then return false end
            if b.value == nil then return true end
            return a.value > b.value
        end
        if a.name ~= b.name then return a.name < b.name end
        return a.id < b.id
    end)
    local ah = A.AuctionAPI()
    local market = ah and ah.GetAuctionPriceByItemID and "AH: quotes up to 7 days old" or "AH: enable Auctionator and run a scan"
    return profile, rows, fmt("%s  ·  %d recipes  ·  Open each profession window to load its recipes.\n%s", market, #recipes, mobStatus or "")
end
