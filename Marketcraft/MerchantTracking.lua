local _, addon = ...

local frame = CreateFrame("Frame")
local active, baseline, timer, purchases, purchaseDeadline, cursorPurchase, repairRequested, guildRepair
local repairDeadline
local updateEvents = {"PLAYER_MONEY", "MERCHANT_UPDATE", "BAG_UPDATE_DELAYED",
    "UNIT_INVENTORY_CHANGED", "UPDATE_INVENTORY_DURABILITY"}

function addon.IsMerchantTrackingEnabled(kind)
    local settings = addon.char and addon.char.merchantTracking
    return settings and settings[kind] == true
end

function addon.GetMerchantTransactions(kind)
    local history = addon.char and addon.char.merchantTransactions
    return history and history[kind]
end

function addon.GetMerchantItemHistory(kind)
    local char = addon.char
    local field = kind == "purchase" and "merchantPurchases" or "merchantSales"
    local history = char[field]
    if not history then
        history = {}
        char[field] = history
        for _, entry in ipairs(addon.GetMerchantTransactions(kind) or {}) do
            local id = tonumber(entry.label:match("item:(%d+)"))
            if id then
                history[#history + 1] = {itemID = id, quantity = entry.quantity, at = entry.at}
            end
        end
    end
    return history
end

local function totals()
    local char = addon.char
    if not char.merchantTotals then
        char.merchantTotals = {}
        -- Earlier versions only saved the entries available in the tooltip.
        for kind, entries in pairs(char.merchantTransactions or {}) do
            local total = 0
            for _, entry in ipairs(entries) do total = total + entry.copper end
            char.merchantTotals[kind] = total
        end
    end
    return char.merchantTotals
end

function addon.GetMerchantRecordedTotal(kind)
    return totals()[kind] or 0
end

local function addDailyAmount(daily, kind, at, copper)
    local day = addon.TradeDayKey(at)
    local amounts = daily[kind] or {}
    amounts[day] = (amounts[day] or 0) + copper
    daily[kind] = amounts
end

local function dailyTotals()
    local char = addon.char
    if not char.merchantDailyTotals then
        local daily = {}
        for kind, entries in pairs(char.merchantTransactions or {}) do
            for _, entry in ipairs(entries) do
                if addon.Positive(entry.at) then addDailyAmount(daily, kind, entry.at, entry.copper) end
            end
        end
        char.merchantDailyTotals = daily
    end
    return char.merchantDailyTotals
end

function addon.GetMerchantTradeTotal(kind, firstDay, lastDay)
    if not addon.IsMerchantTrackingEnabled(kind) then return 0 end
    if not firstDay then return addon.GetMerchantRecordedTotal(kind) end
    local total = 0
    local amounts = dailyTotals()[kind]
    if amounts then
        for day, copper in pairs(amounts) do
            if day >= firstDay and day <= lastDay then total = total + copper end
        end
    end
    return total
end

local function record(kind, label, quantity, copper, id)
    local char = addon.char
    local tradeTotals = totals()
    local daily = dailyTotals()
    char.merchantTransactions = char.merchantTransactions or {}
    local entries = char.merchantTransactions[kind] or {}
    char.merchantTransactions[kind] = entries
    local at = GetServerTime()
    if kind == "purchase" or kind == "sale" then
        id = id or tonumber(label:match("item:(%d+)"))
        if id then
            local history = addon.GetMerchantItemHistory(kind)
            history[#history + 1] = {itemID = id, quantity = quantity, at = at}
        end
    end
    entries[#entries + 1] = {label = label, quantity = quantity, copper = copper, at = at}
    if #entries > 10 then table.remove(entries, 1) end
    tradeTotals[kind] = (tradeTotals[kind] or 0) + copper
    addDailyAmount(daily, kind, at, copper)
    addon.RefreshSales()
end

local function snapshot()
    local state = {money = GetMoney(), counts = {}, buyback = {}}
    local trackRepairs = CanMerchantRepair()
    if trackRepairs then
        state.repairCost = GetRepairAllCost()
        state.durability = {}
        for slot = 1, 19 do
            local durability, maximum = GetInventoryItemDurability(slot)
            if maximum and maximum > 0 then
                local guid = C_Item.GetItemGUID(ItemLocation:CreateFromEquipmentSlot(slot))
                if guid then
                    state.durability[guid] = {value = durability, link = GetInventoryItemLink("player", slot)}
                end
            end
        end
    end
    for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info then
                state.counts[info.itemID] = (state.counts[info.itemID] or 0) + info.stackCount
                if trackRepairs then
                    local durability, maximum = C_Container.GetContainerItemDurability(bag, slot)
                    if maximum and maximum > 0 then
                        local guid = C_Item.GetItemGUID(ItemLocation:CreateFromBagAndSlot(bag, slot))
                        if guid then state.durability[guid] = {value = durability, link = info.hyperlink} end
                    end
                end
            end
        end
    end
    for slot = 1, GetNumBuybackItems() do
        local _, _, price, quantity = GetBuybackItemInfo(slot)
        local link = GetBuybackItemLink(slot)
        if not (link and price and quantity) then
            state.buyback = nil
            break
        end
        state.buyback[slot] = {link = link, price = price, quantity = quantity}
    end
    return state
end

local function sameSale(a, b)
    return a.link == b.link and a.price == b.price and a.quantity == b.quantity
end

local function firstNewSale(before, after, copper)
    if not before or not after or copper <= 0 then return end
    local total = 0
    for first = #after, 1, -1 do
        total = total + after[first].price
        if total > copper then return end
        local offset = #before - first + 1
        if total == copper and (offset == 0 or (offset > 0 and #after == BUYBACK_ITEMS_PER_PAGE)) then
            local matches = true
            for i = 1, first - 1 do
                if not sameSale(before[i + offset], after[i]) then
                    matches = false
                    break
                end
            end
            if matches and (first > 1 or offset == 0) then return first end
        end
    end
end

local function purchasesMatch(before, after, copper)
    local quantities, total = {}, 0
    for _, purchase in ipairs(purchases) do
        total = total + purchase.price
        quantities[purchase.id] = (quantities[purchase.id] or 0) + purchase.quantity
    end
    if total ~= copper then return false end
    for id, quantity in pairs(quantities) do
        if (after[id] or 0) - (before[id] or 0) ~= quantity then return false end
    end
    return true
end

local function confirmedRepair(before, after)
    if not repairRequested or not before.repairCost or not after.repairCost then return 0 end
    local cost = before.repairCost - after.repairCost
    if cost <= 0 then return 0 end
    local repaired, label = 0
    for guid, item in pairs(before.durability) do
        local current = after.durability[guid]
        if current and current.value > item.value then
            repaired, label = repaired + 1, current.link
        end
    end
    if repaired == 1 then return cost, label end
    return repaired > 1 and repairRequested == "all" and cost or 0
end

local function reconcile(closing)
    timer = nil
    local before, after = baseline, snapshot()
    local copper = after.money - before.money
    if purchases == nil then
        local repairCost, repairLabel = confirmedRepair(before, after)
        local proceeds = copper + repairCost
        local firstSale = firstNewSale(before.buyback, after.buyback, proceeds)
        local paidRepair = repairCost > 0 and (firstSale or proceeds == 0)
        if not closing and repairDeadline and not paidRepair and GetTime() < repairDeadline then
            timer = C_Timer.NewTimer(0.2, function() reconcile() end)
            return
        end
        if guildRepair and repairCost > 0 then
            local guildSale = firstNewSale(before.buyback, after.buyback, copper)
            if guildSale or copper == 0 then
                firstSale = not paidRepair and guildSale or nil
                paidRepair = false
            end
        end
        if paidRepair then record("repair", repairLabel, nil, repairCost) end
        if firstSale then
            for i = firstSale, #after.buyback do
                local sale = after.buyback[i]
                record("sale", sale.link, sale.quantity, sale.price)
            end
        end
    elseif purchases and copper < 0 and not repairRequested and purchasesMatch(before.counts, after.counts, -copper) then
        for _, purchase in ipairs(purchases) do
            record("purchase", purchase.link, purchase.quantity, purchase.price, purchase.id)
        end
    elseif purchases and not closing and copper <= 0 and not repairRequested and GetTime() < purchaseDeadline then
        timer = C_Timer.NewTimer(0.2, function() reconcile() end)
        return
    end
    baseline, purchases, purchaseDeadline, repairRequested, guildRepair = after, nil, nil, nil, nil
    repairDeadline = nil
end

local function schedule()
    -- Money, bag and merchant updates for one action can arrive separately.
    if not timer then timer = C_Timer.NewTimer(0.2, function() reconcile() end) end
end

local function start()
    if active or not addon.char then return end
    -- Another addon's merchant handler can call a vendor API before our MERCHANT_SHOW handler.
    active, baseline = true, snapshot()
    for _, event in ipairs(updateEvents) do frame:RegisterEvent(event) end
end

local function reset()
    if timer then timer:Cancel() end
    timer, baseline, purchases, repairRequested = nil, nil, nil, nil
    active, purchaseDeadline, cursorPurchase, guildRepair, repairDeadline = nil, nil, nil, nil, nil
    for _, event in ipairs(updateEvents) do frame:UnregisterEvent(event) end
end

function addon.SetMerchantTrackingEnabled(kind, enabled)
    addon.char.merchantTracking = addon.char.merchantTracking or {}
    addon.char.merchantTracking[kind] = enabled
end

frame:RegisterEvent("MERCHANT_SHOW")
frame:RegisterEvent("MERCHANT_CLOSED")
frame:SetScript("OnEvent", function(_, event, unit)
    if event == "MERCHANT_SHOW" then
        start()
    elseif event == "MERCHANT_CLOSED" then
        if purchases then
            if timer then timer:Cancel() end
            reconcile(true)
        end
        reset()
    elseif baseline and (event ~= "UNIT_INVENTORY_CHANGED" or unit == "player") then
        if not repairRequested and baseline.durability and InRepairMode() then repairRequested = "single" end
        schedule()
    end
end)

local function merchantPurchase(index, quantity)
    local info = C_MerchantFrame.GetItemInfo(index)
    if not info or not info.name or info.price <= 0 or info.hasExtendedCost
        or (info.currencyID and info.currencyID ~= 0) then return end
    local link = GetMerchantItemLink(index)
    local id = GetMerchantItemID(index) or (link and tonumber(link:match("item:(%d+)")))
    if not id or id <= 0 then return end
    local stack = math.max(info.stackCount or 0, 1)
    quantity = quantity or stack
    local price = math.floor(info.price * quantity / stack)
    return {id = id, link = link or info.name, quantity = quantity, price = price}
end

local function queuePurchase(purchase)
    if purchases ~= false then
        if purchase then
            purchases = purchases or {}
            purchases[#purchases + 1] = purchase
            purchaseDeadline = GetTime() + 1.5
        else
            purchases = false
        end
    end
    schedule()
end

hooksecurefunc("BuyMerchantItem", function(index, quantity)
    if not baseline then return end
    cursorPurchase = nil
    queuePurchase(merchantPurchase(index, quantity))
end)

hooksecurefunc("PickupMerchantItem", function(index)
    if baseline then
        cursorPurchase = GetCursorInfo() == "merchant" and merchantPurchase(index) or nil
    end
end)

hooksecurefunc(C_Container, "PickupContainerItem", function()
    if cursorPurchase then
        local purchase = cursorPurchase
        cursorPurchase = nil
        if GetCursorInfo() ~= "merchant" then queuePurchase(purchase) end
    end
end)

hooksecurefunc("ClearCursor", function()
    cursorPurchase = nil
end)

hooksecurefunc("RepairAllItems", function(useGuildFunds)
    if CanMerchantRepair() then start() end
    if baseline and baseline.durability then
        if useGuildFunds and useGuildFunds ~= 0 then
            guildRepair = true
        else
            repairRequested = "all"
            repairDeadline = GetTime() + 1.5
        end
        schedule()
    end
end)

local function onVendorSale()
    if not active and C_PlayerInteractionManager.IsInteractingWithNpcOfType(Enum.PlayerInteractionType.Merchant) then
        start()
        if baseline then schedule() end
    end
end

hooksecurefunc(C_Container, "UseContainerItem", onVendorSale)
hooksecurefunc(C_MerchantFrame, "SellAllJunkItems", onVendorSale)
