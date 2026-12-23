local name, addon = ...
local L = addon.L
local day = 86400
local lastAlert = {}
local lastTarget
local secret = issecretvalue or function() return false end

local function plain(value)
    if not secret(value) then return value end
end

local function priceFor(market, id, now)
    if market then
        local quote = market.searchQuotes and market.searchQuotes[id]
        local row = market.items and market.items[id]
        local current = row and row[1] == market.at and row.scanSequence == market.scanSequence
        local scanAt = current and market.at
        local quoteAt = quote and quote.at
        if quoteAt and (not scanAt or quoteAt >= scanAt) and now - quoteAt < 7 * day then
            return quote.price
        end
        if scanAt and now - scanAt < 7 * day then return row[3] end
    end
    local api = Auctionator and Auctionator.API and Auctionator.API.v1
    if not api or not api.GetAuctionAgeByItemID or not api.GetAuctionPriceByItemID then return end
    local age = api.GetAuctionAgeByItemID(name, id)
    if type(age) == "number" and age >= 0 and age < 7 then
        return api.GetAuctionPriceByItemID(name, id)
    end
end

local function formatDrops(mobName, drops)
    local messages = {}
    for index, drop in ipairs(drops) do
        local itemName, link = C_Item.GetItemInfo(drop.id)
        itemName = itemName or drop.name or L.LOOT_ITEM:format(drop.id)
        local gold = math.floor(drop.price / 10000)
        local silver = math.floor(drop.price / 100) % 100
        local price = ("%d |TInterface\\MoneyFrame\\UI-SilverIcon:0|t"):format(silver)
        if gold > 0 then
            price = ("%d |TInterface\\MoneyFrame\\UI-GoldIcon:0|t %s"):format(gold, price)
        end
        messages[index] = ("%s · %.0f%% · %s"):format(link or itemName, drop.chance, price)
    end
    return L.LOOT_CHAT:format(mobName) .. "\n    " .. table.concat(messages, "\n    ")
end

local function checkValuableLoot(guid, mobName, settings)
    local npc = tonumber(guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-"))
    local loot = DropTablesData
    if not npc or not loot or loot.format ~= 1 or not loot.GetMob or not loot.GetChance then return end
    local mob = loot.GetMob(npc)
    if not mob then return end
    local now = GetServerTime()
    if lastAlert[npc] and now - lastAlert[npc] < settings.lootRepeatDelay then return end

    local market = addon.Market(addon.playerHouse)

    local minPrice = settings.lootMinPrice * 10000
    local seen, drops = {}, {}
    for _, bucket in pairs(mob.buckets) do
        for id in pairs(bucket.items) do
            if not seen[id] then
                seen[id] = true
                local chance = loot.GetChance(npc, id)
                if chance and chance > 0 and chance >= settings.lootMinChance then
                    local price = priceFor(market, id, now)
                    if type(price) == "number" and price > 0 and price >= minPrice then
                        drops[#drops + 1] = {id = id, chance = chance, price = price}
                    end
                end
            end
        end
    end
    if #drops == 0 then return end
    lastAlert[npc] = now
    table.sort(drops, function(a, b)
        if a.price ~= b.price then return a.price > b.price end
        if a.chance ~= b.chance then return a.chance > b.chance end
        return a.id < b.id
    end)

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
