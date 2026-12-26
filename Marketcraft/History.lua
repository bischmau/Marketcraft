local _, addon = ...
local L = addon.L
local frame = CreateFrame("Frame", "MarketcraftPriceHistory", UIParent, "BackdropTemplate")
local historyWidth = 636
local plotLeft, plotWidth = 123, historyWidth - 148
frame:SetSize(historyWidth, 396)
frame:SetPoint("CENTER")
frame:SetFrameStrata("FULLSCREEN_DIALOG")
frame:SetClampedToScreen(true)
frame:SetMovable(true)
frame:EnableMouse(true)
frame:RegisterForDrag("LeftButton")
frame:SetScript("OnDragStart", frame.StartMoving)
frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
frame:SetBackdrop({bgFile="Interface/Tooltips/UI-Tooltip-Background",
    edgeFile="Interface/Tooltips/UI-Tooltip-Border", edgeSize=14,
    insets={left=5,right=5,top=5,bottom=5}})
frame:SetBackdropColor(0.055, 0.075, 0.10, 0.98)
frame:SetBackdropBorderColor(0.35, 0.48, 0.55)
frame:Hide()
tinsert(UISpecialFrames, "MarketcraftPriceHistory")

local function enableHistoryEscape(self)
    if InCombatLockdown() then
        self:EnableKeyboard(false)
        return
    end
    self:SetPropagateKeyboardInput(true)
    self:EnableKeyboard(true)
end

frame:HookScript("OnShow", enableHistoryEscape)
frame:RegisterEvent("PLAYER_REGEN_ENABLED")
frame:SetScript("OnEvent", function(self)
    if self:IsShown() then enableHistoryEscape(self) end
end)
frame:SetScript("OnKeyDown", function(self, key)
    if InCombatLockdown() then return end
    if key == "ESCAPE" and AuctionHouseFrame and AuctionHouseFrame:IsVisible() then
        self:SetPropagateKeyboardInput(false)
        self:Hide()
    end
end)

function addon.ShowPriceAlertMessage(id, notice)
    local prefs = addon.preferences
    local sound = prefs.priceAlertWarningSound and SOUNDKIT and SOUNDKIT.RAID_WARNING
    if sound and PlaySound then PlaySound(sound, "Master") end
    if not prefs.priceAlertScreen or not RaidWarningFrame or not RaidNotice_AddMessage then return end
    local color = ChatTypeInfo and ChatTypeInfo.RAID_WARNING
    if not color then return end
    local custom = prefs.priceAlertScreenText
    local message = addon.FormatPriceAlertText(custom ~= "" and custom or L.PRICE_ALERT_SCREEN, id, notice)
    if notice.test then message = L.PRICE_ALERT_TEST_FORMAT:format(message) end
    RaidNotice_AddMessage(RaidWarningFrame, message, color, prefs.priceAlertScreenDuration)
end

local function label(font, x, y, width, anchor)
    local text = frame:CreateFontString(nil, "OVERLAY", font)
    text:SetPoint(anchor or "TOPLEFT", frame, "TOPLEFT", x, y)
    text:SetWidth(width)
    text:SetJustifyH("LEFT")
    return text
end

local function button(text, x, click)
    local b = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    b:SetSize(110, 23)
    b:SetPoint("TOPLEFT", x, -65)
    b:SetText(text)
    b:SetScript("OnClick", click)
    return b
end

local itemButton = CreateFrame("Button", nil, frame)
itemButton:SetSize(28, 28)
itemButton:SetPoint("TOPLEFT", 18, -12)
local itemIcon = itemButton:CreateTexture(nil, "ARTWORK")
itemIcon:SetAllPoints()
local title = label("GameFontNormalLarge", 53, -18, 580)
title:SetWordWrap(false)
local itemNameHover = CreateFrame("Button", nil, frame)
itemNameHover:SetPoint("TOPLEFT", title, "TOPLEFT")
local itemNameMeasure = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
itemNameMeasure:Hide()
local scanPriceText = label("GameFontNormal", 0, 0, 320)
scanPriceText:ClearAllPoints()
scanPriceText:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -40, -18)
scanPriceText:SetJustifyH("RIGHT")
scanPriceText:SetWordWrap(false)
local searchPriceHover = CreateFrame("Frame", nil, frame)
searchPriceHover:SetPoint("TOPRIGHT", scanPriceText, "TOPRIGHT")
searchPriceHover:EnableMouse(true)
searchPriceHover:Hide()
searchPriceHover:SetScript("OnEnter", function(self)
    if not addon.preferences.historyTooltips then return end
    GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
    GameTooltip:AddLine(L.UNIT_SALE_PRICE)
    addon.TooltipHint(GameTooltip, L.LAST_SEARCH_PRICE_TOOLTIP)
    GameTooltip:Show()
end)
local function hideSearchPriceTooltip(self)
    if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
end
searchPriceHover:SetScript("OnLeave", hideSearchPriceTooltip)
searchPriceHover:SetScript("OnHide", hideSearchPriceTooltip)
local recommendationText = label("GameFontHighlightSmall", 0, 0, 270)
recommendationText:ClearAllPoints()
recommendationText:SetPoint("TOPRIGHT", frame, "TOPLEFT", plotLeft + plotWidth - 1, -36)
recommendationText:SetJustifyH("RIGHT")
local recommendationHover = CreateFrame("Frame", nil, frame)
recommendationHover:SetPoint("TOPRIGHT", frame, "TOPLEFT", plotLeft + plotWidth - 1, -34)
recommendationHover:EnableMouse(true)
recommendationHover:Hide()
local recommendation
local item, days = nil, 7
local historyRefreshTimer
local comparePanel

function addon.UpdateHistoryRefreshTimer()
    if addon.auctionOpen and frame:IsVisible() then
        if not historyRefreshTimer then
            historyRefreshTimer = C_Timer.NewTicker(30, function()
                addon.SearchVisiblePrices({item})
            end)
        end
    elseif historyRefreshTimer then
        historyRefreshTimer:Cancel()
        historyRefreshTimer = nil
    end
end

frame:HookScript("OnShow", addon.UpdateHistoryRefreshTimer)
frame:HookScript("OnHide", addon.UpdateHistoryRefreshTimer)
local usageLabel = label("GameFontHighlightSmall", 18, -43, 150)
local usageIcons = {}
for i, category in ipairs({
    {"recipes", "ITEM_USE_RECIPES", 134939, "showRecipeUses"},
    {"spells", "ITEM_USE_SPELLS", 136243, "showSpellUses"},
    {"writs", "ITEM_USE_WRITS", 134941, "showWritUses"},
    {"crates", "ITEM_USE_CRATES", 132762, "showCrateUses"},
    {"darkmoon", "ITEM_USE_DARKMOON_TOOLTIP", 134481, "showDarkmoonUses"},
}) do
    local button = CreateFrame("Button", nil, frame)
    button:SetSize(17, 17)
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", 1, -1)
    icon:SetPoint("BOTTOMRIGHT", -1, 1)
    icon:SetTexture(category[3])
    button.key, button.heading, button.preference = category[1], category[2], category[4]
    button:SetScript("OnEnter", function(self)
        if not addon.preferences.historyTooltips or not self.entries then return end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine(L[self.heading])
        addon.AddItemUseTooltip(GameTooltip, self.entries, self.key, addon.Name(item))
        GameTooltip:Show()
    end)
    local function hideTooltip(self)
        if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end
    button:SetScript("OnLeave", hideTooltip)
    button:SetScript("OnHide", hideTooltip)
    button:Hide()
    usageIcons[i] = button
end

local displayedUsageID, displayedUses
local function refreshUsage(id)
    if displayedUsageID ~= id then
        displayedUsageID = id
        displayedUses = addon.ItemUses(id)
    end
    usageLabel:SetText(L.ITEM_USE_LABEL)
    local x = 25 + usageLabel:GetStringWidth()
    local hasUses = false
    for _, button in ipairs(usageIcons) do
        button.entries = addon.preferences.showItemUses and addon.preferences[button.preference]
            and addon.ItemUseTooltipRows(displayedUses[button.key], button.key) or nil
        if button.entries then
            button:ClearAllPoints()
            button:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -40)
            x = x + 23
            hasUses = true
        end
        button:SetShown(button.entries ~= nil)
    end
    usageLabel:SetShown(hasUses)
end

local summary = label("GameFontHighlight", 18, -371, historyWidth - 36)
summary:SetWordWrap(false)
summary:SetJustifyH("LEFT")
local medianFooter = CreateFrame("Frame", nil, frame)
medianFooter:Hide()
local medianFooterText = medianFooter:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
medianFooterText:SetPoint("LEFT")
medianFooterText:SetWordWrap(false)
local iconButtonSize = 23
local compareButtonGap = 6
local legend = label("GameFontHighlight", 252, -70,
    plotLeft + plotWidth - 252 - 3 * iconButtonSize - compareButtonGap - 6)
