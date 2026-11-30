local addonName, A = ...

local requested, itemMetadata = {}, {}
local pendingReads, retryScheduled = {}, false
local exhausted = {}
local MAX_METADATA_RETRIES = 3
local MAX_QUOTE_AGE = 7
A.auctionCut = 0.05

function A.Money(value)
    if value == nil then return "no estimate" end
    local n = math.floor(math.abs(value) + 0.5)
    local g, s, c = math.floor(n / 10000), math.floor(n / 100) % 100, n % 100
    local sign = value < 0 and "−" or ""
    if g > 0 then return ("%s%dg %02ds %02dc"):format(sign, g, s, c) end
    if s > 0 then return ("%s%ds %02dc"):format(sign, s, c) end
    return sign .. c .. "c"
end

function A.AuctionAPI()
    return Auctionator and Auctionator.API and Auctionator.API.v1
end

local function readNumber(fn, id)
    if type(fn) ~= "function" then return nil end
    local ok, value = pcall(fn, addonName, id)
    if ok and type(value) == "number" and value >= 0 and value < math.huge then return value end
end

local function readItemMetadata(id)
    local info = C_Item and C_Item.GetItemInfo or GetItemInfo
    if not info then return end
    local name, link, _, _, _, _, _, _, _, _, sell, classID, _, bind = info(id)
    if not name or type(sell) ~= "number" or type(classID) ~= "number" or type(bind) ~= "number" then return end

    local bindTypes = Enum and Enum.ItemBind or {}
    local tradeable = (bind == (bindTypes.None or 0) or bind == (bindTypes.OnEquip or 2) or bind == (bindTypes.OnUse or 3))
        and not (C_Item and C_Item.IsItemBindToAccountUntilEquip and C_Item.IsItemBindToAccountUntilEquip(link or id))
    local questItem = classID == (Enum and Enum.ItemClass and Enum.ItemClass.Questitem or 12)
    local item = {name = name, sell = sell, tradeable = tradeable, questItem = questItem}
    itemMetadata[id] = item
    return item
end

function A.ItemMetadata(id)
    local item = itemMetadata[id] or readItemMetadata(id)
    if not item and (not requested[id] or requested[id] == exhausted) then
        requested[id] = true
        if C_Item and C_Item.RequestLoadItemDataByID then
            C_Item.RequestLoadItemDataByID(id)
        end
    end
    return item or itemMetadata[id]
end

local function finishItemRead(id)
    if not (itemMetadata[id] or readItemMetadata(id)) then return false end
    requested[id], pendingReads[id] = nil, nil
    return true
end

local function retryItemReads(onReady)
    for id, remaining in pairs(pendingReads) do
        if finishItemRead(id) then
            onReady(id)
        elseif remaining > 1 then
            pendingReads[id] = remaining - 1
        else
            -- A later request can try again. Duplicate events can still deliver complete data.
            requested[id], pendingReads[id] = exhausted, nil
        end
    end
    if next(pendingReads) then
        C_Timer.After(0.1, function() retryItemReads(onReady) end)
    else
        retryScheduled = false
    end
end

function A.ReceivedItemMetadata(id, success, onReady)
    if requested[id] == nil then return end
    if success == false then
        if requested[id] ~= exhausted then requested[id] = false end
    elseif finishItemRead(id) then
        onReady(id)
    elseif requested[id] ~= exhausted and not pendingReads[id] then
        -- Both load events can fire before GetItemInfo exposes the full record.
        pendingReads[id] = MAX_METADATA_RETRIES
        if not retryScheduled then
            retryScheduled = true
            C_Timer.After(0, function() retryItemReads(onReady) end)
        end
    end
end

-- Metadata stays available for the session. Auction and merchant prices are read per ranking.
function A.Quote(cache, id)
    if cache[id] then return cache[id] end
    local item = A.ItemMetadata(id)
    local q = item and {name = item.name, sell = item.sell, tradeable = item.tradeable, questItem = item.questItem}
        or {name = "Item #" .. id}
    cache[id] = q
    if not item then return q end
    local api = A.AuctionAPI()
    if api then
        if q.tradeable then
            q.quoted = readNumber(api.GetAuctionPriceByItemID, id)
            if q.quoted and q.quoted > 0 then
                q.age = readNumber(api.GetAuctionAgeByItemID, id)
                if q.age and q.age <= MAX_QUOTE_AGE then q.auction = q.quoted end
            end
        end
        q.vendorHint = readNumber(api.GetVendorPriceByItemID, id)
        if q.vendorHint == 0 then q.vendorHint = nil end
    end
    q.merchants = A.charDB.merchants and A.charDB.merchants[id]
    return q
