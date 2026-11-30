local _, A = ...

local listings, inbox = {}, nil
local auctionOpen, mailboxOpen

local function accessible(value)
    return not canaccessvalue or canaccessvalue(value)
end

local function count(value, minimum)
    return accessible(value) and type(value) == "number" and value >= minimum
        and value < math.huge and value % 1 == 0
end

local function observeListings(id, auctions, units, scope)
    listings[id] = { auctions = auctions, units = units, scope = scope, time = GetServerTime() }
end

local function modernListings(key, commodity)
    local api = C_AuctionHouse
    if not api then return end
    if commodity then
        if not count(key, 1) or not api.GetCommoditySearchResultsQuantity then return end
        local units = api.GetCommoditySearchResultsQuantity(key)
        if count(units, 0) then
            local full = api.HasFullCommoditySearchResults and api.HasFullCommoditySearchResults(key)
            local complete = accessible(full) and full == true
            if complete or units > 0 then
                observeListings(key, nil, units, complete and "commodity search" or "loaded commodity results")
                return true, key
            end
        end
    elseif accessible(key) and type(key) == "table" and count(key.itemID, 1)
        and api.GetNumItemSearchResults and api.GetItemSearchResultsQuantity then
        local auctions, units = api.GetNumItemSearchResults(key), api.GetItemSearchResultsQuantity(key)
        if count(auctions, 0) and count(units, 0) and units >= auctions and (auctions > 0 or units == 0) then
            local full = api.HasFullItemSearchResults and api.HasFullItemSearchResults(key)
            local complete = accessible(full) and full == true
            if complete or auctions > 0 then
                observeListings(key.itemID, auctions, units, complete and "searched variant" or "loaded results for searched variant")
                return true, key.itemID
            end
        end
    end
end

local function legacyListings()
    if not GetNumAuctionItems or not GetAuctionItemInfo then return end
    local rows = GetNumAuctionItems("list")
    if not count(rows, 1) then return end
    local page = {}
    for index = 1, math.min(rows, 500) do
        local _, _, units, _, _, _, _, _, _, _, _, _, _, _, _, _, id = GetAuctionItemInfo("list", index)
        if count(id, 1) and count(units, 1) then
            local entry = page[id] or { auctions = 0, units = 0 }
            entry.auctions, entry.units = entry.auctions + 1, entry.units + units
            page[id] = entry
        end
    end
    for id, entry in pairs(page) do
        observeListings(id, entry.auctions, entry.units, "loaded AH page")
    end
    return next(page) ~= nil
end

local function saleInvoices()
    if not GetInboxNumItems or not GetInboxInvoiceInfo then return end
    local rows = GetInboxNumItems()
    if not count(rows, 0) then return end
    local sales = {}
    for index = 1, rows do
        local kind, name, _, _, _, _, _, _, _, _, units = GetInboxInvoiceInfo(index)
        if accessible(kind) and kind == "seller" and accessible(name) and type(name) == "string" and name ~= ""
            and accessible(units) and (units == nil or count(units, 1)) then
            local entry = sales[name] or { auctions = 0, units = 0 }
            entry.auctions, entry.units = entry.auctions + 1, entry.units + (units or 1)
            sales[name] = entry
        end
    end
    inbox = { sales = sales, time = GetServerTime() }
    return true
end

function A.ObserveCraftMarket(event, key)
    if event == "AUCTION_HOUSE_SHOW" then
        auctionOpen = true
    elseif event == "AUCTION_HOUSE_CLOSED" then
        auctionOpen = false
    elseif event == "MAIL_SHOW" then
        mailboxOpen = true
    elseif event == "MAIL_CLOSED" then
        mailboxOpen = false
    elseif event == "AUCTION_ITEM_LIST_UPDATE" and auctionOpen then
        return legacyListings()
    elseif (event == "ITEM_SEARCH_RESULTS_UPDATED" or event == "ITEM_SEARCH_RESULTS_ADDED") and auctionOpen then
        return modernListings(key, false)
    elseif (event == "COMMODITY_SEARCH_RESULTS_UPDATED" or event == "COMMODITY_SEARCH_RESULTS_ADDED") and auctionOpen then
        return modernListings(key, true)
    elseif event == "MAIL_INBOX_UPDATE" and mailboxOpen then
        return saleInvoices()
    end