legend:SetWordWrap(false)
local priceBottom, priceHeight = 122, 167
local rangeButtonLeft = 15
local priceLabelLeft = rangeButtonLeft + 5
local priceLabelWidth = plotLeft - priceLabelLeft - 5
local priceBottomY = priceBottom - frame:GetHeight()
local highText = label("GameFontHighlight", priceLabelLeft, priceBottomY + priceHeight - 5, priceLabelWidth, "LEFT")
local middleText = label("GameFontHighlight", priceLabelLeft, priceBottomY + priceHeight / 2, priceLabelWidth, "LEFT")
local lowText = label("GameFontHighlight", priceLabelLeft, priceBottomY + 5, priceLabelWidth, "LEFT")
local quantityText = label("GameFontHighlightSmall", 18, -299, 120)
quantityText:SetTextColor(0.65, 0.69, 0.73)
local quantityMax = label("GameFontHighlightSmall", 18, -314, 120)
quantityMax:SetTextColor(0.54, 0.59, 0.64)
local help = label("GameFontHighlight", 0, 0, 250)
help:ClearAllPoints()
help:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -54, -371)
help:SetJustifyH("RIGHT")
help:SetWordWrap(false)
local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
close:SetPoint("TOPRIGHT", -4, -4)

local LONG_RANGE = 14
local quantityBottom, quantityHeight = 69, 27

local function guideTexture(red, green, blue, alpha, layer)
    local texture = frame:CreateTexture(nil, layer)
    texture:SetColorTexture(red, green, blue, alpha)
    texture:Hide()
    return texture
end

local priceArea = guideTexture(0.09, 0.13, 0.17, 0.30, "BORDER")
local vendorGuide = guideTexture(0.48, 0.74, 0.69, 0.85, "OVERLAY")
local vendorMarker = label("GameFontHighlightSmall", 0, 0, 255)
vendorMarker:ClearAllPoints()
vendorMarker:SetPoint("BOTTOMRIGHT", frame, "BOTTOMLEFT", plotLeft + plotWidth, priceBottom + priceHeight + 3)
vendorMarker:SetJustifyH("RIGHT")
vendorMarker:SetTextColor(0.61, 0.80, 0.75)
vendorMarker:Hide()
local vendorNotice = label("GameFontHighlightSmall", 18, -92, 345)
vendorNotice:SetTextColor(0.52, 0.88, 0.62)
vendorNotice:Hide()
local quantityArea = guideTexture(0.18, 0.23, 0.28, 0.26, "BORDER")
local quantityGuide = guideTexture(0.56, 0.65, 0.73, 0.22, "ARTWORK")
local priceGuides, dateGuides, dateLabels = {}, {}, {}
for i = 1, 3 do
    priceGuides[i] = guideTexture(0.56, 0.65, 0.73, 0.24, "ARTWORK")
end
for i = 1, LONG_RANGE + 1 do
    dateGuides[i] = guideTexture(0.56, 0.65, 0.73, 0.13, "ARTWORK")
    if i <= LONG_RANGE then
        local text = label("GameFontHighlightSmall", 0, 0, 34)
        text:SetJustifyH("CENTER")
        text:SetTextColor(0.65, 0.69, 0.73)
        text:Hide()
        dateLabels[i] = text
    end
end
local function showRecommendationTooltip(self)
    if not addon.preferences.historyTooltips then return end
    if not recommendation then return end
    GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
    if not recommendation.guidance then
        GameTooltip:AddLine(L.BUY_RECOMMENDATION_TITLE .. " · " .. L.HISTORY_INSUFFICIENT_DATA)
        addon.TooltipHints(GameTooltip, L.HISTORY_MEDIAN_DAYS:format(recommendation.count, recommendation.target),
            L.BUY_RECOMMENDATION_HINT)
        GameTooltip:Show()
        return
    end
    GameTooltip:AddLine(L.BUY_RECOMMENDATION_TITLE .. " · " ..
        (recommendation.vendorPrice and recommendation.guidance
            or addon.RecommendationLabel(recommendation.guidance, recommendation.count)))
    addon.TooltipValue(GameTooltip, recommendation.priceLabel, addon.WholeMoney(recommendation.price))
    if recommendation.vendorPrice then
        addon.TooltipValue(GameTooltip, L.VENDOR_BUY_PRICE, addon.Money(recommendation.vendorPrice))
        addon.TooltipHints(GameTooltip, L.VENDOR_CHEAPER_REASON)
    else
        addon.TooltipValue(GameTooltip, L.HISTORY_MEDIAN, addon.WholeMoney(recommendation.median))
        if recommendation.period then addon.TooltipValue(GameTooltip, L.HISTORY_MEDIAN_PERIOD, recommendation.period) end
        addon.TooltipValue(GameTooltip, L.DEVIATION, recommendation.deviation)
        addon.TooltipHints(GameTooltip, L.BUY_RECOMMENDATION_HINT,
            recommendation.count < recommendation.target
                and L.HISTORY_MEDIAN_DAYS:format(recommendation.count, recommendation.target) or nil)
    end
    GameTooltip:Show()
end

recommendationHover:SetScript("OnEnter", showRecommendationTooltip)
recommendationHover:SetScript("OnLeave", function() GameTooltip:Hide() end)
recommendationHover:SetScript("OnHide", function(self)
    if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
end)

local function showHistoryItemTooltip(self)
    if not addon.preferences.historyTooltips then return end
    if not item then return end
    GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
    GameTooltip:SetItemByID(item)
    GameTooltip:Show()
end
local function hideHistoryItemTooltip(self)
    if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
end
local function searchHistoryItem(_, mouse)
    if mouse ~= "LeftButton" or not item then return end
    if not IsShiftKeyDown() and (not addon.auctionOpen or IsAltKeyDown() or IsControlKeyDown()) then return end
    local message = addon.SearchItem(item)
    if message then addon.ChatMessage(message, "MC -") end
end
for _, target in ipairs({itemButton, itemNameHover}) do
    target.marketcraftHideHistoryHint = true
    target:SetScript("OnEnter", showHistoryItemTooltip)
    target:SetScript("OnLeave", hideHistoryItemTooltip)
    target:SetScript("OnHide", hideHistoryItemTooltip)
    target:SetScript("OnClick", searchHistoryItem)
end
local function timed(label, at, day)
    if not at then return label end
    local localTime = at + addon.ViennaOffset(at)
    return label .. " (" .. addon.FormatScanTime(at, math.floor(localTime / 86400) ~= day) .. ")"
end

local function beginDayTooltip(owner, day)
    GameTooltip:SetOwner(owner, "ANCHOR_CURSOR")
    local timestamp = day * 86400
    local weekday = L.WEEKDAYS[date("!*t", timestamp).wday]
    GameTooltip:AddLine(weekday .. " - " .. addon.FormatHistoryDate(timestamp))
    GameTooltip:AddLine(" ")
end

local function graphColor(texture, key, alpha)
    local rgb = addon.preferences[key]
    texture:SetColorTexture(rgb[1], rgb[2], rgb[3], alpha)
end

local function addRollingPriceTooltip(cell)
    if cell.rollingMedian or cell.rollingSMA then
        GameTooltip:AddLine(" ")
    end
    if cell.rollingMedian then
        addon.TooltipValue(GameTooltip, L.HISTORY_ROLLING_MEDIAN, addon.WholeMoney(cell.rollingMedian))
    end
    if cell.rollingSMA then
        addon.TooltipValue(GameTooltip, ("SMA (%d)"):format(addon.preferences.smaPeriod), addon.WholeMoney(cell.rollingSMA))
    end
end

StaticPopupDialogs.MARKETCRAFT_CONFIRM_PRICE_DAY = {
    text = "%s",
    button1 = YES,
    button2 = CANCEL,
    OnAccept = function(_, action) action() end,
    OnShow = function(self)
        self.marketcraftOriginalStrata = self:GetFrameStrata()
        self:SetFrameStrata("TOOLTIP")
    end,
    OnHide = function(self)
        if self.marketcraftOriginalStrata then
            self:SetFrameStrata(self.marketcraftOriginalStrata)
            self.marketcraftOriginalStrata = nil
        end
    end,
    timeout = 0,
    hideOnEscape = true,
}

