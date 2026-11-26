local _, A = ...

local professions = {
    [40] = { "Poisons", "Trucizny" },
    [129] = { "First Aid", "Pierwsza pomoc" },
    [164] = { "Blacksmithing", "Kowalstwo" },
    [165] = { "Leatherworking", "Kuśnierstwo" },
    [171] = { "Alchemy", "Alchemia" },
    [182] = { "Herbalism", "Zielarstwo" },
    [185] = { "Cooking", "Gotowanie" },
    [186] = { "Mining", "Górnictwo" },
    [197] = { "Tailoring", "Krawiectwo" },
    [202] = { "Engineering", "Inżynieria" },
    [333] = { "Enchanting", "Zaklinanie" },
    [356] = { "Fishing", "Wędkarstwo" },
    [393] = { "Skinning", "Skórowanie" },
}

local pendingItems = {}
local missingItem = {}
local activeScan
local recipesPerFrame = 24

local function PositiveInteger(value)
    return type(value) == "number" and value > 0 and value < math.huge and value % 1 == 0
end

local function ProfessionNames()
    local names, liveLines = {}, {}
    local localizedName = C_TradeSkillUI and C_TradeSkillUI.GetTradeSkillDisplayName
    local skillLineInfo = C_SkillInfo and C_SkillInfo.GetSkillLineInfoByID
    for id, labels in pairs(professions) do
        names[labels[1]] = id
        local name = localizedName and localizedName(id)
        if type(name) == "string" and name ~= "" then
            names[name] = id
        end
        local info = skillLineInfo and skillLineInfo(id)
        if info and not info.isHeader then
            liveLines[id] = info
            if type(info.name) == "string" and info.name ~= "" then
                names[info.name] = id
            end
        end
    end
    return names, liveLines
end

local function RecordSkill(skills, id, clientName, rank, maxRank, modifier, reported)
    if not PositiveInteger(id) or not PositiveInteger(rank) then
        return false
    end
    modifier = tonumber(modifier) or 0
    skills[id] = {
        name = professions[id] and professions[id][2] or clientName,
        clientName = clientName,
        reportedID = reported,
        rank = rank,
        max = tonumber(maxRank) or 0,
        modifier = modifier,
        effectiveRank = rank + modifier,
    }
    return true
end

local function ReadProfessionBook(skills, names, ...)
    local complete = true
    -- The primary and secondary slots can have nil gaps.
    for slot = 1, select("#", ...) do
        local index = select(slot, ...)
        if index then
            local name, _, rank, maximum, _, _, reported, modifier = GetProfessionInfo(index)
            local id = names[name] or reported
            if type(name) ~= "string" or name == "" or not RecordSkill(skills, id, name, rank, maximum, modifier, reported) then
                complete = false
            end
        end
    end
    -- An empty book can mean that its slots are still loading.
    return complete and next(skills) ~= nil
end

function A.GetProfile()
    local profile = {
        level = math.max(0, UnitLevel("player") or 0),
        faction = UnitFactionGroup("player"),
        skills = {},
    }
    local names, liveLines = ProfessionNames()
    local bookReady = GetProfessions and GetProfessionInfo and ReadProfessionBook(profile.skills, names, GetProfessions())
    local skillInfo = C_SkillInfo
    -- Covers skills that do not have a profession book slot, such as rogue poisons.
    for id, info in pairs(liveLines) do
        if not profile.skills[id] then
            RecordSkill(profile.skills, id, info.name, info.rank, info.maxRank or info.maxSkillRank, info.modifier, id)
        end
    end
    local skillListReady = skillInfo and skillInfo.GetNumSkillLines and (skillInfo.GetNumSkillLines() or 0) > 0
    local loggedIn = not IsLoggedIn or IsLoggedIn()
    profile.skillsReady = loggedIn and bookReady and skillListReady or false
    return profile
end

local function RecipeBook()
    if not A.charDB then
        return
    end
    if type(A.charDB.recipes) ~= "table" then
        A.charDB.recipes = {}
    end
    return A.charDB.recipes
