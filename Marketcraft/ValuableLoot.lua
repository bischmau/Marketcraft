local name, addon = ...
local L = addon.L
local day = 86400
local lastAlert = {}
local lastTarget
local ignoreSource, ignoredMobs
local secret = issecretvalue or function() return false end

local function plain(value)
    if not secret(value) then return value end
end

local function priceFor(market, id, now, maxAge)
    local quote = market and market.searchQuotes and market.searchQuotes[id]
    local row = market and market.items and market.items[id]
    local scanPrice = row and addon.Positive(row[3])
    local scanAt = scanPrice and row[1]
    local quotePrice = quote and addon.Positive(quote.price)
    local quoteAt = quotePrice and quote.at
    local price, at = scanPrice, scanAt
    if quoteAt and (not at or quoteAt >= at) then price, at = quotePrice, quoteAt end
    if at then
        local elapsed = now - at
        if maxAge > 0 and elapsed >= maxAge * day then
            price, at = nil, nil
        elseif elapsed < 7 * day then
            return price
        end
    end

    local api = Auctionator and Auctionator.API and Auctionator.API.v1
    if not api or not api.GetAuctionAgeByItemID or not api.GetAuctionPriceByItemID then return price, true end
    local age = api.GetAuctionAgeByItemID(name, id)
    local dayZero = Auctionator.Constants and Auctionator.Constants.SCAN_DAY_0 or 0
    local marketAge = at and math.floor((now - dayZero) / day) - math.floor((at - dayZero) / day)
    local datedPriceIsNewer = type(age) == "number" and age >= 0
        and (maxAge == 0 or age < maxAge) and (not marketAge or age <= marketAge)
    if datedPriceIsNewer or (maxAge == 0 and age == nil and not price) then
        local cached = addon.Positive(api.GetAuctionPriceByItemID(name, id))
        if cached then return cached, age == nil or age >= 7 end
    end
    return price, true
end