local slots = {}
for i = 1, LONG_RANGE do
    local cell = CreateFrame("Button", nil, frame)
    cell:EnableMouse(true)
    cell:SetScript("OnClick", function(self, mouse)
        if mouse ~= "LeftButton" or not self.point or not item or not addon.IsFactionAuctionHouse(addon.lastHouse) then return end
        local id, date, market = item, self.point.day, addon.Market()
        local excluded = self.excluded
        local prompt = excluded and L.HISTORY_INCLUDE_DAY or L.HISTORY_EXCLUDE_DAY
        GameTooltip:Hide()
        StaticPopup_Show("MARKETCRAFT_CONFIRM_PRICE_DAY", prompt:format(addon.FormatHistoryDate(date * 86400)), nil, function()
            addon.SetPriceDayExcluded(market, id, date, not excluded)
            addon.Refresh()
        end)
    end)
    local quantityHover = CreateFrame("Frame", nil, cell)
    quantityHover:EnableMouse(true)
    quantityHover:SetFrameLevel(cell:GetFrameLevel() + 1)
    quantityHover:SetPoint("BOTTOMLEFT")
    quantityHover:SetScript("OnEnter", function(self)
        if not addon.preferences.historyTooltips then return end
        local point = cell.point
        beginDayTooltip(self, point.day)
        local quantityLabel = point.archived and L.ARCHIVE_QUANTITY or L.QUANTITY
        addon.TooltipValue(GameTooltip, timed(quantityLabel, point.lastAt, point.day),
            addon.FormatQuantity(point.available))
        local change = cell.quantityChange
        local text = "—"
        if change then
            local magnitude = math.floor(math.abs(change) + 0.5)
            if change == 0 then text = "0%"
            elseif magnitude == 0 then text = change > 0 and "+<1%" or "−<1%"
            else text = ("%+d%%"):format(change > 0 and magnitude or -magnitude) end
        end
        addon.TooltipValue(GameTooltip, L.PREVIOUS_DAY_CHANGE, text)
        GameTooltip:Show()
    end)
    quantityHover:SetScript("OnLeave", function() GameTooltip:Hide() end)
    cell.quantityHover = quantityHover
    cell.quantityDot = cell:CreateTexture(nil, "OVERLAY")
    cell.quantityLine = frame:CreateLine(nil, "ARTWORK")
    cell.quantityLine:SetThickness(1)
    cell.quantityLine:SetColorTexture(0.54, 0.63, 0.70, 0.58)
    cell.wick = cell:CreateTexture(nil, "ARTWORK")
    cell.body = cell:CreateTexture(nil, "OVERLAY")
    cell.wickLimit = cell:CreateTexture(nil, "OVERLAY")
    cell.wickLimit:SetColorTexture(0.94, 0.79, 0.52, 1)
    cell.wickLimit:Hide()
    cell.lineEdge = frame:CreateLine(nil, "ARTWORK")
    cell.lineEdge:SetThickness(1.7)
    cell.lineEdge:Hide()
    cell.line = frame:CreateLine(nil, "ARTWORK")
    cell.line:SetColorTexture(0.42, 0.8, 0.94, 0.58)
    cell.line:SetThickness(1)
    cell:SetScript("OnEnter", function(self)
        if not addon.preferences.historyTooltips then return end
        local point = self.point
        beginDayTooltip(self, point.day)
        local wickHint = self.wickLimit:IsShown() and L.WICK_LIMIT_HINT
        local exclusionHint = self.excluded and L.HISTORY_DAY_EXCLUDED
        if point.archived then
            GameTooltip:AddLine(L.ARCHIVE_DAY, 0.58, 0.68, 0.84)
            addon.TooltipValue(GameTooltip, L.DAILY_LOW, addon.WholeMoney(point.low))
            addon.TooltipValue(GameTooltip, L.DAILY_HIGH, addon.WholeMoney(point.minHigh))
            addRollingPriceTooltip(self)
            addon.TooltipHints(GameTooltip, wickHint, exclusionHint)
            GameTooltip:Show()
            return
        end
        local preferences = addon.preferences
        local detailed = point.source == 1
        local function addPrice(caption, value, at)
            if value then
                addon.TooltipValue(GameTooltip, timed(caption, preferences.priceTimes and at, point.day), addon.WholeMoney(value))
            end
        end
        local last = detailed and point.close or point.minClose
        addPrice(detailed and L.LATEST_SCAN_AVERAGE or L.LATEST_SCAN, last, point.lastAt)
        if preferences.firstScan then
            addPrice(L.FIRST_SCAN, detailed and point.open or point.minOpen, point.firstAt)
        end
        addPrice(L.DAILY_LOW, point.low, point.lowAt)
        addPrice(L.DAILY_HIGH, detailed and point.high or point.minHigh,
            detailed and point.highAt or point.minHighAt)
        if preferences.dailyAverage and point.weight and point.weight > 0 then
            addPrice(detailed and L.DAILY_AVG or L.EST_DAILY_AVG, point.sum / point.weight)
        end
        addRollingPriceTooltip(self)
        addon.TooltipHints(GameTooltip, wickHint, exclusionHint)
        GameTooltip:Show()
    end)
    cell:SetScript("OnLeave", function() GameTooltip:Hide() end)
    slots[i] = cell
end

local saleText = label("GameFontHighlightSmall", 0, 0, 315)
saleText:ClearAllPoints()
saleText:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -40, -50)
saleText:SetJustifyH("RIGHT")
saleText:SetWordWrap(false)
local saleHover = CreateFrame("Frame", nil, frame)
saleHover:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -40, -51)
saleHover:EnableMouse(true)

local sale, saleStatus, saleExpiresAt

local function saleTitle()
    local guidance = saleStatus and L[saleStatus]
        or sale.guidance and addon.RecommendationLabel(sale.guidance, sale.count)
        or L.HISTORY_INSUFFICIENT_DATA
    return L.SELL_RECOMMENDATION_TITLE .. " · " .. guidance
end

local function showSaleTooltip(self)
    if not addon.preferences.historyTooltips or not (sale or saleStatus) then return end
    GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
    GameTooltip:AddLine(saleTitle())
    if not sale then
        addon.TooltipHints(GameTooltip,
            saleStatus == "SALE_NO_BUYOUT" and L.SALE_NO_BUYOUT_HINT or L.SALE_SEARCH_HINT)
        GameTooltip:Show()
        return
    end
    if sale.median then
        addon.TooltipValue(GameTooltip, L.HISTORY_MEDIAN, addon.WholeMoney(sale.median))
    end
    addon.TooltipValue(GameTooltip, L.SALE_LOWEST_QUANTITY, addon.FormatQuantity(sale.cheapest))
    addon.TooltipValue(GameTooltip, L.SALE_ESTIMATED_DAILY,
        sale.salesPerDay and "≈ " .. addon.FormatQuantity(math.floor(sale.salesPerDay + 0.5)) or L.SALE_DEMAND_UNKNOWN)
    if sale.deviation then addon.TooltipValue(GameTooltip, L.DEVIATION, sale.deviation) end
    addon.TooltipHints(GameTooltip,
        sale.count < sale.target and L.HISTORY_MEDIAN_DAYS:format(sale.count, sale.target) or nil,
        sale.salesPerDay and L.SALE_DEMAND_HINT or L.SALE_DEMAND_MISSING_HINT)
    GameTooltip:Show()
end

local function hideSaleTooltip(self)
    if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
end

local function refreshSale(decoded)
    local visible = addon.preferences.showHistorySaleRecommendation
    saleText:SetShown(visible)
    saleHover:SetShown(visible)
    if not visible then
        sale, saleStatus, saleExpiresAt = nil, nil, nil
        return
    end
    sale, saleStatus, saleExpiresAt = addon.SaleAssessment(item, decoded)
    saleText:SetText(saleTitle())
    local red, green, blue = 0.76, 0.79, 0.83
    if sale and sale.guidance == L.SALE_ATTRACTIVE_PRICE then
        red, green, blue = 0.64, 0.80, 0.68
    elseif sale and sale.guidance == L.WAIT then
        red, green, blue = 0.84, 0.74, 0.58
    end
    saleText:SetTextColor(red, green, blue)
    saleHover:SetSize(math.min(saleText:GetStringWidth(), saleText:GetWidth()) + 4, 16)
    if GameTooltip:IsOwned(saleHover) then
        if addon.preferences.historyTooltips then showSaleTooltip(saleHover)
        else GameTooltip:Hide() end
    end
end

saleHover:SetScript("OnEnter", showSaleTooltip)
saleHover:SetScript("OnLeave", hideSaleTooltip)
saleHover:SetScript("OnHide", hideSaleTooltip)
local vendorNoticeExpiresAt
local quoteElapsed = 0
frame:SetScript("OnUpdate", function(_, elapsed)
    if not saleExpiresAt and not vendorNoticeExpiresAt then return end
    quoteElapsed = quoteElapsed + elapsed
    if quoteElapsed < 1 then return end
    quoteElapsed = 0
    local now = GetServerTime()
    if saleExpiresAt and now >= saleExpiresAt then refreshSale() end
    if vendorNoticeExpiresAt and now >= vendorNoticeExpiresAt then
        vendorNoticeExpiresAt = nil
        vendorNotice:Hide()
    end
end)

local function place(texture, x, y, width, height)
    texture:ClearAllPoints()
    texture:SetPoint("BOTTOMLEFT", x, y)
    texture:SetSize(width, height)
end

local craftText = label("GameFontHighlightSmall", 0, 0, 315)
craftText:ClearAllPoints()
craftText:SetPoint("BOTTOMRIGHT", vendorMarker, "BOTTOMRIGHT")
craftText:SetJustifyH("RIGHT")
local craftHover = CreateFrame("Frame", nil, frame)
craftHover:SetPoint("TOPRIGHT", craftText, "TOPRIGHT", 2, 1)
craftHover:EnableMouse(true)
local craftComparison, craftLimited
craftHover:SetScript("OnEnter", function(self)
    if not addon.preferences.historyTooltips then return end
    GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
    GameTooltip:AddLine(L.CRAFT_COMPARE_LABEL)
    if not craftComparison then
        addon.TooltipHint(GameTooltip, L.MATERIAL_TIER_CAP)
        GameTooltip:Show()
        return
    end
    local quantity = craftComparison.quantity
    local suffix = quantity > 1 and (" ×%d"):format(quantity) or ""
    addon.TooltipValue(GameTooltip, L.CRAFT_COMPARE_AUCTION .. suffix,
        addon.Money(craftComparison.buy))
    addon.TooltipValue(GameTooltip, L.CRAFT_COMPARE_TOTAL .. suffix,
        addon.Money(craftComparison.cost))
    local difference = craftComparison.buy - craftComparison.cost
    local sign = difference < 0 and "-" or difference > 0 and "+" or ""
    addon.TooltipValue(GameTooltip, L.DEVIATION, sign .. addon.Money(math.abs(difference)))
    if craftLimited then addon.TooltipHint(GameTooltip, L.MATERIAL_TIER_CAP) end
    local scanAt = addon.Positive(addon.Market().at)
    local scanTime = scanAt and addon.FormatScanTime(scanAt, true)
    if scanTime then
        addon.TooltipHints(GameTooltip, L.LAST_SCAN_PRICE .. " (" .. scanTime .. ")")
    end
    GameTooltip:Show()
end)
craftHover:SetScript("OnLeave", hideSaleTooltip)
craftHover:SetScript("OnHide", hideSaleTooltip)

