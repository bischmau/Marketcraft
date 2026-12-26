local _, addon = ...
addon.raidWarningDuration = {minimum = 4, maximum = 15, default = 6}
local warning = addon.raidWarningDuration
local lootDefaults = {
    valuableLoot = true, valuableLootRaid = false, lootAlertSound = true, lootHideInInstances = true,
    lootMinChance = 10, lootMinPrice = 1, lootRepeatDelay = 900, lootRaidDuration = warning.default,
    lootMaxPriceAge = 0, lootRankingOpenWorld = true, lootIgnoredMobs = "",
}
local lootMeta = {__index = lootDefaults}
local defaults = {
    language = "auto", startTab = "last", openMarketcraftOnAH = false, showSalesTab = true, dateFormat = "auto", timeFormat = "24h",
    showArchive = true, useArchiveForRecommendations = true,
    comparisonPeriod = "standard",
    favoriteBuyOnly = false, useBagMaterials = false,
    lowProfit = 1, highProfit = 5, cutPercent = -1, includeCut = true, depositDuration = 0,
    secondary = false, gathering = false, recipeTooltips = true, professionQuote = true,
    favoriteBuy = -20, favoriteWait = 5, favoriteTooltips = true, historyTooltips = true,
    showHistoryBuyRecommendation = false, showHistorySaleRecommendation = false,
    priceAlertScreen = true, priceAlertChat = true, priceAlertWarningSound = true,
    priceAlertScreenDuration = warning.default, priceAlertScreenText = "", priceAlertChatText = "",
    priceAlertResetOnTrigger = true,
    itemPriceAlertHint = true,
    crateTooltips = true, writTooltips = true,
    showCraftComparison = true, showAuctionHouseComparison = true, showItemUses = true, itemCraftingCosts = true,
    itemHistoryHint = true, itemAuctionQuantities = false, firstScan = false, priceTimes = false, dailyAverage = false,
    showRecipeUses = true, showSpellUses = true, showWritUses = true,
    showCrateUses = true, showDarkmoonUses = true,
    wickRatio = 250, historyVendorRange = 10,
    candleMinimum = {0.99, 0.62, 0.36}, candleUp = {0.34, 0.78, 0.70},
    candleDown = {0.92, 0.52, 0.40}, archivePoint = {0.50, 0.65, 0.84},
    wickMinimum = {0.87, 0.67, 0.47}, wickDetailed = {0.79, 0.85, 0.90},
    wickClipped = {0.94, 0.79, 0.52},
    averagePoint = {0.54, 0.63, 0.70}, quantityLine = {0.54, 0.63, 0.70},
    estimatedSMALine = {76 / 255, 90 / 255, 99 / 255}, estimatedQuantityLine = {76 / 255, 90 / 255, 99 / 255},
    smaPeriod = 7, medianLineWidth = 1, vendorLineWidth = 1, quantityLineWidth = 1,
    pricePointSize = 4, quantityPointSize = 4,
    vendorLine = {0.48, 0.74, 0.69},
    quantityPoint = {0.58, 0.65, 0.71}, archiveQuantity = {0.50, 0.65, 0.84},
}

local meta = {__index = defaults}
addon.preferences = setmetatable({}, meta)

function addon.LoadPreferences()
    MarketcraftDB = MarketcraftDB or {}
    MarketcraftDB.preferences = type(MarketcraftDB.preferences) == "table" and MarketcraftDB.preferences or {}
    MarketcraftDB.preferences.vendorRange = nil
    local duration = tonumber(MarketcraftDB.preferences.priceAlertScreenDuration)
    MarketcraftDB.preferences.priceAlertScreenDuration = duration and math.max(warning.minimum, math.min(warning.maximum, duration)) or nil
    local saved = MarketcraftDB.preferences
    saved.favoriteBuy = saved.favoriteBuy or saved.historyBuy
    saved.favoriteWait = saved.favoriteWait or saved.historyWait
    saved.historyBuy, saved.historyWait = nil, nil
    addon.preferences = setmetatable(MarketcraftDB.preferences, meta)
    if type(addon.char.lootAlerts) ~= "table" then
        local previous = GatherWatchDB
        local alerts = {}
        if type(previous) == "table" then
            for key, default in pairs(lootDefaults) do
                local value = previous[key == "lootRaidDuration" and "raidWarningDuration" or key]
                if type(value) == type(default) then alerts[key] = value end
            end
        end
        addon.char.lootAlerts = alerts
    end
    addon.lootPreferences = setmetatable(addon.char.lootAlerts, lootMeta)
end

function addon.DefaultProfitThreshold(level)
    return level >= 40 and defaults.highProfit or defaults.lowProfit
end

function addon.RecommendationBounds()
    local saved = addon.preferences
    return saved.favoriteBuy, saved.favoriteWait
end

function addon.RecommendationRule()
    local buy, wait = addon.RecommendationBounds()
    local L = addon.L
    return L.HISTORY_RECOMMENDATION_RULE:format(L.BUY, buy, L.WAIT, wait, L.NORMAL_PRICE)
end