end

local function SyncKnownProfessions(book, profile)
    if not profile.skillsReady then return end
    local ranks = A.charDB.professionRanks or {}
    A.charDB.professionRanks = ranks
    for skill in pairs(book) do
        local current = profile.skills[skill]
        if not current or (ranks[skill] and current.rank < ranks[skill]) then
            book[skill] = nil
        end
    end
    for skill in pairs(ranks) do
        if not profile.skills[skill] then ranks[skill] = nil end
    end
    for skill, current in pairs(profile.skills) do ranks[skill] = current.rank end
end

function A.GetRecipes(profile)
    profile = profile or A.GetProfile()
    local recipes = {}
    local book = RecipeBook()
    if not book then
        return recipes
    end
    SyncKnownProfessions(book, profile)
    for skill, entries in pairs(book) do
        if profile.skills[skill] then
            for _, recipe in pairs(entries) do
                if not recipe.blocked then
                    recipes[#recipes + 1] = recipe
                end
            end
        end
    end
    table.sort(recipes, function(left, right) return left.id < right.id end)
    return recipes
end

local function MatchProfession(info, skills)
    if type(info) ~= "table" or not PositiveInteger(info.professionID) then
        return
    end
    if skills[info.professionID] then
        return info.professionID
    end
    if skills[info.parentProfessionID] then
        return info.parentProfessionID
    end
    for id, skill in pairs(skills) do
        if info.professionID == skill.reportedID or (info.parentProfessionID and info.parentProfessionID == skill.reportedID)
            or (info.professionName and info.professionName == skill.clientName)
            or (info.displayName and info.displayName == skill.clientName) then
            return id
        end
    end
end

local function IsRecipeInProfession(api, id, skill, skills)
    local info = api.GetProfessionInfoByRecipeID and api.GetProfessionInfoByRecipeID(id)
    if type(info) ~= "table" or not PositiveInteger(info.professionID) then
        return true
    end
    return MatchProfession(info, skills) == skill
end

local function ActiveProfession(api, skills)
    if not api or not api.GetBaseProfessionInfo or not api.GetAllRecipeIDs or not api.GetRecipeInfo or not api.GetRecipeSchematic then
        return nil, "api"
    end
    if not ProfessionsFrame or not ProfessionsFrame:IsShown() then
        return nil, "closed"
    end
    if (api.IsTradeSkillLinked and api.IsTradeSkillLinked()) or (api.IsTradeSkillGuild and api.IsTradeSkillGuild())
        or (api.IsNPCCrafting and api.IsNPCCrafting()) then
        return nil, "foreign"
    end
    if (api.IsDataSourceChanging and api.IsDataSourceChanging()) or (api.IsTradeSkillReady and not api.IsTradeSkillReady()) then
        return nil, "loading"
    end
    return MatchProfession(api.GetBaseProfessionInfo(), skills), "loading"
end

function A.IsPendingRecipeItem(itemID)
    return pendingItems[itemID] == true
end

local function ItemSaleType(itemID, scanItems)
    if scanItems[itemID] == missingItem then
        return nil
    end
    if scanItems[itemID] ~= nil then
        return scanItems[itemID]
    end
    local getInfo = C_Item and C_Item.GetItemInfo or GetItemInfo
    if not getInfo then
        return
    end
    local name, link, _, _, _, _, _, _, _, _, sell, classID, _, bind = getInfo(itemID)
    if not name or type(bind) ~= "number" or type(classID) ~= "number" then
        scanItems[itemID] = missingItem
        pendingItems[itemID] = true
        if C_Item and C_Item.RequestLoadItemDataByID then
            C_Item.RequestLoadItemDataByID(itemID)
        end
        return
    end

    local bindTypes = Enum and Enum.ItemBind or {}
    local questClass = Enum and Enum.ItemClass and Enum.ItemClass.Questitem or 12
    local tradeBind = bind == (bindTypes.None or 0) or bind == (bindTypes.OnEquip or 2) or bind == (bindTypes.OnUse or 3)
    local accountBound = C_Item and C_Item.IsItemBindToAccountUntilEquip and C_Item.IsItemBindToAccountUntilEquip(link or itemID)
    local sale = false
    if classID ~= questClass then
        if tradeBind and not accountBound then
            sale = "auction"
        elseif type(sell) == "number" and sell > 0 then
            sale = "vendor"
        end
    end
    scanItems[itemID] = sale
    return sale
end

local function ReadInputs(schematic, scanItems)
    local types = Enum and Enum.CraftingReagentType
    if not types or type(schematic.reagentSlotSchematics) ~= "table" then
        return nil
    end
    local counts = {}
    for _, slot in ipairs(schematic.reagentSlotSchematics) do
        if slot.reagentType == types.Basic then
            local quantity = slot.quantityRequired
            local options = slot.reagents
            if not PositiveInteger(quantity) or type(options) ~= "table" or not options[1] then
                return nil
            end
            -- One fixed material per basic slot. Distinct alternatives or currency need an explicit selection model.
            local itemID = options[1].itemID
            if not PositiveInteger(itemID) then
                return false
            end
            for i = 2, #options do
                if options[i].itemID ~= itemID then
                    return false
                end
            end
            counts[itemID] = (counts[itemID] or 0) + quantity
        elseif slot.required ~= false or (slot.reagentType ~= types.Modifying and slot.reagentType ~= types.Finishing) then
            return false
        end
    end
    if not next(counts) then
        return nil
    end
    local inputs = {}
    for itemID, count in pairs(counts) do
        local sale = ItemSaleType(itemID, scanItems)
        if sale == nil then
            return nil
        elseif sale ~= "auction" then
            return false
        end
        inputs[#inputs + 1] = { id = itemID, qty = count }
    end
    table.sort(inputs, function(left, right) return left.id < right.id end)
    return inputs
end

local function ReadRequirements(api, id)
    local descriptions, seen = {}, {}
    local blocked = false
    local types = Enum and Enum.RecipeRequirementType or {}
    local requirements = api.GetRecipeRequirements and api.GetRecipeRequirements(id) or {}
    for _, requirement in ipairs(requirements) do
        local prefix
        if requirement.type == (types.Totem or 1) then
            prefix = "Narzędzie"
        elseif requirement.type == (types.SpellFocus or 0) or requirement.type == (types.Area or 2) then
            prefix = "Stanowisko lub miejsce"
        else
            prefix = "Wymaganie"
            blocked = blocked or requirement.met == false
        end
        if type(requirement.name) == "string" and requirement.name ~= "" then
            local label = prefix .. " — " .. requirement.name
            if not seen[label] then
                descriptions[#descriptions + 1] = label
                seen[label] = true
            end
        end
    end
    return table.concat(descriptions, ", "), blocked
end

local function Accessible(value)
    return not canaccessvalue or canaccessvalue(value)
end

local function Number(value)
    if Accessible(value) and type(value) == "number" and value >= 0 and value < math.huge then
        return value
    end
end

local function Remaining(start, duration, modRate)
    if start and start > 0 and duration and duration > 0 and GetTime then
        local rate = modRate and modRate > 0 and modRate or 1
        return math.max(0, start + duration / rate - GetTime())
    end
end

local function ReadSpellCooldown(id, requiresCharges)
    if not C_Spell then return end
    local chargeInfo = C_Spell.GetSpellCharges and C_Spell.GetSpellCharges(id)
    if not Accessible(chargeInfo) then return end
    if type(chargeInfo) == "table" then
        local count, maximum = Number(chargeInfo.currentCharges), Number(chargeInfo.maxCharges)
        if maximum and maximum > 0 then
            if count and count > 0 then return 0, true end
            local remaining = count == 0 and Remaining(Number(chargeInfo.cooldownStartTime),
                Number(chargeInfo.cooldownDuration), Number(chargeInfo.chargeModRate))
            return remaining or nil, true
        end
        if maximum == nil then return end
    end
    if requiresCharges then return end

    local info = C_Spell.GetSpellCooldown and C_Spell.GetSpellCooldown(id)
    if not Accessible(info) or type(info) ~= "table" then return end
    local start, duration = Number(info.startTime), Number(info.duration)
    if not start or start == 0 or not duration or duration == 0 then return end
    local gcd = C_Spell.GetSpellCooldown(61304)
    local gcdStart, gcdDuration
    if Accessible(gcd) and type(gcd) == "table" then
        gcdStart, gcdDuration = Number(gcd.startTime), Number(gcd.duration)
    end
    -- The generic spell API also reports the global cooldown for ordinary recipes.
    if gcdStart and gcdDuration then
        if math.abs(start - gcdStart) < 0.05 and math.abs(duration - gcdDuration) < 0.05 then return end
    elseif duration <= 2 then
        return
    end
    return Remaining(start, duration, Number(info.modRate))
end

local function CooldownExpiry(remaining, previous, now)
    local expires = remaining > 0 and now + math.ceil(remaining) or nil
    if expires and previous and previous.cooldownUntil and previous.cooldownUntil > now
        and math.abs(previous.cooldownUntil - expires) <= 1 then
        return previous.cooldownUntil
    end
    return expires
end

local function ReadCooldown(api, id, info, previous, now, crafted, shared)
    local base = info and GetSpellBaseCooldown and Number(GetSpellBaseCooldown(id))
    local knownCooldown = (base and base > 0) or (info and info.hasCooldown == true)
        or (previous and (previous.hasCooldown or previous.cooldownUntil ~= nil)) or false
    local getRecipeCooldown = api and api.GetRecipeCooldown
    local remaining, daily, charges, maximum
    if getRecipeCooldown then
        remaining, daily, charges, maximum = getRecipeCooldown(id)
        remaining, charges, maximum = Number(remaining), Number(charges), Number(maximum)
    end
    local active = remaining and remaining > 0
    local hasCharges = maximum and maximum > 0
    knownCooldown = knownCooldown or active or hasCharges or (Accessible(daily) and daily == true) or false
    if charges and charges > 0 then return nil, true, false end
    if active and (not hasCharges or charges == 0) then
        return CooldownExpiry(remaining, previous, now), true, false
    end

    if knownCooldown or crafted or shared then
        local spellRemaining, spellHasCharges = ReadSpellCooldown(id, hasCharges)
        knownCooldown = knownCooldown or spellHasCharges or false
        if spellRemaining then
            return CooldownExpiry(spellRemaining, previous, now), true, false
        end
    end
    if remaining == 0 and not hasCharges and info then return nil, knownCooldown, false end

    -- A nil cooldown can also mean the recipe API lost its data source when the window closed.
    local expiry = previous and previous.cooldownUntil
    local uncertain = not getRecipeCooldown or (knownCooldown and (not info or (expiry and expiry > now) or hasCharges))
    local needsCheck = uncertain and ((previous and previous.cooldownNeedsCheck) or (crafted and knownCooldown))
    if uncertain and not info and not needsCheck and previous then
        uncertain = previous.cooldownUnknown
    end
    -- An observed expiry is sufficient to determine when the recipe becomes available again.
    return expiry, knownCooldown, not not uncertain, needsCheck and (not expiry or expiry <= now) or nil
end

function A.IsCachedRecipe(id)
    if not Accessible(id) or not PositiveInteger(id) then return false end
    local book = RecipeBook()
    for _, entries in pairs(book or {}) do
        if entries[id] then return true end
    end
    return activeScan ~= nil and type(activeScan.updates[id]) == "table"
end

function A.RefreshRecipeCooldowns(craftedIDs, sharedSkills)
    local book = RecipeBook()
    if not book then return false end
    local api = C_TradeSkillUI
    local now = GetServerTime and GetServerTime() or time()
    local changed = false
    local function update(recipe, draft, shared)
        local previous = draft or recipe
        local id = previous.id
        if not (previous.hasCooldown or previous.cooldownUntil or craftedIDs[id] or shared) then
            return
        end
        local oldExpiry = previous.cooldownUntil
        local expiry, hasCooldown, unknown, needsCheck = ReadCooldown(api, id, nil, previous, now, craftedIDs[id], shared)
        if recipe then
            changed = changed or recipe.cooldownUntil ~= expiry or recipe.hasCooldown ~= hasCooldown
                or recipe.cooldownUnknown ~= unknown or recipe.cooldownNeedsCheck ~= needsCheck
            recipe.cooldownUntil, recipe.hasCooldown, recipe.cooldownUnknown = expiry, hasCooldown, unknown
            recipe.cooldownNeedsCheck = needsCheck
        end
        -- The scan may already have read this row but will only commit after its final batch.
        if draft then
            draft.cooldownUntil, draft.hasCooldown, draft.cooldownUnknown = expiry, hasCooldown, unknown
            draft.cooldownNeedsCheck = needsCheck
        end
        return expiry and expiry > now and expiry ~= oldExpiry
    end

    for skill, entries in pairs(book) do
        local updates = activeScan and activeScan.skill == skill and activeScan.updates
        for id, recipe in pairs(entries) do
            local draft = updates and updates[id]
            if update(recipe, draft or nil) then sharedSkills[skill] = true end
        end
    end
    if activeScan then
        for id, draft in pairs(activeScan.updates) do
            if draft and not activeScan.entries[id] and update(nil, draft) then sharedSkills[activeScan.skill] = true end
        end
    end
    -- A newly observed lockout may be shared with recipes that have no individual cooldown metadata.
    -- Keep rechecking affected professions through the delayed pass, using independent evidence per recipe.
    for skill in pairs(sharedSkills) do
        local updates = activeScan and activeScan.skill == skill and activeScan.updates
        local entries = book[skill] or {}
        for id, recipe in pairs(entries) do
            local draft = updates and updates[id] or nil
            if not (recipe.hasCooldown or (draft and draft.hasCooldown) or craftedIDs[id]) then
                update(recipe, draft, true)
            end
        end
        if updates then
            for id, draft in pairs(updates) do
                if draft and not entries[id] and not draft.hasCooldown and not craftedIDs[id] then
                    update(nil, draft, true)
                end
            end
        end
    end
    return changed
end

local function ReadRecipe(api, id, info, skill, scanItems, previous, now)
    local schematic = api.GetRecipeSchematic(id, false)
    if not schematic then
        return nil
    end
    local types = Enum and Enum.TradeskillRecipeType or {}
    local recipeType = schematic.recipeType
    if schematic.isRecraft or (recipeType ~= nil and (recipeType == types.Salvage or recipeType == types.Gathering or recipeType == types.Enchant)) then
        return false
    end
    local output = schematic.outputItemID
    if not PositiveInteger(output) or not PositiveInteger(schematic.quantityMin) then
        return nil
    end
    for _, itemID in ipairs(info.qualityItemIDs or {}) do
        if itemID ~= output then
            return false
        end
    end
    local sale = ItemSaleType(output, scanItems)
    if not sale then
        return sale
    end
    local inputs = ReadInputs(schematic, scanItems)
    if not inputs then
        return inputs
    end
    local requirements, blocked = ReadRequirements(api, id)
    local cooldownUntil, hasCooldown, cooldownUnknown, cooldownNeedsCheck = ReadCooldown(api, id, info, previous, now)
    return {
        id = id,
        name = info.name,
        skill = skill,
        output = output,
        quantity = schematic.quantityMin,
        inputs = inputs,
        requirements = requirements,
        blocked = blocked,
        cooldownUntil = cooldownUntil,
        hasCooldown = hasCooldown,
        cooldownUnknown = cooldownUnknown,
        cooldownNeedsCheck = cooldownNeedsCheck,
        vendorOnly = sale == "vendor",
    }
end

local function SameRecipe(left, right)
    if not left or left.name ~= right.name or left.output ~= right.output or left.quantity ~= right.quantity
        or left.requirements ~= right.requirements or left.blocked ~= right.blocked or left.cooldownUntil ~= right.cooldownUntil
        or left.hasCooldown ~= right.hasCooldown or left.cooldownUnknown ~= right.cooldownUnknown
        or left.cooldownNeedsCheck ~= right.cooldownNeedsCheck
        or left.vendorOnly ~= right.vendorOnly or #left.inputs ~= #right.inputs then
        return false
    end
    for i, input in ipairs(right.inputs) do
        if input.id ~= left.inputs[i].id or input.qty ~= left.inputs[i].qty then
            return false
        end
    end
    return true
end

local function ScanStep(scan)
    if activeScan ~= scan then
        return false, "loading"
    end
    if ActiveProfession(scan.api, scan.skills) ~= scan.skill then
        activeScan, pendingItems = nil, {}
        return false, "loading"
    end

    local last = math.min(scan.index + recipesPerFrame - 1, #scan.ids)
    local now = GetServerTime and GetServerTime() or time()
    for index = scan.index, last do
        local id = scan.ids[index]
        local info = scan.api.GetRecipeInfo(id)
        if info and type(info.learned) == "boolean" and IsRecipeInProfession(scan.api, id, scan.skill, scan.skills) then
            -- Missing rows and incomplete data preserve prior observations.
            if not info.learned then
                scan.updates[id] = false
            elseif type(info.name) == "string" and info.name ~= "" then
                scan.updates[id] = ReadRecipe(scan.api, id, info, scan.skill, scan.items, scan.entries[id], now)
            end
        end
    end
    scan.index = last + 1
    if last < #scan.ids then
        C_Timer.After(0, function()
            local changed = ScanStep(scan)
            if changed and A.Refresh then
                A.Refresh()
            end
        end)
        return false, "scanning"
    end

    local current = A.GetProfile()
    if ActiveProfession(scan.api, current.skills) ~= scan.skill or scan.snapshot ~= scan.book[scan.skill] then
        activeScan, pendingItems = nil, {}
        return false, "loading"
    end
    local changed = false
    for id, recipe in pairs(scan.updates) do
        if recipe == false then
            if scan.entries[id] then
                scan.entries[id], changed = nil, true
            end
        elseif not SameRecipe(scan.entries[id], recipe) then
            scan.entries[id], changed = recipe, true
        end
    end
    scan.book[scan.skill] = scan.entries
    activeScan = nil
    if scan.queued then
        C_Timer.After(0, function()
            if not activeScan then
                local refreshed = A.ScanRecipes()
                if refreshed and A.Refresh then
                    A.Refresh()
                end
            end
        end)
    end
    return changed, next(pendingItems) and "items" or "ready"
end

function A.ScanRecipes(profile)
    local book = RecipeBook()
    if not book then
        return false, "loading"
    end
    profile = profile or A.GetProfile()
    SyncKnownProfessions(book, profile)
    local api = C_TradeSkillUI
    local skill, status = ActiveProfession(api, profile.skills)
    if not skill then
        activeScan, pendingItems = nil, {}
        return false, status
    end
    if activeScan and activeScan.skill == skill then
        -- An item or recipe can arrive after an earlier chunk read its row. One follow-up covers the burst.
        activeScan.queued = true
        return false, "scanning"
    end
    activeScan, pendingItems = nil, {}
    local ids = api.GetAllRecipeIDs()
    if type(ids) ~= "table" or #ids == 0 then
        return false, "loading"
    end
    activeScan = {
        api = api,
        skills = profile.skills,
        skill = skill,
        ids = ids,
        index = 1,
        book = book,
        snapshot = book[skill],
        entries = book[skill] or {},
        updates = {},
        items = {},
    }
    return ScanStep(activeScan)
end