local houseOrder = {"Alliance", "Horde", "Neutral"}
local houseLabels = {Alliance = "HOUSE_ALLIANCE", Horde = "HOUSE_HORDE", Neutral = "HOUSE_NEUTRAL"}
local housePanel = CreateFrame("Frame", nil, frame, "BackdropTemplate")
housePanel:SetSize(plotWidth, 116)
housePanel:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", plotLeft, 39)
housePanel:SetFrameLevel(frame:GetFrameLevel() + 8)
housePanel:SetBackdrop(frame:GetBackdrop())
housePanel:SetBackdropColor(0.055, 0.075, 0.10, 1)
housePanel:SetBackdropBorderColor(0.35, 0.48, 0.55)
housePanel:EnableMouse(true)
housePanel:Hide()

local houseToggle = CreateFrame("Button", nil, frame)
houseToggle:SetSize(iconButtonSize, iconButtonSize)
houseToggle:SetPoint("BOTTOMRIGHT", frame, "BOTTOMLEFT", plotLeft + plotWidth, 10)
houseToggle:SetNormalTexture("Interface\\Icons\\INV_Misc_Coin_01")
local coin = houseToggle:GetNormalTexture()
coin:ClearAllPoints()
coin:SetPoint("TOPLEFT", 1, -1)
coin:SetPoint("BOTTOMRIGHT", -1, 1)
local coinIdleAlpha = 0.65
coin:SetAlpha(coinIdleAlpha)
houseToggle:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
houseToggle:SetScript("OnEnter", function(self)
    coin:SetAlpha(1)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(L.HOUSE_COMPARE_TITLE)
    GameTooltip:Show()
end)
local function resetHouseToggle(self)
    coin:SetAlpha(coinIdleAlpha)
    if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
end
houseToggle:SetScript("OnLeave", resetHouseToggle)
houseToggle:SetScript("OnHide", resetHouseToggle)
houseToggle:SetScript("OnClick", function()
    housePanel:SetShown(not housePanel:IsShown())
    addon.RefreshAuctionHouseComparison()
end)
frame:HookScript("OnHide", function() housePanel:Hide() end)

local houseHeadings, houseRows = {}, {}
for column, x in ipairs({12, 96, 182, 240, 351}) do
    local heading = housePanel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    heading:SetPoint("TOPLEFT", x, -14)
    houseHeadings[column] = heading
    for row = 1, #houseOrder do
        houseRows[row] = houseRows[row] or {}
        local cell = housePanel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        cell:SetPoint("TOPLEFT", x, -18 - row * 22)
        houseRows[row][column] = cell
    end
end

function addon.RefreshAuctionHouseComparison()
    if not item or not housePanel:IsVisible() then return end
    local reference = addon.IsFactionAuctionHouse(addon.lastHouse) and addon.lastHouse or addon.playerHouse
    local referencePrice = addon.AuctionHouseScanQuote(item, reference)
    if not referencePrice then
        for _, house in ipairs(houseOrder) do
            referencePrice = addon.AuctionHouseScanQuote(item, house)
            if referencePrice then
                reference = house
                break
            end
        end
    end
    houseHeadings[1]:SetText(L.HOUSE_COMPARE_HOUSE)
    houseHeadings[2]:SetText(L.UNIT_SALE_PRICE)
    houseHeadings[3]:SetText(L.HOUSE_COMPARE_QUANTITY)
    houseHeadings[4]:SetText(L.HOUSE_COMPARE_SCAN)
    houseHeadings[5]:SetText(referencePrice and L.HOUSE_COMPARE_DELTA:format(L[houseLabels[reference]]) or "")
    for index, house in ipairs(houseOrder) do
        local price, quantity, at = addon.AuctionHouseScanQuote(item, house)
        local row = houseRows[index]
        row[1]:SetText(L[houseLabels[house]])
        row[2]:SetText(price and addon.Money(price) or "—")
        row[3]:SetText(quantity and addon.FormatQuantity(quantity) or (at and "0" or "—"))
        row[4]:SetText(at and addon.FormatScanTime(at, true) or "—")
        local delta = "—"
        if price and referencePrice and house ~= reference then
            local difference = price - referencePrice
            local money = addon.Money(difference)
            delta = ("%s%s (%+.0f%%)"):format(difference > 0 and money ~= "" and "+" or "",
                money ~= "" and money or "0", 100 * difference / referencePrice)
        end
        row[5]:SetText(delta)
    end
end

