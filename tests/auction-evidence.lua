local A = {charDB = {sellThrough = 70}}
local timestamp = 1795940514
GetServerTime = function() return timestamp end
assert(loadfile("src/AuctionEvidence.lua"))("GoldTrail", A)

local function details(id, name, tradeable, channel)
    return A.CraftMarketText(id, name or "Linen Cloth", tradeable ~= false and true or false, channel or "AH")
end

local function contains(value, fragment)
    assert(value:find(fragment, 1, true), ("%s not found in:\n%s"):format(fragment, value))
end

contains(details(2589), "no observation yet")
contains(details(2589), "70%")
contains(details(2589, nil, false), "cannot be listed")
contains(A.CraftMarketText(2589), "waiting for item data")
assert(not A.CraftMarketURL(2589))

local listings = {{2589, 20}, {100, 2}, {2589, 8}}
GetNumAuctionItems = function() return #listings, 80 end
GetAuctionItemInfo = function(_, index)
    local id, units = table.unpack(listings[index])
    return "Item", nil, units, nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, id
end
assert(not A.ObserveCraftMarket("AUCTION_ITEM_LIST_UPDATE"))
A.ObserveCraftMarket("AUCTION_HOUSE_SHOW")
assert(A.ObserveCraftMarket("AUCTION_ITEM_LIST_UPDATE"))
contains(details(2589), "2 listings, 28 units (loaded AH page")
contains(details(100), "1 listings, 2 units")
assert(A.ObserveCraftMarket("AUCTION_ITEM_LIST_UPDATE"))
contains(details(2589), "2 listings, 28 units")
listings = {}
assert(not A.ObserveCraftMarket("AUCTION_ITEM_LIST_UPDATE"))
contains(details(2589), "2 listings, 28 units")

local fullItem, fullCommodity, auctionCount, unitCount = false, true, 0, 0
C_AuctionHouse = {
    HasFullItemSearchResults = function() return fullItem end,
    HasFullCommoditySearchResults = function() return fullCommodity end,
    GetNumItemSearchResults = function() return auctionCount end,
    GetItemSearchResultsQuantity = function() return unitCount end,
    GetCommoditySearchResultsQuantity = function() return 150 end,
}
local itemKey = {itemID = 88}
assert(not A.ObserveCraftMarket("ITEM_SEARCH_RESULTS_UPDATED", itemKey))
contains(details(88), "no observation yet")
fullItem = true
assert(A.ObserveCraftMarket("ITEM_SEARCH_RESULTS_UPDATED", itemKey))
contains(details(88), "0 listings, 0 units (searched variant")
assert(A.ObserveCraftMarket("COMMODITY_SEARCH_RESULTS_ADDED", 2589))
contains(details(2589), "150 units (commodity search")
A.ObserveCraftMarket("AUCTION_HOUSE_CLOSED")
assert(not A.ObserveCraftMarket("ITEM_SEARCH_RESULTS_UPDATED", itemKey))

local invoices = {{"seller", "Linen Cloth", 8}, {"buyer", "Linen Cloth", 30},
    {"seller_temp_invoice", "Linen Cloth", 40}, {"seller", "Linen Cloth"}, {"seller", "Other Cloth", 2}}
GetInboxNumItems = function() return #invoices, #invoices + 4 end
GetInboxInvoiceInfo = function(index)
    local kind, name, units = table.unpack(invoices[index])
    return kind, name, nil, nil, nil, nil, nil, nil, nil, nil, units
end
assert(not A.ObserveCraftMarket("MAIL_INBOX_UPDATE"))
A.ObserveCraftMarket("MAIL_SHOW")
assert(A.ObserveCraftMarket("MAIL_INBOX_UPDATE"))
assert(A.ObserveCraftMarket("MAIL_INBOX_UPDATE"))
contains(details(2589), "2 sale invoices, 9 units in the loaded inbox")
invoices = {{"seller", "Other Cloth", 2}}
assert(A.ObserveCraftMarket("MAIL_INBOX_UPDATE"))
contains(details(2589), "no matching sale invoices")
contains(details(100, "Other Cloth"), "1 sale invoices, 2 units")

A.auctionMarketKey, A.auctionMarketFaction, A.auctionMarketGroup = "eu-2-111", "alliance", 2
A.auctionMarketAsOf = timestamp - 7 * 3600
A.auctionMarketItems = {
    [2589] = {auctions = 397, units = 25218, coverage = 22, sales = 95186, added = 148020, confirmed = 82141},
    [100] = {auctions = 4, units = 4, coverage = 0},
    [88] = {auctions = 0, units = 0, coverage = 20, sales = 0, added = 0},
}
assert(A.CraftMarketURL(2589) == "https://auctionhouse.tk.gg/m/eu-2-111/2589")
contains(details(2589), "EU Normal alliance (stale, 7 h ago)")
contains(details(2589), "397 active listings, 25218 units listed")
contains(details(2589), "Last 24 h (22 h compared): 148020 units newly listed, 95186 units estimated sold")
contains(details(2589), "82141 supported by partial fills")
contains(details(100), "Sales volume unavailable")
contains(details(88), "0 units estimated sold")
contains(details(213), "No item record in this snapshot")
print("Auction supply, imported market statistics and personal sale invoices passed")
