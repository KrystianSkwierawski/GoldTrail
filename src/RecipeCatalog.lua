local _, A = ...

-- Forever 1.60.1, checked 2026-11-28 against the client catalog and the recipe's Forever item page.
local mooncloth = {
    id = 18560,
    skill = 197,
    name = "Mooncloth",
    output = 14342,
    quantity = 1,
    inputs = {{id = 14256, qty = 2}},
    requiredRank = 230,
    cooldownSeconds = 95 * 3600,
    station = "Moonwell",
    observedForever = true,
}
local fallback = {[mooncloth.id] = mooncloth}
local metadata = A.recipeCatalogMetadata
local cachedAPI, cachedTracks, catalog
local requirementsDirty, catalogWaiting = false, false

local function Read(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, result, reason = pcall(fn, ...)
    if ok and (not canaccessvalue or canaccessvalue(result)) then return result, reason end
end

local function PositiveInteger(value)
    return type(value) == "number" and value > 0 and value < math.huge and value % 1 == 0
end

local function PositiveNumber(value)
    return type(value) == "number" and value > 0 and value < math.huge
end

local function Nonempty(value)
    if type(value) == "string" and value ~= "" then return value end
end

local function SkillUpAPI()
    return SkillUpForever and SkillUpForever.API
end

local function TrackRecipe(tracks, id, skillID)
    local line = tracks and tracks.lines and tracks.lines[skillID]
    return line and line.recipes and line.recipes[id]
end

function A.IsSeasonalRecipe(id, skillID)
    if metadata.seasonal[id] then return true end
    local track = TrackRecipe(ItemTree and ItemTree.ProfessionTracks, id, skillID)
    return track and track.sod == true or false
end

function A.GetRecipeSpecialization(id, skillID)
    local tracks = ItemTree and ItemTree.ProfessionTracks
    local track = TrackRecipe(tracks, id, skillID)
    local specialization = track and PositiveInteger(track.spec) and track.spec or metadata.specialization[id]
    if specialization then
        local spellName = C_Spell and C_Spell.GetSpellName
        local names = tracks and tracks.names
        return specialization, Nonempty(Read(spellName, specialization)) or Nonempty(names and names[-specialization])
            or metadata.specializationNames[specialization]
    end
    local unknown = metadata.uncertainSpecialization[id]
        or (specialization == nil and not track and metadata.specializationSkills[skillID])
    return nil, nil, unknown or nil
end

function A.InvalidateCatalogRequirements()
    requirementsDirty = true
end

function A.CatalogWaitingForData()
    return catalogWaiting
end

local function RefreshRequirements(api, rows)
    requirementsDirty = false
    for id, row in pairs(rows) do
        if row ~= mooncloth then
            local requirement = Read(api.RecipeRequirement, id)
            local rank = type(requirement) == "table" and requirement.skill
            row.requiredRank = PositiveInteger(rank) and rank or nil
            row.rankReference = row.requiredRank and requirement.source == "trainer" or nil
        end
    end
end

local function Cooldown(id, track)
    local native = Read(GetSpellBaseCooldown or (C_Spell and C_Spell.GetSpellBaseCooldown), id)
    local direct, category = track and track.cd, track and track.ccd
    local duration = math.max(PositiveInteger(native) and native or 0,
        PositiveInteger(direct) and direct or 0, PositiveInteger(category) and category or 0)
    if duration > 0 then return duration / 1000 end
end

function A.GetCatalogRecipes()
    local api = SkillUpAPI()
    if not api then
        catalogWaiting = false
        return fallback
    end
    local tracks = ItemTree and ItemTree.ProfessionTracks
    if catalog and cachedAPI == api and cachedTracks == tracks then
        if requirementsDirty then RefreshRequirements(api, catalog) end
        return catalog
    end
    local ids, reason = Read(api.Recipes)
    catalogWaiting = reason == "loading"
    if type(ids) ~= "table" or #ids == 0 then return fallback end

    local rows = {[mooncloth.id] = mooncloth}
    for _, id in ipairs(ids) do
        local data = id ~= mooncloth.id and PositiveInteger(id) and Read(api.Recipe, id)
        local output = data and data.output
        local skill = data and data.skillLineID
        local track = TrackRecipe(tracks, id, skill)
        if skill and A.GetProfessionName(skill) and not A.IsSeasonalRecipe(id, skill)
            and output and PositiveInteger(output.itemID) and PositiveNumber(output.quantity)
            and type(data.reagents) == "table" and #data.reagents > 0 then
            local counts, valid = {}, true
            for _, reagent in ipairs(data.reagents) do
                if not PositiveInteger(reagent.itemID) or not PositiveInteger(reagent.quantity) then
                    valid = false
                    break
                end
                counts[reagent.itemID] = (counts[reagent.itemID] or 0) + reagent.quantity
            end
            if valid then
                local inputs = {}
                for itemID, quantity in pairs(counts) do
                    inputs[#inputs + 1] = {id = itemID, qty = quantity}
                end
                table.sort(inputs, function(left, right) return left.id < right.id end)
                local spellName = C_Spell and C_Spell.GetSpellName
                local names = tracks and tracks.names
                local specialization, specializationName, specializationUnknown = A.GetRecipeSpecialization(id, skill)
                local minimum = track and track.out == output.itemID and (track.n or 1) or nil
                rows[id] = {
                    id = id,
                    skill = skill,
                    name = Nonempty(Read(spellName, id)) or Nonempty(names and names[-id]) or ("Recipe #%d"):format(id),
                    output = output.itemID,
                    quantity = minimum or output.quantity,
                    averageYield = not minimum,
                    inputs = inputs,
                    cooldownSeconds = Cooldown(id, track),
                    specialization = specialization,
                    specializationName = specializationName,
                    specializationUnknown = specializationUnknown,
                }
            end
        end
    end
    RefreshRequirements(api, rows)
    cachedAPI, cachedTracks, catalog = api, tracks, rows
    return catalog
end

local function Names(entries, field)
    local names, seen = {}, {}
    for _, entry in ipairs(entries or {}) do
        if entry.usable ~= false and Nonempty(entry[field]) then
            local location = Nonempty(entry.zone)
            local name = entry[field] .. (location and (" in " .. location) or "")
            if not seen[name] then
                names[#names + 1] = name
                if #names == 3 then break end
                seen[name] = true
            end
        end
    end
    if #names > 0 then return table.concat(names, ", ") end
end

local function ItemAcquisition(details, itemID, sources)
    local item = Nonempty(Read(C_Item and C_Item.GetItemNameByID, itemID)) or ("item #%d"):format(itemID)
    details[#details + 1] = "Use " .. item .. " to learn the recipe."
    local vendor, quest, drop
    if sources then
        vendor = Names(sources.vendors, "name")
        quest = Names(sources.quests, "title")
        drop = Names(sources.drops, "name")
    end
    if vendor then details[#details + 1] = "Vendor: " .. vendor .. "." end
    if quest then details[#details + 1] = "Quest reward: " .. quest .. "." end
    if drop then details[#details + 1] = "Drop: " .. drop .. "." end
    if sources and sources.world then details[#details + 1] = "Also listed as a world drop." end
    if vendor or quest or drop or (sources and sources.world) then
        details[#details + 1] = "Source reference: SkillUp Forever may use Classic Era data. Confirm availability in Forever."
    else
        details[#details + 1] = ("Look up the pattern source: https://www.wowhead.com/forever/item=%d"):format(itemID)
    end
end

local function ObservedTrainers(details, id, profile, skillID)
    local observations = A.recipeTrainerSources and A.recipeTrainerSources[id]
    local faction = profile and profile.faction
    local count, seen = 0, {}
    for _, entry in ipairs(observations or {}) do
        if (not entry.side or not faction or entry.side == faction) and (not skillID or entry.skill == skillID)
            and Nonempty(entry.name) and PositiveInteger(entry.npcID) and not seen[entry.npcID] then
            seen[entry.npcID] = true
            local map = entry.mapID and Read(C_Map and C_Map.GetMapInfo, entry.mapID)
            local where = map and Nonempty(map.name)
            local trainer = entry.name .. (where and (" in " .. where) or "")
            if PositiveInteger(entry.rank) then trainer = trainer .. (" · skill %d"):format(entry.rank) end
            if PositiveInteger(entry.level) then trainer = trainer .. (" · character level %d"):format(entry.level) end
            details[#details + 1] = "Train with " .. trainer .. "."
            count = count + 1
            if count == 3 then break end
        end
    end
    if count > 0 then
        details[#details + 1] = "Trainer observations from Efficient Games (https://efficient.games), CC BY 4.0, in WoW Forever."
    end
    return count > 0
end

function A.GetRecipeLearning(id, profile, cachedClientSource, skillID)
    if id == mooncloth.id then
        return {"Buy Pattern: Mooncloth from Qia in Everlook, Winterspring, and use it at Tailoring 230.",
            "Forever source: https://www.wowhead.com/forever/item=14526/pattern-mooncloth"}
    end

    local details = {}
    local trade = C_TradeSkillUI
    local clientSource = Nonempty(Read(trade and trade.GetRecipeSourceText, id)) or Nonempty(cachedClientSource)
    if clientSource then details[#details + 1] = clientSource end
    local observedTrainer = ObservedTrainers(details, id, profile, skillID)

    local api = SkillUpAPI()
    local req = api and Read(api.RecipeRequirement, id)
    local sources = api and Read(api.RecipeSources, id)
    local itemID = sources and sources.itemID or req and req.recipeItem
    if not observedTrainer and not clientSource and req and req.source == "trainer" then
        local recipe = not skillID and A.GetCatalogRecipes()[id]
        local profession = A.GetProfessionName(skillID or (recipe and recipe.skill))
        local trainer = profession and ("a trainer for " .. profession) or "a profession trainer"
        details[#details + 1] = "SkillUp Forever lists " .. trainer .. ". Confirm the offer in Forever."
    end
    if PositiveInteger(itemID) then ItemAcquisition(details, itemID, sources) end
    if #details == 0 then details[1] = "The learning source is unavailable in the current recipe data." end
    details[#details + 1] = ("Forever recipe: https://www.wowhead.com/forever/spell=%d"):format(id)
    return details
end
