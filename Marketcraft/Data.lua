local _, addon = ...
local L = addon.L
addon.chatGold = "|cffe8bd72"
addon.chatAlertColor = "|cffffff00"

function addon.ChatMessage(message, heading)
    if heading then
        message = addon.chatGold .. heading .. "|r" .. (message and " " .. message or "")
    end
    DEFAULT_CHAT_FRAME:AddMessage(message, 1, 1, 1)
end
addon.priceAlertBellTexture = "Interface\\Icons\\INV_Misc_Bell_01"
local now = GetServerTime

function addon.Positive(value)
    if issecretvalue and issecretvalue(value) then return end
    if type(value) == "number" and value > 0 and value < math.huge then return value end
end

function addon.DisplayCopper(value)
    if value < 10000 then return math.floor(value + 0.5) end
    return math.floor((value + 50) / 100) * 100
end

function addon.Money(value)
    if value == nil then return "—" end
    local amount = addon.DisplayCopper(math.abs(value))
    local sign = value < 0 and amount > 0 and "-" or ""
    local gold = math.floor(amount / 10000)
    local silver = math.floor(amount / 100) % 100
    local silverIcon = "|TInterface\\MoneyFrame\\UI-SilverIcon:12:12:1:0|t"
    local goldIcon = "|TInterface\\MoneyFrame\\UI-GoldIcon:12:12:1:0|t"
    local copperIcon = "|TInterface\\MoneyFrame\\UI-CopperIcon:12:12:1:0|t"
    if gold > 0 then
        local text = ("%s%d%s"):format(sign, gold, goldIcon)
        return silver > 0 and text .. (" %d%s"):format(silver, silverIcon) or text
    end
    local copper = amount - silver * 100
    if silver > 0 then
        local text = ("%s%d%s"):format(sign, silver, silverIcon)
        return copper > 0 and text .. (" %d%s"):format(copper, copperIcon) or text
    end
    if copper == 0 then return "" end
    return ("%s%d%s"):format(sign, copper, copperIcon)
end

function addon.QuoteMoney(value, estimated)
    local money = addon.Money(value)
    return value and estimated and addon.L.TRADE_STOCK_ESTIMATE:format(money) or money
end

addon.WholeMoney = addon.Money

function addon.TooltipValue(tooltip, caption, value)
    tooltip:AddDoubleLine(caption, value, 1, 1, 1, 1, 1, 1)
end

local hintFonts = setmetatable({}, {__mode = "k"})

local function restoreHintFonts(tooltip)
    local fonts = hintFonts[tooltip]
    for line, font in pairs(fonts) do
        line:SetFont(font.path, font.size, font.flags)
        fonts[line] = nil
    end
end

function addon.TooltipHint(tooltip, hint, font)
    tooltip:AddLine(hint, 0.75, 0.75, 0.75, true)
    local name = tooltip.GetName and tooltip:GetName()
    local index = tooltip.NumLines and tooltip:NumLines()
    local line = name and index and _G[name .. "TextLeft" .. index]
    if not line or not line.GetFont or not line.SetFont or not tooltip.HookScript then return end
    local fonts = hintFonts[tooltip]
    if fonts and fonts[line] then return end
    local path, size, flags = line:GetFont()
    if not path or not size or size <= 8 then return end
    if not fonts then
        fonts = {}
        hintFonts[tooltip] = fonts
        tooltip:HookScript("OnTooltipCleared", restoreHintFonts)
        tooltip:HookScript("OnHide", restoreHintFonts)
    end
    fonts[line] = {path = path, size = size, flags = flags}
    if font then path, size, flags = font:GetFont() end
    if path and size and size > 8 then line:SetFont(path, size - 1, flags) end
end

function addon.TooltipHints(tooltip, ...)
    local started
    for i = 1, select("#", ...) do
        local hint = select(i, ...)
        if hint then
            if not started then
                tooltip:AddLine(" ")
                started = true
            end
            addon.TooltipHint(tooltip, hint)
        end
    end
end

function addon.FormatQuantity(value)
    if value == nil then return "—" end
    if value < 10000 then return tostring(value) end
    return ("%dk"):format(math.floor(value / 1000 + 0.5))
end

