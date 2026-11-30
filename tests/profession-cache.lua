-- Run from the addon directory with: lua tests/profession-cache.lua
local A = {}
assert(loadfile("src/Character.lua"))("GoldTrail", A)

local alchemy = 171
local tailoring = 197
local recipe = {id = 123, skill = alchemy}
local saved = {[123] = recipe}
A.charDB = {recipes = {[alchemy] = saved}, professionRanks = {[alchemy] = 50}}

local primary = alchemy
local rank = 50
local poisons
UnitLevel = function() return 60 end
UnitFactionGroup = function() return "Alliance" end
GetProfessions = function() return nil, primary, nil end
GetProfessionInfo = function(id)
    local name = id == alchemy and "Alchemy" or "Tailoring"
    return name, nil, rank, 75, nil, nil, id
end
C_SkillInfo = {
    GetNumSkillLines = function() return 10 end,
    GetSkillLineInfoByID = function(id)
        if poisons and id == 40 then return {name = "Poisons", rank = 1} end
    end,
}

local profile = A.GetProfile()
assert(profile.skillsReady)
assert(A.GetRecipes(profile)[1] == recipe)

primary = nil
profile = A.GetProfile()
assert(profile.professionsReady and not profile.skillsReady)
assert(#A.GetRecipes(profile) == 0)
assert(A.charDB.recipes[alchemy] == saved)
assert(A.charDB.professionRanks[alchemy] == 50)

poisons = true
profile = A.GetProfile()
assert(profile.skills[40] and profile.professionsReady and not profile.skillsReady)
assert(#A.GetRecipes(profile) == 0)
assert(A.charDB.recipes[alchemy] == saved)
assert(A.charDB.professionRanks[alchemy] == 50)

local getNumSkillLines = C_SkillInfo.GetNumSkillLines
C_SkillInfo.GetNumSkillLines = function() return 0 end
assert(not A.GetProfile().professionsReady)
C_SkillInfo.GetNumSkillLines = getNumSkillLines

primary = alchemy
assert(A.GetRecipes()[1] == recipe)

rank = 10
assert(#A.GetRecipes() == 0)
assert(A.charDB.recipes[alchemy] == nil and A.charDB.professionRanks[alchemy] == 10)

primary = tailoring
A.charDB.recipes[alchemy] = saved
profile = A.GetProfile()
assert(profile.skillsReady and profile.skills[tailoring] and not profile.skills[alchemy])
assert(#A.GetRecipes(profile) == 0)
assert(A.charDB.recipes[alchemy] == nil and A.charDB.professionRanks[alchemy] == nil)
print("Passed profession cache regressions.")