function addon.RefreshHistory()
    if not item or not frame:IsShown() then return end
    local showHouseComparison = addon.preferences.showAuctionHouseComparison
    houseToggle:SetShown(showHouseComparison)
    if not showHouseComparison then housePanel:Hide() end
    addon.RefreshAuctionHouseComparison()
    refreshUsage(item)
    local comparison, hasRecipe, limited
    if addon.preferences.showCraftComparison then
        comparison, hasRecipe, limited = addon.CraftComparison(item)
    end
    craftComparison, craftLimited = comparison, limited
    local caption = limited and L.MATERIAL_TIER_CAP_SHORT or hasRecipe and L.CRAFT_COMPARE_UNAVAILABLE or ""
    if comparison then
        local difference = comparison.buy - comparison.cost
        caption = difference > 0 and L.CRAFT_COMPARE_MAKE_CHEAPER
            or difference < 0 and L.CRAFT_COMPARE_BUY_CHEAPER or L.CRAFT_COMPARE_SAME_COST
    end
    craftText:SetText(caption)
    craftHover:SetSize(craftText:GetStringWidth() + 4, 14)
    craftHover:SetShown(comparison ~= nil or limited == true)
    craftText:ClearAllPoints()
    craftText:SetPoint("BOTTOMRIGHT", vendorMarker, "BOTTOMRIGHT")
    local decoded = addon.History(item, days == 7 and 20 or 30)
    refreshSale(decoded)
    local graphHistory = addon.VisibleHistory(item, days == 7 and days or 30, false, decoded)
    local points = days == 7 and graphHistory or addon.HistoryWindow(graphHistory, days)
    local included = addon.PriceAnalysisHistory(item, points)
    if comparePanel:IsShown() then comparePanel:Refresh(included) end
    local excluded = addon.ExcludedPriceDays(item)
    local latest = points[#points]
    local _, available = addon.ScanQuote(item)
    local scanPrice, _, _, quoteAt, source = addon.LatestPrice(item)
    local scanAt = addon.Market().at
    local priceLabel = (source == "auctionator" or source == "search") and L.UNIT_SALE_PRICE or L.LAST_SCAN_PRICE
    local vendor = addon.Positive(select(11, C_Item.GetItemInfo(item)))
    vendorNoticeExpiresAt = nil
    if source ~= "auctionator" and vendor and scanPrice and scanPrice < vendor and quoteAt and quoteAt > 0
        and GetServerTime() - quoteAt < 900 then
        vendorNoticeExpiresAt = quoteAt + 900
        vendorNotice:SetText(L.HISTORY_BELOW_VENDOR:format(addon.Money(vendor)))
    end
    vendorNotice:SetShown(vendorNoticeExpiresAt ~= nil)
    local referenceMedian, count, target, firstDay, lastDay
    if scanPrice and quoteAt then
        referenceMedian, count, target, firstDay, lastDay = addon.PriorPriceMedian(item, quoteAt, decoded)
    end
    local referencePeriod = addon.FormatMedianPeriod(firstDay, lastDay)
    local fresh = quoteAt and GetServerTime() - quoteAt <= 86400
    local median, cheaperVendor
    if addon.preferences.showHistoryBuyRecommendation and scanPrice and quoteAt then
        local vendorPrice = fresh and addon.VendorBuyPrice(item)
        if vendorPrice and vendorPrice < scanPrice then
            cheaperVendor = vendorPrice
        elseif fresh then
            median = referenceMedian
        end
    end
    if median or cheaperVendor then
        local ratio = median and scanPrice / median
        local guidance = cheaperVendor and L.BUY_FROM_VENDOR or addon.PriceRecommendation(ratio)
        local deviation = ratio and addon.FormatPriceDeviation((ratio - 1) * 100) or ""
        recommendation = { price = scanPrice, median = median, count = count, target = target, period = referencePeriod,
            guidance = guidance, deviation = deviation, priceLabel = priceLabel, vendorPrice = cheaperVendor }
        recommendationText:SetText(L.BUY_RECOMMENDATION_TITLE .. " · " .. addon.RecommendationLabel(guidance, count))
        recommendationHover:SetSize(recommendationText:GetStringWidth() + 4, 17)
        recommendationHover:Show()
        if GameTooltip:IsOwned(recommendationHover) then showRecommendationTooltip(recommendationHover) end
        local red, green, blue = 0.76, 0.79, 0.83
        if guidance == L.BUY then
            red, green, blue = 0.64, 0.80, 0.68
        elseif guidance == L.WAIT or cheaperVendor then
            red, green, blue = 0.84, 0.74, 0.58
        end
        recommendationText:SetTextColor(red, green, blue)
    else
        recommendation = nil
        recommendationText:SetText("")
        if addon.preferences.showHistoryBuyRecommendation and count and count < 3 then
            recommendation = {count = count, target = target}
            recommendationText:SetText(L.BUY_RECOMMENDATION_TITLE .. " · " .. L.HISTORY_INSUFFICIENT_DATA)
            recommendationText:SetTextColor(0.65, 0.69, 0.73)
            recommendationHover:SetSize(recommendationText:GetStringWidth() + 4, 17)
            recommendationHover:Show()
            if GameTooltip:IsOwned(recommendationHover) then showRecommendationTooltip(recommendationHover) end
        else
            recommendationHover:Hide()
        end
    end
    scanPriceText:SetText(scanPrice and (priceLabel .. ": " .. addon.WholeMoney(scanPrice))
        or source == "search" and L.SEARCH_NO_BUYOUT
        or quoteAt and L.NO_BUYOUT or L.NO_CURRENT_PRICES)
    local priceWidth = math.min(320, scanPriceText:GetStringWidth())
    searchPriceHover:SetSize(priceWidth, 16)
    searchPriceHover:SetShown(source == "search" and scanPrice ~= nil and addon.preferences.historyTooltips)
    local leftHeaderWidth = historyWidth - 103 - priceWidth
    title:SetWidth(leftHeaderWidth)
    itemIcon:SetTexture(addon.ItemIcon(item))
    local name = addon.ShortItemName(item)
    itemNameMeasure:SetText(name)
    local red, green, blue = addon.QualityColor(item)
    title:SetText(("|cff%02x%02x%02x%s|r %s"):format(
        math.floor(red * 255 + 0.5), math.floor(green * 255 + 0.5),
        math.floor(blue * 255 + 0.5), name, L.HISTORY_TITLE))
    itemNameHover:SetSize(math.min(leftHeaderWidth, itemNameMeasure:GetStringWidth()), title:GetStringHeight())
    for _, cell in ipairs(slots) do
        cell:Hide()
        cell.line:Hide()
        cell.lineEdge:Hide()
        cell.quantityLine:Hide()
    end
    quantityText:SetText("")
    quantityMax:SetText("")
    highText:SetText("")
    middleText:SetText("")
    lowText:SetText("")
    priceArea:Hide()
    vendorGuide:Hide()
    vendorMarker:Hide()
    quantityArea:Hide()
    quantityGuide:Hide()
    for _, guide in ipairs(priceGuides) do guide:Hide() end
    for _, guide in ipairs(dateGuides) do guide:Hide() end
    for _, text in ipairs(dateLabels) do text:Hide() end
    legend:SetText(days == 7 and L.CANDLE_LEGEND or L.LINE_LEGEND:format(addon.preferences.smaPeriod))
    if not latest then
        medianFooter:Hide()
        summary:SetWidth(370)
        summary:SetText(addon.IsFactionAuctionHouse(addon.lastHouse) and L.NO_HISTORY or L.FACTION_AH_ONLY)
        help:ClearAllPoints()
        help:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -54, -371)
        help:SetJustifyH("RIGHT")
        help:SetWidth(250)
        help:SetText(addon.IsFactionAuctionHouse(addon.lastHouse) and L.HISTORY_HELP or "")
        return
    end
    local scanSummary = ""
    if available and scanAt and scanAt > 0 then
        local scanDate = addon.FormatScanTime(scanAt, true)
        scanSummary = L.LAST_SCAN_QUANTITY:format(scanDate, L.PRICE_QUANTITY:format(addon.FormatQuantity(available)))
    elseif available then
        scanSummary = L.LISTED_PREFIX .. addon.FormatQuantity(available)
    end
    local windowMedian, firstVisibleDay, lastVisibleDay = addon.HistoryWindowMedian(included)
    summary:SetWidth(historyWidth - 36)
    summary:SetText(scanSummary)
    if windowMedian then
        local prefix = scanSummary ~= "" and "·    " or ""
        local period = " (" .. addon.FormatMedianPeriod(firstVisibleDay, lastVisibleDay) .. ")"
        medianFooterText:SetText(prefix .. L.HISTORY_WINDOW_MEDIAN .. ": " .. addon.WholeMoney(windowMedian) .. period)
        medianFooter:ClearAllPoints()
        medianFooter:SetPoint("TOPLEFT", frame, "TOPLEFT", 18 + summary:GetStringWidth() + (prefix ~= "" and 9 or 0), -371)
        medianFooter:SetSize(medianFooterText:GetStringWidth(), 15)
        medianFooter:Show()
    else
        medianFooter:Hide()
    end
    help:SetText("")
    local round = addon.DisplayCopper
    local lineHistory = days ~= 7 and addon.PriceAnalysisHistory(item, graphHistory)
    local rollingMedians = lineHistory and addon.RollingLowMedians(addon.HistoryWindow(lineHistory, 20))
    local rollingSMAs = lineHistory and addon.RollingLowSMA(lineHistory, addon.preferences.smaPeriod)
    local low, high, maxQuantity = math.huge, 0, 0
    local secondHigh, bodyHigh = 0, 0
    local candleHighs = {}
    local scalePoints = #included > 0 and included or points
    for _, point in ipairs(scalePoints) do
        if #included > 0 then maxQuantity = math.max(maxQuantity, point.available or 0) end
        if days == 7 then
            local detailed = point.source == 1
            local minimum = round(point.low)
            local peak = round(detailed and point.high or point.minHigh or point.low)
            candleHighs[point.day] = peak
            low = math.min(low, minimum)
            bodyHigh = math.max(bodyHigh, minimum,
                round((detailed and point.open or point.minOpen) or point.low),
                round((detailed and point.close or point.minClose) or point.low))
            secondHigh = math.max(secondHigh, math.min(peak, high))
            high = math.max(high, peak)
        else
            local value = round(point.low)
            local sma = rollingSMAs[point.day]
            local smaValue = sma and round(sma) or value
            low, high = math.min(low, value, smaValue), math.max(high, value, smaValue)
        end
    end
    local referenceHigh = math.max(secondHigh, bodyHigh)
    if days == 7 and #included >= 4 and referenceHigh > 0 and high * 100 > referenceHigh * addon.preferences.wickRatio then
        high = round(referenceHigh * 1.15)
    end
    local vendorRange = addon.preferences.historyVendorRange
    local vendorPrice
    if days == 7 and vendorRange > 0 and #included > 0 then
        local latestIncluded = included[#included]
        local chartPrice = latestIncluded.minClose or latestIncluded.close or latestIncluded.low
        if vendor and math.abs(chartPrice - vendor) * 100 <= vendor * vendorRange then
            vendorPrice = vendor
            local marked = round(vendor)
            low, high = math.min(low, marked), math.max(high, marked)
        end
    end
    local range = high - low
    local width = plotWidth / days
    local priceInset = priceBottom - quantityBottom
    local today = math.floor(GetServerTime() / 86400)
    place(priceArea, plotLeft, priceBottom, plotWidth, priceHeight)
    priceArea:Show()
    for i, guide in ipairs(priceGuides) do
        if range > 0 or i == 2 then
            place(guide, plotLeft, priceBottom + (i - 1) * priceHeight / 2, plotWidth, 1)
            guide:Show()
        end
    end
    middleText:SetText(addon.WholeMoney(low + range / 2))
    if range > 0 then
        highText:SetText(addon.WholeMoney(high))
        lowText:SetText(addon.WholeMoney(low))
    end
    if maxQuantity > 0 then
        place(quantityArea, plotLeft, quantityBottom, plotWidth, quantityHeight + 4)
        quantityArea:Show()
        place(quantityGuide, plotLeft, quantityBottom, plotWidth, 1)
        quantityGuide:Show()
        quantityText:SetText(L.QUANTITY)
        quantityMax:SetText("Max. " .. addon.FormatQuantity(maxQuantity))
    end
    local gridBottom = maxQuantity > 0 and quantityBottom or priceBottom
    for i = 1, days + 1 do
        local x = plotLeft + (i - 1) * width
        local guide = dateGuides[i]
        place(guide, x, gridBottom, 1, priceBottom + priceHeight - gridBottom)
        guide:Show()
        if i <= days and (days == 7 or i == days or (i % 2 == 1 and i < days - 1)) then
            local text = dateLabels[i]
            text:ClearAllPoints()
            text:SetPoint("TOP", frame, "BOTTOMLEFT", x + width / 2, quantityBottom - 5)
            local timestamp = (today - days + i) * 86400
            text:SetText(days == 7 and L.WEEKDAYS[date("!*t", timestamp).wday] or addon.FormatHistoryDate(timestamp))
            text:Show()
        end
    end
    local function y(value)
        if range == 0 then return priceHeight / 2 end
        return priceHeight * (math.max(low, math.min(round(value), high)) - low) / range
    end
    if vendorPrice then
        local thickness = addon.preferences.vendorLineWidth
        local overhang = 6
        place(vendorGuide, plotLeft - overhang, priceBottom + y(vendorPrice) + (1 - thickness) / 2,
            plotWidth + 2 * overhang, thickness)
        graphColor(vendorGuide, "vendorLine", 0.85)
        vendorGuide:Show()
        vendorMarker:SetText(L.HISTORY_VENDOR_PRICE .. ": " .. addon.WholeMoney(vendorPrice))
        vendorMarker:SetShown(caption == "")
    end
    local function placePriceMark(texture, x, bottom, markWidth, markHeight)
        bottom = math.max(0, math.min(bottom, priceHeight - markHeight))
        place(texture, x, priceInset + bottom, markWidth, markHeight)
    end
    local prefs = addon.preferences
    local priceSize, quantitySize = prefs.pricePointSize, prefs.quantityPointSize
    local lastPriceDay, lastX, lastY
    local lastQuantityDay, lastQuantityX, lastQuantityY, lastQuantity, lastQuantityArchived
    for index, point in ipairs(points) do
        local cell = slots[index]
        local x = plotLeft + (days - 1 - (today - point.day)) * width
        cell.point = point
        cell.excluded = excluded and excluded[point.day]
        cell.rollingMedian = rollingMedians and rollingMedians[point.day]
        cell.rollingSMA = rollingSMAs and rollingSMAs[point.day]
        cell:ClearAllPoints()
        cell:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", x, quantityBottom)
        cell:SetSize(width, 176 + priceInset)
        local quantity = not cell.excluded and point.available or nil
        local hasPreviousDay = lastQuantityDay == point.day - 1 and lastQuantityArchived == point.archived
        cell.quantityChange = quantity and hasPreviousDay and lastQuantity > 0
            and (quantity - lastQuantity) / lastQuantity * 100 or nil
        cell.quantityHover:SetSize(width, quantityHeight + 4)
        cell.quantityHover:SetShown(quantity ~= nil)
        cell.quantityDot:SetShown(quantity ~= nil)
        if quantity then
            local mid = x + width * 0.5
            local height = quantityHeight * quantity / math.max(1, maxQuantity)
            local plotY = quantityBottom + height
            if point.archived then graphColor(cell.quantityDot, "archiveQuantity", 0.7)
            else graphColor(cell.quantityDot, "quantityPoint", 0.7) end
            place(cell.quantityDot, (width - quantitySize) / 2, height + 1.5 - quantitySize / 2, quantitySize, quantitySize)
            if lastQuantityDay and lastQuantityArchived == point.archived then
                graphColor(cell.quantityLine, hasPreviousDay and "quantityLine" or "estimatedQuantityLine", 0.58)
                cell.quantityLine:SetThickness(prefs.quantityLineWidth)
                cell.quantityLine:SetStartPoint("BOTTOMLEFT", frame, lastQuantityX, lastQuantityY)
                cell.quantityLine:SetEndPoint("BOTTOMLEFT", frame, mid, plotY + 1.5)
                cell.quantityLine:Show()
            end
            lastQuantityDay, lastQuantityX, lastQuantityY = point.day, mid, plotY + 1.5
            lastQuantity, lastQuantityArchived = quantity, point.archived
        end
        if days ~= 7 then
            cell.wick:Hide()
            graphColor(cell.body, point.archived and "archivePoint" or "candleMinimum", 1)
            placePriceMark(cell.body, (width - priceSize) / 2, y(point.low) - priceSize / 2, priceSize, priceSize)
            if cell.rollingSMA then
                local mid, plotY = x + width * 0.5, priceBottom + y(cell.rollingSMA)
                if lastPriceDay then
                    local color = lastPriceDay == point.day - 1 and "averagePoint" or "estimatedSMALine"
                    cell.line:SetThickness(prefs.medianLineWidth)
                    cell.lineEdge:SetThickness(prefs.medianLineWidth + 0.7)
                    graphColor(cell.lineEdge, color, 0.16)
                    graphColor(cell.line, color, 0.58)
                    for _, line in ipairs({cell.lineEdge, cell.line}) do
                        line:SetStartPoint("BOTTOMLEFT", frame, lastX, lastY)
                        line:SetEndPoint("BOTTOMLEFT", frame, mid, plotY)
                        line:Show()
                    end
                end
                lastPriceDay, lastX, lastY = point.day, mid, plotY
            end
        elseif point.archived then
            local bottom = y(point.low)
            graphColor(cell.body, "archivePoint", 0.9)
            placePriceMark(cell.body, width * 0.5 - priceSize * 0.75, bottom - priceSize / 2, priceSize * 1.5, priceSize)
            cell.wick:SetShown(point.minHigh > point.low)
            if cell.wick:IsShown() then
                graphColor(cell.wick, "archivePoint", 0.75)
                placePriceMark(cell.wick, width * 0.5 - 1, bottom, 2, math.max(1, y(point.minHigh) - bottom))
            end
        elseif point.source ~= 1 and point.minOpen then
            local lower = math.min(y(point.minOpen), y(point.minClose))
            local height = math.abs(y(point.minOpen) - y(point.minClose))
            graphColor(cell.wick, "wickMinimum", 1)
            placePriceMark(cell.wick, width * 0.5 - 1, y(point.low), 2, math.max(2, y(point.minHigh) - y(point.low)))
            graphColor(cell.body, "candleMinimum", 1)
            placePriceMark(cell.body, width * 0.33, lower, width * 0.34, math.max(4, height))
            cell.wick:Show()
        elseif point.source ~= 1 then
            cell.wick:Hide()
            graphColor(cell.body, "candleMinimum", 1)
            local pointHeight = priceSize * 1.25
            placePriceMark(cell.body, width * 0.5 - priceSize * 0.75, y(point.low) + 0.5 - pointHeight / 2, priceSize * 1.5, pointHeight)
        else
            local lower = math.min(y(point.open), y(point.close))
            local height = math.abs(y(point.open) - y(point.close))
            graphColor(cell.wick, "wickDetailed", 1)
            placePriceMark(cell.wick, width * 0.5 - 1, y(point.low), 2, math.max(2, y(point.high) - y(point.low)))
            if point.close >= point.open then graphColor(cell.body, "candleUp", 1)
            else graphColor(cell.body, "candleDown", 1) end
            placePriceMark(cell.body, width * 0.33, lower, width * 0.34, math.max(4, height))
            cell.wick:Show()
        end
        if cell.excluded then
            cell.body:SetColorTexture(0.61, 0.61, 0.61, 0.65)
            cell.wick:SetColorTexture(0.61, 0.61, 0.61, 0.65)
        end
        local candleHigh = candleHighs[point.day]
        local clipped = candleHigh and candleHigh > high
        cell.wickLimit:SetShown(clipped == true)
        if clipped then
            graphColor(cell.wickLimit, "wickClipped", 1)
            place(cell.wickLimit, width * 0.5 - 4, priceInset + priceHeight - 2, 8, 2)
        end
        cell:Show()
    end
end

local candlesButton = button(L.CANDLE_BUTTON, rangeButtonLeft, function() days = 7; addon.RefreshHistory() end)
local lineButton = button(L.LINE_BUTTON, 129, function() days = LONG_RANGE; addon.RefreshHistory() end)

local alertDialog
local alertButton = CreateFrame("Button", "MarketcraftPriceAlertButton", frame)
alertButton:SetSize(iconButtonSize, iconButtonSize)
alertButton:SetPoint("TOPRIGHT", frame, "TOPLEFT", plotLeft + plotWidth, -65)
alertButton:RegisterForClicks("LeftButtonUp", "RightButtonUp")
local bell = alertButton:CreateTexture(nil, "ARTWORK")
bell:SetTexture(addon.priceAlertBellTexture)
bell:SetAllPoints()
local bellGlow = alertButton:CreateTexture(nil, "OVERLAY")
bellGlow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
bellGlow:SetPoint("CENTER")
bellGlow:SetSize(33, 33)
bellGlow:SetBlendMode("ADD")
bellGlow:SetVertexColor(0.35, 0.85, 0.38, 0.58)
bellGlow:Hide()
alertButton:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
alertButton:SetScript("OnClick", function(self, mouseButton)
    if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    if mouseButton == "RightButton" then
        if addon.PriceAlert(item) then
            addon.SetPriceAlert(item)
            alertDialog:Hide()
            addon.UpdatePriceAlertNotice(item)
        end
        return
    end
    comparePanel:Hide()
    alertDialog:Open(item)
end)
alertButton:SetScript("OnEnter", function(self)
    if not addon.preferences.historyTooltips then return end
    local rule = addon.PriceAlert(item)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine(rule and L.PRICE_ALERT_ACTIVE or L.PRICE_ALERT)
    if rule then
        local direction = rule.direction == "below" and L.PRICE_ALERT_BELOW or L.PRICE_ALERT_ABOVE
        local money = GetMoneyString or addon.Money
        addon.TooltipValue(GameTooltip, direction, money(rule.target))
    end
    GameTooltip:Show()
end)
local function hideAlertTooltip(self)
    if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
end
alertButton:SetScript("OnLeave", hideAlertTooltip)
alertButton:SetScript("OnHide", hideAlertTooltip)

local alertNotice = CreateFrame("Button", "MarketcraftPriceAlertNotice", frame)
alertNotice:SetSize(22, 23)
local compareButton = CreateFrame("Button", nil, frame)
compareButton:SetSize(iconButtonSize, iconButtonSize)
compareButton:SetPoint("RIGHT", alertButton, "LEFT", -compareButtonGap, 0)
compareButton:SetNormalTexture("Interface\\Icons\\INV_Misc_Spyglass_01")
compareButton:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
compareButton:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
    GameTooltip:AddLine(L.HISTORY_COMPARE_TITLE)
    GameTooltip:Show()
end)
compareButton:SetScript("OnLeave", hideAlertTooltip)
compareButton:SetScript("OnHide", hideAlertTooltip)
alertNotice:SetPoint("RIGHT", compareButton, "LEFT", -3, 0)
local noticeMark = alertNotice:CreateTexture(nil, "ARTWORK")
noticeMark:SetTexture("Interface\\GossipFrame\\AvailableQuestIcon")
noticeMark:SetSize(20, 20)
noticeMark:SetPoint("CENTER")
alertNotice:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
alertNotice:Hide()
alertNotice:SetScript("OnEnter", function(self)
    if not addon.preferences.historyTooltips then return end
    local notice = addon.PriceAlertNotice(item)
    if not notice then return end
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    local money = GetMoneyString or addon.Money
    GameTooltip:AddLine(L.PRICE_ALERT_TRIGGERED)
    GameTooltip:AddLine(notice.below and L.PRICE_ALERT_TRIGGER_BELOW or L.PRICE_ALERT_TRIGGER_ABOVE, 1, 1, 1, true)
    addon.TooltipValue(GameTooltip, L.PRICE_ALERT_FOUND_PRICE, money(math.floor(notice.price + 0.5)))
    addon.TooltipValue(GameTooltip, L.PRICE_ALERT_TARGET_PRICE, money(notice.target))
    GameTooltip:Show()
end)
alertNotice:SetScript("OnLeave", hideAlertTooltip)
alertNotice:SetScript("OnHide", hideAlertTooltip)
alertNotice:SetScript("OnClick", function(self)
    addon.AcknowledgePriceAlert(item)
    hideAlertTooltip(self)
    addon.UpdatePriceAlertNotice(item)
end)

