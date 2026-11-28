-- Run from the addon directory with: lua tests/recommendations.lua
local A = {charDB = {vendorOnly = true}, routes = {}}
local profile = {level = 20, faction = "Horde", skills = {[171] = {name = "Alchemy", rank = 200}}}
local mobs, rates, camps = {}, {}, {}
local prices = {[1] = 100, [2] = 1000000, [3] = 100, [4] = 1200, [8] = 100, [9] = 100}
local quoteCalls = {}
local recipes = {{id = 1, name = "Hi Potion", skill = 171, output = 8, quantity = 30, inputs = {}}}
local function near(actual, expected)
    assert(type(actual) == "number" and math.abs(actual - expected) < 1e-6,
        "Expected " .. tostring(expected) .. ", got " .. tostring(actual))
end
GetMoney = function() return 10000 end
GetServerTime = function() return 100 end
A.charDB.batch = 1
A.GetProfile = function() return profile end
A.GetMobRoutes = function() return mobs end
A.GetRecipes = function() return recipes end
A.FarmSettings = function(row) return rates[row.id], camps[row.campKey] end
A.AuctionAPI = function() end
A.AuctionText = function() return "no quote" end
A.Money = function(value) return value and ("%.2fc"):format(value) or "no estimate" end
A.Quote = function(cache, id)
    assert(id, "Direct coin must bypass quoting")
    quoteCalls[id] = (quoteCalls[id] or 0) + 1
    cache[id] = cache[id] or {name = "item " .. id, sell = prices[id]}
    return cache[id]
end
A.Sale = function(quote) return quote.sell, "vendor" end
assert(loadfile("src/Ranking.lua"))("GoldTrail", A)

local function measured(id, chance, drops, kills, lootable, opened)
    return {id = id, chance = chance, qty = 1, observed = true, drops = drops,
        trials = {kills = kills, lootable = lootable or kills, opened = opened or kills}}
end

