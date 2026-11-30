local _, A = ...
local fmt, floor = string.format, math.floor
local min, max = math.min, math.max
local wilsonZ = 1.96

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
        return personal, "measured"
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
    if cap then
        rate = math.min(rate, cap)
    elseif route.spawnSlots and route.respawnSeconds then
        local cycle = route.respawnSeconds + 3600 / rate
        local supplyRate = route.spawnSlots * 3600 / cycle
        details[#details + 1] = fmt("Supply model uses %d local spawn positions and a VMaNGOS Classic 1.12 respawn of %.1f min. Allowing %s min to find and kill each target caps the sustained pace at %s/hour before competition.",
            route.spawnSlots, route.respawnSeconds / 60, paceText(60 / rate), paceText(supplyRate))
        rate = math.min(rate, supplyRate)
    end
    details[#details + 1] = fmt("Estimated rate: %s %s/hour (base %d, level multiplier ×%.2f).", paceText(rate), unit, route.pace, factor)
    if campKey and not cap then
        details[#details + 1] = "The estimate assumes an uncontested route. To account for search and respawn time, count the available targets in a full loop and use /goldtrail camp 4 10, for example. Set your actual rate with /goldtrail rate."
    end
    return rate, cap and "camp" or "estimate"
end

local function wilson(chance, sample)
    local zSquared = wilsonZ^2
    local denominator = 1 + zSquared / sample
    local center = (chance + zSquared / (2 * sample)) / denominator
    local margin = wilsonZ * math.sqrt((chance * (1 - chance) + zSquared / (4 * sample)) / sample) / denominator
    return max(0, center - margin), min(1, center + margin)
end

local function sampledKills(output)
    if not output.observed then return end
    local trials = output.trials
    if trials and trials.kills > 0 and output.drops ~= nil then
        return output.drops, trials.kills
    end
    if output.sampleUnit == "killed" and output.sample and output.sample > 0 then
        return floor(output.chance * output.sample + 0.5), output.sample
    end
end

local function scoreLine(output, value)
    if output.perLootWindow or output.conflict or output.referenceConflict then return end
    local drops, kills = sampledKills(output)
    if kills then
        -- Missing loot windows count as unseen successes, even for lootable corpses.
        -- This lower bound uses recorded drops out of kills, not a modeled per-kill rate.
        if drops < 3 or (output.trials and output.trials.opened < 20) or (not output.trials and kills < 20) then return end
        local lower = wilson(drops / kills, kills)
        return {chance = min(output.chance, lower), worth = output.qty * value, supported = true}
    end
    if output.observed then return end
    return {chance = output.chance, worth = output.qty * value}
end

local function lootValue(outputs, quotes, recommend)
    local result = {expected = 0, vendor = 0, priced = 0, count = 0, observedValue = 0, observedPriced = 0, lines = {}}
    for _, output in ipairs(outputs) do
        local line = {output = output}
        result.lines[#result.lines + 1] = line
        if not output.perLootWindow then
            local quote = A.Quote(quotes, output.id)
            local value, channel = A.Sale(quote)
            local perAction = output.chance * output.qty
            line.quote, line.channel = quote, channel
            result.count = result.count + 1
            if value ~= nil then
                line.contribution = perAction * value
                result.expected = result.expected + line.contribution
                result.priced = result.priced + 1
                if output.observed then
                    result.observedValue = result.observedValue + line.contribution
                    result.observedPriced = result.observedPriced + 1
                end
                if recommend then line.score = scoreLine(output, value) end
            end
            result.vendor = result.vendor + perAction * (quote.sell or 0)
        end
    end
    return result
end

local function repeatableValue(line, attempts)
    if not line or line.chance <= 0 or attempts < 2 then return 0 end
    local chance = line.chance
    -- Under independent kills, require at least a 50% chance of two or more drops.
    local miss = 1 - chance
    local zeroOrOne = miss^attempts + attempts * chance * miss^(attempts - 1)
    return zeroOrOne <= 0.5 and attempts * chance * line.worth or 0
end

local function lootScore(loot, attempts)
    loot.scores = loot.scores or {}
    local score = loot.scores[attempts]
    if not score then
        score = {supported = 0, provisional = 0}
        for _, line in ipairs(loot.lines) do
            local value = repeatableValue(line.score, attempts)
            if value > 0 then
                local key = line.score.supported and "supported" or "provisional"
                score[key] = score[key] + value
            end
        end
        loot.scores[attempts] = score
    end
    return score.supported, score.provisional
end

local function evidenceText(output)
    local drops, kills = sampledKills(output)
    local trials = output.trials
    if kills and trials then
        return fmt("Sample: %d drops in %d opened loot windows, %d lootable corpses, %d kills.",
            drops, trials.opened, trials.lootable, kills)
    end
    if output.sample and output.sample > 0 then
        local sample, chance = output.sample, output.chance
        local lower, upper = wilson(chance, sample)
        local unit = output.sampleUnit == "killed" and "kills" or "loot windows"
        return fmt("Sample: %d %s. 95%% confidence interval: %.1f–%.1f%%.", sample, unit, 100 * lower, 100 * upper)
    end
end

local function scoreDetail(output, line, attempts, provisional)
    if output.perLootWindow then return "This observation is excluded from the estimate because it has no per-kill drop rate." end
    if output.conflict then return "Forever sources disagree on the opened-window frequency. The score excludes this drop pending corroboration." end
    if output.referenceConflict then return "The Classic reference rate remains in the average. The score excludes it because current Forever loot windows conflict with it." end
    local drops, kills = sampledKills(output)
    if kills and (output.trials and output.trials.opened or kills) < 20 then return "The score requires at least 20 sampled corpses." end
    if kills and drops < 3 then return "The score requires at least three recorded drops." end
    if output.observed and not kills then return "The historical observation lacks a verified kill denominator for scoring." end
    if line and attempts and line.worth > 0 then
        if line.supported then
            local value = repeatableValue(line, attempts)
            return fmt("Conservative rate: %.2f%% per kill. Score contribution: %s.", 100 * line.chance, A.Money(value))
        end
        if provisional then
            return "Provisional score contribution: " .. A.Money(repeatableValue(line, attempts)) .. "."
        end
        return "The score uses supported earnings here. This reference or unsampled rate contributes to the average."
    end
end

local function lootDetails(loot, rate, quotes, details, recommend, provisional)
    local lines = {}
    for i, line in ipairs(loot.lines) do lines[i] = line end
    table.sort(lines, function(a, b)
        local left, right = a.contribution or -1, b.contribution or -1
        if left ~= right then return left > right end
        if a.output.id ~= b.output.id then return a.output.id < b.output.id end
        return not a.output.perLootWindow and b.output.perLootWindow == true
    end)
    for _, line in ipairs(lines) do
        local output = line.output
        local q = line.quote or A.Quote(quotes, output.id)
        local scope = output.perLootWindow and " in opened loot windows" or ""
        local hourly = rate and not output.perLootWindow and fmt(" → %.1f items/hour", rate * output.chance * output.qty) or ""
        local sale = line.channel and fmt(" %s. Sold via: %s.", prices(q), line.channel) or ""
        local contribution = line.contribution and (" Value per attempt: " .. A.Money(line.contribution) .. ".") or ""
        details[#details + 1] = fmt("%s — %.2f%%%s drop chance, %.2f items per drop%s.%s%s",
            q.name, 100 * output.chance, scope, output.qty, hourly, sale, contribution)
        local evidence = evidenceText(output)
        if evidence then details[#details + 1] = evidence end
        if output.source then details[#details + 1] = output.source end
        if output.classicChance ~= nil then
            details[#details + 1] = fmt("Separate Classic reference: %.2f%% per kill. The average uses the Forever rate above.", 100 * output.classicChance)
        end
        if recommend or output.perLootWindow then
            local context = scoreDetail(output, line.score, rate and floor(rate), provisional)
            if context then details[#details + 1] = context end
        end
        if not output.perLootWindow and rate and rate >= 1 and output.chance < 0.1 then
            local attempts = floor(rate)
            details[#details + 1] = fmt("At the average rate, the chance of getting no %s in %d independent attempts is about %.0f%%.", q.name, attempts, 100 * (1 - output.chance)^attempts)
        end
    end
end

local function scoreRoute(row, rate, loot, coin)
    local attempts = floor(rate)
    local supported, provisional = lootScore(loot, attempts)
    local coinScore = coin and scoreLine(coin, 1)
    if coinScore and coinScore.supported then
        supported = supported + repeatableValue(coinScore, attempts)
    else
        provisional = provisional + repeatableValue(coinScore, attempts)
    end
    if supported > 0 then
        row.score = supported
    elseif provisional > 0 then
        row.score, row.provisional = provisional, true
    else
        row.score = 0
    end
end

local function recommendationDetails(row, loot, coin, rate, details)
    if row.score ~= nil and rate > 0 then
        details[#details + 1] = fmt("The score counts returns with at least a 50%% chance of two or more drops in %d whole kills. Forever rates need 20 sampled corpses and three recorded drops. The comparison uses the lower end of a 95%% Wilson interval for recorded drops per kill. Unopened corpses count as no recorded drop. The calculation assumes independent kills.", floor(rate))
        if row.score == 0 then
            details[#details + 1] = "No priced return met the evidence and repeatability checks at this pace. Rare and disputed drops may still contribute to the average."
        elseif row.provisional then
            details[#details + 1] = "This provisional score uses Classic or unsampled rates. Positive scores backed by Forever observations rank ahead of provisional scores."
        else
            details[#details + 1] = "The score uses qualifying Forever observations. Reference rates and rare or disputed drops may still contribute to the average."
        end
        details[#details + 1] = "The score compares routes using the listed pace, stack sizes, and prices. Actual earnings may vary."
    end
    if loot.count > 0 then
        details[#details + 1] = fmt("Prices available for %d of %d per-kill item entries. Items without a current AH quote use their vendor price when available.", loot.priced, loot.count)
    end
end

local function coinDetails(coin, rate, details, recommend)
    if coin then
        details[#details + 1] = coin.chance == 0 and "Direct coin: measured zero coin drops."
            or fmt("Direct coin: %.2f%% of kills yield money, averaging %s per positive drop%s.",
                100 * coin.chance, A.Money(coin.qty), rate and (" → " .. A.Money(rate * coin.chance * coin.qty) .. " / 60 min") or "")
        local evidence = evidenceText(coin)
        if evidence then details[#details + 1] = evidence end
        if coin.source then details[#details + 1] = coin.source end
        if recommend and coin.chance > 0 then
            local context = scoreDetail(coin, scoreLine(coin, 1), rate and floor(rate), false)
            if context then details[#details + 1] = context end
        end
    else
        details[#details + 1] = "Direct coin is unmeasured and excluded."
    end
end

local function perKillValue(outputs, quotes, estimates)
    local loot = estimates[outputs]
    if not loot then
        loot = lootValue(outputs, quotes, true)
        estimates[outputs] = loot
    end
    return loot
end

local function routeRow(route, profile, quotes, includeDetails, estimates)
    local skill = profile.skills[route.skill]
    local mob = route.kind == "mob"
    local combat = mob or route.killLoot
    local buffer = combat and (A.charDB.mobBuffer or 4) or 0
    if profile.level + buffer < route.min
        or (route.skill and (not skill or (skill.effectiveRank or skill.rank) < route.rank)) then return end
    local required = combat and "Rate depends on the level difference" or fmt("Character level %d+", route.min)
    if route.skill then required = required .. fmt(" · %s %d (you have %d)", skill.name, route.rank, skill.effectiveRank or skill.rank) end
    if route.mobLow and route.mobHigh then required = required .. fmt(" · mob levels %d–%d", route.mobLow, route.mobHigh) end
    local campKey = combat and (route.campKey or route.id) or nil
    local row = {id = route.id, kind = route.kind, name = route.name, subtitle = route.place, campKey = campKey,
        paceKey = route.paceKey, sameLegacySite = route.sameLegacySite, spot = route.spot}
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
    local rate, paceSource = routePace(route, profile, row, d)
    row.paceSource = paceSource
    if combat and paceSource then
        local paceLabel = paceSource == "measured" and "your measured pace" or paceSource == "camp" and "your camp limit" or "modeled pace"
        row.subtitle = row.subtitle .. " · " .. paceLabel
    end
    local killLoot = route.killLoot and perKillValue(route.killLoot, quotes, estimates)
    local loot = mob and perKillValue(route.outputs, quotes, estimates) or lootValue(route.outputs, quotes)
    local coin = route.coin
    local coinValue = coin and coin.chance * coin.qty or 0
    local value = loot.expected + (killLoot and killLoot.expected or 0) + coinValue
    local vendor = loot.vendor + (killLoot and killLoot.vendor or 0)
    local count = loot.count + (killLoot and killLoot.count or 0)
    local priced = loot.priced + (killLoot and killLoot.priced or 0)
    local complete = priced == count
    local missingKillRate = killLoot ~= nil and killLoot.count == 0 and coinValue == 0
    if rate == 0 then
        row.value = 0
        d[#d + 1] = "A rate of zero gives an estimated 0c per hour."
    elseif route.lootUnknown and not coin then
        row.label = "No loot data"
    elseif count == 0 and coinValue == 0 then
        row.label = coin and "No per-kill item data" or "No per-kill drop rate"
    elseif rate == nil then
        row.label = "Measure mob availability"
        if complete or priced > 0 or coin then
            d[#d + 1] = "Estimated loot value per attempt: " .. A.Money(value) .. "."
        end
    elseif complete or coinValue > 0 or (combat and priced > 0) then
        row.value = rate * value
        row.partial = not complete or missingKillRate
        local vendorText = "Vendor value of items: " .. A.Money(rate * vendor) .. ". The estimate excludes travel and repairs."
        d[#d + 1] = mob and vendorText or "Loot value per hour: " .. A.Money(row.value) .. ". " .. vendorText
        if combat then d[#d + 1] = "Estimated loot value per attempt: " .. A.Money(value) .. "." end
        local regular = killLoot or loot
        if regular.observedPriced > 0 then
            d[#d + 1] = "Forever-derived per-kill item rates contribute " .. A.Money(rate * regular.observedValue) .. " to the hourly average."
        end
        if combat and regular.observedPriced < regular.priced then
            d[#d + 1] = "Reference item rates contribute " .. A.Money(rate * (regular.expected - regular.observedValue)) .. " to the hourly average."
        end
    else
        row.label = "Missing loot prices"
    end
    if mob and row.value ~= nil then scoreRoute(row, rate, loot, coin) end
    if includeDetails then
        if mob then recommendationDetails(row, loot, coin, rate, d) end
        if killLoot then
            d[#d + 1] = "Kill loot"
            if killLoot.count == 0 then d[#d + 1] = "No per-kill item rates are available for the regular loot." end
            if killLoot.priced < killLoot.count then
                d[#d + 1] = fmt("Prices available for %d of %d per-kill item entries.", killLoot.priced, killLoot.count)
            end
            lootDetails(killLoot, rate, quotes, d)
            coinDetails(coin, rate, d, false)
            d[#d + 1] = "Skinning loot"
        end
        if mob then coinDetails(coin, rate, d, true) end
        lootDetails(loot, rate, quotes, d, mob, row.provisional)
        if route.lootReset then d[#d + 1] = "Forever loot changed on " .. route.lootReset .. ". Earlier rates may differ." end
        d[#d + 1] = "Estimate source: " .. route.source
        d[#d + 1] = saleAssumptions()
        row.details = d
    else
        row.loadDetails = function() return routeRow(route, profile, quotes, true, estimates).details end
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

local function red(text)
    return "|cffff6666" .. text .. "|r"
end

local function durationText(seconds)
    local minutes = math.ceil(seconds / 60)
    local hours = math.floor(minutes / 60)
    minutes = minutes % 60
    if hours == 0 then return minutes .. " min" end
    return hours .. " h" .. (minutes > 0 and (" " .. minutes .. " min") or "")
end

local function trainerRequirements(recipe, faction)
    local rank, level, observed
    local trainers = A.recipeTrainerSources and A.recipeTrainerSources[recipe.id]
    if not trainers then return end
    for _, trainer in ipairs(trainers) do
        if (not trainer.side or trainer.side == faction) and (not trainer.skill or trainer.skill == recipe.skill) then
            observed = true
            if trainer.rank then rank = math.min(rank or trainer.rank, trainer.rank) end
            if trainer.level then level = math.min(level or trainer.level, trainer.level) end
        end
    end
    return rank, level, observed
end

local function craftRow(r, profile, quotes, inventory, purse, now, liveRequirements)
    local skill = profile.skills[r.skill]
    local skillName = skill and skill.name or A.GetProfessionName(r.skill)
    local out = A.Quote(quotes, r.output)
    if r.catalogOnly and (out.sell == nil or out.questItem or (out.tradeable == false and out.sell <= 0)) then return end
    local proceeds, channel = A.Sale(out)
    local row = {id = "craft-" .. r.id, kind = "craft", name = r.name, subtitle = skillName}
    local skillUnknown = not skill and profile.skillsReady == false and not profile.professionsReady
    row.professionID = r.skill
    if not skillUnknown then row.professionOwned = skill ~= nil end
    row.recipeURL = ("https://www.wowhead.com/forever/spell=%d"):format(r.id)
    row.marketItem = {id = r.output, name = out.name, tradeable = out.tradeable, channel = channel}
    local yield = r.averageYield and " on average" or ""
    local d = {fmt("Output: %s ×%s per craft%s. %s. Sold via: %s.", out.name, r.quantity, yield, prices(out), channel)}
    local unlearned = r.learned == false
    local trainerRank, trainerLevel, observed = trainerRequirements(r, profile.faction)
    local professionRank = not r.rankReference and r.requiredRank or nil
    local useTrainerRank = trainerRank and (not professionRank or trainerRank <= professionRank)
    if useTrainerRank then professionRank = trainerRank end
    local skillMissing = not skill or (professionRank and skill.rank < professionRank)
    local skillRule = skill and fmt("%s %d/%d", skillName, skill.rank, skill.max or skill.rank) or (skillName .. " untrained")
    if professionRank then
        skillRule = skillRule .. fmt(" · requires %d%s", professionRank, useTrainerRank and " (Forever trainer)" or "")
    elseif r.requiredRank and r.rankReference then
        skillRule = skillRule .. fmt(" · SkillUp trainer estimate %d (may use Classic Era data)", r.requiredRank)
    end
    if skillUnknown then skillRule = skillName .. " · character skill data loading" end
    d[#d + 1] = "Requirements: " .. (skillMissing and not skillUnknown and red(skillRule) or skillRule)
        .. " · " .. (r.learningUnconfirmed and "learning status unavailable"
            or (unlearned and not skillUnknown and red("recipe not learned") or (unlearned and "recipe status loading" or "recipe learned")))
    if unlearned then
        if trainerRank and not useTrainerRank then
            local rule = fmt("Observed trainer requirement — %s %d", skillName, trainerRank)
            d[#d + 1] = (not skillUnknown and (not skill or skill.rank < trainerRank)) and red(rule) or rule
        end
        if trainerLevel then
            local rule = fmt("Observed trainer requirement — character level %d", trainerLevel)
            d[#d + 1] = profile.level > 0 and profile.level < trainerLevel and red(rule) or rule
        end
        if r.catalogOnly and not (observed or r.observedForever) then
            d[#d + 1] = "Catalog recipe. Confirm that it is obtainable on the current WoW Forever realms."
        end
    end
    local live = liveRequirements and liveRequirements(r)
    local conditions = live and #live > 0 and live or r.conditions or {}
    local unmet, professionConditionUnmet = false, false
    local stationShown = false
    local specializationKnown
    if r.specialization then
        local label = "Specialization — " .. (r.specializationName or ("spell #" .. r.specialization))
        local known = skill and A.KnowsSpell(r.specialization)
        specializationKnown = known
        unmet = known == false
        d[#d + 1] = unmet and red(label) or label
    elseif r.specializationUnknown then
        d[#d + 1] = "Specialization requirement unconfirmed."
    end
    if #conditions > 0 then
        for _, rule in ipairs(conditions) do
            unmet = unmet or rule.unmet
            professionConditionUnmet = professionConditionUnmet or (rule.contextual == false and rule.unmet)
            d[#d + 1] = rule.unmet and red(rule.label) or rule.label
            stationShown = stationShown or (r.station and rule.label:lower():find(r.station:lower(), 1, true))
        end
    elseif r.requirements and r.requirements ~= "" then
        d[#d + 1] = r.requirements
        stationShown = r.station and r.requirements:lower():find(r.station:lower(), 1, true)
    end
    if live == nil and r.blocked then
        unmet = true
        d[#d + 1] = red("The last scan reported an unmet requirement. Reopen the profession window to check.")
    end
    if r.station and not stationShown then
        d[#d + 1] = "Station or location — " .. r.station
    end
    if row.professionOwned == false or (skill and ((professionRank and skill.rank < professionRank)
        or specializationKnown == false or professionConditionUnmet)) then
        row.professionRequirementsMet = false
    elseif skill and (professionRank or not unlearned) and not r.specializationUnknown
        and (not r.specialization or specializationKnown == true) then
        row.professionRequirementsMet = true
    end
    if skillMissing or unlearned or unmet then
        row.potential = true
        local status = skillUnknown and "Skill data loading" or (not skill and "Profession required")
            or (r.learningUnconfirmed and "Learning status unavailable") or (unlearned and "Unlearned") or "Requirements unmet"
        local uncertain = skillUnknown or r.learningUnconfirmed
        row.subtitle = skillName .. " · " .. (uncertain and status or red(status))
    end
    if r.cooldownSeconds then
        d[#d + 1] = "Cooldown: one craft every " .. durationText(r.cooldownSeconds) .. "."
    end
    row.details = d
    if unlearned and A.GetRecipeLearning then
        local learningIndex = #d + 1
        d[learningIndex] = ""
        row.details = nil
        row.loadDetails = function()
            local learning = A.GetRecipeLearning(r.id, profile, r.source, r.skill)
            d[learningIndex] = "How to learn: " .. table.concat(learning, "\n")
            return d
        end
    elseif unlearned then
        d[#d + 1] = "How to learn: " .. (r.source or ("Check https://www.wowhead.com/forever/spell=" .. r.id))
    end
    local unknown, items = {}, {}
    for _, input in ipairs(r.inputs) do
        local q = A.Quote(quotes, input.id)
        if r.catalogOnly and q.sell ~= nil and (q.questItem or q.tradeable == false) then return end
        local price, source = A.Purchase(q)
        local have = bagCount(input.id, inventory)
        items[#items + 1] = {qty = input.qty, have = have, quote = q}
        if not price then unknown[#unknown + 1] = q.name .. " (" .. source .. ")" end
    end
    local batch = A.charDB.batch
    if r.cooldownUntil and r.cooldownUntil > now then
        row.label = "On cooldown"
        d[#d + 1] = red("On cooldown for about " .. durationText(r.cooldownUntil - now) .. ".")
    elseif r.cooldownNeedsCheck then
        row.label = "Check cooldown"
        d[#d + 1] = "Cooldown availability is unconfirmed. Open the profession window to check whether the recipe is ready."
    elseif #unknown > 0 then
        row.label = "Missing material price"
        d[#d + 1] = "Missing purchase price for: " .. table.concat(unknown, ", ") .. ". Scan the AH or visit a vendor that sells the material."
    elseif proceeds == nil then
        row.label = "No output item data"
    else
        if r.cooldownSeconds or r.hasCooldown or r.cooldownUnknown then
            batch = 1
            if not r.cooldownSeconds then
                d[#d + 1] = r.cooldownUnknown and "Cooldown data is unavailable. The plan covers one craft." or "This recipe has a cooldown. The plan covers one craft."
            end
        end
        if not row.potential then batch = affordableBatch(items, batch, purse) end
        local cash, cost = shoppingCost(items, math.max(1, batch), d)
        local margin = proceeds * r.quantity - cost
        d[#d + 1] = fmt("Per craft: %s revenue, %s material cost, %s profit. Materials in your bags are valued at their replacement cost.", A.Money(proceeds * r.quantity), A.Money(cost), A.Money(margin))
        if channel == "AH" then
            local share = (cost / r.quantity - out.sell) / (out.auction * (1 - A.auctionCut) - out.sell)
            if share > 1 then
                d[#d + 1] = "AH break-even: even selling every unit at the quoted price would not cover material costs."
            else
                d[#d + 1] = fmt("AH break-even: sell at least %.1f%% of output at the quoted price, before deposits.",
                    math.ceil(math.max(0, share) * 1000) / 10)
            end
        end
        if batch == 0 then
            row.label = "Insufficient gold"
            d[#d + 1] = fmt("The first craft requires spending %s. You have %s on hand.", A.Money(cash), A.Money(purse))
        else
            row.value = batch * margin
            local label = row.potential and "After meeting the requirements" or "Plan"
            d[#d + 1] = fmt("%s: %d crafts per batch. Spend %s after using materials in your bags. Estimated profit: %s.", label, batch, A.Money(cash), A.Money(row.value))
            if row.potential then d[#d + 1] = "The estimate covers materials. Learning and training costs are separate." end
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

local function comparison(row)
    local value = row.kind == "mob" and row.score or row.value
    if value == nil then return 0, 0 end
    if value <= 0 then return 1, value end
    return row.provisional and 2 or 3, value
end

local function ranksBefore(a, b)
    -- Use the same ordering for every filter, including mixed farming hours and crafting batches.
    local groupA, valueA = comparison(a)
    local groupB, valueB = comparison(b)
    if groupA ~= groupB then return groupA > groupB end
    if valueA ~= valueB then return valueA > valueB end
    if a.name ~= b.name then return a.name < b.name end
    return a.id < b.id
end

function A.Rank()
    local profile = A.GetProfile()
    local rows, quotes, inventory, estimates = {}, {}, {}, {}
    local mobs, mobStatus, skinningCamps = A.GetMobRoutes(profile, A.charDB.mobBuffer or 4)
    local sharedCamps = {}
    for _, route in ipairs(mobs or {}) do
        local row = routeRow(route, profile, quotes, false, estimates)
        if row then
            rows[#rows + 1] = row
            if route.campKey then sharedCamps[route.campKey] = route end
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
            local camp = skinningCamps and skinningCamps[route.targetId]
            local candidate = route.kind == "mob" and A.ResearchMobRoute and A.ResearchMobRoute(route, camp and camp.evidence) or route
            if route.killLoot then
                local evidence = camp and camp.evidence or A.MobEvidence(route.targetId)
                candidate = setmetatable({}, {__index = route})
                candidate.killLoot, candidate.coin, candidate.lootReset = evidence.outputs, evidence.coin, evidence.lootReset
                candidate.source = evidence.source .. " Route notes: " .. route.source
                if camp then
                    candidate.spawnSlots, candidate.respawnSeconds = camp.spawnSlots, camp.respawnSeconds
                    candidate.measureCamp = camp.measureCamp
                else
                    candidate.measureCamp = "Time a full loop on this skinning route to establish how many beasts you can claim."
                end
            end
            local row = routeRow(candidate, profile, quotes, route.kind ~= "mob" and not route.killLoot, estimates)
            if row then
                rows[#rows + 1] = row
            end
        end
    end
    local recipes, liveRequirements = A.GetRecipes(profile)
    local purse, now = GetMoney(), GetServerTime()
    for _, recipe in ipairs(recipes) do
        local row = craftRow(recipe, profile, quotes, inventory, purse, now, liveRequirements)
        if row then rows[#rows + 1] = row end
    end
    table.sort(rows, ranksBefore)
    local ah = A.AuctionAPI()
    local market = ah and ah.GetAuctionPriceByItemID and "AH: quotes up to 7 days old" or "AH: enable Auctionator and run a scan"
    return profile, rows, fmt("%s  ·  %d recipes checked  ·  Open a profession to refresh its recipe data.\n%s", market, #recipes, mobStatus or "")
end