function addon.UpdatePriceAlertNotice(id)
    if addon.RefreshFavoriteAlerts then addon.RefreshFavoriteAlerts() end
    if id and id ~= item then return end
    id = item
    local active = addon.PriceAlert(item) ~= nil
    bell:SetAlpha(active and 1 or 0.65)
    bellGlow:SetShown(active)
    alertNotice:SetShown(id ~= nil and addon.PriceAlertNotice(id) ~= nil)
end

alertDialog = CreateFrame("Frame", nil, frame, "BackdropTemplate")
alertDialog:SetSize(220, 136)
alertDialog:SetPoint("TOPRIGHT", alertButton, "BOTTOMRIGHT", -2, -4)
alertDialog:SetFrameLevel(frame:GetFrameLevel() + 20)
alertDialog:SetBackdrop(frame:GetBackdrop())
alertDialog:SetBackdropColor(0.055, 0.075, 0.10, 1)
alertDialog:SetBackdropBorderColor(0.35, 0.48, 0.55)
alertDialog:EnableMouse(true)
alertDialog:Hide()
local alertClose = CreateFrame("Button", nil, alertDialog, "UIPanelCloseButton")
alertClose:SetSize(24, 24)
alertClose:SetPoint("TOPRIGHT", -3, -3)
local alertHistoryButton = CreateFrame("Button", nil, alertDialog)
alertHistoryButton:SetSize(18, 18)
alertHistoryButton:SetPoint("RIGHT", alertClose, "LEFT", -5, 0)
alertHistoryButton:SetNormalTexture("Interface\\Icons\\INV_Misc_PocketWatch_01")
alertHistoryButton:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")

