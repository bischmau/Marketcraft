local _, addon = ...
local L = addon.L
addon.priceAlertHistoryLimit = 5
local DAY = 86400
local LIVE_QUOTE_AGE = 900
local MAX_TIERS = 24
local HISTORY_DAYS = 30
local MEDIAN_LOOKBACK_DAYS = 20
local MAX_MEDIAN_DAYS = 14
local SHORT_MEDIAN_DAYS = 7
local MIN_MEDIAN_TARGET = 5
local floor = math.floor
local searchQuotes = setmetatable({}, {__mode = 'k'})

local function day(at)
    return floor(at / DAY)
end

local lastPrunedDay

function addon.ExcludedPriceDays(id)
    local excluded = addon.Market().excludedPriceDays
    return excluded and excluded[id]
end

function addon.SetPriceDayExcluded(market, id, date, excluded)
    market.excludedPriceDays = market.excludedPriceDays or {}
    local days = market.excludedPriceDays[id] or {}
    days[date] = excluded and true or nil
    market.excludedPriceDays[id] = next(days) and days or nil
end

function addon.PriceAnalysisHistory(id, points)
    local excluded = addon.ExcludedPriceDays(id)
    if not excluded then return points end
    local included = {}
    for _, point in ipairs(points) do
        if not excluded[point.day] then included[#included + 1] = point end
    end
    return included
end

local function trimHistory(series, cutoff)
    return (series:gsub("(%d+)(,[^;]*;)", function(date, rest)
        return tonumber(date) >= cutoff and date .. rest or ""
    end))
end

function addon.PrunePriceHistory()
    local today = day(GetServerTime())
    if lastPrunedDay == today then return end
    lastPrunedDay = today
    local cutoff = today - HISTORY_DAYS + 1
    for _, market in pairs(addon.db.markets) do
        for id, excluded in pairs(market.excludedPriceDays or {}) do
            for date in pairs(excluded) do
                if date < cutoff then excluded[date] = nil end
            end
            if not next(excluded) then market.excludedPriceDays[id] = nil end
        end
        for id, row in pairs(market.items) do
            if row[1] < cutoff * DAY then
                market.items[id] = nil
            else
                row[2] = trimHistory(row[2] or "", cutoff)
            end
        end
    end
    for _, items in pairs(addon.db.auctionatorArchives or {}) do
        for id, series in pairs(items) do
            local remaining = trimHistory(series, cutoff)
            items[id] = remaining ~= "" and remaining or nil
        end
    end
end

function addon.History(id, days, market)
    local result = {}
    local cutoff = day(GetServerTime()) - days + 1
    local entry = (market or addon.Market()).items[id]
    for date, low, high, open, close, sum, weight, available, source, minima in ((entry and entry[2]) or ""):
        gmatch("(%d+),([%d.]+),([%d.]+),([%d.]+),([%d.]+),(%d+),(%d+),(%d+),?(%d*),?([%d.:]*);") do
        if tonumber(date) >= cutoff then
            local values = {}
            for value in minima:gmatch("[^:]+") do values[#values + 1] = tonumber(value) end
            local first, last, peak, lastAt, firstAt, lowAt, minHighAt, highAt = unpack(values)
            date = tonumber(date)
            if lastAt == 0 then lastAt = nil end
            if not lastAt and last and entry[3] == last and day(entry[1]) == date then
                lastAt = entry[1]
            end
            result[#result + 1] = {
                day = date, low = tonumber(low), high = tonumber(high),
                open = tonumber(open), close = tonumber(close), sum = tonumber(sum),
                weight = tonumber(weight), available = tonumber(available), source = tonumber(source) or 0,
                minOpen = tonumber(first), minClose = last, minHigh = peak, lastAt = lastAt,
                firstAt = firstAt and firstAt > 0 and firstAt or nil,
                lowAt = lowAt and lowAt > 0 and lowAt or nil,
                minHighAt = minHighAt and minHighAt > 0 and minHighAt or nil,
                highAt = highAt and highAt > 0 and highAt or nil,
            }
        end
    end
    return result
end

local function packedHistory(points)
    local packed = {}
    for _, point in ipairs(points) do
        packed[#packed + 1] = ("%d,%.10f,%.10f,%.10f,%.10f,%d,%d,%d,%d;"):format(
            point.day, point.low, point.high, point.open, point.close, point.sum, point.weight, point.available, point.source or 0)
        if point.minOpen then
            packed[#packed] = packed[#packed]:sub(1, -2) .. (",%.10f:%.10f:%.10f:%d:%d:%d:%d:%d;"):format(
                point.minOpen, point.minClose, point.minHigh, point.lastAt or 0, point.firstAt or 0,
                point.lowAt or 0, point.minHighAt or 0, point.highAt or 0)
        end
    end
    return table.concat(packed)
end

local function isLeather(id)
    if not C_Item.GetItemInfoInstant then return false end
    local class, subclass = select(6, C_Item.GetItemInfoInstant(id))
    local tradegoods = Enum.ItemClass and Enum.ItemClass.Tradegoods or 7
    return class == tradegoods and subclass == 6 -- Leather trade goods, not leather armor.
end

function addon.ScanItemCount(market)
    local count = 0
    for _, row in pairs(market.items) do
        if row[1] == market.at then count = count + 1 end
    end
    return count
end

local function saveScanComparison(market, at, count, previousCount, rejected)
    local previous = market.scanComparison
    if previous and previous.at > at then return end
    local difference = math.abs(count - previousCount)
    market.scanComparison = {at = at, count = count, previous = previousCount, rejected = rejected,
        significant = rejected or (difference >= 100 and difference * 5 >= previousCount and previousCount > 0)}
end

local function looksIncomplete(count, previousCount)
    return previousCount >= 500 and count * 5 < previousCount
end

local function acceptedScanMedian(counts)
    if not counts or #counts < 3 then return end
    local a, b, c = counts[1], counts[2], counts[3]
    return a + b + c - math.min(a, b, c) - math.max(a, b, c)
end

function addon.RecoverScanBaseline()
    local cutoff = (day(GetServerTime()) - MEDIAN_LOOKBACK_DAYS + 1) * DAY
    for _, market in pairs(addon.db.markets) do
        if market.at and market.browse then
            local sizes, detailed = {}, {}
            for _, row in pairs(market.items) do
                local at = row[1]
                sizes[at] = (sizes[at] or 0) + 1
                if row[6] and row[6] ~= "" then detailed[at] = true end
            end
            local currentCount = sizes[market.at] or 0
            local baseline
            for at, count in pairs(sizes) do
                if at >= cutoff and at < market.at and (not baseline or at > baseline)
                    and looksIncomplete(currentCount, count) then
                    baseline = at
                end
            end
            if baseline then
                market.at = baseline
                market.browse = not detailed[baseline]
            end
        end
    end
end

function addon.PriceAlert(id)
    local alerts = addon.char and addon.char.priceAlerts
    return alerts and alerts[id]
end

function addon.SetPriceAlert(id, target, direction)
    if not addon.char then return end
    addon.char.priceAlerts = addon.char.priceAlerts or {}
    addon.char.priceAlerts[id] = target and {target = target, direction = direction, states = {}} or nil
end

function addon.PriceAlertNotice(id)
    local notices = addon.char and addon.char.priceAlertNotices
    local notice = notices and notices[id]
    if notice and addon.IsFactionAuctionHouse(notice.house) then return notice end
end

function addon.AcknowledgePriceAlert(id)
    local notices = addon.char and addon.char.priceAlertNotices
    if notices then notices[id] = nil end
end

function addon.FormatPriceAlertText(template, id, notice)
    local money = GetMoneyString or addon.Money
    local name = addon.Name(id)
    local values = {
        item = name,
        itemname = name,
        price = money(math.floor(notice.price + 0.5)),
        target = money(notice.target),
        direction = notice.below and L.PRICE_ALERT_BELOW or L.PRICE_ALERT_ABOVE,
    }
    return (template:gsub("%%(%a+)%%", values))
end

local chatIndentMeasure
function addon.ChatIndent(prefix, extraSpaces)
    local path, size, flags = DEFAULT_CHAT_FRAME:GetFont()
    if not path or not size then return "" end
    if not chatIndentMeasure then
        chatIndentMeasure = DEFAULT_CHAT_FRAME:CreateFontString(nil, "OVERLAY")
        chatIndentMeasure:Hide()
    end
    chatIndentMeasure:SetFont(path, size, flags)
    chatIndentMeasure:SetText(prefix .. "|")
    local prefixWidth = chatIndentMeasure:GetStringWidth()
    chatIndentMeasure:SetText("|")
    local markerWidth = chatIndentMeasure:GetStringWidth()
    chatIndentMeasure:SetText(" |")
    local spaceWidth = chatIndentMeasure:GetStringWidth() - markerWidth
    if spaceWidth <= 0 then return "" end
    -- The chat frame already offsets continuation lines.
    local continuationIndent = 14 / DEFAULT_CHAT_FRAME:GetEffectiveScale()
    local indent = math.max(0, math.floor((prefixWidth - markerWidth - continuationIndent) / spaceWidth + 0.5))
    return string.rep(" ", indent + (extraSpaces or 0))
end

local function indentPriceAlert(template, test)
    local itemStart = template:find("%itemname%", 1, true)
    local lineBreak = template:find("\n", 1, true)
    if not itemStart or not lineBreak or itemStart >= lineBreak then return template end
    local prefix = template:sub(1, itemStart - 1)
    if test then prefix = L.PRICE_ALERT_TEST_FORMAT:format(prefix) end
    local priceLine = template:sub(lineBreak + 1):gsub("^ +", "")
    return template:sub(1, lineBreak) .. addon.ChatIndent(prefix, 2) .. priceLine
end

function addon.NotifyPriceAlert(id, notice)
    if addon.ShowPriceAlertMessage then addon.ShowPriceAlertMessage(id, notice) end
    if addon.preferences.priceAlertChat then
        local template = addon.preferences.priceAlertChatText
        if template == "" then
            template = notice.below and L.PRICE_ALERT_HIT_BELOW or L.PRICE_ALERT_HIT_ABOVE
            template = indentPriceAlert(template, notice.test)
            template = template:gsub("^([^:]+:)", addon.chatAlertColor .. "%1|r", 1)
        end
        local message = addon.FormatPriceAlertText(template, id, notice)
        if notice.test then message = "|cff9a9a9a" .. L.PRICE_ALERT_TEST_FORMAT:format("|r" .. message) end
        addon.ChatMessage(message)
    end
end

function addon.NotifyPendingPriceAlerts()
    for id, notice in pairs(addon.char and addon.char.priceAlertNotices or {}) do
        if notice.pendingLogin then
            notice.pendingLogin = nil
            addon.NotifyPriceAlert(id, notice)
        end
    end
end

local function priceAlertHistory(owner)
    if not owner.priceAlertHistoryByItem then
        local byItem = {}
        for _, entry in ipairs(owner.priceAlertHistory or {}) do
            local entries = byItem[entry.id] or {}
            byItem[entry.id] = entries
            entries[#entries + 1] = entry
        end
        owner.priceAlertHistoryByItem = byItem
        owner.priceAlertHistory = nil
    end
    return owner.priceAlertHistoryByItem
end

function addon.RecentPriceAlerts(id)
    return priceAlertHistory(addon.char)[id] or {}
end

local function checkPriceAlert(owner, id, price, house, at, search)
    local rule = owner and owner.priceAlerts and owner.priceAlerts[id]
    if not rule or not addon.Positive(price) then return end
    local state = rule.states[house]
    if state and (state.at > at or (state.at == at and state.search and not search)) then return end
    local below = rule.direction == "below"
    local matched = (below and price < rule.target) or (not below and price > rule.target)
    rule.states[house] = {at = at, search = search, matched = matched}
    if not matched or (state and state.matched) then return end
    local notice = {price = price, target = rule.target, below = below, house = house}
    owner.priceAlertNotices = owner.priceAlertNotices or {}
    owner.priceAlertNotices[id] = notice
    local byItem = priceAlertHistory(owner)
    local history = byItem[id] or {}
    byItem[id] = history
    table.insert(history, 1, {id = id, at = at, price = price, target = rule.target, below = below})
    history[addon.priceAlertHistoryLimit + 1] = nil
    if addon.preferences.priceAlertResetOnTrigger then owner.priceAlerts[id] = nil end
    if owner == addon.char then
        if addon.UpdatePriceAlertNotice then addon.UpdatePriceAlertNotice(id) end
        addon.NotifyPriceAlert(id, notice)
    else
        notice.pendingLogin = true
    end
end

local function checkScanAlerts(snapshot, house, at)
    for _, owner in pairs(addon.db.characters) do
        if owner == addon.char or (owner.alertRealm == addon.regionRealm and owner.alertFaction == house) then
            for id in pairs(owner.priceAlerts or {}) do
                local stats = snapshot[id]
                if stats then checkPriceAlert(owner, id, stats.low, house, at, false) end
            end
        end
    end
end

function addon.ImportScan(rows, house, browse)
    if not addon.IsFactionAuctionHouse(house) then return end
    addon.PrunePriceHistory()
    if type(rows) ~= "table" or not addon.db or #rows == 0 then return end
    local market, at = addon.Market(house), GetServerTime()
    local snapshot, counts, index, currentDay = {}, {}, 1, day(at)
    local ordered, commitIndex
    local function step()
        if not ordered then
            local limit = math.min(index + 699, #rows)
            for i = index, limit do
                local row = rows[i]
                local info = row and row.replicateInfo
                local id, buyout, quantity
                if browse and row and row.itemKey then
                    id = addon.Positive(row.itemKey.itemID)
                    quantity = addon.Positive(row.totalQuantity)
                    local minimum = addon.Positive(row.minPrice)
                    -- Browse results supply one minimum for a group, not every listing.
                    if minimum and quantity then buyout = minimum * quantity end
                elseif info then
                    id, buyout, quantity = addon.Positive(info[17]), addon.Positive(info[10]), addon.Positive(info[3])
                end
                if id and quantity then counts[id] = (counts[id] or 0) + quantity end
                if id and buyout and quantity then
                    local unit = buyout / quantity
                    local stats = snapshot[id]
                    if not stats then
                        stats = {low = unit, high = unit, sum = 0, quantity = 0, tiers = {}}
                        if not browse and isLeather(id) then stats.stacks = {} end
                        snapshot[id] = stats
                    end
                    stats.low, stats.high = math.min(stats.low, unit), math.max(stats.high, unit)
                    stats.sum, stats.quantity = stats.sum + buyout, stats.quantity + quantity
                    stats.tiers[unit] = (stats.tiers[unit] or 0) + quantity
                    if stats.stacks and quantity > 1 then
                        stats.stacks[quantity] = math.min(stats.stacks[quantity] or buyout, buyout)
                    end
                end
            end
            index = limit + 1
            if index <= #rows then C_Timer.After(0, step); return end
            if not next(counts) or (market.at and market.at >= at) then return end
            local items, previousCount = {}, 0
            for id, previous in pairs(market.items) do
                if previous[1] == market.at then previousCount = previousCount + 1 end
                if previous[1] >= (currentDay - HISTORY_DAYS + 1) * DAY then items[id] = previous end
            end
            ordered = {ids = {}, items = items, previousCount = previousCount, previousAt = market.at}
            for id in pairs(counts) do ordered.ids[#ordered.ids + 1] = id end
            commitIndex = 1
        end

        local limit = math.min(commitIndex + 199, #ordered.ids)
        for i = commitIndex, limit do
            local id = ordered.ids[i]
            local stats = snapshot[id]
            local points = addon.History(id, HISTORY_DAYS, market)
            if stats then
                local quote = stats.sum / stats.quantity
                local point = points[#points]
                if not point or point.day ~= currentDay then
                    point = {day = currentDay, low = stats.low, high = stats.high, open = quote, sum = 0, weight = 0, firstAt = at, lowAt = at, minHighAt = at, highAt = at}
                    points[#points + 1] = point
                end
                point.minOpen = point.minOpen or stats.low
                point.minClose = stats.low
                point.lastAt = at
                if not point.minHigh or stats.low > point.minHigh
                    or (stats.low == point.minHigh and not point.minHighAt) then point.minHighAt = at end
                if stats.low < point.low or (stats.low == point.low and not point.lowAt) then point.lowAt = at end
                if stats.high > point.high or (stats.high == point.high and not point.highAt) then point.highAt = at end
                point.minHigh = math.max(point.minHigh or stats.low, stats.low)
                point.low, point.high = math.min(point.low, stats.low), math.max(point.high, stats.high)
                point.close, point.available = quote, counts[id]
                point.sum, point.weight = point.sum + stats.sum, point.weight + stats.quantity
                if browse or point.source == 2 then point.source = 2
                elseif point.source == nil or point.source == 1 then point.source = 1 end
                local levels, packed = {}, {}
                for price in pairs(stats.tiers) do levels[#levels + 1] = price end
                table.sort(levels)
                for tier = 1, math.min(#levels, MAX_TIERS) do
                    local price = levels[tier]
                    packed[tier] = ("%.10f,%d;"):format(price, stats.tiers[price])
                end
                local stacks
                if stats.stacks then
                    stacks = {}
                    for quantity, price in pairs(stats.stacks) do
                        stacks[#stacks + 1] = ("%d,%d;"):format(quantity, price)
                    end
                    stacks = table.concat(stacks)
                end
                ordered.items[id] = {at, packedHistory(points), stats.low, counts[id], table.concat(packed), stacks}
            else
                ordered.items[id] = {at, packedHistory(points), false, counts[id], ""}
            end
        end
        commitIndex = limit + 1
        if commitIndex <= #ordered.ids then C_Timer.After(0, step); return end
        if not market.at or market.at < at then
            local previousCount = ordered.previousAt == market.at and ordered.previousCount or addon.ScanItemCount(market)
            local count = #ordered.ids
            local accepted = market.acceptedScanCounts
            local median = acceptedScanMedian(accepted)
            local incomplete = median and count * 5 < median * 3
                or not median and browse and looksIncomplete(count, previousCount)
            if incomplete then
                saveScanComparison(market, at, count, previousCount, true)
                addon.ChatMessage(L.PARTIAL_SCAN:format(addon.FormatQuantity(count),
                    addon.FormatQuantity(median or previousCount)), "MC -")
                return
            end
            if not accepted then
                accepted = previousCount > 0 and {previousCount} or {}
                market.acceptedScanCounts = accepted
            end
            accepted[#accepted + 1] = count
            if #accepted > 3 then table.remove(accepted, 1) end
            saveScanComparison(market, at, count, previousCount, false)
            market.items, market.at, market.browse = ordered.items, at, browse == true
            local scanDays = market.scanDays or {}
            market.scanDays = scanDays
            scanDays[currentDay] = true
            for scanDay in pairs(scanDays) do
                if scanDay < currentDay - HISTORY_DAYS + 1 then scanDays[scanDay] = nil end
            end
            for id, quote in pairs(searchQuotes[market] or {}) do
                if quote.at <= at then searchQuotes[market][id] = nil end
            end
            checkScanAlerts(snapshot, house, at)
            addon.DiscoverFavorites()
            addon.Refresh()
        end
    end
    C_Timer.After(0, step)
end

function addon.RecordSearchQuote(id, price, quantity, tiers)
    if not addon.IsFactionAuctionHouse(addon.lastHouse) then return end
    local market = addon.Market()
    local quotes = searchQuotes[market] or {}
    searchQuotes[market] = quotes
    local at = GetServerTime()
    quotes[id] = {price = price, quantity = quantity, tiers = tiers, at = at}
    checkPriceAlert(addon.char, id, price, addon.lastHouse or addon.playerHouse or "Neutral", at, true)
end

function addon.ScanQuote(id)
    local market = addon.Market()
    local row = market.items[id]
    if row and row[1] == market.at then return row[3] or nil, row[4], row[5] end
end

function addon.Current(id)
    local quote = (searchQuotes[addon.Market()] or {})[id]
    if quote then return quote.price, quote.quantity, quote.tiers, quote.at end
    return addon.ScanQuote(id)
end

function addon.LeatherDeals()
    local market = addon.Market()
    local deals = {}
    if market.browse or not market.at then return deals end
    for id, row in pairs(market.items) do
        if row[1] == market.at and row[6] and row[6] ~= "" then
            local vendor = addon.Positive(select(11, C_Item.GetItemInfo(id)))
            if vendor then
                local best
                for count, buyout in row[6]:gmatch("(%d+),(%d+);") do
                    count, buyout = tonumber(count), tonumber(buyout)
                    local resale = count * vendor
                    local profit = resale - buyout
                    if profit > 0 and (not best or profit > best.net
                        or (profit == best.net and buyout < best.cost)) then
                        best = {cost = buyout, price = resale, available = row[4], net = profit,
                            count = count, cut = 0}
                    end
                end
                if best then deals[id] = best end
            elseif vendor == nil and C_Item.RequestLoadItemDataByID and not C_Item.GetItemNameByID(id) then
                C_Item.RequestLoadItemDataByID(id)
            end
        end
    end
    return deals
end

local function auctionatorQuery(byID, byLink, id, link)
    local v1 = Auctionator and Auctionator.API and Auctionator.API.v1
    local linkQuery = link and v1 and v1[byLink]
    local query = linkQuery or v1 and v1[byID]
    if query then
        local ok, value = pcall(query, "Marketcraft", linkQuery and link or id)
        if ok then return value end
    end
end

local function auctionatorPrice(id, link)
    if addon.AuctionatorUsesSharedMarketCache() then return end
    return addon.Positive(auctionatorQuery("GetAuctionPriceByItemID", "GetAuctionPriceByItemLink", id, link))
end

function addon.LatestPrice(id, link)
    local price, available, tiers, searchAt = addon.Current(id)
    local marketAt = searchAt or ((price or available) and addon.Market().at)
    local marketSource = searchAt and "search" or "scan"
    local now = GetServerTime()
    if searchAt and now - searchAt < LIVE_QUOTE_AGE then
        return price, available, tiers, searchAt, marketSource
    end
    if addon.lastHouse == addon.playerHouse and addon.lastHouse ~= "Neutral" then
        local cached = auctionatorPrice(id, link)
        if cached then
            local age = auctionatorQuery("GetAuctionAgeByItemID", "GetAuctionAgeByItemLink", id, link)
            local dayZero = Auctionator.Constants and Auctionator.Constants.SCAN_DAY_0 or 0
            local today = day(now - dayZero)
            local cachedDay = type(age) == "number" and age >= 0 and age <= today and today - age or nil
            -- Auctionator reports only the day. Its stored price wins same-day ties.
            if (not marketAt and not price)
                or (cachedDay and (not marketAt or cachedDay >= day(marketAt - dayZero))) then
                local cachedAt = cachedDay and dayZero + cachedDay * DAY or nil
                return cached, nil, nil, cachedAt, "auctionator"
            end
        end
    end
    return price, available, tiers, marketAt, marketSource
end

function addon.HasAuctionatorCache()
    if addon.AuctionatorUsesSharedMarketCache() then return false end
    local database = Auctionator and Auctionator.Database
    if not database then return false end
    -- The current Auctionator database stores only item entries in this table.
    if type(database.db) == "table" then return next(database.db) ~= nil end
    if database.GetItemCount then
        local ok, count = pcall(database.GetItemCount, database)
        return ok and type(count) == "number" and count > 0
    end
    return false
end

function addon.VendorBuyPrice(id)
    local api = Auctionator and Auctionator.API and Auctionator.API.v1
    if api and api.GetVendorPriceByItemID then
        local ok, price = pcall(api.GetVendorPriceByItemID, "Marketcraft", id)
        if ok then return addon.Positive(price) end
    end
end

function addon.VendorMaterialPrice(id)
    local vendorPrice = addon.VendorBuyPrice(id)
    if vendorPrice then
        local ahPrice
        if addon.AuctionatorUsesSharedMarketCache() then ahPrice = addon.LatestPrice(id)
        else ahPrice = auctionatorPrice(id) end
        return ahPrice and math.min(vendorPrice, ahPrice) or vendorPrice
    end
end

function addon.RecipeBookMaterialCost(ingredients, includeMaterials)
    if not addon.AuctionatorUsesSharedMarketCache() then return end
    local total = 0
    local materials = includeMaterials and {}
    for id, quantity in pairs(ingredients) do
        local vendor = addon.VendorBuyPrice(id)
        local auction = addon.Positive(auctionatorQuery("GetAuctionPriceByItemID", nil, id))
        local price = vendor and auction and math.min(vendor, auction) or vendor or auction
        if not price then return end
        local cost = price * quantity
        total = total + cost
        if materials then materials[id] = {quantity = quantity, cost = cost} end
    end
    return total, materials
end

local function bagCount(id)
    local getItemCount = C_Item.GetItemCount or GetItemCount
    return getItemCount and (addon.Positive(getItemCount(id, false)) or 0) or 0
end

function addon.MaterialCost(recipe, useBagMaterials, fullScanOnly, includeMaterials)
    if recipe.complex then return end
    local total, estimated = 0, false
    local materials = includeMaterials and {}
    for item, required in pairs(recipe.ingredients) do
        local amount = useBagMaterials and math.max(0, required - bagCount(item)) or required
        if amount > 0 then
            local before = total
            local price, available, tiers, source, vendorPrice
            if fullScanOnly then
                price, available, tiers = addon.ScanQuote(item)
                vendorPrice = addon.VendorBuyPrice(item)
                if price and vendorPrice then vendorPrice = math.min(price, vendorPrice) end
            else
                price, available, tiers, _, source = addon.LatestPrice(item)
                vendorPrice = addon.VendorMaterialPrice(item)
            end
            if vendorPrice then
                total = total + vendorPrice * amount
            elseif source == "auctionator" or (source == "search" and not tiers) then
                if not price or (available and available < amount) then return end
                total = total + price * amount
                estimated = true
            else
                if not available or available < amount then return end
                local remaining = amount
                for price, quantity in (tiers or ""):gmatch("([%d.]+),(%d+);") do
                    local take = math.min(remaining, tonumber(quantity))
                    total = total + tonumber(price) * take
                    remaining = remaining - take
                    if remaining == 0 then break end
                end
                if remaining > 0 then return end
            end
            if materials then materials[item] = {quantity = amount, cost = total - before} end
        end
    end
    return total, estimated, materials
end

function addon.AuctionCut(gross)
    local prefs = addon.preferences
    if not prefs.includeCut then return 0 end
    local percent = prefs.cutPercent
    if percent < 0 then percent = addon.lastHouse == "Neutral" and 15 or 5 end
    return floor(gross * percent / 100)
end

function addon.SaleAssessment(id)
    local price, _, tiers, at = addon.Current(id)
    if not at or tiers == nil then return nil, "SALE_SEARCH" end
    local expiresAt = at + LIVE_QUOTE_AGE
    if GetServerTime() >= expiresAt then return nil, "SALE_STALE" end
    if not price or tiers == "" then return nil, "SALE_NO_BUYOUT", expiresAt end

    local cheapest, total = 0, 0
    local lowestTier = ("%.10f"):format(price)
    for tier, units in tiers:gmatch("([%d.]+),(%d+);") do
        units = tonumber(units)
        total = total + units
        if tier == lowestTier then cheapest = cheapest + units end
    end
    local net = price - addon.AuctionCut(price)
    return {price = price, cheapest = cheapest, total = total, net = net, at = at}, nil, expiresAt
end

local function recipeDeposit(id, quantity)
    local duration = addon.preferences.depositDuration
    if duration == 0 then return end
    local ah = C_AuctionHouse
    local bags = C_Container
    if not ah or not bags or not bags.GetContainerNumSlots or not bags.GetContainerItemInfo
        or not ItemLocation or not ah.IsSellItemValid or not ah.GetItemCommodityStatus
        or not Enum.ItemCommodityStatus then return end
    local remaining, total = quantity, 0
    for bag = 0, (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) do
        for slot = 1, bags.GetContainerNumSlots(bag) do
            local item = bags.GetContainerItemInfo(bag, slot)
            if item and item.itemID == id then
                local location = ItemLocation:CreateFromBagAndSlot(bag, slot)
                if ah.IsSellItemValid(location) then
                    if ah.GetItemCommodityStatus(location) == Enum.ItemCommodityStatus.Commodity
                        and ah.CalculateCommodityDeposit then
                        local ok, amount = pcall(ah.CalculateCommodityDeposit, id, duration, quantity)
                        return ok and type(amount) == "number" and amount or nil
                    elseif ah.CalculateItemDeposit then
                        local take = math.min(remaining, item.stackCount)
                        local ok, amount = pcall(ah.CalculateItemDeposit, location, duration, take)
                        if ok and type(amount) == "number" then
                            remaining, total = remaining - take, total + amount
                            if remaining == 0 then return total end
                        end
                    end
                end
            end
        end
    end
end

local function factionCraftCost(schematic, transaction, useBagMaterials, auctionPrice)
    local total = 0
    local stock = useBagMaterials and {}
    local function owned(id)
        if not stock then return 0 end
        if stock[id] == nil then stock[id] = bagCount(id) end
        return stock[id]
    end
    local function consume(id, quantity)
        local used = math.min(quantity, owned(id))
        if stock then stock[id] = stock[id] - used end
        return quantity - used
    end
    for index, slot in ipairs(schematic.reagentSlotSchematics) do
        local allocations = transaction:GetAllocations(index)
        local remaining = slot.reagentType == Enum.CraftingReagentType.Basic
            and math.max(0, slot.quantityRequired - (allocations and allocations:Accumulate() or 0)) or 0
        local lowest, selectedID
        for _, reagent in ipairs(slot.reagents) do
            local id = reagent.itemID
            if id then
                local allocation = allocations and allocations:FindAllocationByReagent(reagent)
                local vendor = addon.VendorBuyPrice(id)
                local auction = auctionPrice(id)
                local price = vendor and auction and math.min(vendor, auction) or vendor or auction
                if allocation and allocation:GetQuantity() > 0 then
                    local missing = consume(id, allocation:GetQuantity())
                    if missing > 0 then
                        if not price then return end
                        total = total + price * missing
                    end
                end
                if remaining > 0 then
                    local missing = math.max(0, remaining - owned(id))
                    local cost = missing == 0 and 0 or price and price * missing
                    if cost and (not lowest or cost < lowest) then lowest, selectedID = cost, id end
                end
            end
        end
        if remaining > 0 then
            if not lowest then return end
            consume(selectedID, remaining)
            total = total + lowest
        end
    end
    return total
end

local function auctionatorRecipeQuote(recipe, recipeID, form)
    local calculate = Auctionator and Auctionator.CraftingInfo and Auctionator.CraftingInfo.CalculateCraftCost
    local trade = C_TradeSkillUI
    if not calculate or not recipeID or not trade or not trade.GetRecipeSchematic then return end

    local level = form and form.GetCurrentRecipeLevel and form:GetCurrentRecipeLevel()
    local schematic = trade.GetRecipeSchematic(recipeID, false, level)
    if not schematic then return end
    local transaction = form and form.GetTransaction and form:GetTransaction()
    if not transaction and CreateProfessionsRecipeTransaction then
        transaction = CreateProfessionsRecipeTransaction(schematic)
    end
    if not transaction then return end

    local cost
    local useBagMaterials = addon.preferences.useBagMaterials
    if useBagMaterials or (not form and addon.AuctionatorUsesSharedMarketCache()) then
        local function auctionPrice(id)
            if form then return addon.Positive(auctionatorQuery("GetAuctionPriceByItemID", nil, id)) end
            return addon.LatestPrice(id)
        end
        cost = factionCraftCost(schematic, transaction, useBagMaterials, auctionPrice)
    else
        cost = calculate(schematic, transaction)
    end
    if cost == nil then return end
    local api = Auctionator.API.v1
    local info = trade.GetRecipeInfo and trade.GetRecipeInfo(recipeID)
    local link
    if info and info.isEnchantingRecipe then
        local vellumID = Auctionator.Constants.EnchantingVellumID
        local outputs = Auctionator.CraftingInfo.EnchantSpellsToItems
        local mapped = outputs and outputs[recipeID]
        if (not form or mapped and addon.Positive(auctionatorQuery("GetAuctionPriceByItemID", nil, mapped[1])))
            and vellumID and (not useBagMaterials or bagCount(vellumID) == 0) then
            cost = cost + (api.GetVendorPriceByItemID("Marketcraft", vellumID) or 0)
        end
    else
        local reagents = transaction:CreateCraftingReagentInfoTbl()
        local allocationGUID = transaction:GetAllocationItemGUID()
        local quality
        if info and info.qualityIDs and trade.GetCraftingOperationInfo then
            local operation = trade.GetCraftingOperationInfo(
                recipeID, reagents, allocationGUID, transaction:IsApplyingConcentration())
            quality = operation and info.qualityIDs[operation.craftingQuality]
        end
        local qualityItems = trade.GetRecipeQualityItemIDs and trade.GetRecipeQualityItemIDs(recipeID)
        if qualityItems and #qualityItems > 1 and quality and trade.GetQualitiesForRecipe then
            for index, qualityID in ipairs(trade.GetQualitiesForRecipe(recipeID) or {}) do
                if qualityID == quality and qualityItems[index] then
                    link = select(2, C_Item.GetItemInfo(qualityItems[index]))
                    break
                end
            end
        elseif trade.GetRecipeOutputItemData then
            local output = trade.GetRecipeOutputItemData(recipeID, reagents, allocationGUID, quality)
            link = output and output.hyperlink
        end
    end
    return cost, link, addon.Positive(schematic.quantityMin) or recipe.yield
end

function addon.RecipeQuote(recipe, recipeID, form)
    if not addon.IsFactionAuctionHouse(addon.lastHouse) then return {} end
    local _, available = addon.Current(recipe.output)
    local ok, cost, link, yield = pcall(auctionatorRecipeQuote, recipe, recipeID, form)
    local usesAuctionator = ok and type(cost) == "number"
    if not usesAuctionator then
        yield = recipe.yield
        if (not form or not Auctionator) and recipe.ingredients then
            cost = addon.MaterialCost(recipe, addon.preferences.useBagMaterials)
        else
            cost, link = nil, nil
        end
    end
    local price
    if form and Auctionator then
        local enchantOutputs = Auctionator.CraftingInfo and Auctionator.CraftingInfo.EnchantSpellsToItems
        local enchant = enchantOutputs and enchantOutputs[recipeID]
        local output = enchant and enchant[1] or recipe.output
        if output then
            price = addon.Positive(auctionatorQuery("GetAuctionPriceByItemID", "GetAuctionPriceByItemLink", output, link))
        end
    elseif recipe.output then
        price = addon.LatestPrice(recipe.output, usesAuctionator and link or nil)
    end
    local gross = price and price * yield
    local cut = gross and addon.AuctionCut(gross)
    local proceeds = gross and gross - cut
    local prefs = addon.preferences
    local factor = usesAuctionator and Auctionator.Constants and Auctionator.Constants.AfterAHCut
    if gross and factor and prefs.includeCut and prefs.cutPercent < 0 then
        proceeds = gross * factor
        cut = gross - proceeds
    end
    local deposit = recipe.output and recipeDeposit(recipe.output, yield)
    local net = cost and proceeds and (prefs.depositDuration == 0 or deposit ~= nil)
        and proceeds - cost - (deposit or 0) or nil
    local vendor = recipe.output and select(11, C_Item.GetItemInfo(recipe.output))
    if type(vendor) ~= "number" or (issecretvalue and issecretvalue(vendor)) or vendor < 0 then vendor = nil end
    return {cost = cost, price = price, available = available, net = net, cut = cut,
        vendor = vendor, deposit = deposit, yield = yield}
end

function addon.PriceRecommendation(ratio)
    local buy, wait = addon.RecommendationBounds()
    if ratio <= 1 + buy / 100 then return L.BUY end
    if ratio <= 1 + wait / 100 then return L.NORMAL_PRICE end
    return L.WAIT
end

function addon.FormatPriceDeviation(delta)
    local buy, wait = addon.RecommendationBounds()
    local rounded = tonumber(("%+.0f"):format(delta))
    local crossesBoundary = (delta <= buy) ~= (rounded <= buy) or (delta > wait) ~= (rounded > wait)
    local value = crossesBoundary and ("%+.1f%%"):format(delta) or (rounded == 0 and "0%" or ("%+d%%"):format(rounded))
    if addon.isGerman then value = value:gsub("%.", ",") end
    return value
end

function addon.RecommendationLabel(guidance, count)
    if count and count < 5 and (guidance == L.BUY or guidance == L.WAIT or guidance == L.NORMAL_PRICE) then
        return L.PROVISIONAL_RECOMMENDATION:format(guidance)
    end
    return guidance
end

local function medianValue(values)
    table.sort(values)
    local count = #values
    local middle = floor((count + 1) / 2)
    if count % 2 == 1 then return values[middle] end
    return (values[middle] + values[middle + 1]) / 2
end

function addon.HistoryWindowMedian(points)
    local lows, firstDay, lastDay = {}
    for _, point in ipairs(points) do
        if addon.Positive(point.low) then
            lows[#lows + 1] = point.low
            firstDay = firstDay or point.day
            lastDay = point.day
        end
    end
    if #lows >= 3 then return medianValue(lows), firstDay, lastDay end
end

function addon.RollingLowMedians(points)
    local medians, lows = {}, {}
    for _, point in ipairs(points) do
        if addon.Positive(point.low) then
            lows[#lows + 1] = point.low
            if #lows > 7 then table.remove(lows, 1) end
            if #lows >= 3 then medians[point.day] = medianValue({unpack(lows)}) end
        end
    end
    return medians
end

function addon.RollingLowSMA(points, period)
    local averages, lows = {}, {}
    local total = 0
    for _, point in ipairs(points) do
        if addon.Positive(point.low) then
            lows[#lows + 1] = point.low
            total = total + point.low
            if #lows > period then total = total - table.remove(lows, 1) end
            if #lows == period then averages[point.day] = total / period end
        end
    end
    return averages
end

local function comparisonTarget()
    local today = day(GetServerTime())
    local cutoff = today - MEDIAN_LOOKBACK_DAYS + 1
    local scanDays = {}
    for scanDay in pairs(addon.Market().scanDays or {}) do
        if scanDay >= cutoff and scanDay <= today then scanDays[#scanDays + 1] = scanDay end
    end
    if #scanDays < 4 then return MAX_MEDIAN_DAYS end
    table.sort(scanDays)
    local intervals = {}
    for i = 2, #scanDays do intervals[i - 1] = scanDays[i] - scanDays[i - 1] end
    return math.max(MIN_MEDIAN_TARGET, math.ceil(MAX_MEDIAN_DAYS / medianValue(intervals)))
end

function addon.PriorPriceMedian(id, scanAt)
    if not scanAt then return end
    local beforeDay = day(scanAt)
    local short = addon.preferences.comparisonPeriod == "short"
    local cutoff = short and beforeDay - SHORT_MEDIAN_DAYS
    local target = short and SHORT_MEDIAN_DAYS or comparisonTarget()
    local prices = {}
    local firstDay, lastDay
    local points = addon.PriceAnalysisHistory(id, addon.VisibleHistory(id, MEDIAN_LOOKBACK_DAYS, true))
    for i = #points, 1, -1 do
        local point = points[i]
        if cutoff and point.day < cutoff then break end
        if point.day < beforeDay and addon.Positive(point.low) then
            firstDay = point.day
            lastDay = lastDay or point.day
            prices[#prices + 1] = point.low
            if #prices == MAX_MEDIAN_DAYS then break end
        end
    end
    local count = #prices
    if count < 3 then return nil, count, target end
    return medianValue(prices), count, target, firstDay, lastDay
end

function addon.FavoriteQuote(id)
    local price, available, _, at, source = addon.LatestPrice(id)
    if source == "auctionator" then
        local _, observedQuantity = addon.Current(id)
        available = observedQuantity
    end
    local typical, days, target, firstDay, lastDay = addon.PriorPriceMedian(id, at)
    local period = addon.FormatMedianPeriod(firstDay, lastDay)
    if not price then
        return nil, available, typical, source == "search" and L.SEARCH_NO_BUYOUT or at and L.NO_BUYOUT or L.NO_CURRENT_PRICES,
            nil, nil, nil, nil, period
    end
    if not at then return price, available, typical, L.CACHED_PRICE end
    if GetServerTime() - at > DAY then
        return price, available, typical, L.STALE_SCAN, nil, nil, source ~= "auctionator" and at or nil, nil, period
    end
    local vendorPrice = addon.VendorBuyPrice(id)
    if vendorPrice and vendorPrice < price then
        return price, available, typical, L.BUY_FROM_VENDOR, nil, nil, nil, nil, period
    end
    if not typical then return price, available, typical, L.NOT_ENOUGH_HISTORY, nil, days, nil, target end
    local ratio = price / typical
    local guidance = addon.PriceRecommendation(ratio)
    return price, available, typical, guidance, (ratio - 1) * 100, days, nil, target, period
end

