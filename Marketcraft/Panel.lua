local _, addon = ...
local L = addon.L
local panel, scanPercent, scanButton, refreshButton, fallbackTab, emptyState
local mode = "recipes"
local headers = {}
local sorting = {recipes = {column = 6, ascending = false}, favorites = {column = 5, ascending = true}, alerts = {column = 2, ascending = true}}
local sortFields = {
    recipes = {"name", "available", "cost", "price", "cut", "net"},
    favorites = {"name", "available", "price", "typical", "delta", "guidance"},
    alerts = {"name", "shortAlertStatus", "price", "alertTarget", "triggerPrice", "typical"},
}
local professionButton, switchRecipes, switchFavorites, stamp, hint, search
local buyOnlyCheck, alertFilterButton
local showAlerts = false
local function tableMode()
    return mode == "favorites" and showAlerts and "alerts" or mode
end
local visibleRows = 14
local scrollPositions, scrollResets = {}, {}
local listScrollBox, listScrollBar, renderedView
local visibleSearchTimer, renderedRows, lastPriceRefresh
local autoRefreshInterval = 5 * 60
local rowHeight = 24
local firstRowTop = 97
local shortProfessionNames = {
    ["Leatherworking"] = "Leatherw.",
    ["Blacksmithing"] = "Blacksmith.",
    ["Jewelcrafting"] = "Jewelcraft.",
    ["Lederverarbeitung"] = "Lederverarb.",
    ["Schmiedekunst"] = "Schmieden",
    ["Ingenieurskunst"] = "Ingenieurk.",
    ["Verzauberkunst"] = "Verzauberung",
    ["Inschriftenkunde"] = "Inschriften",
}

local function label(parent, font, x, y, width, align)
    local text = parent:CreateFontString(nil, "OVERLAY", font)
    text:SetPoint("TOPLEFT", x, y)
    text:SetWidth(width)
    text:SetJustifyH(align or "LEFT")
    text:SetWordWrap(false)
    return text
end

local function minimumRecipeProfit()
    local level = UnitLevel and UnitLevel("player") or 40
    return addon.preferences.manualProfit or addon.DefaultProfitThreshold(level)
end

local function button(text, x, y, width, click)
    local b = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    b:SetSize(width, 24)
    b:SetPoint("TOPLEFT", x, y)
    b:SetText(text)
    b:SetScript("OnClick", click)
    return b
end

