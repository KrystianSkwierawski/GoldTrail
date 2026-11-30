-- Run from the addon directory with: lua tests/recipe-catalog.lua
local A = {GetProfessionName = function(id)
    return ({[164] = "Blacksmithing", [165] = "Leatherworking", [171] = "Alchemy", [197] = "Tailoring",
        [202] = "Engineering"})[id]
end}
assert(loadfile("src/RecipeCatalogMetadata.lua"))("GoldTrail", A)
assert(loadfile("src/RecipeCatalog.lua"))("GoldTrail", A)

local static = A.GetCatalogRecipes()
local mooncloth = static[18560]
assert(mooncloth.requiredRank == 230 and mooncloth.cooldownSeconds == 342000)
assert(mooncloth.output == 14342 and mooncloth.inputs[1].id == 14256 and mooncloth.inputs[1].qty == 2)
assert(A.GetRecipeLearning(18560)[1]:find("Qia in Everlook, Winterspring", 1, true))
assert(not A.CatalogWaitingForData())
assert(A.IsSeasonalRecipe(430397, 164) and not A.IsSeasonalRecipe(16973, 164))
local spec, specName = A.GetRecipeSpecialization(16973, 164)
assert(spec == 17040 and specName == "Master Hammersmith")

local calls, schemaReads, requirementReads, ready = 0, 0, 0, false
local function Recipe(skill, output, reagents)
    return {skillLineID = skill, output = {itemID = output, quantity = 1}, reagents = reagents}
end
local reagents = {{itemID = 2, quantity = 1}, {itemID = 1, quantity = 3}, {itemID = 2, quantity = 2}}
local recipes = {[21] = Recipe(171, 14, reagents), [22] = Recipe(197, 15, reagents),
    [23] = Recipe(202, 16, reagents), [24] = Recipe(9999, 17, reagents), [25] = Recipe(171, 18, {})}
recipes[22].output.quantity = 2.5
-- SkillUp Forever 1.15.6, beta snapshot 1.60.1.71139.
recipes[16973] = Recipe(164, 12776, {{itemID = 8170, quantity = 4}, {itemID = 12359, quantity = 20},
    {itemID = 12364, quantity = 2}, {itemID = 12655, quantity = 6}, {itemID = 12804, quantity = 4}})
recipes[430397] = Recipe(164, 211845, {{itemID = 2863, quantity = 1}, {itemID = 10938, quantity = 1}})
recipes[1266938] = Recipe(202, 260825, {{itemID = 12359, quantity = 8}, {itemID = 249429, quantity = 4},
    {itemID = 249431, quantity = 2}, {itemID = 251290, quantity = 2}})
recipes[1266939] = Recipe(202, 260826, {{itemID = 7076, quantity = 2}, {itemID = 7078, quantity = 2},
    {itemID = 7080, quantity = 2}, {itemID = 7082, quantity = 2}, {itemID = 248822, quantity = 2}})
recipes[12754] = Recipe(202, 10586, {{itemID = 9061, quantity = 1}, {itemID = 10507, quantity = 6},
    {itemID = 10560, quantity = 1}, {itemID = 10561, quantity = 1}})
recipes[12754].output.quantity = 2
recipes[12760] = Recipe(202, 10646, {{itemID = 4338, quantity = 1}, {itemID = 10505, quantity = 3},
    {itemID = 10560, quantity = 1}})
recipes[12717] = Recipe(202, 10542, {{itemID = 3860, quantity = 8}, {itemID = 3864, quantity = 1},
    {itemID = 7067, quantity = 4}})
recipes[2167] = Recipe(165, 2315, {{itemID = 2319, quantity = 4}, {itemID = 2321, quantity = 2},
    {itemID = 4340, quantity = 1}})
