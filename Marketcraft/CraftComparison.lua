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

local function craftingCost(reagents, crafts, fullScanOnly, includeMaterials, preferRecipeBook)
    local ingredients = {}
    for reagent, amount in reagents:gmatch("(%d+):(%d+)") do
        local reagentID = tonumber(reagent)
        ingredients[reagentID] = (ingredients[reagentID] or 0) + tonumber(amount) * crafts
    end
    if preferRecipeBook then
        local cost, materials = addon.RecipeBookMaterialCost(ingredients, includeMaterials)
        if cost then return cost, true, materials end
    end
    return addon.MaterialCost({ingredients = ingredients}, false, fullScanOnly, includeMaterials)
end

function addon.ItemCraftingCost(id, quantity, includeMaterials, preferRecipeBook)
    if id == 18042 then
        -- The repeatable NPC trade converts 200 Thorium Shells into 200 arrows.
        id = 15997
        quantity = math.ceil(quantity / 200) * 200
    end
    local recipes = addon.craftComparisonRecipes[id] or addon.boundCraftingRecipes[id]
    if not recipes then return end
    local best, producedQuantity, bestMaterials
    for _, recipe in ipairs(recipes) do
        local crafts = math.ceil(quantity / recipe[2])
        local produced = crafts * recipe[2]
        local cost, _, materials = craftingCost(recipe[3], crafts, nil, includeMaterials, preferRecipeBook)
        if cost and (not best or cost < best or (cost == best and produced < producedQuantity)) then
            best, producedQuantity, bestMaterials = cost, produced, materials
        end
    end
    return best, producedQuantity, bestMaterials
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
                        best = {buy = buy, cost = cost, quantity = quantity}
                    end
                end
            end
        end
    end
    return best, hasRecipe
end
