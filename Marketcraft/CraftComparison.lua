local _, addon = ...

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
    return addon.MaterialCost({ingredients = ingredients}, false, fullScanOnly, includeMaterials, preferRecipeBook)
end

function addon.ItemCraftingCost(id, quantity, includeMaterials, preferRecipeBook)
    if id == 18042 then
        -- The repeatable NPC trade converts 200 Thorium Shells into 200 arrows.
        id = 15997
        quantity = math.ceil(quantity / 200) * 200
    end
    local recipes = addon.craftComparisonRecipes[id] or addon.boundCraftingRecipes[id]
    if not recipes then return end
    local best, producedQuantity, bestMaterials, bestEstimated, limited
    for _, recipe in ipairs(recipes) do
        local crafts = math.ceil(quantity / recipe[2])
        local produced = crafts * recipe[2]
        local cost, estimated, materials, capped = craftingCost(recipe[3], crafts, nil, includeMaterials, preferRecipeBook)
        limited = limited or capped
        if cost and (not best or cost < best or (cost == best and produced < producedQuantity)) then
            best, producedQuantity, bestMaterials, bestEstimated = cost, produced, materials, estimated
        end
    end
    return best, producedQuantity, bestMaterials, bestEstimated, limited
end

function addon.CraftComparison(id)
    local recipes = addon.craftComparisonRecipes[id]
    if not recipes then return end
    local bindType = select(14, C_Item.GetItemInfo(id))
    if bindType == 1 or bindType == 4 then return end

    local professions = addon.char and addon.char.professions
    local best, bestPerItem, hasRecipe, limited
    for _, recipe in ipairs(recipes) do
        local recipeID, quantity, reagents = unpack(recipe)
        if not recipeLearned(recipeID, professions) then
            hasRecipe = true
            local buy, buyEstimate, capped = addon.ScanPurchaseCost(id, quantity)
            limited = limited or capped
            if buy then
                local cost, estimated, _, materialLimit = craftingCost(reagents, 1, true)
                limited = limited or materialLimit
                if cost then
                    local perItem = (buy - cost) / quantity
                    if not bestPerItem or perItem > bestPerItem then
                        bestPerItem = perItem
                        best = {buy = buy, cost = cost, quantity = quantity, buyEstimated = buyEstimate,
                            estimated = estimated}
                    end
                end
            end
        end
    end
    return best, hasRecipe, limited
end