end

function A.AuctionText(q)
    if not q.tradeable then return q.sell == nil and "waiting for item data" or "bound item or unknown binding" end
    if not q.quoted or q.quoted == 0 then return "no quote" end
    local age = q.age == 0 and "today" or (q.age and (q.age .. " days ago") or "unknown age")
    return A.Money(q.quoted) .. " (" .. age .. (q.auction and ")" or ", excluded)")
end

-- Model one eventual sale attempt, with vendor liquidation of the unsold fraction.
function A.Sale(q)
    if q.sell == nil then return nil, "waiting for item data" end
    local share = A.charDB.sellThrough / 100
    if not A.charDB.vendorOnly and q.auction and q.auction * (1 - A.auctionCut) > q.sell and share > 0 then
        return q.sell + share * (q.auction * (1 - A.auctionCut) - q.sell), "AH"
    end
    return q.sell, q.sell == 0 and "no vendor value" or "vendor"
end

local function legacyPack(merchant)
    if type(merchant.unit) == "number" and merchant.unit > 0 and type(merchant.where) == "string" then
        local pack = merchant.pack or 1
        return pack, math.floor(merchant.unit * pack + 0.5)
    end
end

local function purchaseOffers(q)
    if q.purchaseOffers then return q.purchaseOffers end
    local byPack = {}
    local function add(pack, price, where)
        local current = byPack[pack]
        if not current or price < current.price or (price == current.price and where and (not current.where or where < current.where)) then
            byPack[pack] = {pack = pack, price = price, where = where}
        end
    end
    if q.auction then add(1, q.auction) end
    local merchant = q.merchants
    if merchant then
        if merchant.offers then
            for _, offer in pairs(merchant.offers) do
                for pack, price in pairs(offer.packs) do add(pack, price, offer.where) end
            end
        else
            local pack, price = legacyPack(merchant)
            if pack then add(pack, price, merchant.where) end
        end
    end
    local offers = {}
    for _, offer in pairs(byPack) do offers[#offers + 1] = offer end
    table.sort(offers, function(a, b)
        local left, right = a.price * b.pack, b.price * a.pack
        if left ~= right then return left < right end
        return a.pack < b.pack
    end)
    q.purchaseOffers = offers
    return offers
end

-- Use the cheapest replacement value per unit for materials already in the bag.
function A.Purchase(q)
    local offer = purchaseOffers(q)[1]
    if offer then
        if offer.where then return offer.price / offer.pack, offer.where end
        return offer.price, "AH, " .. A.AuctionText(q), 1
    end
    if q.vendorHint then
        return nil, "Auctionator has a cached price of " .. A.Money(q.vendorHint) .. " each. Visit the vendor to confirm price and pack size"
    end
    return nil, "no purchase price"
end

-- Cache the cheapest basket covering each shortfall across all recipes in this ranking.
-- Each step buys an entire pack, but only its used units contribute to the craft cost.
local function purchasePlan(q, offers, needed)
    local plans = q.purchasePlans
    if not plans then
        plans = {[0] = {spend = 0, units = 0, consumed = 0}}
        q.purchasePlans = plans
    end
    for n = #plans + 1, needed do
        local bestSpend, bestUnits, bestConsumed, bestOffer
        for _, offer in ipairs(offers) do
            local rest = plans[math.max(0, n - offer.pack)]
            local spend, units = rest.spend + offer.price, rest.units + offer.pack
            local used = math.min(n, offer.pack)
            local consumed = rest.consumed + (used == offer.pack and offer.price or offer.price * used / offer.pack)
            if not bestSpend or spend < bestSpend or (spend == bestSpend
                and (units < bestUnits or (units == bestUnits and consumed < bestConsumed))) then
                bestSpend, bestUnits, bestConsumed, bestOffer = spend, units, consumed, offer
            end
        end
        plans[n] = {spend = bestSpend, units = bestUnits, consumed = bestConsumed, offer = bestOffer}
    end
    return plans[needed], plans
end

-- Whole vendor packs and the AH can be combined. Charge used materials to the craft
-- and reserve enough cash for the entire shopping basket, including surplus pack units.
function A.ShoppingLine(q, total, have, withText)
    local offers = purchaseOffers(q)
    local first = offers[1]
    if not first then
        local _, reason = A.Purchase(q)
        return nil, nil, withText and reason
    end
    local base = first.price / first.pack
    local needed = math.max(0, total - have)
    if needed == 0 then
        local source = withText and (first.where or "AH, " .. A.AuctionText(q))
        return 0, total * base, withText and ("from bags, replacement cost " .. A.Money(base) .. " each (" .. source .. ")")
    end
    local spend, units, consumed, counts
    if #offers == 1 or first.pack == 1 or needed % first.pack == 0 then
        local packs = math.ceil(needed / first.pack)
        spend, units, consumed = packs * first.price, packs * first.pack, needed * base
        if withText then counts = {[first] = packs} end
    else
        local plan, plans = purchasePlan(q, offers, needed)
        spend, units, consumed = plan.spend, plan.units, plan.consumed
        if withText then
            counts = {}
            local remaining = needed
            while remaining > 0 do
                local offer = plans[remaining].offer
                counts[offer] = (counts[offer] or 0) + 1
                remaining = remaining - offer.pack
            end
        end
    end
    local description
    if withText then
        local steps = {}
        for _, offer in ipairs(offers) do
            local packs = counts[offer]
            if packs and offer.where then
                steps[#steps + 1] = ("%d from vendor (%s, %d packs of %d at %s each)")
                    :format(packs * offer.pack, offer.where, packs, offer.pack, A.Money(offer.price))
            elseif packs then
                steps[#steps + 1] = packs .. " from the AH at " .. A.AuctionText(q)
            end
        end
        description = "buy " .. table.concat(steps, " and ")
        if units > needed then description = description .. (", %d left over"):format(units - needed) end
    end
    return spend, have * base + consumed, description
end

function A.ReadMerchant()
    if not (C_MerchantFrame and C_MerchantFrame.GetItemInfo and GetMerchantNumItems and GetMerchantItemID) then return end
    local name = UnitName("npc")
    local itemCount = GetMerchantNumItems()
    -- Merchant events can arrive before a seller or its inventory is available.
    if not name or name == "" or not itemCount or itemCount <= 0 then return end
    local zone, subZone = GetZoneText() or "", GetSubZoneText() or ""
    local place = subZone ~= "" and subZone or zone
    local where = name .. " – " .. place
    local guid = UnitGUID and UnitGUID("npc")
    local npc = guid and guid:match("^%a+%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
    local seller = (npc and "npc:" .. npc or name) .. "\031" .. zone .. "\031" .. place
    local observed = {}
    for i = 1, itemCount do
        local entry, id = C_MerchantFrame.GetItemInfo(i), GetMerchantItemID(i)
        if not id or not entry or entry.numAvailable == nil or entry.hasExtendedCost == nil then return end
        local packs = observed[id] or {}
        observed[id] = packs
        if entry.numAvailable == -1 and entry.hasExtendedCost == false and entry.isPurchasable ~= false then
            if entry.price == nil or entry.stackCount == nil then return end
            if entry.price > 0 and entry.stackCount > 0 then
                local previous = packs[entry.stackCount]
                if not previous or entry.price < previous then packs[entry.stackCount] = entry.price end
            end
        end
    end
    if GetMerchantNumItems() ~= itemCount then return end

    local vendors = A.charDB.merchants or {}
    A.charDB.merchants = vendors
    for id, merchant in pairs(vendors) do
        if not observed[id] then
            local offers = merchant.offers
            if offers then
                offers[seller] = nil
                if offers.legacy and offers.legacy.where == where then offers.legacy = nil end
                if not next(offers) then vendors[id] = nil end
            elseif merchant.where == where then
                vendors[id] = nil
            end
        end
    end
    for id, packs in pairs(observed) do
        local merchant = vendors[id]
        if merchant and not merchant.offers then
            local pack, price = legacyPack(merchant)
            local offers = {}
            if pack then offers.legacy = {where = merchant.where, packs = {[pack] = price}} end
            merchant = {offers = offers}
        end
        if merchant or next(packs) then
            merchant = merchant or {offers = {}}
            local offers = merchant.offers
            if offers.legacy and offers.legacy.where == where then offers.legacy = nil end
            offers[seller] = next(packs) and {where = where, packs = packs} or nil
            vendors[id] = next(offers) and merchant or nil
        end
    end
end
