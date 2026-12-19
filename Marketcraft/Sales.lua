local _, addon = ...
local L = addon.L
local panel, tab, tabLibrary, list, summary, hint, search, scrollBar, estimateCheck
local visibleRows, firstRowTop = 14, 97
local browsingPurchases = false
local firstTradeDay, lastTradeDay
local sorting = {sales = {column = 5, ascending = false}, purchases = {column = 4, ascending = false}}

local function itemID(link)
    if type(link) == "string" then return tonumber(link:match("item:(%d+)")) end
end

local function resolveItemID(name)
    local _, link = C_Item.GetItemInfo(name)
    return itemID(link) or (addon.salesItemIDs and addon.salesItemIDs[name])
end

local function isFinishedCraft(id)
    if not id or not addon.craftComparisonRecipes[id] then return false end
    local _, _, _, _, _, _, _, _, _, _, _, classID, _, bindType, _, _, reagent = C_Item.GetItemInfo(id)
    if bindType == nil then return nil end
    local tradeGoods = Enum and Enum.ItemClass and Enum.ItemClass.Tradegoods or 7
    return bindType == 2 and classID ~= tradeGoods and reagent ~= true
end

local function captureCraftCost(sale, id, at, late)
    sale.craftCost = false
    local eligible = isFinishedCraft(id)
    if eligible == false or not sale.quantity then return end
    local cost, produced, materials = addon.ItemCraftingCost(id, sale.quantity, true, true)
    if not cost or not produced or produced <= 0 then return end
    local fraction = sale.quantity / produced
    for _, material in pairs(materials or {}) do
        material.quantity = material.quantity * fraction
        material.cost = material.cost * fraction
    end
    sale.craftCost = {value = cost * fraction, materials = materials, at = at, late = late,
        pending = eligible == nil or nil}
end

local function getCraftCost(sale, id)
    local snapshot = sale.craftCost
    if snapshot and snapshot.pending then
        local eligible = isFinishedCraft(id)
        if eligible == nil then return end
        if not eligible then
            sale.craftCost = false
            return
        end
        snapshot.pending = nil
    end
    return snapshot or nil
end

local function formatMoney(value, estimated)
    local text = (estimated and "≈ " or "") .. (value == 0 and "0" or addon.Money(value))
    if value < 0 then return "|cffff6e6e" .. text .. "|r" end
    return text
end

function addon.RecipeSalesProfit(id)
    if not id or not addon.char then return end
    local profit, estimated
    local estimateEnabled = addon.char.estimateSaleProfit == true
    local resolved = {}
    for _, sale in ipairs(addon.char.sales or {}) do
        local saleID = sale.itemID
        if not saleID then
            if resolved[sale.name] == nil then resolved[sale.name] = resolveItemID(sale.name) or false end
            saleID = resolved[sale.name]
        end
        if saleID == id then
            local cost = sale.cost
            if cost == nil and estimateEnabled then
                if sale.craftCost == nil then captureCraftCost(sale, id, GetServerTime(), true) end
                local snapshot = getCraftCost(sale, id)
                if snapshot then
                    cost = snapshot.value
                    estimated = true
                end
            end
            if cost ~= nil then profit = (profit or 0) + sale.net - cost end
        end
    end
    return profit and formatMoney(profit, estimated)
end

local function costText(group)
    if group.cost == nil then return L.SALES_COST_UNAVAILABLE end
    if group.cost == 0 then return "0" end
    return formatMoney(group.cost, group.estimated)
end

local function averageUnitPrice(group)
    if not group.missingQuantity and group.quantity > 0 then
        return (group.purchased and group.paid or group.net) / group.quantity
    end
end

local function currentSort()
    return browsingPurchases and sorting.purchases or sorting.sales
end

local function sortValue(group, column)
    if column == 1 then return group.name:lower() end
    if column == 2 then return not group.missingQuantity and group.quantity or nil end
    if column == 3 then return averageUnitPrice(group) end
    if column == 4 then return group.purchased and group.paid or group.cost end
    return group.profit
end

local function sortTradeGroups(groups, state)
    if not state.column then return end
    table.sort(groups, function(a, b)
        local av, bv = sortValue(a, state.column), sortValue(b, state.column)
        if av == bv then return a.name < b.name end
        if av == nil then return false end
        if bv == nil then return true end
        if state.ascending then return av < bv end
        return av > bv
    end)
end

local function recordedName(record)
    return record.name or (record.key and record.key:match("^[^\031]+"))
end

local function itemQuantity(records, id, name)
    local total, incomplete, found = 0, false, false
    for _, record in ipairs(records or {}) do
        if record.itemID == id or (not record.itemID and name and name == recordedName(record)) then
            found = true
            total = total + (record.quantity or 0)
            incomplete = incomplete or not record.quantity
        end
    end
    if incomplete then return total > 0 and ("≥ %d"):format(total) or "—", found end
    return tostring(total), found
end

function addon.AddSalesItemTooltip(tooltip, id)
    if not addon.char or not addon.preferences.itemAuctionQuantities then return end
    local name = C_Item.GetItemNameByID(id)
    local sold, hasSales = itemQuantity(addon.char.sales, id, name)
    local bought, hasPurchases = itemQuantity(addon.char.auctionPurchases, id, name)
    if not (hasSales or hasPurchases) then return end
    tooltip:AddLine(" ")
    addon.TooltipValue(tooltip, L.SALES_ITEMS_SOLD, sold)
    addon.TooltipValue(tooltip, L.SALES_ITEMS_BOUGHT, bought)
end

local function hideTooltip(owner)
    if GameTooltip:IsOwned(owner) then GameTooltip:Hide() end
end

local function showSummaryTooltip(owner)
    GameTooltip:SetOwner(owner, "ANCHOR_TOP")
    GameTooltip:AddLine(L.SALES_TITLE)
    addon.TooltipHints(GameTooltip, "• " .. L.SALES_FOOTER_INCOME_HELP,
        "• " .. L.SALES_FOOTER_EXPENSES_HELP, "• " .. L.SALES_CASH_FLOW_HELP,
        "• " .. L.SALES_CRAFT_PROFIT_HELP, L.SALES_LOST_DEPOSITS_HELP)
    GameTooltip:Show()
end