local ids = {18560, 21, 22, 23, 24, 25, 16973, 430397, 1266938, 1266939, 12754, 12760, 12717, 2167}
local requirements = {[21] = {source = "trainer", skill = 200}, [22] = {source = "item", recipeItem = 100, skill = 225}}
SkillUpForever = {API = {
    Recipes = function()
        calls = calls + 1
        if ready then return ids end
        return nil, "loading"
    end,
    Recipe = function(id)
        schemaReads = schemaReads + 1
        return recipes[id]
    end,
    RecipeRequirement = function(id)
        requirementReads = requirementReads + 1
        return requirements[id]
    end,
    RecipeSources = function(id)
        if id == 22 then
            return {itemID = 100, vendors = {
                {name = "Enemy merchant", zone = "Durotar", usable = false},
                {name = "Friendly merchant", zone = "Loch Modan", usable = true},
                {name = "Friendly merchant", zone = "Loch Modan", usable = true},
            }, quests = {{title = "A useful quest"}}, drops = {{name = "A rare enemy", zone = "Westfall"}}, world = true}
        end
    end,
}}
C_Spell = {GetSpellName = function(id) if id == 21 then return "Alchemist's recipe" end end}
C_Item = {GetItemNameByID = function(id) if id == 100 then return "Pattern: test" end end}
C_TradeSkillUI = {GetRecipeSourceText = function(id) if id == 21 then return "Ask the trainer in Ironforge." end end}
GetSpellBaseCooldown = function(id) return id == 21 and 3600000 or 0 end