end

local function ageText(observedAt, now)
    local minutes = math.max(0, math.floor((now - observedAt) / 60))
    if minutes == 0 then return "just now" end
    if minutes < 60 then return ("%d min ago"):format(minutes) end
    return ("%d h ago"):format(math.floor(minutes / 60))
end

function A.CraftMarketURL(itemID)
    if A.auctionMarketKey and count(itemID, 1) then
        return ("https://auctionhouse.tk.gg/m/%s/%d"):format(A.auctionMarketKey, itemID)
    end
end

local marketGroups = {"PvP", "Normal", "Hardcore", "group 4", "group 5"}

local function importedMarketText(itemID, now)
    local key, asOf = A.auctionMarketKey, A.auctionMarketAsOf
    if not key or not asOf then
        return "Market-wide demand: sync an auction house snapshot to see estimated sales."
    end
    local market = key
    local group, faction = marketGroups[A.auctionMarketGroup], A.auctionMarketFaction
    if group and faction and faction ~= "" then
        market = ("%s %s %s"):format(key:sub(1, 2):upper(), group, faction)
    end
    local age = ageText(asOf, now)
    if now - asOf >= 6 * 3600 then age = "stale, " .. age end
    local label = ("Auction House / Blizzard · %s (%s)"):format(market, age)
    local item = A.auctionMarketItems and A.auctionMarketItems[itemID]
    if not item then
        return label .. "\nNo item record in this snapshot."
    end
    local supply = {}
    if item.auctions ~= nil then supply[#supply + 1] = ("%d active listings"):format(item.auctions) end
    if item.units ~= nil then supply[#supply + 1] = ("%d units listed"):format(item.units) end
    local demand = {}
    if item.added ~= nil then demand[#demand + 1] = ("%d units newly listed"):format(item.added) end
    if item.sales ~= nil then
        local sales = ("%d units estimated sold"):format(item.sales)
        if item.confirmed and item.confirmed > 0 then
            sales = sales .. (" (%d supported by partial fills or cheaper listings clearing)"):format(item.confirmed)
        end
        demand[#demand + 1] = sales
    elseif #demand > 0 then
        demand[#demand + 1] = "sales volume unavailable"
    end
    local text = {label}
    if #supply > 0 then text[#text + 1] = table.concat(supply, ", ") .. "." end
    if #demand > 0 then
        text[#text + 1] = ("Last 24 h (%d h compared): %s. Sales are inferred from auction snapshots.")
            :format(item.coverage, table.concat(demand, ", "))
    else
        text[#text + 1] = "Sales volume unavailable for the last 24 h."
    end
    return table.concat(text, "\n")
end

function A.CraftMarketText(itemID, itemName, tradeable, channel)
    if tradeable == nil then return "AH market: waiting for item data." end
    if not tradeable then return "AH market: item cannot be listed." end
    local now = GetServerTime()
    local snapshot = listings[itemID]
    local supply
    if snapshot then
        local amount = ("%d units"):format(snapshot.units)
        if snapshot.auctions then
            amount = ("%d listings, %s"):format(snapshot.auctions, amount)
        end
        supply = ("AH supply: %s (%s, %s)."):format(amount, snapshot.scope, ageText(snapshot.time, now))
    else
        supply = "AH supply: no observation yet. Open this item's results at the auction house."
    end
    local ownSales
    if inbox then
        local sale = inbox.sales[itemName]
        if sale then
            ownSales = ("Your sales: %d sale invoices, %d units in the loaded inbox (%s, matched by item name).")
                :format(sale.auctions, sale.units, ageText(inbox.time, now))
        else
            ownSales = ("Your sales: no matching sale invoices in the loaded inbox (%s)."):format(ageText(inbox.time, now))
        end
    else
        ownSales = "Your sales: open the mailbox to check the loaded inbox for sale invoices."
    end
    local market = { importedMarketText(itemID, now), supply, ownSales }
    if channel == "AH" then
        market[#market + 1] = ("Estimated profit assumes %d%% of your listed units sell."):format(A.charDB.sellThrough)
    end
    return table.concat(market, "\n")
end