local alertHistoryPanel = CreateFrame("Frame", nil, alertDialog, "BackdropTemplate")
alertHistoryPanel:SetWidth(255)
alertHistoryPanel:SetPoint("TOPRIGHT", alertDialog, "TOPLEFT", -5, 0)
alertHistoryPanel:SetFrameLevel(alertDialog:GetFrameLevel() + 1)
alertHistoryPanel:SetClampedToScreen(true)
alertHistoryPanel:EnableMouse(true)
alertHistoryPanel:SetBackdrop(alertDialog:GetBackdrop())
alertHistoryPanel:SetBackdropColor(0.055, 0.075, 0.10, 1)
alertHistoryPanel:SetBackdropBorderColor(0.35, 0.48, 0.55)
alertHistoryPanel:Hide()

local historyTitle = alertHistoryPanel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
historyTitle:SetPoint("TOPLEFT", 13, -12)
local historyEmpty = alertHistoryPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
historyEmpty:SetPoint("TOPLEFT", 13, -35)
local historyRows = {}
for index = 1, addon.priceAlertHistoryLimit do
    local y = -34 - (index - 1) * 34
    local name = alertHistoryPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    name:SetPoint("TOPLEFT", 13, y)
    name:SetWidth(229)
    name:SetWordWrap(false)
    name:SetJustifyH("LEFT")
    local date = alertHistoryPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    date:SetPoint("TOPLEFT", 13, y - 15)
    local prices = alertHistoryPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    prices:SetPoint("TOPRIGHT", -13, y - 15)
    prices:SetPoint("LEFT", date, "RIGHT", 12, 0)
    prices:SetWordWrap(false)
    prices:SetJustifyH("RIGHT")
    historyRows[index] = {name = name, date = date, prices = prices}