local function route(id, outputs)
    local entry = {id = id, name = id, kind = "mob", npcId = 101, campKey = id, outputs = outputs,
        min = 20, mobLow = 20, mobHigh = 20, territory = "Alliance", pace = 40, place = "Test Forest",
        action = "Kill mobs.", requirements = "Follow the cluster.", risk = "Test risk.", source = "Test source."}
    mobs[#mobs + 1] = entry
    return entry
end

local regular = {measured(1, 0.5, 50, 100)}
local lucky = measured(2, 0.05, 1, 20)
route("jackpot", {lucky})
route("regular", regular)
route("larger-sample", {measured(1, 0.5, 100, 200)})
route("rare", {measured(2, 0.006, 6, 1000)})
route("classic", {{id = 4, chance = 0.5, qty = 1}})
route("classic-and-regular", {regular[1], {id = 4, chance = 0.5, qty = 1}})
local classicConflict = {id = 4, chance = 0.5, qty = 1, referenceConflict = true}
route("classic-conflict", {classicConflict})
local conflict = measured(2, 0.5, 500, 1000)
conflict.conflict, conflict.classicChance = true, 0.12
route("conflict", {regular[1], conflict}).lootReset = "2026-11-25"
local windowOnly = {id = 5, chance = 0, qty = 1, perLootWindow = true, sample = 100}
route("window-only", {windowOnly})
route("mixed-windows", {regular[1], windowOnly})
route("unpriced", {measured(6, 0.5, 50, 100)})
route("partial-prices", {regular[1], measured(6, 0.5, 50, 100)})

local twoStage = measured(1, 0.5, 25, 100, 50, 25)
route("partly-opened", {twoStage})
route("legacy-unsampled", {{id = 1, chance = 0.5, qty = 1, observed = true}})
route("legacy-kills", {{id = 1, chance = 0.5, qty = 1, observed = true, sample = 100, sampleUnit = "killed"}})
route("legacy-windows", {{id = 1, chance = 0.5, qty = 1, observed = true, sample = 100}})

local fast, slow = route("fast", regular), route("slow", regular)
rates[fast.id], camps[slow.campKey] = 60, {count = 2, minutes = 12}
local fractional = route("fractional", regular)
camps[fractional.campKey] = {count = 1, minutes = 120}
local stopped = route("stopped", {measured(6, 0.5, 50, 100)})
rates[stopped.id] = 0
local gate = route("requires-measurement", regular)
gate.measureCamp = "Measure this route."

local money = measured(nil, 0.5, 50, 100)
money.qty, money.source = 50, "Test coin evidence."
route("coin-only", {}).coin = money
route("coin-and-items", regular).coin = money
route("coin-and-unpriced", {measured(6, 0.5, 50, 100)}).coin = money
route("coin-and-window", {windowOnly}).coin = money
local noMoney = measured(nil, 0, 0, 100)
noMoney.qty = 0
route("coin-zero", {}).coin = noMoney

local gather = route("gather", {{id = 9, chance = 1, qty = 1}})
table.remove(mobs)
gather.kind, gather.npcId, gather.pace = "gather", nil, 30
A.routes = {gather}

local function ranked()
    local _, rows = A.Rank()
    local indexed, positions, ids = {}, {}, {}
    for i, row in ipairs(rows) do
        indexed[row.id], positions[row.id], ids[i] = row, i, row.id
    end
    return indexed, positions, table.concat(ids, ",")
end

local rows, positions, ordered = ranked()
assert(quoteCalls[5] == nil, "Opened-window rows need no quote for ranking")
assert(quoteCalls[1] == 10, "Shared output tables should be priced once")
near(rows.jackpot.value, 2000000)
near(rows.jackpot.score, 0)
near(rows.rare.score, 0)
near(rows.regular.value, 2000)
near(rows.regular.score, 1615.3193143605886)
near(rows["larger-sample"].value, rows.regular.value)
assert(rows["larger-sample"].score > rows.regular.score and positions["larger-sample"] < positions.regular)
near(rows.classic.score, 24000)
assert(rows.classic.provisional and positions.regular < positions.classic and positions.classic < positions.jackpot)
near(rows["classic-and-regular"].score, rows.regular.score)
assert(not rows["classic-and-regular"].provisional)
near(rows.conflict.score, rows.regular.score)
near(rows["classic-conflict"].score, 0)
near(rows["classic-conflict"].value, rows.classic.value)
near(rows["partly-opened"].value, rows.regular.value)
assert(rows["partly-opened"].score > 0 and rows["partly-opened"].score < rows.regular.score / 2)
near(rows["legacy-kills"].score, rows.regular.score)
assert(rows["legacy-unsampled"].score == 0 and rows["legacy-windows"].score == 0)
assert(rows["window-only"].value == nil and rows["window-only"].score == nil)
assert(rows["window-only"].label == "No per-kill drop rate")
near(rows["mixed-windows"].value, rows.regular.value)
near(rows["mixed-windows"].score, rows.regular.score)
assert(rows.unpriced.score == nil and rows["partial-prices"].partial)
near(rows["partial-prices"].score, rows.regular.score)
near(rows.fast.value, 3000)
near(rows.fast.score, rows.regular.score * 1.5)
near(rows.slow.value, 500)
near(rows.slow.score, rows.regular.score / 4)
assert(rows.fast.paceSource == "measured" and rows.slow.paceSource == "camp" and rows.regular.paceSource == "estimate")
near(rows.fractional.value, 25)
near(rows.fractional.score, 0)
near(rows.stopped.value, 0)
near(rows.stopped.score, 0)
assert(rows["requires-measurement"].score == nil and rows["requires-measurement"].label == "Measure mob availability")
near(rows["coin-only"].value, 1000)
near(rows["coin-only"].score, rows.regular.score / 2)
near(rows["coin-and-items"].value, 3000)
near(rows["coin-and-items"].score, rows.regular.score * 1.5)
near(rows["coin-and-window"].value, 1000)
near(rows["coin-and-unpriced"].value, 1000)
assert(rows["coin-and-unpriced"].partial)
assert(rows["coin-zero"].value == nil and rows["coin-zero"].label == "No per-kill item data")
near(rows.gather.value, 3000)
near(rows["craft-1"].value, 3000)
assert(positions["craft-1"] < positions.fast and positions.gather < positions.fast)
assert(rows.gather.score == nil and rows["craft-1"].score == nil)
assert(rows.regular.subtitle:find("opposing faction territory", 1, true))

local function details(id)
    local row = rows[id]
    return table.concat(row.details or row.loadDetails(), "\n")
end
local function has(id, phrase)
    assert(details(id):find(phrase, 1, true), id .. " should explain " .. phrase)
end
has("classic", "This provisional score uses Classic or unsampled rates")
has("partial-prices", "Prices available for 1 of 2")
has("partly-opened", "25 drops in 25 opened loot windows, 50 lootable corpses, 100 kills")
has("coin-only", "50.00c per positive drop")
has("coin-only", "Test coin evidence")
has("coin-zero", "measured zero coin drops")
has("regular", "Direct coin is unmeasured")
has("regular", "Actual earnings may vary")
has("conflict", "Forever sources disagree")
has("conflict", "Separate Classic reference: 12.00%")
has("conflict", "Forever loot changed on 2026-11-25")
has("classic-conflict", "current Forever loot windows conflict")
has("window-only", "0.00% in opened loot windows")
assert(not details("window-only"):find("Sold via", 1, true))
assert(not details("window-only"):find("items/hour", 1, true))

for i = 1, math.floor(#mobs / 2) do
    local j = #mobs - i + 1
    mobs[i], mobs[j] = mobs[j], mobs[i]
end
local _, _, reordered = ranked()
assert(ordered == reordered, "Mixed suggestions should sort deterministically regardless of input order")
print("Passed Gold Trail recommendation regressions")