function addon.QualityColor(id)
    local quality = select(3, C_Item.GetItemInfo(id))
    local color = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
    if color then return color.r, color.g, color.b end
    return 1, 1, 1
end

function addon.ItemIcon(id)
    return (C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)) or 134400
end

function addon.Name(id)
    return C_Item.GetItemNameByID(id) or (L.ITEM_FALLBACK .. id)
end

function addon.ShortItemName(id, name)
    name = name or addon.Name(id)
    local suffix = addon.tradeWrits[id] and name:match("^[^:]+:%s*(.+)$")
    return suffix and (L.WRIT_PREFIX .. suffix) or name
end

function addon.Init()
    if type(MarketcraftDB) ~= "table" then MarketcraftDB = {} end
    -- Keep this store independent from the old standalone scanner's data.
    if type(MarketcraftDB.auctionator) ~= "table" then MarketcraftDB.auctionator = {} end
    local db = MarketcraftDB.auctionator
    if type(db.markets) ~= "table" then db.markets = {} end
    if type(db.characters) ~= "table" then db.characters = {} end
    if type(db.auctionatorArchives) ~= "table" then db.auctionatorArchives = nil end
    for marketKey, market in pairs(db.markets) do
        if type(market) ~= "table" then
            db.markets[marketKey] = nil
        else
            if type(market.items) ~= "table" then
                market.items, market.at, market.scanSequence = {}, nil, nil
            end
            if not addon.Positive(market.at) then market.at, market.scanSequence = nil, nil end
            if not addon.Positive(market.scanSequence) then market.scanSequence = nil end
        end
    end
    local region = GetCurrentRegion and GetCurrentRegion() or 0
    addon.regionRealm = region .. ":" .. GetRealmName()
    addon.playerHouse = UnitFactionGroup("player") or "Neutral"
    local key = UnitGUID("player") or (addon.regionRealm .. ":" .. UnitName("player"))
    if type(db.characters[key]) ~= "table" then db.characters[key] = {} end
    addon.char, addon.db = db.characters[key], db
    for _, field in ipairs({"professions", "favorites", "merchantTracking", "merchantTransactions"}) do
        if type(addon.char[field]) ~= "table" then addon.char[field] = {} end
    end
    for _, field in ipairs({"sales", "auctionPurchases", "merchantTotals", "merchantDailyTotals",
        "merchantPurchases", "merchantSales"}) do
        if type(addon.char[field]) ~= "table" then addon.char[field] = nil end
    end
    addon.char.alertRealm = addon.regionRealm
    addon.char.alertFaction = addon.playerHouse
    addon.lastHouse = addon.playerHouse
end

function addon.IsFactionAuctionHouse(house)
    return house == "Alliance" or house == "Horde"
end

function addon.CanScanAuctionHouse(house)
    return addon.IsFactionAuctionHouse(house) or house == "Neutral"
end

local unavailableMarket = {items = {}}

function addon.Market(house)
    house = house or addon.lastHouse
    if not addon.IsFactionAuctionHouse(house) then return unavailableMarket end
    local key = addon.regionRealm .. ":" .. house
    local markets = addon.db.markets
    if not markets[key] then markets[key] = { items = {} } end
    return markets[key]
end

function addon.AuctionatorUsesSharedMarketCache()
    return Auctionator and Auctionator.Constants and Auctionator.Constants.IsForever
end

local function readRecipe(trade, id)
    local info = trade.GetRecipeInfo(id)
    if not info or not info.learned or info.isRecraft or info.isSalvageRecipe then return end
    local schematic = trade.GetRecipeSchematic(id, false)
    local output = schematic and addon.Positive(schematic.outputItemID)
    if not output then return end
    local result = { name = info.name or addon.Name(output), output = output,
        icon = addon.Positive(info.icon) or addon.Positive(info.iconFileID),
        yield = addon.Positive(schematic.quantityMin) or 1, ingredients = {}, complex = false }
    for _, slot in ipairs(schematic.reagentSlotSchematics or {}) do
        if slot.reagentType == Enum.CraftingReagentType.Basic or slot.required then
            local choices = slot.reagents or {}
            local item = #choices == 1 and addon.Positive(choices[1].itemID)
            local quantity = addon.Positive(slot.quantityRequired)
            if item and quantity then
                result.ingredients[item] = (result.ingredients[item] or 0) + quantity
            else
                result.complex = true
            end
        end
    end
    return result
