local _, addon = ...

local ah = C_AuctionHouse
if not ah then return end

local quote, pendingCommodity, searchKey
local pendingItems = {}
local frame = CreateFrame("Frame")

local function startCommodity(id, quantity)
    quote = {itemID = id, quantity = quantity, commodity = true}
end

local function confirmCommodity(id, quantity)
    if quote and quote.itemID == id and quote.quantity == quantity then
        pendingCommodity = quote
    else
        pendingCommodity = nil
    end
end

local function placeBid(auctionID, amount)
    if not addon.Positive(auctionID) or not addon.Positive(amount) then return end
    local info = ah.GetAuctionInfoByID and ah.GetAuctionInfoByID(auctionID)
    local key = info and info.itemKey or searchKey
    if not key then return end
    local quantity
    if ah.GetNumItemSearchResults and ah.GetItemSearchResultInfo then
        for i = 1, ah.GetNumItemSearchResults(key) or 0 do
            local result = ah.GetItemSearchResultInfo(key, i)
            if result and result.auctionID == auctionID then
                quantity = addon.Positive(result.quantity)
                info = result
                break
            end
        end
    end
    if info and amount == info.buyoutAmount then
        pendingItems[auctionID] = {itemID = key.itemID, quantity = quantity, paid = amount}
    end
end

if ah.StartCommoditiesPurchase and ah.ConfirmCommoditiesPurchase and ah.CancelCommoditiesPurchase then
    hooksecurefunc(ah, "StartCommoditiesPurchase", startCommodity)
    hooksecurefunc(ah, "ConfirmCommoditiesPurchase", confirmCommodity)
    hooksecurefunc(ah, "CancelCommoditiesPurchase", function() quote = nil end)
    frame:RegisterEvent("COMMODITY_PRICE_UPDATED")
    frame:RegisterEvent("COMMODITY_PRICE_UNAVAILABLE")
    frame:RegisterEvent("COMMODITY_PURCHASE_SUCCEEDED")
    frame:RegisterEvent("COMMODITY_PURCHASE_FAILED")
end

if ah.PlaceBid then
    hooksecurefunc(ah, "PlaceBid", placeBid)
    frame:RegisterEvent("AUCTION_HOUSE_PURCHASE_COMPLETED")
    frame:RegisterEvent("ITEM_SEARCH_RESULTS_UPDATED")
end

frame:RegisterEvent("AUCTION_HOUSE_CLOSED")
frame:SetScript("OnEvent", function(_, event, value, total)
    if event == "COMMODITY_PRICE_UPDATED" then
        if quote and (quote ~= pendingCommodity or not quote.paid) then quote.paid = addon.Positive(total) end
    elseif event == "COMMODITY_PRICE_UNAVAILABLE" then
        if quote ~= pendingCommodity then quote = nil end
    elseif event == "COMMODITY_PURCHASE_SUCCEEDED" or event == "COMMODITY_PURCHASE_FAILED" then
        local purchase = pendingCommodity
        pendingCommodity = nil
        if quote == purchase then quote = nil end
        if event == "COMMODITY_PURCHASE_SUCCEEDED" and purchase then addon.RecordAuctionPurchase(purchase) end
    elseif event == "ITEM_SEARCH_RESULTS_UPDATED" then
        searchKey = value
    elseif event == "AUCTION_HOUSE_PURCHASE_COMPLETED" then
        -- Commodities can also emit this event with auctionID zero.
        local purchase = pendingItems[value]
        if purchase then
            pendingItems[value] = nil
            addon.RecordAuctionPurchase(purchase)
        end
    elseif event == "AUCTION_HOUSE_CLOSED" then
        quote, pendingCommodity, searchKey, pendingItems = nil, nil, nil, {}
    end
end)