local function estimateDates(range, label)
    if not range then return end
    local text = addon.FormatScanTime(range.first, true)
    if range.last ~= range.first then text = text .. " – " .. addon.FormatScanTime(range.last, true) end
    return label:format(text)
end

local function tradeRecordTime(record)
    if addon.Positive(record.expiry) and record.expiry > 30 * 86400 then
        return record.expiry - 30 * 86400
    end
    return addon.Positive(record.recorded)
end

local function tradeDate(timestamp)
    return date("!*t", timestamp + addon.ViennaOffset(timestamp))
end

local function dayKey(year, month, day)
    return year * 10000 + month * 100 + day
end

local function inTradePeriod(record)
    if not firstTradeDay then return true end
    local timestamp = tradeRecordTime(record)
    if not timestamp then return false end
    local day = tradeDate(timestamp)
    local key = dayKey(day.year, day.month, day.day)
    return key >= firstTradeDay and key <= lastTradeDay
end

local function showSaleTooltip(cell)
    local group, column = cell:GetParent().group, cell.column
    cell:GetParent():LockHighlight()
    GameTooltip:SetOwner(cell, "ANCHOR_CURSOR")
    if column == 1 then
        if group.itemID then
            GameTooltip:SetItemByID(group.itemID)
            if addon.preferences.itemHistoryHint then
                local historyHint = addon.HasPriceHistory(group.itemID) and L.TRADE_ROW_CLICK_HINT
                addon.TooltipHints(GameTooltip, L.TRADE_ROW_SEARCH_HINT, historyHint)
            end
        else
            GameTooltip:AddLine(group.name)
        end
    elseif column == 2 or column == 3 then
        GameTooltip:AddLine(group.name)
        GameTooltip:AddLine(L.MERCHANT_TRACK_RECENT, 1, 1, 1)
        local records = group.purchased and group.purchases or group.sales
        for i = 1, math.min(10, #records) do
            local record = records[i]
            local timestamp = tradeRecordTime(record)
            local when = timestamp and addon.FormatScanTime(timestamp, true) or L.SALES_RECORD_DATE_UNKNOWN
            local total = group.purchased and record.paid or record.net
            local quantity = addon.Positive(record.quantity)
            local details = quantity and L.MERCHANT_TRACK_ITEM:format(addon.FormatQuantity(quantity),
                formatMoney(total / quantity)) or "—"
            GameTooltip:AddDoubleLine(when .. " · " .. details, formatMoney(total), 1, 1, 1, 1, 1, 1)
        end
    else
        GameTooltip:AddLine(L.SALES_COLUMNS[column])
        if column == 4 then
            if group.materials then
                local materials = {}
                for id, material in pairs(group.materials) do
                    materials[#materials + 1] = {name = addon.Name(id), quantity = material.quantity, cost = material.cost}
                end
                table.sort(materials, function(a, b) return a.name < b.name end)
                for _, material in ipairs(materials) do
                    local quantity = ("%.2f"):format(material.quantity):gsub("%.?0+$", "")
                    addon.TooltipValue(GameTooltip, quantity .. " × " .. material.name, addon.Money(material.cost))
                end
                addon.TooltipValue(GameTooltip, L.SALES_COST_TOTAL, costText(group))
            elseif group.cost ~= nil then
                addon.TooltipValue(GameTooltip, L.SALES_COST_TOTAL, costText(group))
            end
            addon.TooltipHints(GameTooltip, L.SALES_COST_HELP, L.SALES_COST_OVERLAP_HELP,
                estimateDates(group.captureDates, L.SALES_ESTIMATED_ON_CAPTURE),
                estimateDates(group.lateDates, L.SALES_ESTIMATED_LATER))
        elseif column == 5 then
            addon.TooltipValue(GameTooltip, L.SALES_NET, formatMoney(group.net, false))
            addon.TooltipValue(GameTooltip, L.SALES_CRAFT_COST_TOTAL, costText(group))
            addon.TooltipValue(GameTooltip, L.SALES_COLUMNS[5], formatMoney(group.profit, group.estimated))
            addon.TooltipHints(GameTooltip, L.SALES_INCOME_HELP)
        end
    end
    GameTooltip:Show()
end

local function leaveSaleCell(cell)
    cell:GetParent():UnlockHighlight()
    hideTooltip(cell)
end

local function addGroupSale(group, sale)
    group.sales[#group.sales + 1] = sale
    group.itemID = group.itemID or sale.itemID
    group.quantity = group.quantity + (sale.quantity or 0)
    group.missingQuantity = group.missingQuantity or sale.quantity == nil
    group.net = group.net + sale.net
end

local function purchaseGroups(purchases, query)
    local groups, byName = {}, {}
    for i = #purchases, 1, -1 do
        local purchase = purchases[i]
        local name = recordedName(purchase)
        if name and (query == "" or name:lower():find(query, 1, true)) and inTradePeriod(purchase) then
            local group = byName[name]
            if not group then
                group = {name = name, purchased = true, purchases = {}, quantity = 0, paid = 0}
                groups[#groups + 1] = group
                byName[name] = group
            end
            if #group.purchases < 10 then group.purchases[#group.purchases + 1] = purchase end
            group.quantity = group.quantity + (purchase.quantity or 0)
            group.paid = group.paid + purchase.paid
            group.itemID = group.itemID or purchase.itemID
            group.missingQuantity = group.missingQuantity or purchase.quantity == nil
        end
    end
    return groups
end

local function coveredCraftCosts(materialEvents)
    local covered = 0
    for _, events in pairs(materialEvents) do
        table.sort(events, function(a, b)
            if a.at ~= b.at then return a.at < b.at end
            -- For simultaneous receipts, apply purchases, then resales, then craft costs.
            return (a.unitCost or (a.quantity > 0 and -2 or -1))
                < (b.unitCost or (b.quantity > 0 and -2 or -1))
        end)
        local available = 0
        for _, event in ipairs(events) do
            if event.unitCost then
                local used = math.min(available, event.quantity)
                covered = covered + used * event.unitCost
                available = available - used
            else
                available = math.max(0, available + event.quantity)
            end
        end
    end
    return covered
end

local function refresh(resetScroll)
    if not panel or not panel:IsVisible() then return end
    local sales = addon.char.sales or {}
    local craftCosts, net, spent = 0, 0, 0
    local craftProfit, estimated, latestRecorded
    local query = strtrim(search:GetText()):lower()
    local data = CreateDataProvider()
    local estimateEnabled = estimateCheck:GetChecked()
    local materialEvents = {}
    local groups, byName, visibleGroups = {}, {}, {}
    for i = #sales, 1, -1 do
        local sale = sales[i]
        if not browsingPurchases then
            local recorded = addon.Positive(sale.recorded)
            if recorded and recorded > (latestRecorded or 0) then latestRecorded = recorded end
        end
        local group = byName[sale.name]
        if not group then
            group = {name = sale.name, sales = {}, quantity = 0, net = 0}
            groups[#groups + 1] = group
            byName[sale.name] = group
        end
        addGroupSale(group, sale)
    end
    for _, group in ipairs(groups) do
        local shown = not browsingPurchases and (query == "" or group.name:lower():find(query, 1, true))
        local id = group.itemID
        if not id and (estimateEnabled or shown) then
            id = resolveItemID(group.name)
            group.itemID = id
        end
        local display = shown and (firstTradeDay and {name = group.name, sales = {}, quantity = 0, net = 0} or group)
        for _, sale in ipairs(group.sales) do
            sale.itemID = sale.itemID or id
            local visibleSale = display and (display == group or inTradePeriod(sale))
            if visibleSale and display ~= group then addGroupSale(display, sale) end
            if estimateEnabled and sale.craftCost == nil then
                captureCraftCost(sale, sale.itemID, GetServerTime(), true)
            end
            local cost = sale.cost
            if cost == nil and estimateEnabled then
                local snapshot = getCraftCost(sale, sale.itemID)
                if snapshot then
                    cost = snapshot.value
                    group.estimated = true
                    if visibleSale then
                        display.estimated = true
                        local dateKey = snapshot.late and "lateDates" or "captureDates"
                        local range = display[dateKey] or {first = snapshot.at, last = snapshot.at}
                        range.first = math.min(range.first, snapshot.at)
                        range.last = math.max(range.last, snapshot.at)
                        display[dateKey] = range
                    end
                    if snapshot.materials then
                        local at = tradeRecordTime(sale)
                        if visibleSale then display.materials = display.materials or {} end
                        for materialID, material in pairs(snapshot.materials) do
                            if visibleSale then
                                local totals = display.materials[materialID] or {quantity = 0, cost = 0}
                                totals.quantity = totals.quantity + material.quantity
                                totals.cost = totals.cost + material.cost
                                display.materials[materialID] = totals
                            end
                            if at and material.quantity > 0 then
                                local events = materialEvents[materialID] or {}
                                events[#events + 1] = {at = at, quantity = material.quantity,
                                    unitCost = material.cost / material.quantity}
                                materialEvents[materialID] = events
                            end
                        end
                    end
                end
            end
            if cost ~= nil then
                group.cost = (group.cost or 0) + cost
                if visibleSale and display ~= group then display.cost = (display.cost or 0) + cost end
                craftProfit = (craftProfit or 0) + sale.net - cost
            end
        end
        net = net + group.net
        craftCosts = craftCosts + (group.cost or 0)
        estimated = estimated or group.estimated
        if display and #display.sales > 0 then
            display.profit = display.net - (display.cost or 0)
            visibleGroups[#visibleGroups + 1] = display
        end
    end
    local purchases = addon.char.auctionPurchases or {}
    local matchMaterials = next(materialEvents) ~= nil
    for _, purchase in ipairs(purchases) do
        spent = spent + purchase.paid
        if matchMaterials and addon.Positive(purchase.quantity) then
            local id = purchase.itemID or resolveItemID(purchase.name)
            local events = materialEvents[id]
            local at = events and tradeRecordTime(purchase)
            if at then events[#events + 1] = {at = at, quantity = purchase.quantity} end
        end
        if browsingPurchases then
            local recorded = addon.Positive(purchase.recorded)
            if recorded and recorded > (latestRecorded or 0) then latestRecorded = recorded end
        end
    end
    local records = browsingPurchases and purchases or sales
    local dateText = latestRecorded and addon.FormatScanTime(latestRecorded, true)
        or (#records > 0 and L.SALES_RECORD_DATE_UNKNOWN or "—")
    hint:SetText(L.TRADE_LAST_RECORDED:format(dateText))
    if browsingPurchases then
        visibleGroups = purchaseGroups(purchases, query)
        for _, group in ipairs(visibleGroups) do
            group.itemID = group.itemID or resolveItemID(group.name)
        end
    end
    sortTradeGroups(visibleGroups, currentSort())
    for index, group in ipairs(visibleGroups) do
        data:Insert({group = group, index = index})
    end
    list:SetDataProvider(data, not resetScroll)
    if resetScroll then list:SetScrollPercentage(0) end
    scrollBar:SetShown(#visibleGroups > visibleRows)
    local income = net + addon.GetMerchantTradeTotal("sale")
    local vendorSpending = addon.GetMerchantTradeTotal("purchase")
    if matchMaterials then
        for _, sale in ipairs(sales) do
            local events = materialEvents[sale.itemID]
            local at = events and tradeRecordTime(sale)
            if at and addon.Positive(sale.quantity) then
                events[#events + 1] = {at = at, quantity = -sale.quantity}
            end
        end
        for _, sale in ipairs(addon.GetMerchantItemHistory("sale")) do
            local events = materialEvents[sale.itemID]
            if events and addon.Positive(sale.quantity) and addon.Positive(sale.at) then
                events[#events + 1] = {at = sale.at, quantity = -sale.quantity}
            end
        end
        if vendorSpending > 0 then
            for _, purchase in ipairs(addon.GetMerchantItemHistory("purchase")) do
                local events = materialEvents[purchase.itemID]
                if events and addon.Positive(purchase.quantity) and addon.Positive(purchase.at) then
                    events[#events + 1] = {at = purchase.at, quantity = purchase.quantity}
                end
            end
        end
    end
    local expenses = craftCosts - coveredCraftCosts(materialEvents) + spent
        + vendorSpending + addon.GetMerchantTradeTotal("repair")
    local totals = L.SALES_SUMMARY:format(formatMoney(income), formatMoney(expenses, estimated),
        formatMoney(income - expenses, estimated), craftProfit and formatMoney(craftProfit, estimated) or "—")
    summary:SetText(firstTradeDay and L.TRADE_ALL_TOTALS:format(totals) or totals)
end

function addon.RefreshSales()
    refresh()
end

local function costEditBox(dialog)
    return dialog.EditBox or dialog.editBox
end

local function closeCostDialog()
    StaticPopup_Hide("MARKETCRAFT_SALE_COST")
end

StaticPopupDialogs.MARKETCRAFT_SALE_COST = {
    text = "%s", button1 = SAVE, button2 = CANCEL, hasEditBox = 1, timeout = 0,
    whileDead = true, hideOnEscape = true,
    EditBoxOnEscapePressed = closeCostDialog,
    OnShow = function(dialog)
        local group = dialog.data
        costEditBox(dialog):SetText(group.cost and ("%.4f"):format(group.cost / 10000) or "")
    end,
    OnAccept = function(dialog, group)
        local text = strtrim(costEditBox(dialog):GetText()):gsub(",", ".")
        if text == "" then
            for _, sale in ipairs(group.sales) do sale.cost = nil end
        else
            local gold = tonumber(text)
            if not gold or not text:match("^%d+%.?%d*$") or gold > 1000000000 then return end
            local total = math.floor(gold * 10000 + 0.5)
            local weight = group.missingQuantity and #group.sales or group.quantity
            local assigned, units = 0, 0
            for _, sale in ipairs(group.sales) do
                units = units + (group.missingQuantity and 1 or sale.quantity)
                local share = math.floor(total * (units / weight) + 0.5)
                sale.cost = share - assigned
                assigned = share
            end
        end
        refresh()
    end,
}

local function clickTradeRow(row, cell)
    local group = row.group
    if not group then return end
    local column = cell and cell.column
    if column == 4 and not group.purchased then
        hideTooltip(cell)
        StaticPopup_Show("MARKETCRAFT_SALE_COST", L.SALES_COST_EDIT:format(group.name), nil, group)
        return
    end
    if not group.itemID then return end
    closeCostDialog()
    hideTooltip(cell or row)
    if column == 1 and not IsAltKeyDown() then
        local message = addon.SearchItem(group.itemID)
        if message then addon.ChatMessage(message, "MC -") end
    else
        addon.OpenPricedHistory(group.itemID)
    end
end

local function anonymousInvoiceKey(key)
    return (key:gsub("^([^\031]*)\031[^\031]*\031", "%1\031\031", 1))
end

local function indexInvoices(records, bounds)
    local byKey = {}
    if not bounds then return byKey end
    for i, record in ipairs(records) do
        if type(record.key) == "string" and type(record.expiry) == "number"
            and record.expiry >= bounds.first - 10 and record.expiry <= bounds.last + 10 then
            local key = anonymousInvoiceKey(record.key)
            local bucket = byKey[key] or {}
            byKey[key] = bucket
            bucket[#bucket + 1] = i
        end
    end
    return byKey
end

local function findInvoice(records, lookup, matched, fingerprint, expiry)
    local anonymous = anonymousInvoiceKey(fingerprint)
    -- Recent invoices often match near the end. Build the index only once
    -- repeated lookups have already traversed the equivalent of the ledger.
    if not lookup.byKey and lookup.visited >= #records and #records > 0 then
        lookup.byKey = indexInvoices(records, lookup.bounds)
    end
    local bucket = lookup.byKey and lookup.byKey[anonymous]
    if lookup.byKey and not bucket then return end
    local count = #(bucket or records)
    local fallback, closest
    for index = count, 1, -1 do
        local i = bucket and bucket[index] or index
        local record = records[i]
        if not matched[i] and record.key and record.expiry then
            local distance = math.abs(record.expiry - expiry)
            if distance <= 10 then
                if record.key == fingerprint then
                    if not bucket then lookup.visited = lookup.visited + count - index + 1 end
                    return i
                end
                local compatible = record.key == anonymous
                    or (fingerprint == anonymous and (bucket or anonymousInvoiceKey(record.key) == anonymous))
                if compatible and (not closest or distance < closest) then
                    fallback, closest = i, distance
                end
            end
        end
    end
    if not bucket then lookup.visited = lookup.visited + count end
    -- Keep the complete identity when WoW fills in the counterparty later.
    if fallback and fingerprint ~= anonymous then records[fallback].key = fingerprint end
    return fallback
end

local function scanMailbox()
    if not addon.char or not GetInboxNumItems or not GetInboxInvoiceInfo then return end
    local sales = addon.char.sales or {}
    addon.char.sales = sales
    local purchases = addon.char.auctionPurchases or {}
    addon.char.auctionPurchases = purchases
    local count = GetInboxNumItems() or 0
    local now = GetServerTime()
    local matched, matchedPurchases = {}, {}
    local changed
    local invoices, expiryBounds = {}, {}
    for index = 1, count do
        local invoice, name, counterparty, bid, buyout, deposit, cut, _, _, _, quantity = GetInboxInvoiceInfo(index)
        if name and (invoice == "buyer" or invoice == "seller") then
            local _, _, _, _, money, _, daysLeft = GetInboxHeaderInfo(index)
            if daysLeft and ((invoice == "seller" and money and money > 0) or (invoice == "buyer" and addon.Positive(bid))) then
                local expiry = now + daysLeft * 86400
                invoices[#invoices + 1] = {index = index, kind = invoice, name = name,
                    counterparty = counterparty or "", bid = bid, buyout = buyout, deposit = deposit,
                    cut = cut, quantity = quantity, money = money, expiry = expiry}
                local bounds = expiryBounds[invoice] or {first = expiry, last = expiry}
                bounds.first, bounds.last = math.min(bounds.first, expiry), math.max(bounds.last, expiry)
                expiryBounds[invoice] = bounds
            end
        end
    end
    local saleLookup = {bounds = expiryBounds.seller, visited = 0}
    local purchaseLookup = {bounds = expiryBounds.buyer, visited = 0}
    -- Match named receipts first so anonymous receipts cannot claim their saved entries.
    table.sort(invoices, function(a, b)
        local aNamed, bNamed = a.counterparty ~= "", b.counterparty ~= ""
        if aNamed ~= bNamed then return aNamed end
        return a.index < b.index
    end)
    for _, receipt in ipairs(invoices) do
        local index, invoice, name, counterparty = receipt.index, receipt.kind, receipt.name, receipt.counterparty
        local bid, buyout, deposit, cut, quantity = receipt.bid, receipt.buyout, receipt.deposit, receipt.cut, receipt.quantity
        local money, expiry = receipt.money, receipt.expiry
        if invoice == "seller" then
            local net = money - (deposit or 0)
            local fingerprint = table.concat({name, counterparty, bid or 0, buyout or 0,
                deposit or 0, cut or 0, money, quantity or 0}, "\031")
            local existing = findInvoice(sales, saleLookup, matched, fingerprint, expiry)
            if not existing then
                existing = #sales + 1
                local sale = {name = name, key = fingerprint, expiry = expiry,
                    quantity = addon.Positive(quantity), net = net, recorded = now}
                if GetInboxItemLink then sale.itemID = itemID(GetInboxItemLink(index, 1)) end
                sale.itemID = sale.itemID or resolveItemID(name)
                captureCraftCost(sale, sale.itemID, now, false)
                sales[existing] = sale
                changed = true
            end
            if not sales[existing].itemID and GetInboxItemLink then
                local id = itemID(GetInboxItemLink(index, 1))
                if id then
                    sales[existing].itemID = id
                    changed = true
                end
            end
            matched[existing] = true
        else
            -- The buyer invoice's bid is the paid total, including for buyouts.
            local fingerprint = table.concat({name, counterparty, bid, buyout or 0}, "\031")
            local existing = findInvoice(purchases, purchaseLookup, matchedPurchases, fingerprint, expiry)
            if not existing then
                existing = #purchases + 1
                purchases[existing] = {name = name, key = fingerprint, expiry = expiry, paid = bid, recorded = now}
                changed = true
            end
            local purchase = purchases[existing]
            if not purchase.quantity then
                local amount = addon.Positive(quantity)
                if not amount and GetInboxItem then
                    amount = addon.Positive(select(4, GetInboxItem(index, 1)))
                end
                purchase.quantity = amount
            end
            if not purchase.itemID and GetInboxItemLink then
                purchase.itemID = itemID(GetInboxItemLink(index, 1))
            end
            matchedPurchases[existing] = true
        end
    end
    if changed then refresh() end
end

local mailbox = CreateFrame("Frame")
mailbox:RegisterEvent("MAIL_SHOW")
mailbox:RegisterEvent("MAIL_INBOX_UPDATE")
mailbox:SetScript("OnEvent", scanMailbox)

local columnWeights = {38, 10, 17, 16, 19}
local function positionColumns(frame, fields, itemIcon)
    local columnSpace = math.floor(panel:GetWidth()) - 56
    if columnSpace <= 0 then return end
    local x, remaining = 13, columnSpace
    local columnCount = browsingPurchases and #L.PURCHASE_COLUMNS or #L.SALES_COLUMNS
    for i, field in ipairs(fields) do
        field:SetShown(i <= columnCount)
        if i <= columnCount then
            local width = i == #columnWeights and remaining or math.floor(columnSpace * columnWeights[i] / 100)
            local inset = i == 1 and itemIcon and 21 or 0
            field:SetPoint("LEFT", frame, "LEFT", x + inset, 0)
            field:SetWidth(width - inset)
            x, remaining = x + width + 6, remaining - width
        end
    end
end

function addon.UpdateSalesTabVisibility()
    if not tab then return end
    local shown = addon.preferences.showSalesTab
    if not shown and panel:IsShown() then
        if tabLibrary then tabLibrary:SetSelected("MarketcraftAnalysis")
        else panel:Hide(); addon.OpenFallbackTab() end
    end
    tab:SetShown(shown)
end

local function tradeDayLabel(key)
    local year = math.floor(key / 10000)
    local month = math.floor(key / 100) % 100
    local day = key % 100
    return L.TRADE_DATE_FORMAT:format(day, month, year)
end

local function createTradeDatePicker()
    local toggle = CreateFrame("Button", nil, panel)
    toggle:SetSize(24, 24)
    toggle:SetPoint("TOPRIGHT", -13, -38)
    toggle:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    local strokes = {}
    local function stroke(x, y, width, height)
        local texture = toggle:CreateTexture(nil, "ARTWORK")
        texture:SetPoint("TOPLEFT", x, -y)
        texture:SetSize(width, height)
        strokes[#strokes + 1] = texture
    end
    stroke(5, 6, 14, 1)
    stroke(5, 17, 14, 1)
    stroke(5, 7, 1, 10)
    stroke(18, 7, 1, 10)
    stroke(6, 10, 12, 1)
    stroke(8, 4, 1, 4)
    stroke(15, 4, 1, 4)
    local label = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    label:SetPoint("RIGHT", toggle, "LEFT", -3, 0)
    local function updateToggle()
        for _, texture in ipairs(strokes) do
            if firstTradeDay then texture:SetColorTexture(1, 0.82, 0.32)
            else texture:SetColorTexture(0.82, 0.85, 0.89) end
        end
        label:SetText(firstTradeDay and (tradeDayLabel(firstTradeDay) .. " – " .. tradeDayLabel(lastTradeDay)) or "")
    end
    updateToggle()
    toggle:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine(L.TRADE_DATE_RANGE)
        if not firstTradeDay then GameTooltip:AddLine(L.TRADE_DATE_ALL, 1, 1, 1) end
        GameTooltip:Show()
    end)
    toggle:SetScript("OnLeave", hideTooltip)
    toggle:SetScript("OnHide", hideTooltip)

    local calendar = CreateFrame("Frame", nil, panel)
    calendar:SetSize(248, 262)
    calendar:SetPoint("TOPRIGHT", toggle, "BOTTOMRIGHT", 0, -4)
    calendar:SetFrameStrata("DIALOG")
    calendar:EnableMouse(true)
    calendar:Hide()
    local border = calendar:CreateTexture(nil, "BACKGROUND")
    border:SetAllPoints()
    border:SetColorTexture(0.28, 0.32, 0.38, 1)
    local background = calendar:CreateTexture(nil, "BORDER")
    background:SetPoint("TOPLEFT", 1, -1)
    background:SetPoint("BOTTOMRIGHT", -1, 1)
    background:SetColorTexture(0.055, 0.075, 0.10, 1)

    local function button(text, width, point, x, y)
        local control = CreateFrame("Button", nil, calendar, "UIPanelButtonTemplate")
        control:SetSize(width, 22)
        control:SetPoint(point, x, y)
        control:SetText(text)
        return control
    end
    local previous = button("‹", 24, "TOPLEFT", 12, -9)
    local nextMonth = button("›", 24, "TOPRIGHT", -12, -9)
    local clear = button(L.TRADE_DATE_ALL, 104, "BOTTOMLEFT", 10, 10)
    local apply = button(L.TRADE_DATE_APPLY, 104, "BOTTOMRIGHT", -10, 10)
    local title = calendar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOP", 0, -13)
    local selection = calendar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    selection:SetPoint("BOTTOM", 0, 40)

    for index, name in ipairs(L.TRADE_WEEKDAYS) do
        local weekday = calendar:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        weekday:SetPoint("TOPLEFT", 12 + (index - 1) * 32, -40)
        weekday:SetSize(32, 14)
        weekday:SetText(name)
    end
    local days, year, month = {}
    local draftFirst, draftLast, choosingEnd
    local function render()
        title:SetText(("%s %d"):format(L.TRADE_MONTHS[month], year))
        previous:SetEnabled(year > 1970 or month > 1)
        nextMonth:SetEnabled(year < 2099 or month < 12)
        local first = date("*t", time({year = year, month = month, day = 1, hour = 12}))
        local last = date("*t", time({year = year, month = month + 1, day = 0, hour = 12}))
        local offset = (first.wday + 5) % 7
        for index, cell in ipairs(days) do
            local day = index - offset
            local visible = day > 0 and day <= last.day
            cell:SetShown(visible)
            if visible then
                local key = dayKey(year, month, day)
                cell.key = key
                cell.caption:SetText(day)
                cell.fill:SetShown(draftFirst and key >= draftFirst and key <= (draftLast or draftFirst))
            end
        end
        if choosingEnd then
            selection:SetText(L.TRADE_DATE_END:format(tradeDayLabel(draftFirst)))
        elseif draftFirst then
            selection:SetText(tradeDayLabel(draftFirst) .. " – " .. tradeDayLabel(draftLast))
        else
            selection:SetText(L.TRADE_DATE_START)
        end
        apply:SetEnabled(draftFirst ~= nil)
    end
    for index = 1, 42 do
        local cell = CreateFrame("Button", nil, calendar)
        cell:SetSize(30, 22)
        cell:SetPoint("TOPLEFT", 13 + (index - 1) % 7 * 32, -57 - math.floor((index - 1) / 7) * 24)
        cell.fill = cell:CreateTexture(nil, "BACKGROUND")
        cell.fill:SetAllPoints()
        cell.fill:SetColorTexture(0.48, 0.36, 0.12, 1)
        cell.caption = cell:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        cell.caption:SetPoint("CENTER")
        cell:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
        cell:SetScript("OnClick", function(self)
            if choosingEnd then
                draftFirst, draftLast = math.min(draftFirst, self.key), math.max(draftFirst, self.key)
                choosingEnd = false
            else
                draftFirst, draftLast, choosingEnd = self.key, nil, true
            end
            render()
        end)
        days[index] = cell
    end
    local function changeMonth(delta)
        local index = year * 12 + month - 1 + delta
        year, month = math.floor(index / 12), index % 12 + 1
        render()
    end
    previous:SetScript("OnClick", function() changeMonth(-1) end)
    nextMonth:SetScript("OnClick", function() changeMonth(1) end)
    local function applyPeriod(first, last)
        firstTradeDay, lastTradeDay = first, last
        calendar:Hide()
        closeCostDialog()
        updateToggle()
        refresh(true)
    end
    clear:SetScript("OnClick", function() applyPeriod() end)
    apply:SetScript("OnClick", function() applyPeriod(draftFirst, draftLast or draftFirst) end)
    toggle:SetScript("OnClick", function(self)
        hideTooltip(self)
        if calendar:IsShown() then
            calendar:Hide()
            return
        end
        draftFirst, draftLast, choosingEnd = firstTradeDay, lastTradeDay, false
        if firstTradeDay then
            year, month = math.floor(firstTradeDay / 10000), math.floor(firstTradeDay / 100) % 100
        else
            local today = tradeDate(GetServerTime())
            year, month = today.year, today.month
        end
        render()
        calendar:Show()
    end)
    return calendar
end

function addon.AttachSalesTab(tabs, fallbackTab, mainPanel)
    if panel then return end
    tabLibrary = tabs
    panel = CreateFrame("Frame", nil, AuctionHouseFrame)
    panel:SetPoint("TOPLEFT", AuctionHouseFrame, "TOPLEFT", 12, -46)
    panel:SetPoint("BOTTOMRIGHT", AuctionHouseFrame, "BOTTOMRIGHT", -12, 29)
    panel:Hide()
    local bg = panel:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.055, 0.075, 0.10, 0.98)

    search = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
    search:SetSize(184, 24)
    search:SetPoint("TOPLEFT", 209, -10)
    search:SetAutoFocus(false)
    search:SetMaxLetters(80)
    search:SetScript("OnEscapePressed", search.ClearFocus)
    search:SetScript("OnEnterPressed", search.ClearFocus)
    local placeholder = search:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    placeholder:SetPoint("TOPLEFT", 5, -7)
    placeholder:SetText(L.SEARCH_PLACEHOLDER)
    search:SetScript("OnTextChanged", function(self)
        placeholder:SetShown(self:GetText() == "" and not self:HasFocus())
        refresh(true)
    end)
    search:SetScript("OnEditFocusGained", function() placeholder:Hide() end)
    search:SetScript("OnEditFocusLost", function(self) placeholder:SetShown(self:GetText() == "") end)

    estimateCheck = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
    estimateCheck:SetSize(22, 22)
    estimateCheck:SetPoint("LEFT", search, "RIGHT", 12, 0)
    local estimateLabel = estimateCheck:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    estimateLabel:SetPoint("LEFT", estimateCheck, "RIGHT", 1, 0)
    estimateLabel:SetText(L.SALES_ESTIMATE)
    estimateCheck:SetHitRectInsets(0, -estimateLabel:GetStringWidth() - 3, 0, 0)
    local function showEstimateTooltip(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine(L.SALES_ESTIMATE)
        if not self:GetChecked() then GameTooltip:AddLine(L.SALES_ESTIMATE_DISABLED) end
        addon.TooltipHints(GameTooltip, L.SALES_ESTIMATE_HELP)
        GameTooltip:Show()
    end
    estimateCheck:SetScript("OnClick", function(self)
        addon.char.estimateSaleProfit = not not self:GetChecked()
        refresh()
        if GameTooltip:IsOwned(self) then showEstimateTooltip(self) end
    end)
    estimateCheck:SetScript("OnEnter", showEstimateTooltip)
    estimateCheck:SetScript("OnLeave", hideTooltip)
    estimateCheck:SetScript("OnHide", hideTooltip)

    summary = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    summary:SetPoint("TOPLEFT", panel, "BOTTOMLEFT", 13, 25)
    local summaryHover = CreateFrame("Frame", nil, panel)
    summaryHover:SetAllPoints(summary)
    summaryHover:EnableMouse(true)
    summaryHover:SetScript("OnEnter", showSummaryTooltip)
    summaryHover:SetScript("OnLeave", hideTooltip)
    summaryHover:SetScript("OnHide", hideTooltip)
    hint = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hint:SetPoint("TOPLEFT", 13, -45)
    local hintHover = CreateFrame("Frame", nil, panel)
    hintHover:SetAllPoints(hint)
    hintHover:EnableMouse(true)
    hintHover:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
        addon.TooltipHint(GameTooltip, L.SALES_HINT, GameTooltipText)
        GameTooltip:Show()
    end)
    hintHover:SetScript("OnLeave", hideTooltip)
    hintHover:SetScript("OnHide", hideTooltip)
    local calendar = createTradeDatePicker()
    local merchantChecks = {}
    local purchaseLabel
    for _, kind in ipairs({"purchase", "repair", "sale"}) do
        local title = L["MERCHANT_TRACK_" .. kind:upper()]
        local check = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
        check:SetSize(22, 22)
        merchantChecks[kind] = check
        if kind == "purchase" then
            check:SetPoint("LEFT", search, "RIGHT", 12, 0)
        else
            check:SetPoint("LEFT", kind == "sale" and estimateLabel or purchaseLabel, "RIGHT", 12, 0)
        end
        local label = check:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        label:SetPoint("LEFT", check, "RIGHT", 1, 0)
        label:SetText(title)
        if kind == "purchase" then purchaseLabel = label end
        check:SetHitRectInsets(0, -label:GetStringWidth() - 3, 0, 0)
        check:SetChecked(addon.IsMerchantTrackingEnabled(kind))
        check:SetScript("OnClick", function(self)
            addon.SetMerchantTrackingEnabled(kind, not not self:GetChecked())
            refresh()
        end)
        check:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:AddLine(title)
            if not self:GetChecked() then GameTooltip:AddLine(L.MERCHANT_TRACK_DISABLED) end
            GameTooltip:AddLine(L.MERCHANT_TRACK_RECENT, 1, 1, 1)
            local entries = addon.GetMerchantTransactions(kind)
            if not entries or #entries == 0 then
                GameTooltip:AddLine(L.MERCHANT_TRACK_EMPTY)
            else
                for i = #entries, 1, -1 do
                    local entry = entries[i]
                    local line = addon.FormatScanTime(entry.at, true)
                    if entry.quantity then
                        line = line .. " · " .. L.MERCHANT_TRACK_ITEM:format(addon.FormatQuantity(entry.quantity), entry.label)
                    elseif entry.label then
                        line = line .. " · " .. entry.label
                    end
                    GameTooltip:AddDoubleLine(line, addon.Money(entry.copper), 1, 1, 1, 1, 1, 1)
                end
            end
            GameTooltip:AddLine(" ")
            local total = addon.GetMerchantRecordedTotal(kind)
            GameTooltip:AddDoubleLine(L.MERCHANT_TRACK_TOTAL, formatMoney(total), 1, 1, 1, 1, 1, 1)
            GameTooltip:Show()
        end)
        check:SetScript("OnLeave", hideTooltip)
        check:SetScript("OnHide", hideTooltip)
    end
    local header = CreateFrame("Frame", nil, panel)
    header:SetPoint("TOPLEFT", 0, -74)
    header:SetPoint("TOPRIGHT", -28, -74)
    header:SetHeight(20)
    local columns = {}
    local function updateHeaders()
        positionColumns(header, columns)
        local state = currentSort()
        local captions = browsingPurchases and L.PURCHASE_COLUMNS or L.SALES_COLUMNS
        for i, button in ipairs(columns) do
            local sorted = i == state.column and captions[i] ~= nil
            local width = button:GetWidth()
            button.caption:SetText(captions[i] or "")
            button.caption:SetWidth(math.max(1, width - (sorted and 13 or 0)))
            if sorted then
                local offset = math.min(button.caption:GetStringWidth() + 4, width - 9)
                button.arrow:ClearAllPoints()
                button.arrow:SetPoint("LEFT", button, "LEFT", offset, 0)
                local top = state.ascending and 1 or 0
                button.arrow:SetTexCoord(0, 0.5625, top, 1 - top)
            end
            button.arrow:SetShown(sorted)
        end
    end
    for i, title in ipairs(L.SALES_COLUMNS) do
        local column = i
        local button = CreateFrame("Button", nil, header)
        button:SetHeight(20)
        button:SetHighlightTexture("Interface/QuestFrame/UI-QuestTitleHighlight", "ADD")
        button.caption = button:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        button.caption:SetPoint("LEFT")
        button.caption:SetJustifyH("LEFT")
        button.caption:SetWordWrap(false)
        button.caption:SetText(title)
        button.arrow = button:CreateTexture(nil, "OVERLAY")
        button.arrow:SetTexture("Interface/Buttons/UI-SortArrow")
        button.arrow:SetSize(9, 8)
        button.arrow:Hide()
        button:SetScript("OnClick", function()
            local state = currentSort()
            if state.column == column then
                state.ascending = not state.ascending
            else
                state.column, state.ascending = column, column == 1
            end
            updateHeaders()
            refresh(true)
        end)
        columns[i] = button
    end
    local salesButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    salesButton:SetPoint("TOPLEFT", 10, -10)
    salesButton:SetSize(84, 24)
    salesButton:SetText(L.SALES_VIEW)
    local purchasesButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    purchasesButton:SetPoint("TOPLEFT", 97, -10)
    purchasesButton:SetSize(90, 24)
    purchasesButton:SetText(L.PURCHASE_VIEW)
    local function switch(purchases)
        calendar:Hide()
        if purchases ~= browsingPurchases then closeCostDialog() end
        browsingPurchases = purchases
        salesButton:SetEnabled(purchases)
        purchasesButton:SetEnabled(not purchases)
        estimateCheck:SetShown(not purchases)
        merchantChecks.sale:SetShown(not purchases)
        merchantChecks.purchase:SetShown(purchases)
        merchantChecks.repair:SetShown(purchases)
        updateHeaders()
        refresh(true)
    end
    salesButton:SetScript("OnClick", function() switch(false) end)
    purchasesButton:SetScript("OnClick", function() switch(true) end)

    list = CreateFrame("Frame", nil, panel, "WowScrollBoxList")
    list:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -firstRowTop)
    list:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -28, -firstRowTop)
    list:SetHeight(24 * visibleRows)
    scrollBar = CreateFrame("EventFrame", nil, panel, "WowTrimScrollBar")
    scrollBar:SetScale(0.73)
    scrollBar:SetPoint("TOPLEFT", list, "TOPRIGHT", 3, 0)
    scrollBar:SetPoint("BOTTOMLEFT", list, "BOTTOMRIGHT", 3, 0)
    local view = CreateScrollBoxListLinearView()
    view:SetElementExtent(24)
    view:SetElementFactory(function(factory, entry)
        factory("Button", function(row)
            local group = entry.group
            if not row.fields then
                row.fields, row.cells = {}, {}
                row:RegisterForClicks("LeftButtonUp")
                row:SetScript("OnClick", function(self) clickTradeRow(self) end)
                row.shade = row:CreateTexture(nil, "BACKGROUND")
                row.shade:SetAllPoints()
                row:SetHighlightTexture("Interface/QuestFrame/UI-QuestTitleHighlight", "ADD")
                row:GetHighlightTexture():SetAlpha(0.55)
                row.icon = row:CreateTexture(nil, "ARTWORK")
                row.icon:SetSize(16, 16)
                for i = 1, #columns do
                    local field = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
                    field:SetJustifyH("LEFT")
                    field:SetMaxLines(1)
                    row.fields[i] = field
                    if i == 1 then row.icon:SetPoint("RIGHT", field, "LEFT", -5, 0) end
                    local cell = CreateFrame("Button", nil, row)
                    cell.column = i
                    cell.marketcraftHideHistoryHint = i == 1
                    cell:RegisterForClicks("LeftButtonUp")
                    cell:SetPoint("LEFT", i == 1 and row.icon or field, "LEFT")
                    cell:SetPoint("RIGHT", field, "RIGHT")
                    cell:SetPoint("TOP", row, "TOP")
                    cell:SetPoint("BOTTOM", row, "BOTTOM")
                    cell:SetScript("OnEnter", showSaleTooltip)
                    cell:SetScript("OnLeave", leaveSaleCell)
                    cell:SetScript("OnHide", leaveSaleCell)
                    cell:SetScript("OnClick", function(self) clickTradeRow(self:GetParent(), self) end)
                    row.cells[i] = cell
                end
            end
            for _, cell in pairs(row.cells) do leaveSaleCell(cell) end
            row.shade:SetColorTexture(0.55, 0.72, 0.8, entry.index % 2 == 0 and 0.075 or 0.025)
            row.group = group
            positionColumns(row, row.fields, row.icon)
            for i, cell in pairs(row.cells) do cell:SetShown(not group.purchased or i <= 3) end
            row.icon:SetTexture(group.itemID and addon.ItemIcon(group.itemID) or 134400)
            row.fields[1]:SetText(group.name)
            local r, g, b = 1, 1, 1
            if group.itemID then r, g, b = addon.QualityColor(group.itemID) end
            row.fields[1]:SetTextColor(r, g, b)
            row.fields[2]:SetText(not group.missingQuantity and addon.FormatQuantity(group.quantity) or "—")
            row.fields[3]:SetText(addon.Money(averageUnitPrice(group)))
            if group.purchased then
                row.fields[4]:SetText(addon.Money(group.paid))
            else
                row.fields[4]:SetText(costText(group))
                row.fields[5]:SetText(formatMoney(group.profit, group.estimated))
            end
        end)
    end)
    ScrollUtil.InitScrollBoxListWithScrollBar(list, scrollBar, view)
    scrollBar:Hide()
    local function layout()
        local height = panel:GetHeight()
        if panel:GetWidth() <= 56 or height <= 0 then return end
        local rowHeight = math.max(14, math.min(24, math.floor((height - 31 - firstRowTop - 2) / visibleRows)))
        list:SetHeight(rowHeight * visibleRows)
        view:SetElementExtent(rowHeight)
        updateHeaders()
        list:ForEachFrame(function(row)
            if row.fields then positionColumns(row, row.fields, row.icon) end
        end)
    end
    panel:SetScript("OnSizeChanged", layout)
    panel:SetScript("OnHide", function()
        calendar:Hide()
        closeCostDialog()
    end)
    panel:SetScript("OnShow", function()
        if mainPanel then mainPanel:Hide() end
        estimateCheck:SetChecked(addon.char.estimateSaleProfit == true)
        layout()
        switch(browsingPurchases)
    end)
    if tabs then
        tabs:CreateTab("MarketcraftSales", panel, L.SALES_TAB, L.SALES_TITLE)
        tab = tabs:GetButton("MarketcraftSales")
    else
        tab = CreateFrame("Button", nil, AuctionHouseFrame, "UIPanelButtonTemplate")
        tab:SetSize(85, 23)
        tab:SetPoint("LEFT", fallbackTab, "RIGHT", 4, 0)
        tab:SetText(L.SALES_TAB)
        tab:SetScript("OnClick", function() panel:SetShown(not panel:IsShown()) end)
        mainPanel:HookScript("OnShow", function() panel:Hide() end)
        AuctionHouseFrame:HookScript("OnHide", function() panel:Hide() end)
    end
    addon.UpdateSalesTabVisibility()
end
