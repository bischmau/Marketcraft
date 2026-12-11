local _, addon = ...
local L = addon.L

local function crateOptions(data, known)
    local amounts, names = {}, {}
    for _, item in ipairs(known) do
        amounts[item[1]] = item[2]
        local name = C_Item.GetItemNameByID(item[1])
        if name then names[name] = item[1] end
    end
    for _, line in ipairs(data and data.lines or {}) do
        local text = line.leftText
        if type(text) == "string" and not (issecretvalue and issecretvalue(text)) then
            text = text:gsub("|n", "\n"):gsub("|cn[%w_]+:", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
                :gsub("–", "-"):gsub("•", "-")
            for part in text:gmatch("[^\r\n]+") do
                local quantity, label = part:match("%-%s*(%d+)%s*[xX]?%s+(.+)")
                if quantity then
                    local id = tonumber(label:match("|Hitem:(%d+)")) or names[strtrim(label)]
                    if id and amounts[id] and tonumber(quantity) > 0 then amounts[id] = tonumber(quantity) end
                end
            end
        end
    end
    return amounts
end

local function itemLabel(id, quantity)
    local name = C_Item.GetItemNameByID(id)
    if not name and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
    return ("%s × %s"):format(addon.FormatQuantity(quantity), name or addon.Name(id))
end

local function priceText(cost, estimated)
    return cost and addon.QuoteMoney(cost, estimated) or L.TRADE_NO_PRICE
end

local function cheapestOption(known, data)
    local amounts = crateOptions(data, known)
    local bestItem, bestCost, bestEstimated, priced, limited = nil, nil, false, 0
    for _, item in ipairs(known) do
        local id = item[1]
        local cost, estimated, capped = addon.MaterialQuote(id, amounts[id])
        limited = limited or capped
        if cost then priced = priced + 1 end
        if cost and (not bestCost or cost < bestCost) then
            bestItem, bestCost, bestEstimated = id, cost, estimated
        end
    end
    return bestItem, bestCost, bestItem and amounts[bestItem], priced, bestEstimated, limited
end

function addon.TradeSearchItems(id)
    local crate = addon.tradeCrates[id]
    local writ = addon.tradeWrits[id]
    if not crate and not writ then return end
    if crate then
        local data = C_TooltipInfo and C_TooltipInfo.GetItemByID and C_TooltipInfo.GetItemByID(id)
        local best = cheapestOption(crate, data)
        if best then return {best} end
    end
    local ids = {}
    for _, item in ipairs(crate or writ.items) do ids[#ids + 1] = item[1] end
    return ids
end

local function showCrate(tooltip, data, known)
    local bestItem, bestCost, amount, priced, estimated, limited = cheapestOption(known, data)
    tooltip:AddLine(" ")
    tooltip:AddLine(L.TRADE_CRATE_HEADING, 1, 0.82, 0)
    if bestItem then
        addon.TooltipValue(tooltip, itemLabel(bestItem, amount), priceText(bestCost, estimated))
        if limited then addon.TooltipHint(tooltip, L.MATERIAL_TIER_CAP) end
        if priced < #known then
            return L.TRADE_CRATE_PARTIAL:format(priced, #known)
        end
    else
        return limited and L.MATERIAL_TIER_CAP or L.TRADE_NO_PRICE
    end
end

local function turnInZone(writ)
    local mapID = writ.map
    if not mapID then return end
    local info = mapID and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
    local name = info and info.name
    if type(name) == "string" and not (issecretvalue and issecretvalue(name)) and strtrim(name) ~= "" then
        return name
    end
    return L.TRADE_ZONES[mapID]
end

local function showWrit(tooltip, writ)
    tooltip:AddLine(" ")
    tooltip:AddLine(L.TRADE_WRIT_HEADING, 1, 0.82, 0)
    local limited
    for _, item in ipairs(writ.items) do
        local cost, estimated, capped = addon.MaterialQuote(item[1], item[2])
        addon.TooltipValue(tooltip, itemLabel(item[1], item[2]), priceText(cost, estimated))
        limited = limited or capped
    end
    if limited then addon.TooltipHint(tooltip, L.MATERIAL_TIER_CAP) end
    local zone = turnInZone(writ)
    if zone then addon.TooltipValue(tooltip, L.TRADE_TURN_IN, zone) end
end

local function priceAlertHint(id)
    if not addon.preferences.itemPriceAlertHint then return end
    local active = addon.PriceAlert(id) ~= nil
    local bell = "|T" .. addon.priceAlertBellTexture .. ":13:13|t"
    if addon.PriceAlertNotice(id) then
        local marker = "|cffffb347!|r"
        if not active then return L.PRICE_ALERT_TRIGGERED, marker end
        return L.PRICE_ALERT_TRIGGERED, bell .. " " .. marker
    end
    if active then return L.PRICE_ALERT_ACTIVE, bell end
end

local function addTradeLines(tooltip, id, data)
    local crate = addon.tradeCrates[id]
    local writ = addon.tradeWrits[id]
    if not crate and not writ then return end
    local coverage
    if crate then
        if not addon.preferences.crateTooltips then return end
        data = data or (C_TooltipInfo and C_TooltipInfo.GetItemByID and C_TooltipInfo.GetItemByID(id))
        coverage = showCrate(tooltip, data, crate)
    else
        if not addon.preferences.writTooltips then return end
        showWrit(tooltip, writ)
    end
    addon.TooltipHints(tooltip, coverage, priceAlertHint(id), L.TRADE_SEARCH_HINT)
    return true
end

local auctionTooltipHooked

local function isCraftingMaterial(id)
    local _, _, _, _, _, _, _, _, _, _, _, classID, _, _, _, _, reagent = C_Item.GetItemInfo(id)
    local tradeGoods = Enum.ItemClass and Enum.ItemClass.Tradegoods or 7
    return reagent == true or (reagent == nil and classID == tradeGoods)
end

function addon.HookAuctionMaterialTooltip()
    local prices = Auctionator and Auctionator.Tooltip
    if auctionTooltipHooked or not prices or not prices.ShowTipWithPricingDBKey then return end
    auctionTooltipHooked = true
    hooksecurefunc(prices, "ShowTipWithPricingDBKey", function(tooltip, keys, itemLink, itemCount)
        if not addon.db or not addon.preferences.itemCraftingCosts
            or (tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip) then return end
        local config = Auctionator.Config
        local database, utilities = Auctionator.Database, Auctionator.Utilities
        if not config or not config.Get(config.Options.AUCTION_TOOLTIPS)
            or not keys or not keys[1] or not utilities or not utilities.IsBound
            or not database or not database.GetFirstPrice then return end
        local owner = tooltip:GetOwner()
        local bankItem = owner and type(owner.csItem) == "table" and owner.csItem
        local bankID = bankItem and addon.Positive(bankItem.id)
        local _, link = tooltip:GetItem()
        local id = type(link) == "string" and not (issecretvalue and issecretvalue(link))
            and tonumber(link:match("item:(%d+)"))
        local pricedID = type(itemLink) == "string" and not (issecretvalue and issecretvalue(itemLink))
            and tonumber(itemLink:match("item:(%d+)"))
        if bankID and id and bankID ~= id then return end
        id = bankID or id
        if id ~= pricedID then return end
        if not id or (id ~= 18042 and not addon.craftComparisonRecipes[id]) or isCraftingMaterial(id) then return end
        local itemInfo = {C_Item.GetItemInfo(itemLink)}
        if (#itemInfo > 0 and utilities.IsBound(itemInfo))
            or not addon.Positive(database:GetFirstPrice(keys)) then return end
        -- Recipe-item tooltips can include a second tooltip for the resulting item.
        local primary = tooltip.GetPrimaryTooltipData and tooltip:GetPrimaryTooltipData()
        local primaryID = primary and addon.Positive(primary.id)
        if primaryID and primaryID ~= id then return end
        local tooltipName = tooltip:GetName()
        local heading = tooltipName and _G[tooltipName .. "TextLeft1"]
        local title = heading and heading:GetText()
        local itemName = C_Item.GetItemNameByID(id)
        if not bankID and title and not (issecretvalue and issecretvalue(title))
            and itemName and title ~= itemName then return end
        local quantity = bankID and addon.Positive(bankItem.count) or addon.Positive(itemCount) or 1
        local cost, _, _, _, limited = addon.ItemCraftingCost(id, quantity)
        if cost then
            local countString = utilities.CreateCountString(quantity)
            local money = utilities.CreatePaddedMoneyString(cost)
            tooltip:AddDoubleLine(L.CRAFT_COMPARE_TOTAL .. countString, WHITE_FONT_COLOR:WrapTextInColorCode(money))
        end
        if limited then addon.TooltipHint(tooltip, L.MATERIAL_TIER_CAP) end
    end)
end

addon.HookAuctionMaterialTooltip()

local explicitItem

function addon.ShowTradeItemTooltip(tooltip, owner, id)
    tooltip:SetOwner(owner, "ANCHOR_RIGHT")
    explicitItem = id
    tooltip:SetItemByID(id)
    explicitItem = nil
    addTradeLines(tooltip, id)
    addon.AddSalesItemTooltip(tooltip, id)
    tooltip:Show()
end

local function onItem(tooltip, data)
    if not addon.db or not data or explicitItem then return end
    if tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip then return end
    if tooltip == GameTooltip and addon.WatchBankHistoryCell then
        addon.WatchBankHistoryCell(tooltip:GetOwner())
    end
    local id = addon.Positive(data.id)
    if not id and tooltip.GetItem then
        local _, link = tooltip:GetItem()
        if type(link) == "string" and not (issecretvalue and issecretvalue(link)) then
            id = tonumber(link:match("item:(%d+)"))
        end
    end
    if not id then return end
    local primary = tooltip.GetPrimaryTooltipData and tooltip:GetPrimaryTooltipData()
    local primaryID = primary and addon.Positive(primary.id)
    if not primaryID or primaryID == id then addon.AddSalesItemTooltip(tooltip, id) end
    if addon.preferences.itemCraftingCosts and addon.boundCraftingRecipes[id]
        and select(14, C_Item.GetItemInfo(id)) == 1 and not isCraftingMaterial(id) then
        local quantity = addon.Positive(data.stackCount)
        local info = tooltip.processingInfo or tooltip.info
        if not quantity and info and info.getterName == "GetBagItem" and info.getterArgs
            and C_Container and C_Container.GetContainerItemInfo then
            local item = C_Container.GetContainerItemInfo(info.getterArgs[1], info.getterArgs[2])
            if item and addon.Positive(item.itemID) == id then quantity = addon.Positive(item.stackCount) end
        end
        quantity = quantity or 1
        local cost, _, _, _, limited = addon.ItemCraftingCost(id, quantity)
        local caption = L.CRAFT_COMPARE_TOTAL .. (quantity > 1 and " x" .. quantity or "")
        if cost then addon.TooltipValue(tooltip, caption, addon.Money(cost)) end
        if limited then addon.TooltipHint(tooltip, L.MATERIAL_TIER_CAP) end
    end
    if tooltip == GameTooltip and (addon.tradeCrates[id] or addon.tradeWrits[id]) then
        if addon.WatchTradeBagItem then addon.WatchTradeBagItem(tooltip) end
        if addon.WatchTradeAuctionItem then addon.WatchTradeAuctionItem(tooltip, id) end
    end
    if addTradeLines(tooltip, id, data) then return end
    local owner = tooltip:GetOwner()
    local historyHint = tooltip == GameTooltip and addon.preferences.itemHistoryHint
        and not (owner and owner.marketcraftHideHistoryHint)
        and addon.HasPriceHistory and addon.HasPriceHistory(id)
        and L.ROW_CLICK_HINT
    local alertHint, alertBadge = priceAlertHint(id)
    if alertBadge then
        tooltip:AddLine(" ")
        tooltip:AddDoubleLine(historyHint or alertHint, alertBadge, 0.75, 0.75, 0.75, 1, 1, 1)
    else
        addon.TooltipHints(tooltip, alertHint, historyHint)
    end
end

if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, onItem)
end