end

function addon.ReadProfessionRecipe(id)
    local trade = C_TradeSkillUI
    if trade and trade.GetRecipeInfo and trade.GetRecipeSchematic then
        return readRecipe(trade, id)
    end
end

local craftingProfessions = {
    [164] = true, [165] = true, [171] = true, [197] = true,
    [202] = true, [333] = true, [755] = true, [773] = true,
}

local function includeProfession(id)
    return craftingProfessions[id] or addon.preferences.secondary and (id == 129 or id == 185)
        or addon.preferences.gathering and (id == 182 or id == 186 or id == 393 or id == 356)
end

function addon.LearnedCraftingProfessions()
    local learned = {}
    if GetProfessions and GetProfessionInfo then
        for _, slot in pairs({GetProfessions()}) do
            local name, _, skill, _, _, _, id = GetProfessionInfo(slot)
            if name and includeProfession(id) and skill and skill > 0 then learned[id] = name end
        end
    else
        for id, profession in pairs(addon.char.professions) do
            if includeProfession(id) then learned[id] = profession.name end
        end
    end
    return learned
end

function addon.CaptureProfession()
    if not addon.char or not ProfessionsFrame or not ProfessionsFrame:IsVisible() then return end
    local trade = C_TradeSkillUI
    if not trade or not trade.GetBaseProfessionInfo then return end
    for _, method in ipairs({"IsDataSourceChanging", "IsTradeSkillLinked", "IsTradeSkillGuild", "IsNPCCrafting"}) do
        if trade[method] and trade[method]() then return end
    end
    local profession = trade.GetBaseProfessionInfo()
    local id = profession and addon.Positive(profession.professionID)
    local getIDs = trade.GetAllRecipeIDs or trade.GetFilteredRecipeIDs
    if not id or not includeProfession(id) or not getIDs then return end
    local recipes = {}
    local stored = addon.char.professions[id]
    if stored and not trade.GetAllRecipeIDs then
        for key, value in pairs(stored.recipes) do recipes[key] = value end
    end
    for _, recipeID in ipairs(getIDs() or {}) do
        local recipe = readRecipe(trade, recipeID)
        if recipe then recipes[recipeID] = recipe end
    end
    if not next(recipes) then return end
    addon.char.professions[id] = {name = profession.professionName or L.PROFESSION, recipes = recipes, at = now()}
    addon.char.primary = addon.char.primary or id
end

-- Vienna follows EU daylight-saving time, beginning and ending at 01:00 UTC.
function addon.ViennaOffset(timestamp)
    local utc = date("!*t", timestamp)
    local summer = utc.month > 3 and utc.month < 10
    if utc.month == 3 or utc.month == 10 then
        local lastSunday = 31 - ((utc.wday - 1 + 31 - utc.day) % 7)
        local pastTransition = utc.day > lastSunday or (utc.day == lastSunday and utc.hour >= 1)
        summer = (utc.month == 3 and pastTransition) or (utc.month == 10 and not pastTransition)
    end
    return summer and 7200 or 3600
end

function addon.TradeDayKey(timestamp)
    local day = date("!*t", timestamp + addon.ViennaOffset(timestamp))
    return day.year * 10000 + day.month * 100 + day.day
end

local dateFormats = {dayDot = "%d.%m.", monthSlash = "%m/%d", daySlash = "%d/%m"}

function addon.FormatHistoryDate(timestamp)
    local format = dateFormats[addon.preferences.dateFormat] or L.DATE_SHORT
    return date("!" .. format, timestamp)
end

function addon.FormatMedianPeriod(firstDay, lastDay)
    if not firstDay or not lastDay then return end
    return addon.FormatHistoryDate(firstDay * 86400) .. " – " .. addon.FormatHistoryDate(lastDay * 86400)
end

function addon.FormatScanTime(timestamp, includeDate)
    local localTime = timestamp + addon.ViennaOffset(timestamp)
    local format = addon.preferences.timeFormat == "12h" and "!%I:%M %p" or "!%H:%M"
    local clock = date(format, localTime)
    if includeDate then return addon.FormatHistoryDate(localTime) .. " " .. clock end
    return clock
end
