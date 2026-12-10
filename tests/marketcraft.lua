-- Run from the repository root with Lua 5.1 or later.
unpack = unpack or table.unpack
local addon = {L = {PARTIAL_SCAN = "%s/%s"}, craftComparisonRecipes = {}}
local now = 22000 * 86400
local timers = {}
local bag, vendor, cache = {}, {}, {}
GetServerTime = function() return now end
GetRealmName = function() return "Test" end
UnitFactionGroup = function() return "Alliance" end
UnitGUID = function() return "Character" end
Enum = {CraftingReagentType = {Basic = 1}}
C_Item = {GetItemInfo = function() end, GetItemCount = function(id) return bag[id] or 0 end}
C_Timer = {After = function(_, callback) timers[#timers + 1] = callback end}
Auctionator = {
    Constants = {IsForever = true, AfterAHCut = 0.95},
    API = {v1 = {
        GetVendorPriceByItemID = function(_, id) return vendor[id] end,
        GetAuctionPriceByItemID = function(_, id) return cache[id] end,
    }},
}

local function loadModule(name)
    assert(loadfile("Marketcraft/" .. name .. ".lua"))("Marketcraft", addon)
end

local function equal(actual, expected, message)
    assert(actual == expected, ("%s: expected %s, got %s"):format(message, tostring(expected), tostring(actual)))
end

local function flush()
    while #timers > 0 do table.remove(timers, 1)() end
end

loadModule("Data")
loadModule("Preferences")
loadModule("Prices")
loadModule("AuctionatorHistory")
local sales, purchases = {}, {}
MarketcraftDB = {
    auctionator = {
        markets = {broken = {items = true, at = now}, ["0:Test:Alliance"] = {items = {[42] = false}}},
        auctionatorArchives = {broken = false},
        characters = {Character = {sales = sales, auctionPurchases = purchases, favorites = false}},
    },
}
addon.Init()
addon.LoadPreferences()
equal(addon.db.markets.broken.at, nil, "invalid market status is cleared")
equal(type(addon.char.favorites), "table", "missing or invalid favorites are repaired")
equal(addon.char.sales, sales, "existing sale ledger is preserved")
equal(addon.char.auctionPurchases, purchases, "existing purchase ledger is preserved")
addon.PrunePriceHistory()
equal(addon.Market().items[42], nil, "invalid market row does not block the rest of the market")
equal(addon.db.auctionatorArchives.broken, nil, "invalid archive does not block pruning")

local commits = {}
addon.Refresh = function() commits[#commits + 1] = addon.Market().at end
addon.DiscoverFavorites = function() end
addon.ChatMessage = function() end

local function listing(id, price, quantity)
    return {replicateInfo = {[3] = quantity, [10] = price and price * quantity, [17] = id}}
end

local first, second = {listing(1, 10, 2), listing(2, 20, 1)}, {listing(1, 30, 2)}
for id = 100, 800 do first[#first + 1] = listing(id, 50, 1) end
for id = 100, 350 do second[#second + 1] = listing(id, 60, 1) end
addon.ImportScan(first, "Alliance")
table.remove(timers, 1)()
now = now + 1
addon.ImportScan(second, "Alliance")
flush()
equal(#commits, 2, "both imports committed")
equal(commits[1] + 1, commits[2], "multi-batch import order")
local point = addon.History(1, 30)[1]
equal(point.sum, 80, "both imports contribute to the aggregate")
equal(point.weight, 4, "both import quantities are retained")
equal(point.open, 10, "older import defines opening price")
equal(point.close, 30, "newer import defines closing price")
equal(addon.History(2, 30)[1].low, 20, "older-only item remains in history")

addon.ImportScan({listing(3, 40, 1)}, "Horde")
addon.ImportScan({listing(4, 50, 1)}, "Horde")
flush()
addon.lastHouse = "Horde"
equal(addon.ScanItemCount(addon.Market()), 1, "same-second scan counts only its own items")
equal(addon.ScanQuote(3), nil, "same-second scan does not expose a stale quote")
equal(addon.History(3, 30)[1].low, 40, "same-second history is retained")
equal(addon.ScanQuote(4), 50, "second scan in the same second is accepted")
addon.lastHouse = "Alliance"

local market = addon.Market()
market.acceptedScanCounts = nil
now = now + 1
addon.ImportScan({listing(10, 10, 2), listing(10, 30, 20), listing(11, nil, 100)}, "Alliance")
flush()
vendor[10] = 20
local cost, estimated = addon.MaterialQuote(10, 10)
equal(cost, 180, "buy two cheap units and get eight at the vendor")
equal(estimated, nil, "detailed scan and vendor cost is observed")
equal(addon.MaterialQuote(11, 1), nil, "bid-only inventory has no purchase price")
vendor[10] = nil
equal(addon.MaterialQuote(10, 10), 260, "multiple AH price tiers")

local levels = {}
for price = 1, 25 do levels[#levels + 1] = listing(12, price, 1) end
market.acceptedScanCounts = nil
now = now + 1
addon.ImportScan(levels, "Alliance")
flush()
equal(addon.MaterialQuote(12, 24), 300, "all stored tiers remain usable")
local missing, _, capped = addon.MaterialQuote(12, 25)
equal(missing, nil, "unknown 25th tier is not priced")
equal(capped, true, "tier cap is reported")
vendor[12] = 100
local cappedCost, cappedEstimate, cappedWithVendor = addon.MaterialQuote(12, 25)
equal(cappedCost, 400, "vendor covers the unit beyond the stored tiers")
equal(cappedEstimate, true, "vendor fallback can miss a cheaper omitted tier")
equal(cappedWithVendor, true, "vendor fallback retains the tier limitation")
vendor[12] = nil
local _, _, shortage = addon.MaterialQuote(12, 26)
assert(not shortage, "quantity beyond all observed listings is not a tier-cap failure")
addon.RecordSearchQuote(12, 1, 25, market.items[12][5] .. "25,1;")
addon.RecordSearchQuote(12, 1, 25)
equal(addon.MaterialQuote(12, 25), 325, "detailed search resolves the scan cap")
equal(addon.ScanPurchaseCost(12, 25), 325, "scan comparison can recover missing tiers from a detailed search")

local browse = {{itemKey = {itemID = 10}, minPrice = 10, totalQuantity = 2},
    {itemKey = {itemID = 10}, minPrice = 30, totalQuantity = 10}}
market.acceptedScanCounts = nil
now = now + 1
addon.ImportScan(browse, "Alliance", true)
addon.RecordSearchQuote(13, 110, 1, "110,1;")
flush()
equal(addon.LatestPrice(13), 110, "a search after the scan receipt survives in the same server second")
vendor[10] = 20
local browseCost, browseEstimate = addon.MaterialQuote(10, 10)
equal(browseCost, 180, "browse cost uses group quantities and vendor balance")
equal(browseEstimate, true, "browse quote is marked as estimated")

local reagent = {itemID = 10}
local unpriced = {itemID = 99}
local slots = {{reagentType = 1, quantityRequired = 2, reagents = {reagent}},
    {reagentType = 1, quantityRequired = 2, reagents = {reagent}}}
local transaction = {
    GetAllocations = function() end,
    CreateCraftingReagentInfoTbl = function() return {} end,
    GetAllocationItemGUID = function() end,
}
C_TradeSkillUI = {GetRecipeSchematic = function() return {quantityMin = 1, reagentSlotSchematics = slots} end}
local form = {GetTransaction = function() return transaction end}
cache[80] = 300
local recipe = {output = 80, yield = 1}
local outputBindType
C_Item.GetItemInfo = function(id)
    if id == 80 then
        return nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, outputBindType
    end
end
equal(addon.RecipeQuote(recipe, 1000), nil, "unknown binding excludes recipe from list")
outputBindType = 1
equal(addon.RecipeQuote(recipe, 1000), nil, "bound output excludes recipe from list")
local boundQuote = addon.RecipeQuote(recipe, 1000, form)
equal(boundQuote.materialOnly, true, "bound output shows only material costs")
equal(boundQuote.cost, 60, "bound output keeps the profession material costs")
equal(boundQuote.price, nil, "bound output has no sale price")
equal(boundQuote.net, nil, "bound output has no auction profit")
equal(boundQuote.deposit, nil, "bound output has no auction deposit")
outputBindType = 2
equal(addon.RecipeQuote(recipe, 1000).output, 80, "bind-on-equip output appears in the list")
local quote = addon.RecipeQuote(recipe, 1000, form)
equal(quote.cost, 60, "two slots cannot buy the same cheap units twice")
equal(quote.estimated, true, "browse estimate reaches the profession quote")
equal(quote.net, 225, "uses the configured default auction cut")
slots[2].reagents = {unpriced}
quote = addon.RecipeQuote(recipe, 1000, form)
equal(quote.cost, nil, "unpriced required reagent")
equal(quote.net, nil, "missing reagent price suppresses the profit")
addon.preferences.useBagMaterials = true
bag[99] = 2
equal(addon.RecipeQuote(recipe, 1000, form).cost, 20, "owned unpriced reagents require no purchase")

local visible = addon.VisibleHistory(10, 7)
local reused = addon.VisibleHistory(10, 7, false, addon.History(10, 30))
equal(#reused, #visible, "window retains the same points with shared decoding")
equal(reused[#reused].sum, visible[#visible].sum, "shared decoding preserves graph data")
local yesterday = math.floor(now / 86400) - 1
addon.db.auctionatorArchives["0:Test:Alliance"] = {[10] = ("%d,8,12,10;"):format(yesterday)}
addon.preferences.showArchive = false
addon.preferences.useArchiveForRecommendations = true
local decoded = addon.History(10, 30)
equal(#addon.VisibleHistory(10, 7, false, decoded), #visible, "graph respects disabled archive display")
equal(#addon.VisibleHistory(10, 7, true, decoded), #visible + 1, "analysis can include archives independently")

market.acceptedScanCounts = {10, 10, 10}
now = now + 1
addon.ImportScan({listing(90, 10, 1)}, "Alliance", false)
local complete = {}
for id = 91, 97 do complete[#complete + 1] = listing(id, 20, 1) end
addon.ImportScan(complete, "Alliance", false)
flush()
equal(#addon.History(90, 30), 0, "a rejected scan does not publish history")
equal(addon.ScanItemCount(market), 7, "queue continues after a rejected scan")

local mailCallback
StaticPopupDialogs = {}
CreateFrame = function()
    return {RegisterEvent = function() end, SetScript = function(_, _, callback) mailCallback = callback end}
end
local mail = {}
GetInboxNumItems = function() return #mail end
GetInboxInvoiceInfo = function(i)
    return "buyer", "Ore", mail[i].buyer, 100, 100, 0, 0, nil, nil, nil, 2
end
GetInboxHeaderInfo = function(i) return nil, nil, nil, nil, 0, nil, mail[i].days end
loadModule("Sales")
for i = 1, 500 do purchases[i] = {key = "old", expiry = 1, paid = 100} end
mail = {{buyer = "", days = 1}, {buyer = "", days = 1}}
mailCallback()
equal(#purchases, 502, "identical receipts remain separate purchases")
mail[2].buyer = "Seller"
mailCallback()
equal(#purchases, 502, "named receipt upgrades an existing anonymous receipt")
assert(purchases[501].key:find("Seller", 1, true) or purchases[502].key:find("Seller", 1, true))
mailCallback()
equal(#purchases, 502, "repeated mailbox events remain idempotent")

print("Marketcraft regressions passed.")
