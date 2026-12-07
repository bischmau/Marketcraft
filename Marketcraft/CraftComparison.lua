local _, addon = ...

local function auctionCost(price, available, tiers, quantity)
    if not price or (available and available < quantity) then return end
    if not tiers then return price * quantity end
    local total = 0
    for tierPrice, units in tiers:gmatch("([%d.]+),(%d+);") do
        local take = math.min(quantity, tonumber(units))
        total = total + tonumber(tierPrice) * take
        quantity = quantity - take
        if quantity == 0 then return total end
    end
end

local function recipeLearned(id, professions)
    if IsPlayerSpell and IsPlayerSpell(id) then return true end
    for _, profession in pairs(professions or {}) do
        if profession.recipes and profession.recipes[id] then return true end
    end
    local trade = C_TradeSkillUI
    local info = trade and trade.GetRecipeInfo and trade.GetRecipeInfo(id)
    return info and info.learned == true
end

local function craftingCost(reagents, crafts, fullScanOnly)
    local ingredients = {}
    for reagent, amount in reagents:gmatch("(%d+):(%d+)") do
        local reagentID = tonumber(reagent)
        ingredients[reagentID] = (ingredients[reagentID] or 0) + tonumber(amount) * crafts
    end
    return addon.MaterialCost({ingredients = ingredients}, false, fullScanOnly)
end

function addon.ItemCraftingCost(id, quantity)
    local tradeQuantity
    if id == 18042 then
        -- The repeatable NPC trade converts 200 Thorium Shells into 200 arrows.
        id = 15997
        tradeQuantity = math.ceil(quantity / 200) * 200
        quantity = tradeQuantity
    end
    local recipes = addon.craftComparisonRecipes[id]
    if not recipes then return end
    local best
    for _, recipe in ipairs(recipes) do
        local cost = craftingCost(recipe[3], math.ceil(quantity / recipe[2]))
        if cost and (not best or cost < best) then best = cost end
    end
    return best, tradeQuantity
end

function addon.CraftComparison(id)
    local recipes = addon.craftComparisonRecipes[id]
    if not recipes then return end
    local bindType = select(14, C_Item.GetItemInfo(id))
    if bindType == 1 or bindType == 4 then return end

    local professions = addon.char and addon.char.professions
    local price, available, tiers = addon.ScanQuote(id)
    local best, bestPerItem, hasRecipe
    for _, recipe in ipairs(recipes) do
        local recipeID, quantity, reagents = unpack(recipe)
        if not recipeLearned(recipeID, professions) then
            hasRecipe = true
            local buy = auctionCost(price, available, tiers, quantity)
            if buy then
                local cost = craftingCost(reagents, 1, true)
                if cost then
                    local perItem = (buy - cost) / quantity
                    if not bestPerItem or perItem > bestPerItem then
                        bestPerItem = perItem
                        best = {buy = buy, cost = cost}
                    end
                end
            end
        end
    end
    return best, hasRecipe
end
