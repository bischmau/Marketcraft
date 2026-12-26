local _, addon = ...
local L = addon.L
local ah = C_AuctionHouse
local hooked = {}
local scanHouses = {}
local scanEvents = {}
local scanProgress = {}
local listener = {}
local showPriceAlerts

local function auctionHouseFaction()
    local faction = UnitFactionGroup("npc")
    if faction then return faction end
    -- A neutral auctioneer has no faction. An unavailable NPC token is different:
    -- the interaction can open before WoW exposes the auctioneer as "npc".
    if UnitExists and UnitExists("npc") then return "Neutral" end
end

function addon.ScanProgress()
    return scanProgress.browse or scanProgress.replicate
end

function listener:ReceiveEvent(event, payload)
    local rule = scanEvents[event]
    if not rule then return end
    if rule.phase == "start" then
        local house = auctionHouseFaction() or addon.lastHouse
        scanHouses[rule.kind] = addon.CanScanAuctionHouse(house) and house or false
        scanProgress[rule.kind] = scanHouses[rule.kind] and 0 or nil
    elseif rule.phase == "progress" then
        if scanProgress[rule.kind] ~= nil and type(payload) == "number" then
            scanProgress[rule.kind] = math.max(0, math.min(100, math.floor(payload * 100 + 0.5)))
        end
    elseif rule.phase == "failed" then
        local house = scanHouses[rule.kind]
        if addon.IsFactionAuctionHouse(house) and addon.db then
            addon.Market(house).lastScanFailureAt = GetServerTime()
        end
        if house and addon.db then
            addon.ChatMessage(L.SCAN_ABORTED, "MC -")
        end
        scanHouses[rule.kind] = false
        scanProgress[rule.kind] = nil
    else
        local house = scanHouses[rule.kind]
        if house == nil and addon.auctionOpen then house = addon.lastHouse end
        scanHouses[rule.kind] = nil
        scanProgress[rule.kind] = nil
        if house then addon.ImportScan(payload, house, rule.kind == "browse") end
    end
    addon.UpdateScanProgress()
end

local registeredScanBus