local function refreshVisiblePrices(allRows)
    if not panel:IsVisible() then return end
    local ids, seen = {}, {}
    local function add(id)
        if id and id > 0 and not seen[id] then
            seen[id] = true
            ids[#ids + 1] = id
        end
    end
    local recipes = {}
    local function collect(row)
        add(row.id)
        if row.recipe then recipes[#recipes + 1] = row.recipe end
    end
    if allRows then
        for _, row in ipairs(renderedRows or {}) do collect(row) end
    else
        listScrollBox:ForEachFrame(function(widget)
            if widget.row and widget:IsVisible() then collect(widget.row) end
        end)
    end
    for _, recipe in ipairs(recipes) do
        for id in pairs(recipe.ingredients or {}) do add(id) end
    end
    if addon.SearchVisiblePrices(ids) then lastPriceRefresh = GetTime() end
end

local function autoRefreshPrices(allRows)
    if not lastPriceRefresh or GetTime() - lastPriceRefresh >= autoRefreshInterval then
        refreshVisiblePrices(allRows)
    end
end

local function professionals()
    local names = addon.LearnedCraftingProfessions()
    local ids = {}
    for id in pairs(names) do ids[#ids + 1] = id end
    table.sort(ids)
    if not names[addon.char.primary] then addon.char.primary = ids[1] end
    return ids, names
end

function addon.CycleProfession()
    local ids, names = professionals()
    if #ids < 2 then return end
    for i, id in ipairs(ids) do
        if id == addon.char.primary then
            addon.char.primary = ids[i % #ids + 1]
            break
        end
    end
    scrollResets[tableMode()] = true
    addon.Refresh()
    return names[addon.char.primary]
end

local function recipeRows(query, minimumProfit)
    local list = {}
    local profession = addon.char.professions[addon.char.primary]
    for recipeID, recipe in pairs(profession and profession.recipes or {}) do
        if recipe.name:lower():find(query, 1, true) then
            local quote = addon.RecipeQuote(recipe, recipeID)
            if quote and (quote.net == nil or quote.net >= minimumProfit) then
                list[#list + 1] = {id = quote.output, name = recipe.name, recipe = recipe, recipeID = recipeID, quote = quote}
            end
        end
    end
    for id, quote in pairs(addon.LeatherDeals()) do
        local name = addon.Name(id)
        if name:lower():find(query, 1, true) then
            list[#list + 1] = {id = id, name = L.VENDOR_STACK_NAME:format(name, addon.FormatQuantity(quote.count)),
                stackDeal = true, quote = quote}
        end
    end
    return list
end

local function favoriteRows(query)
    local list = {}
    local favorites = addon.char.favorites
    if showAlerts then
        favorites = {}
        for id in pairs(addon.char.priceAlerts or {}) do favorites[id] = {itemID = id} end
        for id in pairs(addon.char.priceAlertNotices or {}) do
            if addon.PriceAlertNotice(id) then favorites[id] = {itemID = id} end
        end
    end
    for key, favorite in pairs(favorites) do
        local id = favorite.itemID
        local fullName = addon.Name(id)
        local name = addon.ShortItemName(id, fullName)
        if name:lower():find(query, 1, true) or fullName:lower():find(query, 1, true) then
            local price, available, typical, guidance, delta, days, quoteAt, target, period = addon.FavoriteQuote(id)
            if not showAlerts and addon.IsFavoriteVariant(favorite) then guidance, delta = L.BASE_VARIANT, nil end
            if showAlerts or not addon.preferences.favoriteBuyOnly or (guidance == L.BUY and days and days >= 5) then
                local active = showAlerts and addon.PriceAlert(id)
                local notice = showAlerts and addon.PriceAlertNotice(id)
                local status = notice and (active and L.FAVORITE_ALERT_BOTH or L.PRICE_ALERT_TRIGGERED)
                    or active and L.PRICE_ALERT_ACTIVE
                list[#list + 1] = {id = id, name = name, price = price, available = available,
                    typical = typical, guidance = guidance, delta = delta, days = days, quoteAt = quoteAt,
                    target = target, medianPeriod = period, favoriteKey = key, alertStatus = status,
                    alertTarget = active and active.target or notice and notice.target,
                    triggerPrice = notice and notice.price,
                    alertBelow = active and active.direction == "below" or not active and notice and notice.below,
                    shortAlertStatus = notice and (active and L.FAVORITE_ALERT_BOTH_SHORT or L.FAVORITE_ALERT_HIT_SHORT)
                        or active and L.FAVORITE_ALERT_ACTIVE_SHORT}
            end
        end
    end
    return list
end

local function sortRows(list)
    local view = tableMode()
    local state = sorting[view]
    local field = sortFields[view][state.column]
    local function value(row)
        local result = field == "name" and row.name or (row.quote or row)[field]
        if type(result) == "string" then return result:lower() end
        return result
    end
    table.sort(list, function(a, b)
        local av, bv = value(a), value(b)
        if av ~= bv then
            if av == nil then return false end
            if bv == nil then return true end
            if state.ascending then return av < bv end
            return av > bv
        end
        if a.name ~= b.name then return a.name < b.name end
        if a.id ~= b.id then return a.id < b.id end
        return tostring(a.recipeID or a.favoriteKey or "") < tostring(b.recipeID or b.favoriteKey or "")
    end)
end

local profitDivider
local quoteKeys = {"MATERIAL_COST", "CUT", "UNIT_SALE_PRICE", "RECIPE_PROFIT"}

local function recipePriceLabel(yield)
    if yield and yield > 1 then
        return L.UNIT_SALE_PRICE .. " × " .. addon.FormatQuantity(yield)
    end
    return L.UNIT_SALE_PRICE
end

local function recipeAmounts(quote)
    local money = addon.Money
    return {
        quote.cost == 0 and "0" or money(quote.cost and -quote.cost),
        money(quote.cut and -quote.cut),
        money(quote.gross), money(quote.net),
    }
end

local professionSummary

local function showProfessionTooltip(self)
    local summary = professionSummary
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine(L.RECIPE_MATERIALS)
    if summary.depositLabel:IsShown() then
        addon.TooltipValue(GameTooltip, L.DEPOSIT, addon.Money(summary.deposit))
    end
    if summary.materials then
        local itemIDs = {}
        for id in pairs(summary.materials) do itemIDs[#itemIDs + 1] = id end
        table.sort(itemIDs)
        for _, id in ipairs(itemIDs) do
            local material = summary.materials[id]
            local name = C_Item.GetItemInfo(id)
            addon.TooltipValue(GameTooltip, ("%d × %s"):format(material.quantity, name or ("#" .. id)),
                material.cost == 0 and "0" or addon.Money(material.cost))
        end
    end
    if summary.notice:IsShown() then
        GameTooltip:AddLine(summary.tierLimited and L.MATERIAL_TIER_CAP or summary.notice:GetText(), 0.90, 0.74, 0.46, true)
    end
    GameTooltip:Show()
end

local function hideProfessionTooltip(self)
    if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
end

local function overlapsProfessionContent(frame, left, bottom, right, top)
    if not frame.GetChildren then return false end
    for _, child in ipairs({frame:GetChildren()}) do
        if child:IsShown() then
            if child.GetReagentSlotSchematic or child == AuctionatorCraftingInfoProfessionsFrame then
                local x, y, width, height = child:GetRect()
                if x and y and x < right and x + width > left and y < top and y + height > bottom then
                    return true
                end
            elseif child ~= professionSummary and overlapsProfessionContent(child, left, bottom, right, top) then
                return true
            end
        end
    end
    return false
end

local function refreshProfessionSummary()
    local page = ProfessionsFrame and ProfessionsFrame.CraftingPage
    local form = page and page.SchematicForm
    if not addon.preferences.professionQuote or not addon.IsFactionAuctionHouse(addon.lastHouse)
        or not form or not form:IsVisible() then
        if professionSummary then
            professionSummary:Hide()
            professionSummary.compact:Hide()
        end
        return
    end
    if not professionSummary then
        local summary = CreateFrame("Frame", nil, form)
        summary:SetSize(205, 61)
        if form.TrackRecipeCheckbox then
            summary:SetPoint("BOTTOMRIGHT", form.TrackRecipeCheckbox, "LEFT", -18, -8)
        else
            summary:SetPoint("BOTTOMLEFT", form, "BOTTOMLEFT", 14, 10)
        end
        local compact = CreateFrame("Frame", nil, form)
        compact:SetSize(205, 18)
        for _, block in ipairs({summary, compact}) do
            block:EnableMouse(true)
            block:SetScript("OnEnter", showProfessionTooltip)
            block:SetScript("OnLeave", hideProfessionTooltip)
            block:SetScript("OnHide", hideProfessionTooltip)
            if block.SetMouseClickEnabled then block:SetMouseClickEnabled(false) end
        end
        compact:Hide()
        compact.caption = label(compact, "GameFontHighlight", 0, 0, 205, "RIGHT")
        summary.compact = compact
        summary.amounts, summary.labels = {}, {}
        summary.depositLabel = label(summary, "GameFontNormal", 0, 15, 95)
        summary.depositLabel:SetText(L.DEPOSIT)
        summary.depositAmount = label(summary, "GameFontHighlight", 95, 15, 110, "RIGHT")
        summary.notice = label(summary, "GameFontHighlightSmall", 0, 17, 205)
        summary.notice:SetTextColor(0.90, 0.74, 0.46)
        for i, key in ipairs(quoteKeys) do
            local y = -(i - 1) * 15 - (i == 4 and 3 or 0)
            summary.labels[i] = label(summary, "GameFontNormal", 0, y, 95)
            summary.labels[i]:SetText(L[key])
            summary.amounts[i] = label(summary, "GameFontHighlight", 95, y, 110, "RIGHT")
        end
        local divider = summary:CreateTexture(nil, "ARTWORK")
        divider:SetColorTexture(0.65, 0.58, 0.45, 0.45)
        divider:SetSize(110, 1)
        divider:SetPoint("TOPRIGHT", 0, -44)
        summary.divider = divider
        professionSummary = summary
        if form.Init then
            hooksecurefunc(form, "Init", function()
                C_Timer.After(0, refreshProfessionSummary)
            end)
        end
        form:HookScript("OnHide", function()
            summary:Hide()
            compact:Hide()
        end)
        form:HookScript("OnSizeChanged", function()
            C_Timer.After(0, refreshProfessionSummary)
        end)
    end
    local info = form.GetRecipeInfo and form:GetRecipeInfo()
    local recipeID = info and info.recipeID
    if not info or not info.learned or not recipeID then
        professionSummary:Hide()
        professionSummary.compact:Hide()
        return
    end
    local recipe = addon.ReadProfessionRecipe(recipeID)
    if not recipe and info.isEnchantingRecipe then recipe = {yield = 1} end
    local quote = recipe and addon.RecipeQuote(recipe, recipeID, form)
    if not quote then
        professionSummary:Hide()
        professionSummary.compact:Hide()
        return
    end
    local materialOnly = quote.materialOnly or (info.isEnchantingRecipe and not quote.price)
    professionSummary.materials = quote.materials
    professionSummary.deposit = quote.deposit
    professionSummary:SetHeight(materialOnly and 18 or 61)
    professionSummary.divider:SetShown(not materialOnly)
    for i = 2, #quoteKeys do
        professionSummary.labels[i]:SetShown(not materialOnly)
        professionSummary.amounts[i]:SetShown(not materialOnly)
    end
    professionSummary.labels[3]:SetText(recipePriceLabel(quote.yield or recipe.yield))
    for i, amount in ipairs(recipeAmounts(quote)) do
        professionSummary.amounts[i]:SetText(amount)
    end
    local showDeposit = not materialOnly and addon.preferences.depositDuration ~= 0
    professionSummary.depositLabel:SetShown(showDeposit)
    professionSummary.depositAmount:SetShown(showDeposit)
    if showDeposit then
        professionSummary.depositAmount:SetText(addon.Money(quote.deposit and -quote.deposit))
    end
    local noticeText
    local minimum = minimumRecipeProfit() * 100
    professionSummary.tierLimited = quote.limited
    if quote.limited then
        noticeText = L.MATERIAL_TIER_CAP_SHORT
    elseif not materialOnly and quote.net and quote.net > 0 and quote.net < minimum then
        noticeText = L.RECIPE_BELOW_MINIMUM:format(addon.Money(minimum))
    end
    local notice = professionSummary.notice
    notice:ClearAllPoints()
    notice:SetPoint("TOPLEFT", 0, showDeposit and 32 or 17)
    notice:SetText(noticeText or "")
    notice:SetShown(noticeText ~= nil)
    local profit = professionSummary.amounts[4]
    if quote.net and quote.net > 0 then
        profit:SetTextColor(0.45, 0.9, 0.55)
    elseif quote.net and quote.net < 0 then
        profit:SetTextColor(1, 0.43, 0.43)
    else
        profit:SetTextColor(1, 1, 1)
    end
    professionSummary:Show()
    local summary = professionSummary
    local compact = summary.compact
    local x, y, width, height
    if summary.GetRect then x, y, width, height = summary:GetRect() end
    local extraTop = noticeText and (showDeposit and 52 or 37) or (showDeposit and 30 or 0)
    if x and y and overlapsProfessionContent(form, x, y, x + width, y + height + extraTop + 3) then
        summary:Hide()
        compact:ClearAllPoints()
        compact.caption:SetJustifyH("RIGHT")
        local auctionatorBlock = AuctionatorCraftingInfoProfessionsFrame
        local auctionatorBottom = auctionatorBlock and auctionatorBlock:IsShown() and auctionatorBlock:GetBottom()
        local formBottom = form:GetBottom()
        if info.isEnchantingRecipe and auctionatorBottom and formBottom and auctionatorBottom - formBottom >= 20 then
            compact:SetWidth(width)
            compact.caption:SetWidth(width)
            compact:SetPoint("TOPLEFT", auctionatorBlock, "BOTTOMLEFT", 0, -2)
            compact.caption:SetJustifyH("LEFT")
            if materialOnly then
                compact.caption:SetText(L.MATERIAL_COST .. "  " .. addon.Money(quote.cost))
                compact.caption:SetTextColor(1, 1, 1)
            else
                compact.caption:SetText(L.RECIPE_PROFIT .. "  " .. profit:GetText())
                compact.caption:SetTextColor(profit:GetTextColor())
            end
        elseif overlapsProfessionContent(form, x, y, x + width, y + 20) then
            local output = form.OutputIcon or form.TrackRecipeCheckbox
            compact:SetWidth(24)
            compact.caption:SetWidth(24)
            if output == form.OutputIcon and output then
                compact:SetPoint("BOTTOMRIGHT", output, "BOTTOMRIGHT", 0, 0)
            elseif output then
                compact:SetPoint("RIGHT", output, "LEFT", -3, 0)
            else
                compact:SetPoint("TOPRIGHT", form, "TOPRIGHT", -8, -8)
            end
            compact.caption:SetText("MC")
            compact.caption:SetTextColor(1, 0.82, 0)
        else
            compact:SetWidth(width)
            compact.caption:SetWidth(width)
            compact:SetPoint("BOTTOMLEFT", summary, "BOTTOMLEFT")
            compact.caption:SetText((materialOnly and L.MATERIAL_COST or L.RECIPE_PROFIT)
                .. "  " .. (materialOnly and addon.Money(quote.cost) or profit:GetText()))
            compact.caption:SetTextColor(profit:GetTextColor())
        end
        compact:Show()
    else
        compact:Hide()
    end
    if GameTooltip:IsOwned(summary) then
        showProfessionTooltip(summary)
    elseif GameTooltip:IsOwned(compact) then
        showProfessionTooltip(compact)
    end
end

local function details(button)
    local row = button.row
    if not row then return end
    local money = addon.Money
    GameTooltip:SetOwner(button, "ANCHOR_CURSOR")
    GameTooltip:AddLine(row.name, addon.QualityColor(row.id))
    GameTooltip:AddLine(" ")
    if row.recipe then
        local quote = row.quote
        local saleLabel = recipePriceLabel(quote.yield or row.recipe.yield)
        for i, amount in ipairs(recipeAmounts(quote)) do
            local key = quoteKeys[i]
            addon.TooltipValue(GameTooltip, key == "UNIT_SALE_PRICE" and saleLabel or L[key], amount)
        end
        local profitIndex = GameTooltip.NumLines and GameTooltip:NumLines()
        local line = profitIndex and _G["GameTooltipTextRight" .. profitIndex]
        local width
        if line then
            for index = profitIndex - 3, profitIndex do
                local amount = _G["GameTooltipTextRight" .. index]
                if amount then
                    local amountWidth = amount:GetStringWidth()
                    -- Tooltip font strings can return protected measurements.
                    if not (issecretvalue and issecretvalue(amountWidth)) then
                        width = math.max(width or 0, amountWidth)
                    end
                end
            end
        end
        if width then
            if not profitDivider then
                profitDivider = GameTooltip:CreateTexture(nil, "ARTWORK")
                profitDivider:SetColorTexture(0.65, 0.58, 0.45, 0.45)
                profitDivider:SetHeight(2)
                GameTooltip:HookScript("OnTooltipCleared", function() profitDivider:Hide() end)
                GameTooltip:HookScript("OnHide", function() profitDivider:Hide() end)
            end
            profitDivider:ClearAllPoints()
            profitDivider:SetWidth(width + 4)
            profitDivider:SetPoint("BOTTOMRIGHT", line, "TOPRIGHT", 0, 0)
            profitDivider:Show()
        elseif profitDivider then
            profitDivider:Hide()
        end
        if addon.preferences.depositDuration ~= 0 then
            addon.TooltipValue(GameTooltip, L.DEPOSIT, money(quote.deposit and -quote.deposit))
        end
        local pastProfit = addon.char.estimateSaleProfit == true and addon.RecipeSalesProfit(row.id)
        if pastProfit then
            GameTooltip:AddLine(" ")
            addon.TooltipValue(GameTooltip, L.RECIPE_PAST_PROFIT, pastProfit)
            addon.TooltipHint(GameTooltip, L.RECIPE_PAST_PROFIT_HELP)
        end
        if quote.limited then addon.TooltipHint(GameTooltip, L.MATERIAL_TIER_CAP) end
    elseif row.stackDeal then
        local q = row.quote
        GameTooltip:AddDoubleLine(L.STACK_PROFIT, money(q.net), 0.4, 1, 0.5, 1, 1, 1)
        addon.TooltipValue(GameTooltip, L.STACK_COST, money(q.cost))
        addon.TooltipValue(GameTooltip, L.STACK_VENDOR, money(q.price))
        addon.TooltipValue(GameTooltip, L.STACK_COUNT, tostring(q.count))
    else
        if row.alertStatus then
            GameTooltip:AddLine(row.alertStatus)
            if row.alertTarget then addon.TooltipValue(GameTooltip, L.PRICE_ALERT_TARGET_PRICE, money(row.alertTarget)) end
            if row.triggerPrice then addon.TooltipValue(GameTooltip, L.ALERT_TRIGGER_PRICE, money(row.triggerPrice)) end
        elseif row.guidance == L.BUY_FROM_VENDOR then
            GameTooltip:AddLine(L.VENDOR_CHEAPER_REASON)
        else
            addon.TooltipValue(GameTooltip, L.RECOMMENDATION, addon.RecommendationLabel(row.guidance, row.days))
        end
        if row.guidance == L.STALE_SCAN and row.quoteAt and row.quoteAt > 0 then
            addon.TooltipValue(GameTooltip, L.FAVORITE_PRICE_AS_OF,
                addon.FormatScanTime(row.quoteAt, true))
        end
        addon.TooltipValue(GameTooltip, L.UNIT_SALE_PRICE, money(row.price))
        if row.guidance == L.BUY_FROM_VENDOR then
            addon.TooltipValue(GameTooltip, L.VENDOR_BUY_PRICE, money(addon.VendorBuyPrice(row.id)))
        end
        addon.TooltipValue(GameTooltip, L.HISTORY_MEDIAN, addon.WholeMoney(row.typical))
        if row.medianPeriod then addon.TooltipValue(GameTooltip, L.HISTORY_MEDIAN_PERIOD, row.medianPeriod) end
        if row.delta then
            addon.TooltipValue(GameTooltip, L.DEVIATION, addon.FormatPriceDeviation(row.delta))
        end
    end
    local coverage = row.target and row.days and row.days < row.target and L.HISTORY_MEDIAN_DAYS:format(row.days, row.target)
    addon.TooltipHints(GameTooltip, coverage, row.recipe and L.RECIPE_SHOPPING_CLICK,
        mode == "favorites" and not showAlerts and row.guidance and L.FAVORITE_RECOMMENDATION_BETA or nil)
    GameTooltip:Show()
end

function addon.UpdateScanProgress()
    if not scanPercent then return end
    local percent = addon.ScanProgress()
    scanPercent:SetText(percent and ("%d%%"):format(percent) or "")
end

function addon.RefreshFavoriteAlerts()
    if showAlerts and mode == "favorites" and panel and panel:IsVisible() then addon.Refresh() end
end

local function populateListRow(widget, row)
    widget.row = row
    local showRecipes = mode == "recipes"
    local money = addon.Money
    local values
    if showRecipes then
        local q = row.quote
        values = {row.name, addon.FormatQuantity(q.available), q.cost == 0 and "0" or money(q.cost),
            money(q.price) .. (row.stackDeal and L.PER_STACK or ""), money(q.cut), money(q.net)}
    elseif showAlerts then
        local target = row.alertTarget and ((row.alertBelow and "< " or "> ") .. money(row.alertTarget)) or "—"
        values = {row.name, row.shortAlertStatus or "—", money(row.price), target, money(row.triggerPrice),
            addon.WholeMoney(row.typical)}
    else
        values = {row.name, addon.FormatQuantity(row.available),
            money(row.price), addon.WholeMoney(row.typical), row.delta and addon.FormatPriceDeviation(row.delta) or "—",
            addon.RecommendationLabel(row.guidance, row.days)}
    end
    local recipeIcon = row.recipe and (row.recipe.icon
        or (C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(row.recipeID)))
    widget.icon:SetTexture(recipeIcon or addon.ItemIcon(row.id))
    widget.fields[1]:SetTextColor(addon.QualityColor(row.id))
    for col, field in ipairs(widget.fields) do field:SetText(values[col]) end
end

function addon.Refresh()
    addon.UpdateSalesTabVisibility()
    addon.RefreshHistory()
    refreshProfessionSummary()
    if not panel or not panel:IsVisible() then return end
    local showRecipes = mode == "recipes"
    local market = addon.Market()
    local hasAuctionator = Auctionator ~= nil
    local supported = addon.IsFactionAuctionHouse(addon.lastHouse)
    local neutral = addon.lastHouse == "Neutral"
    scanButton:SetEnabled(hasAuctionator and addon.CanScanAuctionHouse(addon.lastHouse))
    switchRecipes:SetShown(not neutral)
    switchFavorites:SetShown(not neutral)
    search:SetShown(not neutral)
    refreshButton:SetShown(not neutral)
    stamp:SetText(not supported and "" or not hasAuctionator and L.AUCTIONATOR_MISSING or market.at and L.SCAN_STATUS:format(addon.FormatScanTime(market.at, true))
        or (addon.HasAuctionatorCache() and L.CACHE_STATUS or L.FIRST_FULL_SCAN))
    local ids, names = professionals()
    professionButton:SetShown(not neutral and showRecipes)
    professionButton:SetEnabled(#ids > 1)
    local professionName = names[addon.char.primary]
    professionButton.fullName = professionName
    local professionCaption = shortProfessionNames[professionName] or professionName or L.NO_PROFESSION_BUTTON
    professionButton:SetText(professionCaption)
    switchRecipes:SetEnabled(not showRecipes)
    switchFavorites:SetEnabled(showRecipes)
    local query = strtrim(search:GetText()):lower()
    local threshold = minimumRecipeProfit()
    buyOnlyCheck:SetShown(not neutral and not showRecipes and not showAlerts)
    alertFilterButton:SetShown(not neutral and not showRecipes)
    if showAlerts then alertFilterButton:LockHighlight()
    else alertFilterButton:UnlockHighlight() end
    buyOnlyCheck:SetChecked(addon.preferences.favoriteBuyOnly)
    local list = supported and (showRecipes and recipeRows(query, threshold * 100) or favoriteRows(query)) or {}
    local captions = showRecipes and {L.RECIPE, L.QUANTITY, L.MATERIAL_COST, L.UNIT_SALE_PRICE, L.CUT, L.PROFIT}
        or showAlerts and {L.FAVORITE_ALERT_ITEM, L.FAVORITE_ALERT_STATUS, L.UNIT_SALE_PRICE,
            L.ALERT_TARGET_COLUMN, L.ALERT_TRIGGER_PRICE, L.PREVIOUS_MEDIAN}
        or {L.FAVORITE, L.QUANTITY, L.UNIT_SALE_PRICE, L.PREVIOUS_MEDIAN, L.DEVIATION, L.RECOMMENDATION_COLUMN}
    sortRows(list)
    local active = sorting[tableMode()]
    for i, header in ipairs(headers) do
        header:SetShown(not neutral)
        local sorted = i == active.column
        header.caption:SetWidth(header.columnWidth - (sorted and 13 or 0))
        header.caption:SetText(captions[i])
        if sorted then
            local offset = math.min(header.caption:GetStringWidth() + 4, header.columnWidth - 9)
            header.arrow:ClearAllPoints()
            header.arrow:SetPoint("LEFT", header, "LEFT", offset, 0)
            local top = active.ascending and 1 or 0
            header.arrow:SetTexCoord(0, 0.5625, top, 1 - top)
        end
        header.arrow:SetShown(sorted)
    end
    local view = tableMode()
    if renderedView and not scrollResets[renderedView] then
        scrollPositions[renderedView] = listScrollBox:GetScrollPercentage()
    end
    local reset = scrollResets[view]
    local retain = renderedView == view and not reset
    renderedView, scrollResets[view] = view, nil
    renderedRows = list
    local provider = CreateDataProvider()
    for i, row in ipairs(list) do
        row.listIndex = i
        provider:Insert(row)
    end
    listScrollBox:SetDataProvider(provider, retain)
    if not retain then
        listScrollBox:SetScrollPercentage(not reset and scrollPositions[view] or 0)
    end
    listScrollBar:SetShown(#list > visibleRows)
    local message, emptyMessage
    if showRecipes then
        message = L.RECIPE_THRESHOLD:format(threshold)
        if #list == 0 then
            if not professionName then
                emptyMessage = L.NO_PRIMARY_PROFESSION
            elseif addon.char.professions[addon.char.primary] then
                emptyMessage = L.NO_RECIPE_MATCH
            else
                emptyMessage = L.OPEN_PROFESSION
            end
        end
    else
        message = showAlerts and L.FAVORITE_ALERT_SCOPE or addon.RecommendationRule()
        if #list == 0 and showAlerts then
            emptyMessage = query ~= "" and L.NO_FAVORITE_MATCH or L.FAVORITE_ALERT_EMPTY
        elseif #list == 0 then
            if next(addon.char.favorites) then
                emptyMessage = addon.preferences.favoriteBuyOnly and L.NO_FAVORITE_BUY_MATCH or L.NO_FAVORITE_MATCH
            else
                emptyMessage = L.NO_FAVORITES
            end
        end
    end
    emptyState:SetText(neutral and L.NEUTRAL_SCAN_COMPARE_ONLY or not supported and L.FACTION_AH_ONLY or emptyMessage or "")
    hint:SetText(supported and message or "")
end

function addon.AttachTab()
    if panel or not AuctionHouseFrame or not addon.db then return end
    local tabs = LibStub and LibStub("LibAHTab-1-0", true)
    panel = CreateFrame("Frame", nil, AuctionHouseFrame)
    panel:SetPoint("TOPLEFT", AuctionHouseFrame, "TOPLEFT", 12, -46)
    panel:SetPoint("BOTTOMRIGHT", AuctionHouseFrame, "BOTTOMRIGHT", -12, 29)
    panel:Hide()
    local background = panel:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints()
    background:SetColorTexture(0.055, 0.075, 0.10, 0.98)
    local function switch(value)
        local changed = mode ~= value
        mode = value
        addon.char.lastTab = value
        search:SetText("")
        addon.Refresh()
        if changed then autoRefreshPrices(true) end
    end
    switchRecipes = button(L.RECIPES, 10, -10, 84, function() switch("recipes") end)
    switchFavorites = button(L.FAVORITES, 97, -10, 90, function() switch("favorites") end)
    professionButton = button("", 194, -10, switchFavorites:GetWidth(), addon.CycleProfession)
    if professionButton.SetMotionScriptsWhileDisabled then
        professionButton:SetMotionScriptsWhileDisabled(true)
    end
    local professionTooltip = CreateFrame("GameTooltip", "MarketcraftProfessionTooltip", panel, "GameTooltipTemplate")
    professionTooltip:Hide()
    local function hideProfessionTooltip()
        professionTooltip:Hide()
    end
    local function showButtonTooltip(owner, text)
        professionTooltip:SetOwner(owner, "ANCHOR_BOTTOM")
        professionTooltip:AddLine(text, 1, 1, 1)
        local title = _G.MarketcraftProfessionTooltipTextLeft1
        if title then title:SetFontObject(GameTooltipText) end
        professionTooltip:Show()
    end
    professionButton:SetScript("OnEnter", function(self)
        if not self.fullName then return end
        local text = self.GetFontString and self:GetFontString()
        local truncated = text and text.IsTruncated and text:IsTruncated()
        if self:GetText() == self.fullName and not truncated then return end
        showButtonTooltip(self, self.fullName)
    end)
    professionButton:SetScript("OnLeave", hideProfessionTooltip)
    professionButton:SetScript("OnHide", hideProfessionTooltip)
    search = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
    search:SetSize(184, 24)
    search:SetPoint("TOPLEFT", 209, -10)
    search:SetAutoFocus(false)
    search:SetMaxLetters(80)
    search:SetScript("OnTextChanged", function() scrollResets[tableMode()] = true; addon.Refresh() end)
    search:SetScript("OnEscapePressed", search.ClearFocus)
    search:SetScript("OnEnterPressed", search.ClearFocus)
    local searchLabel = label(search, "GameFontDisableSmall", 5, -7, 171)
    searchLabel:SetText(L.SEARCH_PLACEHOLDER)
    search:HookScript("OnTextChanged", function(self) searchLabel:SetShown(self:GetText() == "" and not self:HasFocus()) end)
    search:SetScript("OnEditFocusGained", function() searchLabel:Hide() end)
    search:SetScript("OnEditFocusLost", function(self) searchLabel:SetShown(self:GetText() == "") end)
    buyOnlyCheck = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
    buyOnlyCheck:SetSize(22, 22)
    buyOnlyCheck:SetPoint("LEFT", search, "RIGHT", 12, 0)
    local buyOnlyLabel = label(buyOnlyCheck, "GameFontHighlightSmall", 23, -5, 100)
    buyOnlyLabel:SetText(L.FAVORITE_BUY_SHORT)
    buyOnlyCheck:SetScript("OnClick", function(self)
        addon.preferences.favoriteBuyOnly = not not self:GetChecked()
        scrollResets[tableMode()] = true
        addon.Refresh()
    end)
    buyOnlyCheck:Hide()
    alertFilterButton = button(L.ALERTS_BUTTON, 0, 0, professionButton:GetWidth(), function()
        showAlerts = not showAlerts
        addon.Refresh()
        autoRefreshPrices(true)
    end)
    alertFilterButton:Hide()
    stamp = label(panel, "GameFontHighlightSmall", 13, -45, 570)
    local function scan(kind)
        local warning = addon.RequestScan(kind)
        if warning then hint:SetText(warning) end
    end
    scanButton = button("Scan", 0, 0, switchFavorites:GetWidth(), function() scan("slow") end)
    scanButton:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        local market = addon.Market()
        if market.at then
            local count = addon.ScanItemCount(market)
            local comparison = market.scanComparison
            local marker = " |cffffb347!|r"
            local changed = comparison and comparison.significant and not comparison.rejected and comparison.at == market.at
            local quantity = L.SCAN_TOOLTIP_COUNT:format(addon.FormatQuantity(count))
            addon.TooltipHint(GameTooltip, addon.FormatScanTime(market.at, true), GameTooltipText)
            addon.TooltipHint(GameTooltip, quantity .. (changed and marker or ""), GameTooltipText)
        else
            addon.TooltipHint(GameTooltip, L.SCAN_TOOLTIP_NONE)
        end
        GameTooltip:Show()
    end)
    scanButton:SetScript("OnLeave", function(self)
        if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
    scanButton:SetScript("OnHide", function(self)
        if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
    scanButton:ClearAllPoints()
    scanButton:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -37, -10)
    refreshButton = CreateFrame("Button", nil, panel, "RefreshButtonTemplate")
    refreshButton:SetSize(24, scanButton:GetHeight())
    refreshButton:SetPoint("LEFT", scanButton, "RIGHT", 5, 0)
    refreshButton:SetScript("OnClick", function()
        addon.Refresh()
        refreshVisiblePrices(true)
    end)
    alertFilterButton:SetHeight(scanButton:GetHeight())
    alertFilterButton:ClearAllPoints()
    alertFilterButton:SetPoint("RIGHT", scanButton, "LEFT", -8, 0)
    scanPercent = label(panel, "GameFontHighlight", 0, 0, 105, "CENTER")
    scanPercent:ClearAllPoints()
    scanPercent:SetPoint("TOP", scanButton, "BOTTOM", 0, -3)
    professionButton:ClearAllPoints()
    professionButton:SetPoint("RIGHT", scanButton, "LEFT", -8, 0)
    addon.UpdateScanProgress()
    local positions, sizes = {13, 263, 334, 428, 522, 609}, {244, 65, 88, 88, 81, 106}
    local weights = {35, 10, 14, 14, 12, 15}
    for i = 1, #positions do
        local column = i
        local header = CreateFrame("Button", nil, panel)
        header:SetSize(sizes[i], 20)
        header:SetPoint("TOPLEFT", positions[i], -74)
        header:SetHighlightTexture("Interface/QuestFrame/UI-QuestTitleHighlight", "ADD")
        header.columnWidth = sizes[i]
        header.caption = label(header, "GameFontNormal", 0, -3, sizes[i])
        header.arrow = header:CreateTexture(nil, "OVERLAY")
        header.arrow:SetTexture("Interface/Buttons/UI-SortArrow")
        header.arrow:SetSize(9, 8)
        header.arrow:Hide()
        header:SetScript("OnClick", function()
            local state = sorting[tableMode()]
            if state.column == column then state.ascending = not state.ascending
            else
                state.column = column
                local field = sortFields[tableMode()][column]
                state.ascending = field == "name" or field == "guidance"
            end
            scrollResets[tableMode()] = true
            addon.Refresh()
        end)
        headers[i] = header
    end
    local function rowCursorX(row)
        local left = row:GetLeft()
        local cursorX = GetCursorPosition()
        return left and cursorX / row:GetEffectiveScale() - left
    end
    local function isFirstColumn(x)
        return x and x >= positions[1] and x < positions[2]
    end
    local function updateRowTooltip(row)
        local entry = row.row
        if not entry then return end
        local x = rowCursorX(row)
        local last = #positions
        local region = isFirstColumn(x) and "item"
            or x and x >= positions[last] and x < positions[last] + sizes[last] and "details"
        if entry == row.tooltipEntry and region == row.tooltipRegion then return end
        row.tooltipEntry, row.tooltipRegion = entry, region
        GameTooltip:Hide()
        local enabled = mode == "recipes" and addon.preferences.recipeTooltips
            or mode == "favorites" and addon.preferences.favoriteTooltips
        if not enabled then return end
        if region == "item" then
            GameTooltip:SetOwner(row, "ANCHOR_CURSOR")
            GameTooltip:SetItemByID(entry.id)
            GameTooltip:Show()
        elseif region == "details" then
            details(row)
        end
    end
    local function stopRowTooltip(row)
        row:SetScript("OnUpdate", nil)
        row.tooltipEntry, row.tooltipRegion = nil, nil
        if GameTooltip:IsOwned(row) then GameTooltip:Hide() end
    end
    local function initializeListRow(row)
        row.shade = row:CreateTexture(nil, "BACKGROUND")
        row.shade:SetAllPoints()
        row:SetHighlightTexture("Interface/QuestFrame/UI-QuestTitleHighlight", "ADD")
        row:GetHighlightTexture():SetAlpha(0.55)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(16, 16)
        row.icon:SetPoint("TOPLEFT", positions[1], -4)
        row.fields = {}
        for j = 1, #positions do
            local inset = j == 1 and 21 or 0
            row.fields[j] = label(row, "GameFontHighlight", positions[j] + inset, -5, sizes[j] - inset)
        end
        row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        row:SetScript("OnClick", function(self, mouse)
            local entry = self.row
            if not entry then return end
            if mouse == "RightButton" then
                if IsAltKeyDown() and not IsShiftKeyDown() and not IsControlKeyDown() then
                    if entry.recipe then
                        hint:SetText(addon.AddRecipeShoppingList(entry.recipe, entry.recipeID))
                    else
                        addon.QueueTradeSearch(entry.id)
                    end
                elseif mode == "favorites" and showAlerts and not IsAltKeyDown()
                    and not IsShiftKeyDown() and not IsControlKeyDown() and addon.PriceAlertNotice(entry.id) then
                    addon.AcknowledgePriceAlert(entry.id)
                    addon.UpdatePriceAlertNotice(entry.id)
                end
                return
            end
            local firstColumn = isFirstColumn(rowCursorX(self))
            local plainClick = not IsControlKeyDown()
            if IsAltKeyDown() then addon.OpenPricedHistory(entry.id, true)
            elseif IsShiftKeyDown() or (plainClick and firstColumn and mode == "favorites") then
                local message = addon.SearchItem(entry.id)
                if message then hint:SetText(message) end
            elseif plainClick and not firstColumn then
                addon.OpenPricedHistory(entry.id)
            elseif firstColumn and entry.recipeID and not InCombatLockdown() and C_TradeSkillUI.OpenRecipe then
                local page = ProfessionsFrame and ProfessionsFrame.CraftingPage
                local list = page and page.RecipeList
                if list then
                    local searchBox, filter = list.SearchBox, list.FilterDropdown
                    if searchBox and searchBox:GetText() ~= "" then searchBox:SetText("") end
                    local trade = C_TradeSkillUI
                    if trade.SetRecipeItemNameFilter then trade.SetRecipeItemNameFilter("") end
                    if trade.SetRecipeItemLevelFilter then trade.SetRecipeItemLevelFilter(0, 0) end
                    if trade.ClearRecipeCategoryFilter then trade.ClearRecipeCategoryFilter() end
                    if trade.ClearRecipeSourceTypeFilter then trade.ClearRecipeSourceTypeFilter() end
                    if trade.SetOnlyShowMakeableRecipes then trade.SetOnlyShowMakeableRecipes(false) end
                    if trade.SetOnlyShowSkillUpRecipes then trade.SetOnlyShowSkillUpRecipes(false) end
                    if trade.SetShowLearned then trade.SetShowLearned(true) end
                    if filter and filter.ValidateResetState then filter:ValidateResetState() end
                end
                C_TradeSkillUI.OpenRecipe(entry.recipeID)
            end
        end)
        row:SetScript("OnEnter", function(self)
            updateRowTooltip(self)
            self:SetScript("OnUpdate", updateRowTooltip)
        end)
        row:SetScript("OnLeave", stopRowTooltip)
        row:SetScript("OnHide", stopRowTooltip)
    end
    listScrollBox = CreateFrame("Frame", nil, panel, "WowScrollBoxList")
    listScrollBox:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -firstRowTop)
    listScrollBox:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -28, -firstRowTop)
    listScrollBox:SetHeight(rowHeight * visibleRows)

    listScrollBar = CreateFrame("EventFrame", nil, panel, "WowTrimScrollBar")
    listScrollBar:SetScale(0.73)
    listScrollBar:SetPoint("TOPLEFT", listScrollBox, "TOPRIGHT", 3, 0)
    listScrollBar:SetPoint("BOTTOMLEFT", listScrollBox, "BOTTOMRIGHT", 3, 0)
    local scrollView = CreateScrollBoxListLinearView()
    scrollView:SetElementExtent(rowHeight)
    scrollView:SetElementFactory(function(factory, entry)
        factory("Button", function(row)
            if not row.fields then initializeListRow(row) end
            row.shade:SetColorTexture(0.55, 0.72, 0.8, entry.listIndex % 2 == 0 and 0.075 or 0.025)
            row.icon:ClearAllPoints()
            row.icon:SetPoint("LEFT", row, "LEFT", positions[1], 0)
            for column, field in ipairs(row.fields) do
                local inset = column == 1 and 21 or 0
                field:SetWidth(sizes[column] - inset)
                field:ClearAllPoints()
                field:SetPoint("TOPLEFT", positions[column] + inset, -math.max(1, math.floor((rowHeight - 13) / 2)))
            end
            populateListRow(row, entry)
        end)
    end)
    scrollView:SetElementResetter(function(row)
        stopRowTooltip(row)
        row.row = nil
    end)
    ScrollUtil.InitScrollBoxListWithScrollBar(listScrollBox, listScrollBar, scrollView)
    listScrollBar:Hide()
    hint = label(panel, "GameFontHighlightSmall", 13, -366, 680)
    emptyState = label(panel, "GameFontHighlight", 0, 0, 620, "CENTER")
    emptyState:ClearAllPoints()
    emptyState:SetPoint("CENTER", panel, "CENTER")
    local function layout()
        local width, height = panel:GetWidth(), panel:GetHeight()
        if width <= 56 or height <= 0 then return end
        local columnSpace = math.floor(width) - 56
        local x, remaining = 13, columnSpace
        local sortedColumn = sorting[tableMode()].column
        for i, header in ipairs(headers) do
            local columnWidth = i == #headers and remaining or math.floor(columnSpace * weights[i] / 100)
            positions[i], sizes[i] = x, columnWidth
            x, remaining = x + columnWidth + 6, remaining - columnWidth
            header:ClearAllPoints()
            header:SetPoint("TOPLEFT", positions[i], -74)
            header:SetWidth(columnWidth)
            header.columnWidth = columnWidth
            header.caption:SetWidth(columnWidth - (i == sortedColumn and 13 or 0))
        end
        local footer = height - 31
        rowHeight = math.max(14, math.min(24, math.floor((footer - firstRowTop - 2) / visibleRows)))
        listScrollBox:SetHeight(rowHeight * visibleRows)
        scrollView:SetElementExtent(rowHeight)
        hint:ClearAllPoints()
        hint:SetPoint("TOPLEFT", 13, -footer - 6)
    end
    panel:SetScript("OnSizeChanged", function()
        layout()
        if panel:IsVisible() then addon.Refresh() end
    end)
    panel:SetScript("OnShow", function()
        local preferred = addon.preferences.startTab
        if preferred == "last" then preferred = addon.char.lastTab end
        preferred = preferred == "favorites" and "favorites" or "recipes"
        addon.char.lastTab = preferred
        if mode ~= preferred then
            mode = preferred
            search:SetText("")
        end
        layout()
        visibleSearchTimer = C_Timer.NewTicker(autoRefreshInterval, function() autoRefreshPrices(false) end)
        if addon.SyncFavorites then addon.SyncFavorites() end
        addon.Refresh()
        C_Timer.After(0, function()
            if panel:IsVisible() then addon.Refresh() end
        end)
    end)
    panel:SetScript("OnHide", function()
        if visibleSearchTimer then
            visibleSearchTimer:Cancel()
            visibleSearchTimer = nil
        end
        addon.CancelVisiblePriceSearch()
    end)
    if tabs then
        tabs:CreateTab("MarketcraftAnalysis", panel, "Marketcraft", "Marketcraft")
        addon.AttachSalesTab(tabs)
        return
    end
    fallbackTab = CreateFrame("Button", nil, AuctionHouseFrame, "UIPanelButtonTemplate")
    fallbackTab:SetSize(100, 23)
    fallbackTab:SetPoint("BOTTOMLEFT", AuctionHouseFrame, "TOPLEFT", 12, 0)
    fallbackTab:SetText("Marketcraft")
    addon.AttachSalesTab(nil, fallbackTab, panel)
    fallbackTab:SetScript("OnClick", function() panel:SetShown(not panel:IsShown()) end)
    AuctionHouseFrame:HookScript("OnHide", function() panel:Hide() end)
end

function addon.OpenFallbackTab()
    if fallbackTab then panel:Show() end
end