end
alertHistoryButton:SetScript("OnClick", function()
    if alertHistoryPanel:IsShown() then alertHistoryPanel:Hide(); return end
    local history = addon.RecentPriceAlerts(item)
    historyTitle:SetText(L.PRICE_ALERT_HISTORY)
    historyEmpty:SetText(L.PRICE_ALERT_HISTORY_EMPTY)
    historyEmpty:SetShown(#history == 0)
    for index, row in ipairs(historyRows) do
        local entry = history[index]
        if entry then
            row.name:SetText(addon.Name(entry.id))
            row.date:SetText(addon.FormatScanTime(entry.at, true))
            local money = addon.Money
            if GetMoneyString and addon.DisplayCopper(entry.price) == addon.DisplayCopper(entry.target) then
                money = GetMoneyString
            end
            local found = money == GetMoneyString and math.floor(entry.price + 0.5) or entry.price
            row.prices:SetText(money(found) .. (entry.below and " < " or " > ") .. money(entry.target))
        end
        row.name:SetShown(entry ~= nil)
        row.date:SetShown(entry ~= nil)
        row.prices:SetShown(entry ~= nil)
    end
    alertHistoryPanel:SetHeight(38 + math.max(1, #history) * 34)
    alertHistoryPanel:Show()
end)
local alertTitle = alertDialog:CreateFontString(nil, "OVERLAY", "GameFontNormal")
alertTitle:SetPoint("TOPLEFT", 13, -12)
local alertHint = alertDialog:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
alertHint:SetPoint("TOPLEFT", 13, -72)
local alertInput = CreateFrame("EditBox", nil, alertDialog, "InputBoxTemplate")
alertInput:SetSize(72, 20)
alertInput:SetPoint("TOPRIGHT", alertDialog, "TOPRIGHT", -13, -67)
alertInput:SetAutoFocus(false)
alertInput:SetMaxLetters(12)
local alertError = alertDialog:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
alertError:SetPoint("TOPLEFT", 13, -90)
alertError:SetWidth(194)
alertError:SetJustifyH("LEFT")
alertError:SetTextColor(1, 0.45, 0.35)
alertError:Hide()
local direction, alertCopperPerUnit, alertDecimals
local function alertAction(x, y, onClick)
    local control = CreateFrame("Button", nil, alertDialog, "UIPanelButtonTemplate")
    control:SetSize(94, 20)
    control:SetPoint("TOPLEFT", x, y)
    control:SetScript("OnClick", onClick)
    return control
end
local belowButton, aboveButton
local function selectDirection(value)
    direction = value
    belowButton:SetEnabled(value ~= "below")
    aboveButton:SetEnabled(value ~= "above")
end
belowButton = alertAction(13, -36, function() selectDirection("below") end)
aboveButton = alertAction(113, -36, function() selectDirection("above") end)
local function saveAlert()
    local value = strtrim(alertInput:GetText()):gsub(",", ".")
    local whole, fraction = value:match("^(%d+)%.?(%d*)$")
    local amount = whole and #fraction <= alertDecimals and addon.Positive(tonumber(value))
    local copper = amount and math.floor(amount * alertCopperPerUnit + 0.5)
    if not copper or copper <= 0 or copper > 99999990000 then
        alertError:SetText(L.PRICE_ALERT_INVALID)
        alertError:Show()
        return
    end
    addon.SetPriceAlert(item, copper, direction)
    alertDialog:Hide()
    addon.UpdatePriceAlertNotice(item)
end
local saveButton = alertAction(13, -106, saveAlert)
local removeButton = alertAction(113, -106, function()
    addon.SetPriceAlert(item)
    alertDialog:Hide()
    addon.UpdatePriceAlertNotice(item)
end)

function addon.TestPriceAlert()
    local id = item or 8170 -- Rugged Leather is the sample when no chart has been opened.
    local rule = addon.PriceAlert(id)
    local latest = addon.Positive(addon.LatestPrice(id))
    local target = rule and rule.target or math.max(1, math.floor((latest or 10000) + 0.5))
    local below = rule and rule.direction == "below" or not rule and target > 1
    local notice = {test = true, price = target + (below and -1 or 1), target = target, below = below}
    addon.NotifyPriceAlert(id, notice)
end

alertInput:SetScript("OnEnterPressed", saveAlert)
alertInput:SetScript("OnEscapePressed", function() alertDialog:Hide() end)
alertDialog:SetScript("OnHide", function()
    alertInput:ClearFocus()
    alertHistoryPanel:Hide()
end)
frame:HookScript("OnHide", function() alertDialog:Hide() end)

function alertDialog:Open(id)
    if self:IsShown() then self:Hide(); return end
    local rule = addon.PriceAlert(id)
    alertTitle:SetText(L.PRICE_ALERT)
    belowButton:SetText(L.PRICE_ALERT_BELOW)
    aboveButton:SetText(L.PRICE_ALERT_ABOVE)
    saveButton:SetText(L.PRICE_ALERT_SAVE)
    removeButton:SetText(L.PRICE_ALERT_REMOVE)
    removeButton:SetEnabled(rule ~= nil)
    local price = addon.Positive(addon.LatestPrice(id))
    if price then price = math.max(1, math.floor(price + 0.5)) end
    local target = rule and rule.target or price
    local basis = price or target
    if not basis or basis >= 10000 then
        alertCopperPerUnit, alertDecimals = 10000, 4
        alertHint:SetText(L.PRICE_ALERT_ENTRY)
    elseif basis >= 100 then
        alertCopperPerUnit, alertDecimals = 100, 2
        alertHint:SetText(L.PRICE_ALERT_ENTRY_SILVER)
    else
        alertCopperPerUnit, alertDecimals = 1, 0
        alertHint:SetText(L.PRICE_ALERT_ENTRY_COPPER)
    end
    local value = ""
    if target then
        if not rule and alertCopperPerUnit == 10000 then target = math.floor(target / 100) * 100 end
        value = ("%.4f"):format(target / alertCopperPerUnit):gsub("0+$", ""):gsub("%.$", "")
    end
    if addon.isGerman then value = value:gsub("%.", ",") end
    alertInput:SetText(value)
    selectDirection(rule and rule.direction or "below")
    alertError:Hide()
    self:Show()
end

do
    comparePanel = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    comparePanel:SetSize(426, 183)
    comparePanel:SetPoint("TOPRIGHT", compareButton, "BOTTOMRIGHT", 0, -4)
    comparePanel:SetFrameLevel(frame:GetFrameLevel() + 20)
    comparePanel:SetBackdrop(alertDialog:GetBackdrop())
    comparePanel:SetBackdropColor(0.055, 0.075, 0.10, 1)
    comparePanel:SetBackdropBorderColor(0.35, 0.48, 0.55)
    comparePanel:EnableMouse(true)
    comparePanel:Hide()

    local function compareLabel(font, x, y, width)
        local text = comparePanel:CreateFontString(nil, "OVERLAY", font)
        text:SetPoint("TOPLEFT", x, y)
        text:SetWidth(width)
        text:SetJustifyH("LEFT")
        text:SetWordWrap(false)
        return text
    end

    local heading = compareLabel("GameFontNormal", 13, -12, 370)
    local hint = compareLabel("GameFontHighlightSmall", 13, -32, 400)
    local closePanel = CreateFrame("Button", nil, comparePanel, "UIPanelCloseButton")
    closePanel:SetSize(24, 24)
    closePanel:SetPoint("TOPRIGHT", -3, -3)
    local input = CreateFrame("EditBox", nil, comparePanel, "InputBoxTemplate")
    input:SetSize(300, 20)
    input:SetPoint("TOPLEFT", 19, -48)
    input:SetAutoFocus(false)
    local apply = CreateFrame("Button", nil, comparePanel, "UIPanelButtonTemplate")
    apply:SetSize(84, 22)
    apply:SetPoint("LEFT", input, "RIGHT", 9, 0)
    local unitHeading = compareLabel("GameFontNormalSmall", 203, -78, 99)
    local medianHeading = compareLabel("GameFontNormalSmall", 306, -78, 110)
    local rows = {}
    for index = 1, 2 do
        local y = -98 - (index - 1) * 21
        local icon = comparePanel:CreateTexture(nil, "ARTWORK")
        icon:SetSize(16, 16)
        icon:SetPoint("TOPLEFT", 13, y + 2)
        rows[index] = {
            icon = icon,
            name = compareLabel("GameFontHighlight", 35, y, 162),
            price = compareLabel("GameFontHighlight", 203, y, 99),
            median = compareLabel("GameFontHighlight", 306, y, 110),
        }
    end
    local differenceLabel = compareLabel("GameFontNormalSmall", 35, -140, 162)
    local priceDifference = compareLabel("GameFontHighlight", 203, -140, 99)
    local medianDifference = compareLabel("GameFontHighlight", 306, -140, 110)
    local status = compareLabel("GameFontHighlightSmall", 13, -163, 400)
    local compareItem

    local function refreshRow(row, id, points)
        row.icon:SetShown(id ~= nil)
        row.icon:SetTexture(id and addon.ItemIcon(id))
        row.name:SetText(id and addon.ShortItemName(id) or "—")
        local price = id and addon.LatestPrice(id)
        local median = points and addon.HistoryWindowMedian(points)
        row.price:SetText(price and addon.WholeMoney(price) or "—")
        row.median:SetText(median and addon.WholeMoney(median) or "—")
        return price, median
    end

    local function formatDifference(first, second)
        if not first or not second then return "—" end
        local difference = first - second
        local money = addon.WholeMoney(difference)
        if money == "" then return "0" end
        return difference > 0 and "+" .. money or money
    end

    function comparePanel:Refresh(primaryPoints)
        if not primaryPoints then
            primaryPoints = addon.PriceAnalysisHistory(item, addon.VisibleHistory(item, days))
        end
        local comparisonPoints = compareItem
            and addon.PriceAnalysisHistory(compareItem, addon.VisibleHistory(compareItem, days))
        medianHeading:SetText(L.HISTORY_COMPARE_MEDIAN:format(days))
        local firstPrice, firstMedian = refreshRow(rows[1], item, primaryPoints)
        local secondPrice, secondMedian = refreshRow(rows[2], compareItem, comparisonPoints)
        priceDifference:SetText(formatDifference(firstPrice, secondPrice))
        medianDifference:SetText(formatDifference(firstMedian, secondMedian))
    end

    function comparePanel:Select(id)
        if id == item then
            status:SetText(L.HISTORY_COMPARE_SAME)
            return
        end
        compareItem = id
        input:SetText("")
        input:ClearFocus()
        status:SetText("")
        if not C_Item.GetItemNameByID(id) then C_Item.RequestLoadItemDataByID(id) end
        self:Refresh()
    end

    local function applyInput()
        local value = strtrim(input:GetText())
        local id = tonumber(value:match("^%d+$") or value:match("item:(%d+)"))
        if not addon.Positive(id) or id > 2147483647
            or (C_Item.GetItemInfoInstant and not C_Item.GetItemInfoInstant(id)) then
            status:SetText(L.HISTORY_COMPARE_INVALID)
            return
        end
        comparePanel:Select(id)
    end

    apply:SetScript("OnClick", applyInput)
    input:SetScript("OnEnterPressed", applyInput)
    input:SetScript("OnEscapePressed", function() comparePanel:Hide() end)
    comparePanel:SetScript("OnEvent", function(self, _, id, success)
        if success and (id == item or id == compareItem) then self:Refresh() end
    end)
    comparePanel:SetScript("OnHide", function(self)
        self:UnregisterEvent("GET_ITEM_INFO_RECEIVED")
        input:ClearFocus()
        input:SetText("")
        status:SetText("")
        compareItem = nil
    end)
    compareButton:SetScript("OnClick", function()
        if comparePanel:IsShown() then comparePanel:Hide(); return end
        alertDialog:Hide()
        heading:SetText(L.HISTORY_COMPARE_TITLE)
        hint:SetText(L.HISTORY_COMPARE_HINT)
        apply:SetText(L.HISTORY_COMPARE_APPLY)
        unitHeading:SetText(L.UNIT_SALE_PRICE)
        differenceLabel:SetText(L.HISTORY_COMPARE_DIFFERENCE)
        comparePanel:RegisterEvent("GET_ITEM_INFO_RECEIVED")
        comparePanel:Refresh()
        comparePanel:Show()
    end)
    frame:HookScript("OnHide", function() comparePanel:Hide() end)
end

function addon.UpdateHistoryLabels()
    candlesButton:SetText(L.CANDLE_BUTTON)
    lineButton:SetText(L.LINE_BUTTON)
    alertDialog:Hide()
    comparePanel:Hide()
    addon.UpdatePriceAlertNotice(item)
end

function addon.OpenHistory(id)
    if not addon.db or not addon.Positive(id) then return end
    comparePanel:Hide()
    item, days = id, 7
    alertDialog:Hide()
    if not C_Item.GetItemNameByID(id) then C_Item.RequestLoadItemDataByID(id) end
    frame:Show()
    addon.UpdatePriceAlertNotice(item)
    addon.RefreshHistory()
end

function addon.HasPriceHistory(id)
    if not addon.db or not addon.Positive(id) then return false end
    if addon.auctionOpen and addon.lastHouse == "Neutral" then return true end
    if addon.Positive(addon.LatestPrice(id)) or #addon.VisibleHistory(id, LONG_RANGE) > 0 then return true end
    if not addon.preferences.showAuctionHouseComparison then return false end
    for _, house in ipairs(houseOrder) do
        if addon.AuctionHouseScanQuote(id, house) then return true end
    end
    return false
end

function addon.OpenPricedHistory(id, compareOnAltClick)
    if compareOnAltClick and comparePanel:IsShown() then
        if addon.Positive(id) then comparePanel:Select(id) end
    elseif addon.HasPriceHistory(id) then
        addon.OpenHistory(id)
    end
end

