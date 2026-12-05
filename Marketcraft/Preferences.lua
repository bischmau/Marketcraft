local _, addon = ...
local defaults = {
    language = "auto", startTab = "last", dateFormat = "auto", timeFormat = "24h",
    showArchive = true, useArchiveForRecommendations = true,
    comparisonPeriod = "standard",
    minimumMargin = 0, favoriteBuyOnly = false,
    lowProfit = 1, highProfit = 5, cutPercent = -1, includeCut = true, depositDuration = 0,
    secondary = false, gathering = false, recipeTooltips = true, professionQuote = true,
    favoriteBuy = -20, favoriteWait = 5, favoriteTooltips = true,
    historyBuy = -20, historyWait = 5, historyTooltips = true,
    showHistoryBuyRecommendation = true, showHistorySaleRecommendation = false,
    priceAlertScreen = true, priceAlertChat = true, priceAlertSound = "raid",
    priceAlertScreenText = "", priceAlertChatText = "",
    itemHistoryHint = true, firstScan = false, priceTimes = false, dailyAverage = false,
    showRecipeUses = true, showSpellUses = true, showWritUses = true,
    showCrateUses = true, showDarkmoonUses = true,
    wickRatio = 250, historyVendorRange = 10,
    candleMinimum = {0.99, 0.62, 0.36}, candleUp = {0.34, 0.78, 0.70},
    candleDown = {0.92, 0.52, 0.40}, archivePoint = {0.50, 0.65, 0.84},
    wickMinimum = {0.87, 0.67, 0.47}, wickDetailed = {0.79, 0.85, 0.90},
    wickClipped = {0.94, 0.79, 0.52},
    averagePoint = {0.54, 0.63, 0.70}, quantityLine = {0.54, 0.63, 0.70},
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
    addon.preferences = setmetatable(MarketcraftDB.preferences, meta)
end

function addon.DefaultProfitThreshold(level)
    return level >= 40 and defaults.highProfit or defaults.lowProfit
end

function addon.RecommendationBounds(context)
    local saved = addon.preferences
    if context == "favorites" then return saved.favoriteBuy, saved.favoriteWait end
    return saved.historyBuy, saved.historyWait
end

function addon.RecommendationRule(context)
    local buy, wait = addon.RecommendationBounds(context)
    local L = addon.L
    return L.HISTORY_RECOMMENDATION_RULE:format(L.BUY, buy, L.WAIT, wait, L.NORMAL_PRICE)
end