local function formatDrops(mobName, drops)
    local messages = {}
    for index = 1, math.min(3, #drops) do
        local drop = drops[index]
        local itemName, link = C_Item.GetItemInfo(drop.id)
        itemName = itemName or drop.name or L.LOOT_ITEM:format(drop.id)
        local gold = math.floor(drop.price / 10000)
        local silver = math.floor(drop.price / 100) % 100
        local price = ("%d |TInterface\\MoneyFrame\\UI-SilverIcon:0|t"):format(silver)
        if gold > 0 then
            price = ("%d |TInterface\\MoneyFrame\\UI-GoldIcon:0|t %s"):format(gold, price)
        end
        if drop.oldPrice then price = price .. " " .. L.LOOT_OLD_PRICE end
        messages[index] = ("%s · %.0f%% · %s"):format(link or itemName, drop.chance, price)
    end
    return L.LOOT_CHAT:format(mobName) .. "\n    " .. table.concat(messages, "\n    ")
end

local function dropData()
    local loot = DropTablesData
    if loot and loot.format == 1 and loot.GetMob and loot.GetChance then return loot end
end

local function mobIgnoreList(source)
    if source ~= ignoreSource then
        ignoreSource, ignoredMobs = source, nil
        if type(source) == "string" then
            for entry in source:gmatch("[^,]+") do
                entry = strtrim(entry)
                if entry ~= "" then
                    local key = entry:match("^%d+$") and tonumber(entry) or entry:lower()
                    ignoredMobs = ignoredMobs or {}
                    ignoredMobs[key] = true
                end
            end
        end
    end
    return ignoredMobs
end

local function isIgnored(ignored, npc, name)
    return ignored and (ignored[npc] or (type(name) == "string" and ignored[name:lower()]))
end

local function eligibleDrops(loot, npc, mob, market, now, settings, prices)
    local minPrice = settings.lootMinPrice * 10000
    local observations, drops = {}, {}
    local quantities = prices and {}
    for _, bucket in pairs(mob.buckets) do
        for id, item in pairs(bucket.items) do
            observations[id] = (observations[id] or 0) + item.drops
            if quantities then quantities[id] = (quantities[id] or 0) + (item.qty or item.drops) end
        end
    end
    local value = 0
    for id, count in pairs(observations) do
        if count >= 2 then
            local chance, opened = loot.GetChance(npc, id)
            if chance and opened >= 10 and chance > 0 and chance >= settings.lootMinChance then
                local price, oldPrice
                if prices then
                    price = prices[id]
                    if price == nil then
                        price = priceFor(market, id, now, settings.lootMaxPriceAge) or 0
                        prices[id] = price
                    end
                else
                    price, oldPrice = priceFor(market, id, now, settings.lootMaxPriceAge)
                end
                if type(price) == "number" and price > 0 and price >= minPrice then
                    drops[#drops + 1] = {id = id, chance = chance, price = price, oldPrice = oldPrice}
                    if quantities then value = value + price * (chance / 100) * (quantities[id] / count) end
                end
            end
        end
    end
    table.sort(drops, function(a, b)
        if a.price ~= b.price then return a.price > b.price end
        if a.chance ~= b.chance then return a.chance > b.chance end
        return a.id < b.id
    end)
    return drops, value
end

function addon.FindTargetDropRanking(isCurrent, complete)
    local loot = dropData()
    if not loot or type(loot.mobs) ~= "table" then complete(); return end
    local settings = addon.lootPreferences
    local ignored = mobIgnoreList(settings.lootIgnoredMobs)
    local filters = {lootMinPrice = settings.lootMinPrice, lootMinChance = settings.lootMinChance,
        lootMaxPriceAge = settings.lootMaxPriceAge}
    local market, now = addon.Market(addon.playerHouse), GetServerTime()
    local prices, ranking, npc = {}, {}, nil
    local function step()
        if not isCurrent() then return end
        local started = debugprofilestop()
        repeat
            local mob
            npc, mob = next(loot.mobs, npc)
            if not npc then
                complete(ranking)
                return
            end
            if not isIgnored(ignored, npc, mob.name) then
                local drops, value = eligibleDrops(loot, npc, mob, market, now, filters, prices)
                if drops[1] then
                    ranking[#ranking + 1] = {npc = npc, name = mob.name, maps = mob.maps,
                        value = value, drop = drops[1]}
                end
            end
        until debugprofilestop() - started >= 2
        C_Timer.After(0, step)
    end
    C_Timer.After(0, step)
end

local function checkValuableLoot(guid, mobName, settings)
    local npc = tonumber(guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-"))
    local loot = dropData()
    if not npc or not loot then return end
    local ignored = mobIgnoreList(settings.lootIgnoredMobs)
    if isIgnored(ignored, npc, mobName) then return end
    local mob = loot.GetMob(npc)
    if not mob or isIgnored(ignored, npc, mob.name) then return end
    local now = GetServerTime()
    if lastAlert[npc] and now - lastAlert[npc] < settings.lootRepeatDelay then return end
    local drops = eligibleDrops(loot, npc, mob, addon.Market(addon.playerHouse), now, settings)
    if #drops == 0 then return end
    lastAlert[npc] = now

    local chat = settings.valuableLoot and formatDrops(mobName, drops)
    return chat, L.LOOT_RAID:format(mobName)
end

local function notify(chat, raid, settings, test)
    if chat then addon.ChatMessage(test and L.PRICE_ALERT_TEST_FORMAT:format(chat) or chat, "MC -") end
    if settings.valuableLootRaid and RaidWarningFrame and RaidNotice_AddMessage then
        local color = ChatTypeInfo and ChatTypeInfo.RAID_WARNING
        if color then
            RaidNotice_AddMessage(RaidWarningFrame, test and L.PRICE_ALERT_TEST_FORMAT:format(raid) or raid,
                color, settings.lootRaidDuration)
        end
    end
    if settings.lootAlertSound then PlaySound(SOUNDKIT.RAID_WARNING or 8959, "Master") end
end

function addon.TestValuableLoot()
    local mobName = addon.isGerman and "Steinwächter" or "Stone Guardian"
    local chat = formatDrops(mobName, {
        {id = 12809, name = addon.isGerman and "Wächterstein" or "Guardian Stone", chance = 37, price = 38100},
        {id = 7076, name = addon.isGerman and "Essenz der Erde" or "Essence of Earth", chance = 15, price = 17500},
    })
    notify(chat, L.LOOT_RAID:format(mobName), addon.lootPreferences, true)
end

function addon.RegisterValuableLoot()
    local frame = CreateFrame("Frame")
    frame:RegisterEvent("PLAYER_TARGET_CHANGED")
    frame:SetScript("OnEvent", function()
        local guid = plain(UnitGUID("target"))
        if guid == lastTarget then return end
        lastTarget = guid
        if not guid then return end
        local settings = addon.lootPreferences
        if not (settings.valuableLoot or settings.valuableLootRaid) then return end
        if settings.lootHideInInstances then
            local _, instanceType = IsInInstance()
            if instanceType == "party" or instanceType == "raid" then return end
        end
        local dead = UnitIsDeadOrGhost("target")
        if secret(dead) or dead or not plain(UnitCanAttack("player", "target")) then return end
        local chat, raid = checkValuableLoot(guid, plain(UnitName("target")) or L.LOOT_TARGET, settings)
        if raid then notify(chat, raid, settings) end
    end)
end