local function registerScans()
    local bus = Auctionator and Auctionator.EventBus
    if not bus or not bus.Register then return end
    if registeredScanBus == bus then return true end
    local names = {}
    local function add(source, kind)
        local events = source and source.Events
        if not events or not events.ScanComplete then return end
        for phase, event in pairs({start = events.ScanStart, failed = events.ScanFailed, progress = events.ScanProgress, complete = events.ScanComplete}) do
            scanEvents[event] = {kind = kind, phase = phase}
            names[#names + 1] = event
        end
    end
    add(Auctionator.FullScan, "replicate")
    add(Auctionator.IncrementalScan, "browse")
    if #names > 0 then
        bus:Register(listener, names)
        registeredScanBus = bus
        return true
    end
end

local function favoriteKey(key)
    local id = key and addon.Positive(key.itemID)
    if not id then return end
    return ("%d:%d:%d:%d"):format(id, key.itemLevel or 0, key.itemSuffix or 0, key.battlePetSpeciesID or 0)
end

function addon.IsFavoriteVariant(key)
    if (key.itemSuffix or 0) ~= 0 or (key.battlePetSpeciesID or 0) ~= 0 then return true end
    local level = key.itemLevel or 0
    if level == 0 then return false end
    local name, _, _, baseLevel, _, _, _, _, equipLocation = C_Item.GetItemInfo(key.itemID)
    if not name or equipLocation == nil then return true end
    if equipLocation == "" then return false end
    return level ~= baseLevel
end

local function rememberFavorite(key, isFavorite)
    local tuple = favoriteKey(key)
    if not tuple then return end
    local favorites = addon.char.favorites
    if not isFavorite then favorites[tuple] = nil; return end
    favorites[tuple] = {itemID = key.itemID, itemLevel = key.itemLevel or 0,
        itemSuffix = key.itemSuffix or 0, battlePetSpeciesID = key.battlePetSpeciesID or 0}
end

function addon.SyncFavorites(includeBrowse)
    if not addon.auctionOpen or not ah.IsFavoriteItem then return end
    for _, key in pairs(addon.char.favorites) do
        -- Pass only documented ItemKey fields.
        local query = {itemID = key.itemID, itemLevel = key.itemLevel,
            itemSuffix = key.itemSuffix, battlePetSpeciesID = key.battlePetSpeciesID}
        if not ah.IsFavoriteItem(query) then rememberFavorite(query, false) end
    end
    if includeBrowse and ah.GetBrowseResults then
        for _, result in ipairs(ah.GetBrowseResults() or {}) do
            local key = result.itemKey
            if key and ah.IsFavoriteItem(key) then rememberFavorite(key, true) end
        end
    end
end

-- Discover already saved base-item favorites from the imported market keys.
-- WoW can supply other variants through its own Favorites browse results.
local discovery
function addon.DiscoverFavorites()
    if not addon.auctionOpen or not ah.MakeItemKey or not ah.IsFavoriteItem then return end
    local market = addon.Market()
    if not market.at or (discovery and discovery.items == market.items) then return end
    local state = {items = market.items}
    discovery = state
    local id
    local function step()
        if discovery ~= state or not addon.auctionOpen or addon.Market().items ~= state.items then return end
        for _ = 1, 200 do
            id = next(state.items, id)
            if not id then addon.Refresh(); return end
            local key = ah.MakeItemKey(id, 0, 0, 0)
            if key and ah.IsFavoriteItem(key) then rememberFavorite(key, true) end
        end
        C_Timer.After(0, step)
    end
    C_Timer.After(0, step)
end

local function isAlt()
    return IsAltKeyDown() and not IsShiftKeyDown() and not IsControlKeyDown()
end

local bankTabsDragWarned
local function warnBankTabsDrag(mouse)
    if bankTabsDragWarned or mouse ~= "LeftButton" or not isAlt() or InCombatLockdown()
        or not GetMouseFoci or not C_AddOns or not C_AddOns.IsAddOnLoaded
        or not C_AddOns.IsAddOnLoaded("BankTabs") then return end

    -- The BankTabs title-bar grip also has a tint, but has its own art texture.
    local focus = (GetMouseFoci() or {})[1]
    if not focus or not focus.csOurs or not focus.tint or focus.art then return end
    local parent = focus:GetParent()
    local name = parent and parent:GetName()
    if not name or (name ~= "ContainerFrameCombinedBags" and not name:match("^ContainerFrame%d+$")) then return end

    StaticPopupDialogs.MARKETCRAFT_BANKTABS_DRAG = {
        text = "%s",
        button1 = OKAY,
        timeout = 0,
        hideOnEscape = true,
    }
    bankTabsDragWarned = StaticPopup_Show("MARKETCRAFT_BANKTABS_DRAG", L.BANKTABS_DRAG_WARNING) ~= nil
end

local bankHistoryCells = setmetatable({}, {__mode = "k"})

function addon.WatchBankHistoryCell(cell)
    if not cell or not cell.HookScript or bankHistoryCells[cell] then return end
    -- BankTabs Vault cells contain a snapshot rather than a live container slot.
    if type(cell.csItem) ~= "table" or not addon.Positive(cell.csItem.id) then return end
    bankHistoryCells[cell] = true
    cell:HookScript("OnClick", function(self, mouse)
        if mouse ~= "LeftButton" or not isAlt() then return end
        local item = self.csItem
        local id = type(item) == "table" and addon.Positive(item.id)
        if id then addon.OpenPricedHistory(id, true) end
    end)
end

local hoveredRecipeReagent

local function installRecipeReagentTooltip()
    if not GameTooltip.SetRecipeReagentItem then return end
    local function clearReagent() hoveredRecipeReagent = nil end
    GameTooltip:HookScript("OnTooltipCleared", clearReagent)
    GameTooltip:HookScript("OnHide", clearReagent)
    hooksecurefunc(GameTooltip, "SetRecipeReagentItem", function(_, recipeID, slotIndex)
        clearReagent()
        local trade = C_TradeSkillUI
        local recipe = trade and trade.GetRecipeSchematic and trade.GetRecipeSchematic(recipeID, false)
        for _, slot in ipairs(recipe and recipe.reagentSlotSchematics or {}) do
            if slot.dataSlotIndex == slotIndex and slot.reagents and #slot.reagents == 1 then
                hoveredRecipeReagent = slot.reagents[1].itemID
                break
            end
        end
    end)
end

local function openProfessionHistory(mouse)
    if mouse ~= "LeftButton" or not isAlt() or not GameTooltip:IsShown() then return end
    local page = ProfessionsFrame and ProfessionsFrame.CraftingPage
    local form = page and page.SchematicForm
    if not form or not form:IsVisible() then return end

    local focus = GetMouseFoci and GetMouseFoci()[1] or GetMouseFocus and GetMouseFocus()
    while focus and focus ~= form do
        focus = focus.GetParent and focus:GetParent()
    end
    if focus ~= form then return end

    local _, link = GameTooltip:GetItem()
    local id = type(link) == "string" and not (issecretvalue and issecretvalue(link))
        and tonumber(link:match("item:(%d+)"))
    local data = GameTooltip.GetPrimaryTooltipData and GameTooltip:GetPrimaryTooltipData()
    if not id and data and data.type == Enum.TooltipDataType.Item then id = addon.Positive(data.id) end
    id = hoveredRecipeReagent or id
    if id then addon.OpenPricedHistory(id, true) end
end

function addon.RequestScan(kind)
    if not addon.auctionOpen or InCombatLockdown() then return L.SCAN_UNAVAILABLE end
    if not addon.CanScanAuctionHouse(auctionHouseFaction() or addon.lastHouse) then return L.FACTION_AH_ONLY end
    local state = Auctionator and Auctionator.State
    local fast = state and state.FullScanFrameRef
    local slow = state and state.IncrementalScanFrameRef
    local requested = fast
    if kind == "slow" then requested = slow end
    if not requested or not requested.InitiateScan then return L.AUCTIONATOR_NOT_READY end
    if (fast and fast.inProgress) or (slow and slow.doingFullScan)
        or scanHouses.replicate or scanHouses.browse then return L.SCAN_RUNNING end
    if ah.IsThrottledMessageSystemReady and not ah.IsThrottledMessageSystemReady() then
        return L.AH_BUSY
    end
    if kind == "fast" and fast.CanInitiate and not fast:CanInitiate() then
        return fast.NextScanMessage and fast:NextScanMessage() or L.SCAN_COOLDOWN
    end
    requested:InitiateScan()
end

function addon.SearchItem(id)
    if not addon.auctionOpen or InCombatLockdown() then return L.SEARCH_UNAVAILABLE end
    if ah.IsThrottledMessageSystemReady and not ah.IsThrottledMessageSystemReady() then
        return L.AH_BUSY
    end
    local frame = AuctionHouseFrame
    local bar = frame and frame.SearchBar
    local modes = AuctionHouseFrameDisplayMode
    if not bar or not bar.SetSearchText or not bar.StartSearch or not modes or not frame.SetDisplayMode then
        return L.SEARCH_MISSING
    end
    local name = C_Item.GetItemNameByID(id)
    if not name then
        C_Item.RequestLoadItemDataByID(id)
        return L.ITEM_LOADING
    end
    local categories = frame.GetCategoriesList and frame:GetCategoriesList()
    if categories and categories.SetSelectedCategory then categories:SetSelectedCategory(nil) end
    frame:SetDisplayMode(modes.Buy)
    bar:SetSearchText(name)
    bar:StartSearch()
end

local function searchTradeItems(id)
    local ids = addon.TradeSearchItems(id)
    if not ids or #ids == 0 then return end
    if #ids == 1 then return addon.SearchItem(ids[1]) end
    if not addon.auctionOpen or InCombatLockdown() then return L.SEARCH_UNAVAILABLE end
    if ah.IsThrottledMessageSystemReady and not ah.IsThrottledMessageSystemReady() then return L.AH_BUSY end
    if not ah.SearchForItemKeys or not ah.MakeItemKey or #ids > 100 then
        return L.TRADE_MULTI_SEARCH_UNAVAILABLE
    end
    local house, modes = AuctionHouseFrame, AuctionHouseFrameDisplayMode
    if not house or not modes or not house.SetDisplayMode then return L.SEARCH_MISSING end
    local keys = {}
    for _, itemID in ipairs(ids) do keys[#keys + 1] = ah.MakeItemKey(itemID) end
    local categories = house.GetCategoriesList and house:GetCategoriesList()
    if categories and categories.SetSelectedCategory then categories:SetSelectedCategory(nil) end
    house:SetDisplayMode(modes.Buy)
    local bar = house.SearchBar
    if bar and bar.SetSearchText then bar:SetSearchText("") end
    local ok = pcall(ah.SearchForItemKeys, keys, {})
    if not ok then return L.SEARCH_UNAVAILABLE end
end

local queuedTradeSearch
function addon.AddRecipeShoppingList(recipe, recipeID)
    local api = Auctionator and Auctionator.API and Auctionator.API.v1
    if not api or not api.CreateShoppingList or not api.ConvertToSearchString then
        return L.RECIPE_SHOPPING_UNAVAILABLE
    end
    if not next(recipe.ingredients) then return L.RECIPE_SHOPPING_EMPTY end
    local terms = {}
    for id, quantity in pairs(recipe.ingredients) do
        local name = C_Item.GetItemNameByID(id)
        if not name then
            if C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
            return L.RECIPE_SHOPPING_LOADING
        end
        local ok, term = pcall(api.ConvertToSearchString, "Marketcraft", {
            searchString = name, isExact = true, quantity = quantity,
        })
        if not ok or not term then return L.RECIPE_SHOPPING_UNAVAILABLE end
        terms[#terms + 1] = term
    end
    table.sort(terms)
    local name = ("MC - %s (%d)"):format(recipe.name, recipeID)
    local ok = pcall(api.CreateShoppingList, "Marketcraft", name, terms)
    if not ok then return L.RECIPE_SHOPPING_UNAVAILABLE end
    return L.RECIPE_SHOPPING_ADDED:format(name)
end

function addon.QueueTradeSearch(id)
    if not addon.auctionOpen or not addon.Positive(id)
        or not (addon.tradeCrates[id] or addon.tradeWrits[id]) then return false end
    local alreadyQueued = queuedTradeSearch ~= nil
    queuedTradeSearch = id
    if not alreadyQueued then
        C_Timer.After(0, function()
            local itemID = queuedTradeSearch
            queuedTradeSearch = nil
            if not itemID or not addon.auctionOpen then return end
            local message = searchTradeItems(itemID)
            if message then addon.ChatMessage(message, "MC -") end
        end)
    end
    return true
end

local function itemClick(id, mouse)
    if not isAlt() then return end
    if mouse == "LeftButton" then addon.OpenPricedHistory(id, true)
    elseif mouse == "RightButton" then addon.QueueTradeSearch(id) end
end

-- Capture Alt-clicks before the bag can hand a right-click to UseContainerItem.
local bagTarget, bagID, bagSlot
local bagClick = CreateFrame("Button", nil, UIParent)
bagClick:SetFrameStrata("TOOLTIP")
bagClick:EnableMouse(true)
bagClick:RegisterForClicks("LeftButtonUp", "RightButtonDown")
bagClick:Hide()

local function bagItemID(bag, slot)
    if type(bag) ~= "number" or type(slot) ~= "number" or not C_Container then return end
    if C_Container.GetContainerItemID then return addon.Positive(C_Container.GetContainerItemID(bag, slot)) end
    local info = C_Container.GetContainerItemInfo and C_Container.GetContainerItemInfo(bag, slot)
    return info and addon.Positive(info.itemID)
end

local function isTradeItem(id)
    return id and (addon.tradeCrates[id] or addon.tradeWrits[id])
end

local function buttonBagSlot(button)
    if button == bagClick or not button.GetID then return end
    if button.GetBagID then return button:GetBagID(), button:GetID() end
    local name = button.GetName and button:GetName()
    if name and name:match("^ContainerFrame%d+Item%d+$") then
        local parent = button:GetParent()
        if parent and parent.GetID then return parent:GetID(), button:GetID() end
    end
end

local function watchBagModifier()
    if not addon.auctionOpen or not isAlt() or InCombatLockdown() then
        bagClick:Hide()
        return
    end
    if bagClick:IsShown() then return end
    local owner, bag, slot
    local mouseFrames = GetMouseFoci and GetMouseFoci()
    for _, focus in ipairs(mouseFrames or {}) do
        bag, slot = buttonBagSlot(focus)
        if bag ~= nil then owner = focus; break end
    end
    if not owner and bagTarget and bagTarget:IsVisible() and bagTarget.IsMouseOver and bagTarget:IsMouseOver() then
        owner, bag, slot = bagTarget, bagID, bagSlot
    end
    if not owner or not isTradeItem(bagItemID(bag, slot)) then return end
    bagTarget, bagID, bagSlot = owner, bag, slot
    bagClick:ClearAllPoints()
    bagClick:SetAllPoints(owner)
    bagClick:Show()
end

function addon.WatchTradeBagItem(tooltip)
    if not addon.auctionOpen then return end
    local owner = tooltip:GetOwner()
    if not owner or owner == bagClick or not owner.IsMouseOver then return end
    local bag, slot = buttonBagSlot(owner)
    local info = tooltip.info or tooltip.processingInfo
    if bag == nil and info and info.getterName == "GetBagItem" and info.getterArgs then
        bag, slot = unpack(info.getterArgs)
    end
    if bag == nil or slot == nil then return end
    bagTarget, bagID, bagSlot = owner, bag, slot
    watchBagModifier()
end

bagClick:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetBagItem(bagID, bagSlot)
end)
bagClick:SetScript("OnLeave", function()
    bagClick:Hide()
    if GameTooltip:IsOwned(bagClick) then GameTooltip:Hide() end
end)
bagClick:SetScript("OnUpdate", function()
    if not bagTarget or not bagTarget:IsVisible() then bagClick:Hide() end
end)
bagClick:SetScript("OnClick", function(_, mouse)
    if not addon.auctionOpen or not isAlt() or InCombatLockdown() then return end
    local id = bagItemID(bagID, bagSlot)
    if isTradeItem(id) then itemClick(id, mouse) end
end)

local ahTradeTarget, ahTradeID
local ahTradeClick = CreateFrame("Button", nil, UIParent)
ahTradeClick:SetFrameStrata("TOOLTIP")
ahTradeClick:EnableMouse(true)
ahTradeClick:RegisterForClicks("LeftButtonUp", "RightButtonUp")
ahTradeClick:Hide()

local function auctionTradeID(frame)
    local element = frame.GetElementData and frame:GetElementData()
    local key = frame.GetItemKey and frame:GetItemKey()
        or type(element) == "table" and element.itemKey or frame.itemKey
    return type(key) == "table" and addon.Positive(key.itemID) or nil
end

local function findAuctionTradeTarget(owner, hintID)
    local house = AuctionHouseFrame
    if not house then return end
    local current, target, id = owner
    while current and current ~= house do
        if current == house.BrowseResultsFrame or current == house.ItemBuyFrame
            or current == house.CommoditiesBuyFrame then
            id = id or hintID
            if isTradeItem(id) then return target or owner, id end
            return
        end
        local candidate = auctionTradeID(current)
        if candidate then target, id = current, candidate end
        current = current.GetParent and current:GetParent()
    end
end

local function watchAuctionTradeModifier()
    if not addon.auctionOpen or not isAlt() or InCombatLockdown() then
        ahTradeClick:Hide()
        return
    end
    if ahTradeClick:IsShown() then return end
    local target, id
    for _, focus in ipairs(GetMouseFoci and GetMouseFoci() or {}) do
        target, id = findAuctionTradeTarget(focus)
        if target then break end
    end
    if not target and ahTradeTarget and ahTradeTarget:IsVisible() and ahTradeTarget:IsMouseOver() then
        target, id = findAuctionTradeTarget(ahTradeTarget, ahTradeID)
    end
    if not target then return end
    ahTradeTarget, ahTradeID = target, id
    ahTradeClick:ClearAllPoints()
    ahTradeClick:SetAllPoints(target)
    ahTradeClick:Show()
end

function addon.WatchTradeAuctionItem(tooltip, id)
    if not addon.auctionOpen then return end
    local owner = tooltip:GetOwner()
    if not owner or owner == ahTradeClick then return end
    local target, itemID = findAuctionTradeTarget(owner, id)
    if not target or not target.IsMouseOver then return end
    ahTradeTarget, ahTradeID = target, itemID
    watchAuctionTradeModifier()
end

ahTradeClick:SetScript("OnEnter", function(self)
    C_Timer.After(0, function()
        if self:IsShown() then addon.ShowTradeItemTooltip(GameTooltip, self, ahTradeID) end
    end)
end)
ahTradeClick:SetScript("OnLeave", function(self) self:Hide() end)
ahTradeClick:SetScript("OnHide", function(self)
    if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
end)
ahTradeClick:SetScript("OnUpdate", function(self)
    local _, id = findAuctionTradeTarget(ahTradeTarget, ahTradeID)
    if id ~= ahTradeID or not ahTradeTarget or not ahTradeTarget:IsVisible() then self:Hide() end
end)
ahTradeClick:SetScript("OnClick", function(self, mouse)
    if not addon.auctionOpen or not isAlt() or InCombatLockdown() then return end
    local _, id = findAuctionTradeTarget(ahTradeTarget, ahTradeID)
    if id then itemClick(id, mouse) end
end)

local function selectMarketcraftTab()
    local tabs = LibStub and LibStub("LibAHTab-1-0", true)
    if tabs and tabs:DoesIDExist("MarketcraftAnalysis") then
        tabs:SetSelected("MarketcraftAnalysis")
    else
        addon.OpenFallbackTab()
    end
end

local function installAH()
    if not addon.auctionOpen then return end
    addon.AttachTab()
    addon.DiscoverFavorites()
    local frame = AuctionHouseFrame
    local browse = frame and frame.BrowseResultsFrame
    if browse and browse.OnBrowseResultSelected and not hooked[browse] then
        hooked[browse] = true
        hooksecurefunc(browse, "OnBrowseResultSelected", function(_, result)
            if not result or not result.itemKey then return end
            if isAlt() then
                itemClick(result.itemKey.itemID, GetMouseButtonClicked and GetMouseButtonClicked() or "LeftButton")
            end
        end)
    end
    local commodity = frame and frame.CommoditiesBuyFrame
    local item = frame and frame.ItemBuyFrame
    for _, display in pairs({commodity = commodity and commodity.BuyDisplay and commodity.BuyDisplay.ItemDisplay,
        item = item and item.ItemDisplay}) do
        if display.GetItemKey and not hooked[display] then
            hooked[display] = true
            local function onItemDisplayClick(self, mouse)
                if not isAlt() then return end
                local key = self:GetItemKey()
                if key then itemClick(key.itemID, mouse) end
            end
            if type(display.OnClick) == "function" then
                -- The icon calls the parent mixin directly, bypassing its frame script.
                hooksecurefunc(display, "OnClick", onItemDisplayClick)
            else
                display:HookScript("OnClick", onItemDisplayClick)
                if display.ItemButton then
                    display.ItemButton:HookScript("OnClick", function(_, mouse)
                        onItemDisplayClick(display, mouse)
                    end)
                end
            end
        end
    end
end

local frame = CreateFrame("Frame")
for _, event in ipairs({"PLAYER_LOGIN", "LOADING_SCREEN_DISABLED", "ADDON_LOADED", "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "TRADE_SKILL_SHOW",
    "TRADE_SKILL_LIST_UPDATE", "AUCTION_HOUSE_FAVORITES_UPDATED", "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED",
    "AUCTION_HOUSE_BROWSE_RESULTS_ADDED", "BAG_UPDATE_DELAYED", "GET_ITEM_INFO_RECEIVED",
    "MODIFIER_STATE_CHANGED", "GLOBAL_MOUSE_DOWN", "PLAYER_REGEN_DISABLED", "ITEM_SEARCH_RESULTS_UPDATED",
    "COMMODITY_SEARCH_RESULTS_UPDATED"}) do
    frame:RegisterEvent(event)
end

local refreshPending
local function queueRefresh()
    if refreshPending then return end
    refreshPending = true
    C_Timer.After(0.15, function()
        refreshPending = nil
        addon.Refresh()
        addon.RefreshSales()
    end)
end

local visiblePriceSearch

function addon.CancelVisiblePriceSearch()
    visiblePriceSearch = nil
end

local function sendPriceBatch(search, retries)
    if visiblePriceSearch ~= search then return end
    local state = Auctionator and Auctionator.State
    local fast = state and state.FullScanFrameRef
    local slow = state and state.IncrementalScanFrameRef
    if not addon.auctionOpen or InCombatLockdown() or not addon.IsFactionAuctionHouse(addon.lastHouse)
        or scanHouses.replicate or scanHouses.browse or addon.ScanProgress()
        or (fast and fast.inProgress) or (slow and slow.doingFullScan) then
        addon.CancelVisiblePriceSearch()
        return
    end
    if ah.IsThrottledMessageSystemReady and not ah.IsThrottledMessageSystemReady() then
        if retries > 0 then
            C_Timer.After(0.5, function() sendPriceBatch(search, retries - 1) end)
        else
            addon.CancelVisiblePriceSearch()
        end
        return
    end

    local keys, requested = {}, {}
    local last = math.min(#search.ids, search.nextIndex + 99)
    for index = search.nextIndex, last do
        local id = search.ids[index]
        keys[#keys + 1] = ah.MakeItemKey(id)
        requested[id] = true
    end
    search.nextIndex = last + 1
    search.items = requested
    search.expires = GetTime() + 15
    local ok = pcall(ah.SearchForItemKeys, keys, {})
    if not ok then addon.CancelVisiblePriceSearch() end
    return ok
end

function addon.SearchVisiblePrices(ids)
    if visiblePriceSearch and GetTime() <= visiblePriceSearch.expires then return end
    if #ids == 0 or not ah.SearchForItemKeys or not ah.MakeItemKey
        or not ah.HasFullBrowseResults or not ah.GetBrowseResults then return end
    local search = {ids = ids, nextIndex = 1, expires = GetTime() + 15}
    visiblePriceSearch = search
    return sendPriceBatch(search, 0)
end

local function captureVisiblePrices()
    local search = visiblePriceSearch
    if not search then return false end
    if GetTime() > search.expires or scanHouses.replicate or scanHouses.browse or addon.ScanProgress() then
        addon.CancelVisiblePriceSearch()
        return false
    end
    if not search.items then return false end
    if not ah.HasFullBrowseResults() then return true end

    local prices, quantities = {}, {}
    for _, row in ipairs(ah.GetBrowseResults() or {}) do
        local key = row.itemKey
        if key and search.items[key.itemID] then
            local price = addon.Positive(row.minPrice)
            local quantity = addon.Positive(row.totalQuantity)
            if price and quantity then
                local id = key.itemID
                prices[id] = math.min(prices[id] or price, price)
                quantities[id] = (quantities[id] or 0) + quantity
            end
        end
    end
    search.items = nil
    for id, price in pairs(prices) do addon.RecordSearchQuote(id, price, quantities[id]) end
    if search.nextIndex <= #search.ids then
        search.expires = GetTime() + 15
        C_Timer.After(0.5, function() sendPriceBatch(search, 10) end)
    else
        addon.CancelVisiblePriceSearch()
    end
    return true
end

local function captureBrowsePrice()
    if not addon.auctionOpen or not addon.IsFactionAuctionHouse(addon.lastHouse)
        or addon.ScanProgress() or not ah.GetBrowseResults
        or not ah.HasFullBrowseResults or not ah.HasFullBrowseResults() then return end
    local bar = AuctionHouseFrame and AuctionHouseFrame.SearchBar
    local box = bar and bar.SearchBox
    local text = box and box.GetText and box:GetText()
    if type(text) ~= "string" or (issecretvalue and issecretvalue(text)) then return end
    local query = strtrim(text):lower()
    if query == "" then return end

    local itemID, price, quantity
    for _, row in ipairs(ah.GetBrowseResults() or {}) do
        local key = row.itemKey
        local id = key and (key.itemSuffix or 0) == 0 and (key.battlePetSpeciesID or 0) == 0
            and addon.Positive(key.itemID)
        local name = id and C_Item.GetItemNameByID(id)
        if name and name:lower() == query then
            local minimum = addon.Positive(row.minPrice)
            local units = addon.Positive(row.totalQuantity)
            if itemID or not minimum or not units then return end
            itemID, price, quantity = id, minimum, units
        end
    end
    if itemID then addon.RecordSearchQuote(itemID, price, quantity) end
end

local function captureSearch(event, key)
    if not addon.auctionOpen or not addon.IsFactionAuctionHouse(addon.lastHouse) or addon.ScanProgress() then return end
    local commodity = event == "COMMODITY_SEARCH_RESULTS_UPDATED"
    if commodity and not addon.Positive(key) then return end
    if not commodity and (type(key) ~= "table" or (key.itemSuffix or 0) ~= 0
        or (key.battlePetSpeciesID or 0) ~= 0) then return end
    local id = addon.Positive(commodity and key or key.itemID)
    if not id then return end
    local full = commodity and ah.HasFullCommoditySearchResults or not commodity and ah.HasFullItemSearchResults
    local count = commodity and ah.GetNumCommoditySearchResults or not commodity and ah.GetNumItemSearchResults
    local result = commodity and ah.GetCommoditySearchResultInfo or not commodity and ah.GetItemSearchResultInfo
    if not full or not count or not result or not full(key) then return end
    local tiers, units = {}, 0
    for i = 1, count(key) do
        local row = result(key, i)
        local quantity = row and addon.Positive(row.quantity)
        if not quantity then return end
        units = units + quantity
        -- Search results give a per-item price and may group multiple listings at that price.
        local unitPrice = addon.Positive(commodity and row.unitPrice or not commodity and row.buyoutAmount)
        if unitPrice then
            tiers[unitPrice] = (tiers[unitPrice] or 0) + quantity
        end
    end
    local prices, packed = {}, {}
    for price in pairs(tiers) do prices[#prices + 1] = price end
    table.sort(prices)
    for i, price in ipairs(prices) do
        packed[i] = ("%.10f,%d;"):format(price, tiers[price])
    end
    addon.RecordSearchQuote(id, prices[1], units, table.concat(packed), tiers[prices[1]])
    queueRefresh()
end

frame:SetScript("OnEvent", function(_, event, ...)
    if event == "PLAYER_LOGIN" then
        addon.Init()
        addon.LoadPreferences()
        addon.ApplyLocale()
        addon.UpdateHistoryLabels()
        addon.RegisterSettings()
        addon.RegisterValuableLoot()
        addon.PrunePriceHistory()
        addon.RecoverScanBaseline()
        installRecipeReagentTooltip()
        if Auctionator and not registerScans() then
            addon.ChatMessage(L.SCAN_EVENTS_MISSING, "MC -")
        end
        if type(HandleModifiedItemClick) == "function" then
            hooksecurefunc("HandleModifiedItemClick", function(link)
                if not isAlt() or (issecretvalue and issecretvalue(link)) or type(link) ~= "string" then return end
                local mouse = GetMouseButtonClicked and GetMouseButtonClicked()
                if not mouse or mouse == "LeftButton" then
                    addon.OpenPricedHistory(tonumber(link:match("item:(%d+)")), true)
                end
            end)
        end
        if type(ContainerFrameItemButton_OnModifiedClick) == "function" then
            hooksecurefunc("ContainerFrameItemButton_OnModifiedClick", function(button, mouse)
                if mouse ~= "RightButton" or not addon.auctionOpen or not isAlt() then return end
                local bag, slot = buttonBagSlot(button)
                local id = bagItemID(bag, slot)
                if isTradeItem(id) then addon.QueueTradeSearch(id) end
            end)
        end
        if ah.SetFavoriteItem then
            hooksecurefunc(ah, "SetFavoriteItem", function(key, enabled)
                rememberFavorite(key, enabled)
                queueRefresh()
            end)
        end
    elseif not addon.db then
        return
    elseif event == "LOADING_SCREEN_DISABLED" then
        if addon.char then
            frame:UnregisterEvent(event)
            C_Timer.After(4, addon.NotifyPendingPriceAlerts)
            C_Timer.After(8, function()
                showPriceAlerts(true, true)
            end)
        end
    elseif event == "ADDON_LOADED" then
        if ... == "Auctionator" then
            addon.HookAuctionMaterialTooltip()
            registerScans()
            queueRefresh()
        end
    elseif event == "AUCTION_HOUSE_SHOW" then
        registerScans()
        addon.auctionOpen = true
        addon.UpdateHistoryRefreshTimer()
        addon.lastHouse = auctionHouseFaction() or "Unknown"
        C_Timer.After(0, function()
            if not addon.auctionOpen then return end
            addon.lastHouse = auctionHouseFaction() or addon.lastHouse
            installAH()
            if addon.preferences.openMarketcraftOnAH and not InCombatLockdown() then
                selectMarketcraftTab()
            end
            queueRefresh()
        end)
    elseif event == "AUCTION_HOUSE_CLOSED" then
        addon.CancelVisiblePriceSearch()
        addon.auctionOpen = false
        addon.UpdateHistoryRefreshTimer()
        addon.lastHouse = addon.playerHouse
        queuedTradeSearch = nil
        bagClick:Hide()
        bagTarget = nil
        ahTradeClick:Hide()
        ahTradeTarget, ahTradeID = nil, nil
        discovery = nil
        queueRefresh()
    elseif event == "ITEM_SEARCH_RESULTS_UPDATED" or event == "COMMODITY_SEARCH_RESULTS_UPDATED" then
        captureSearch(event, ...)
    elseif event == "GLOBAL_MOUSE_DOWN" then
        warnBankTabsDrag(...)
        openProfessionHistory(...)
    elseif event == "MODIFIER_STATE_CHANGED" then
        if isAlt() and GetMouseFoci then
            for _, focus in ipairs(GetMouseFoci() or {}) do addon.WatchBankHistoryCell(focus) end
        end
        watchBagModifier()
        watchAuctionTradeModifier()
    elseif event == "PLAYER_REGEN_DISABLED" then
        bagClick:Hide()
        ahTradeClick:Hide()
    elseif event == "TRADE_SKILL_SHOW" or event == "TRADE_SKILL_LIST_UPDATE" then
        C_Timer.After(0, function()
            addon.CaptureProfession()
            queueRefresh()
        end)
    elseif event == "AUCTION_HOUSE_FAVORITES_UPDATED" then
        addon.SyncFavorites()
        queueRefresh()
    elseif event == "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" or event == "AUCTION_HOUSE_BROWSE_RESULTS_ADDED" then
        addon.SyncFavorites(true)
        if not captureVisiblePrices() then captureBrowsePrice() end
        queueRefresh()
    else
        queueRefresh()
    end
end)

showPriceAlerts = function(finds, automatic)
    local alerts = {}
    local field = finds and "priceAlertNotices" or "priceAlerts"
    for id, alert in pairs(addon.char and addon.char[field] or {}) do
        if not finds or addon.PriceAlertNotice(id) then
            alerts[#alerts + 1] = {id = id, name = addon.Name(id), data = alert}
        end
    end
    if #alerts == 0 then
        if not automatic then
            local empty = finds and L.PRICE_FINDS_LIST_EMPTY or L.PRICE_ALERTS_LIST_EMPTY
            addon.ChatMessage(addon.chatAlertColor .. empty .. "|r")
        end
        return
    end
    table.sort(alerts, function(a, b)
        if a.name == b.name then return a.id < b.id end
        return a.name < b.name
    end)
    local title = finds and L.PRICE_FINDS_LIST_TITLE or L.PRICE_ALERTS_LIST_TITLE
    addon.ChatMessage(addon.chatAlertColor .. title .. "|r")
    local money = GetMoneyString or addon.Money
    for _, alert in ipairs(alerts) do
        local below = alert.data.below or alert.data.direction == "below"
        local direction = below and "<" or ">"
        local name = alert.name
        if finds then name = name .. " · " .. money(math.floor(alert.data.price + 0.5)) end
        addon.ChatMessage(("%s %s %s"):format(name, direction, money(alert.data.target)))
    end
end

local function confirmAlertAction(acknowledge)
    if not addon.char then return end
    local field = acknowledge and "priceAlertNotices" or "priceAlerts"
    local entries = addon.char[field]
    if not entries or not next(entries) then
        addon.ChatMessage(nil, acknowledge and L.PRICE_FINDS_LIST_EMPTY or L.PRICE_ALERTS_LIST_EMPTY)
        return
    end
    StaticPopupDialogs.MARKETCRAFT_CONFIRM_ALERT_ACTION = {
        text = "%s",
        button1 = YES,
        button2 = CANCEL,
        OnAccept = function(_, action) action() end,
        timeout = 0,
        hideOnEscape = true,
    }
    local prompt = acknowledge and L.PRICE_FINDS_ACK_CONFIRM or L.PRICE_ALERTS_DELETE_CONFIRM
    StaticPopup_Show("MARKETCRAFT_CONFIRM_ALERT_ACTION", prompt, nil, function()
        addon.char[field] = nil
        addon.UpdatePriceAlertNotice()
        addon.ChatMessage(acknowledge and L.PRICE_FINDS_ACK_DONE or L.PRICE_ALERTS_DELETE_DONE, "MC -")
    end)
end

local function showScanStatus()
    if not addon.db then return end
    local prefix = "MC - " .. L.STATUS_SCAN_LABEL .. ": "
    if not addon.IsFactionAuctionHouse(addon.lastHouse) then
        addon.ChatMessage(prefix .. L.FACTION_AH_ONLY)
        return
    end
    local lines = {}
    local function report(message)
        lines[#lines + 1] = message
    end
    local market = addon.Market()
    if not Auctionator then
        report(L.STATUS_NO_AUCTIONATOR)
    elseif addon.ScanProgress() then
        report(L.SCAN_RUNNING)
    end
    if market.at then
        report(L.STATUS_LAST_SCAN:format(addon.FormatScanTime(market.at, true), addon.FormatQuantity(addon.ScanItemCount(market))))
    elseif Auctionator then
        report(L.SCAN_TOOLTIP_NONE)
    end

    local comparison = market.scanComparison
    local failure = market.lastScanFailureAt
    if failure and failure >= (market.at or 0) and failure >= (comparison and comparison.at or 0) then
        report(L.SCAN_ABORTED .. " (" .. addon.FormatScanTime(failure, true) .. ")")
    elseif comparison and comparison.rejected then
        report(L.STATUS_REJECTED:format(addon.FormatQuantity(comparison.count), addon.FormatScanTime(comparison.at, true)))
    end
    local possibleGap = comparison and not comparison.rejected and comparison.at == market.at
        and comparison.significant and comparison.count < comparison.previous
    if possibleGap then
        report(L.STATUS_SCAN_DROP:format(100 * (comparison.previous - comparison.count) / comparison.previous))
    end
    local checked, missing, noBuyout = {}, 0, 0
    for _, favorite in pairs(addon.char and addon.char.favorites or {}) do
        local id = favorite.itemID
        if id and not checked[id] then
            checked[id] = true
            local price, _, _, at = addon.LatestPrice(id)
            if not price then
                if at then noBuyout = noBuyout + 1
                else missing = missing + 1 end
            end
        end
    end
    if missing > 0 then report(L.STATUS_FAVORITE_MISSING:format(missing)) end
    if noBuyout > 0 then report(L.STATUS_FAVORITE_NO_BUYOUT:format(noBuyout)) end
    if possibleGap then
        report("")
        report(L.STATUS_DATA_WARNING)
    end
    if #lines > 0 then addon.ChatMessage(prefix .. table.concat(lines, "\n" .. addon.ChatIndent(prefix, 2))) end
end

local function itemNameKey(name)
    return name:lower():gsub("Ä", "ä"):gsub("Ö", "ö"):gsub("Ü", "ü"):gsub("ẞ", "ß")
end

local function openHistoryByName(input)
    if not addon.db then return end
    local wanted = itemNameKey(input)
    local matches, checked = {}, {}
    local function collect(id)
        if not id or checked[id] then return end
        checked[id] = true
        local name = C_Item.GetItemNameByID(id)
        if name and itemNameKey(name) == wanted then matches[#matches + 1] = id end
    end

    local _, link = C_Item.GetItemInfo(input)
    if type(link) == "string" and not (issecretvalue and issecretvalue(link)) then
        collect(tonumber(link:match("item:(%d+)")))
    end
    for id in pairs(addon.Market().items) do collect(id) end
    for _, favorite in pairs(addon.char.favorites or {}) do collect(favorite.itemID) end
    for _, profession in pairs(addon.char.professions or {}) do
        for _, recipe in pairs(profession.recipes or {}) do
            collect(recipe.output)
            for id in pairs(recipe.ingredients or {}) do collect(id) end
        end
    end
    if #matches == 1 then
        addon.OpenHistory(matches[1])
    elseif #matches > 1 then
        addon.ChatMessage(L.SLASH_ITEM_AMBIGUOUS:format(input), "MC -")
        table.sort(matches)
        for _, id in ipairs(matches) do
            addon.ChatMessage(("%s · %d"):format(addon.Name(id), id))
        end
    else
        addon.ChatMessage(L.SLASH_ITEM_NOT_FOUND:format(input), "MC -")
    end
end

SLASH_MARKETCRAFT1 = "/mc"
SlashCmdList.MARKETCRAFT = function(message)
    local input = strtrim(message)
    local command = input:lower()
    if command == "status" then
        showScanStatus()
        return
    end
    if command == "drops" then
        addon.OpenTargetDropRanking()
        return
    end
    if command == "del alerts" or command == "ack alerts" or command == "ack finds" then
        confirmAlertAction(command ~= "del alerts")
        return
    end
    if command == "alerts" or command == "alerts triggered" or command == "finds" then
        showPriceAlerts(command ~= "alerts")
        return
    end
    local id = tonumber(message) or tonumber(message:match("item:(%d+)"))
    if id then addon.OpenHistory(id)
    elseif command == "" and addon.settingsCategory and Settings.OpenToCategory then
        Settings.OpenToCategory(addon.settingsCategory:GetID())
    elseif input ~= "" then
        openHistoryByName(input)
    else
        addon.ChatMessage(L.SLASH_HELP, "MC -")
    end
end