assert(A.GetCatalogRecipes() == static)
assert(A.CatalogWaitingForData())
ready = true
local rows = A.GetCatalogRecipes()
assert(not A.CatalogWaitingForData())
assert(rows[18560] == mooncloth and rows[21].skill == 171 and rows[22].skill == 197 and rows[23].skill == 202)
assert(rows[21].name == "Alchemist's recipe" and rows[21].cooldownSeconds == 3600 and rows[21].rankReference)
assert(rows[22].requiredRank == 225 and not rows[22].rankReference and rows[23].requiredRank == nil)
assert(rows[22].quantity == 2.5 and rows[22].averageYield)
assert(#rows[21].inputs == 2 and rows[21].inputs[1].id == 1 and rows[21].inputs[2].qty == 3)
assert(rows[24] == nil and rows[25] == nil)
assert(rows[430397] == nil and rows[16973].specialization == 17040)
assert(rows[16973].specializationName == "Master Hammersmith" and not rows[16973].specializationUnknown)
assert(rows[1266939].specializationUnknown and not rows[1266938].specializationUnknown)
local function AssertTrainerSpecializations(catalog)
    for _, id in ipairs({12715, 12716, 12718, 12754, 12755, 12758, 12760, 12908}) do
        local spell, name, unknown = A.GetRecipeSpecialization(id, 202)
        assert(spell == 20222 and name == "Goblin Engineering" and not unknown, id)
    end
    assert(catalog[12754].specialization == 20222 and catalog[12760].specialization == 20222)
    assert(catalog[12717].specialization == nil and catalog[12717].specializationUnknown)
    local bootsSpec, _, bootsUnknown = A.GetRecipeSpecialization(8895, 202)
    assert(bootsSpec == nil and bootsUnknown)
    assert(A.GetRecipeSpecialization(12895, 202) == nil)
    assert(catalog[2167].specialization == nil and not catalog[2167].specializationUnknown)
end
AssertTrainerSpecializations(rows)
assert(A.GetCatalogRecipes() == rows and calls == 2 and schemaReads == 13 and requirementReads == 10)

local cachedInputs = rows[21].inputs
requirements[21], requirements[22] = {source = "trainer", skill = 215}, nil
assert(A.GetCatalogRecipes()[21].requiredRank == 200)
A.InvalidateCatalogRequirements()
A.InvalidateCatalogRequirements()
assert(requirementReads == 10)
assert(A.GetCatalogRecipes() == rows and calls == 2 and schemaReads == 13 and requirementReads == 20)
assert(rows[21].requiredRank == 215 and rows[21].rankReference and rows[21].inputs == cachedInputs)
assert(rows[22].requiredRank == nil and rows[22].rankReference == nil and mooncloth.requiredRank == 230)
assert(A.GetCatalogRecipes() == rows and requirementReads == 20)

ItemTree = {ProfessionTracks = {lines = {[197] = {recipes = {[22] = {out = 15, n = 2, cd = 0, ccd = 7200000, spec = 1000}}},
    [164] = {recipes = {[430397] = {sod = true}, [16973] = {spec = 17040}}},
    [165] = {recipes = {[2167] = {out = 2315, learn = "trainer"}}},
    [202] = {recipes = {[23] = {sod = true}, [1266938] = {}, [12754] = {out = 10586, n = 2, learn = "trainer"},
        [12760] = {out = 10646, learn = "trainer"}, [12717] = {out = 10542, by = {221336}, learn = "trainer"},
        [8895] = {out = 7189, by = {7192}, learn = "trainer"}, [12895] = {out = 10713, learn = "trainer"}}}},
    names = {[-22] = "Tailor's recipe", [-1000] = "Cloth specialist"}}}
rows = A.GetCatalogRecipes()
assert(rows[22].cooldownSeconds == 7200 and rows[22].name == "Tailor's recipe" and rows[23] == nil)
assert(rows[22].quantity == 2 and not rows[22].averageYield)
assert(rows[22].specialization == 1000 and rows[22].specializationName == "Cloth specialist")
assert(rows[430397] == nil and A.IsSeasonalRecipe(23, 202))
assert(rows[16973].specialization == 17040 and rows[16973].specializationName == "Master Hammersmith")
assert(rows[1266939].specializationUnknown and not rows[1266938].specializationUnknown)
AssertTrainerSpecializations(rows)

local trainer = table.concat(A.GetRecipeLearning(21, nil, "Old trainer text", 171), "\n")
assert(trainer:find("trainer in Ironforge", 1, true))
assert(not trainer:find("Old trainer text", 1, true))
C_TradeSkillUI = nil
assert(A.GetRecipeLearning(21, nil, "Trainer in Ironforge.", 171)[1] == "Trainer in Ironforge.")
assert(A.GetRecipeLearning(21, nil, nil, 171)[1]:find("trainer for Alchemy", 1, true))
A.recipeTrainerSources = {[21] = {
    {npcID = 1, name = "Enemy trainer", mapID = 1411, skill = 171, side = "Horde"},
    {npcID = 2, name = "Wrong profession", mapID = 1426, skill = 197, side = "Alliance"},
    {npcID = 3, name = "Alchemy master", mapID = 1426, skill = 171, rank = 200, level = 35, side = "Alliance"},
    {npcID = 4, name = "Another master", skill = 171, rank = 200},
    {npcID = 5, name = "Third master", skill = 171},
    {npcID = 6, name = "Fourth master", skill = 171},
}}
C_Map = {GetMapInfo = function(id) if id == 1426 then return {name = "Dun Morogh"} end end}
local observed = table.concat(A.GetRecipeLearning(21, {faction = "Alliance"}, nil, 171), "\n")
assert(observed:find("Alchemy master in Dun Morogh · skill 200 · character level 35", 1, true))
assert(observed:find("Another master", 1, true) and observed:find("Third master", 1, true))
assert(observed:find("Efficient Games", 1, true))
for _, hidden in ipairs({"Enemy trainer", "Wrong profession", "Fourth master", "trainer for Alchemy"}) do
    assert(not observed:find(hidden, 1, true), hidden)
end
local pattern = table.concat(A.GetRecipeLearning(22), "\n")
for _, expected in ipairs({"Use Pattern: test", "Friendly merchant in Loch Modan", "A useful quest", "A rare enemy in Westfall",
    "world drop", "Classic Era", "forever/spell=22"}) do
    assert(pattern:find(expected, 1, true), expected)
end
assert(not pattern:find("Enemy merchant", 1, true))
assert(not pattern:find("Friendly merchant in Loch Modan, Friendly merchant", 1, true))
assert(A.GetRecipeLearning(23)[2]:find("forever/spell=23", 1, true))
print("Passed recipe catalog regressions.")
