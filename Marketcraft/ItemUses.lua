local _, addon = ...
local L = addon.L

-- Material quantities and NPCs from the WoW Forever Darkmoon Prize Ticket turn-ins.
local darkmoon = {
    [5117] = {5, "Yebb Neblegear"}, [11407] = {5, "Yebb Neblegear"},
    [4582] = {5, "Yebb Neblegear"}, [5134] = {5, "Yebb Neblegear"},
    [11404] = {10, "Yebb Neblegear"}, [19933] = {10, "Yebb Neblegear"},
    [3240] = {10, "Kerri Hicks"}, [3486] = {7, "Kerri Hicks"},
    [3835] = {3, "Kerri Hicks"}, [7945] = {1, "Kerri Hicks"}, [12644] = {8, "Kerri Hicks"},
    [4363] = {5, "Rinling"}, [4375] = {7, "Rinling"}, [9313] = {36, "Rinling"},
    [11590] = {6, "Rinling"}, [15994] = {6, "Rinling"},
    [2309] = {3, "Chronos"}, [2314] = {3, "Chronos"}, [5739] = {3, "Chronos"},
    [8185] = {1, "Chronos"}, [15564] = {8, "Chronos"}, [19338] = {1, "Gelvas Grimegate"},
}

local writs, crates
local function indexUses(source, entriesFor)
    local result = {}
    for itemID, entry in pairs(source) do
        for _, requirement in ipairs(entriesFor(entry)) do
            local id, quantity = requirement[1], requirement[2]
            local uses = result[id] or {}
            result[id] = uses
            uses[#uses + 1] = {id = itemID, quantity = quantity}
        end
    end
    return result
end

local function spellUses(rows, id)
    local packed = rows[id]
    if not packed then return end
    local uses = {}
    for spell, quantity in packed:gmatch("(%d+):(%d+)") do
        uses[#uses + 1] = {id = tonumber(spell), quantity = tonumber(quantity), spell = true}
    end
    return uses
end

function addon.ItemUses(id)
    if not writs then
        writs = indexUses(addon.tradeWrits, function(entry) return entry.items end)
        crates = indexUses(addon.tradeCrates, function(entry) return entry end)
    end
    local data = addon.itemUseData
    local handIn = darkmoon[id]
    return {
        recipes = spellUses(data.recipes, id),
        spells = spellUses(data.spells, id),
        writs = writs[id],
        crates = crates[id],
        darkmoon = handIn and {{name = handIn[2], quantity = handIn[1]}},
    }
end

local function useName(entry)
    if entry.name then return entry.name end
    if entry.spell then
        local getSpellName = C_Spell and C_Spell.GetSpellName or GetSpellInfo
        return getSpellName and getSpellName(entry.id) or addon.itemUseData.spellNames[entry.id]
            or L.ITEM_USE_SPELL_FALLBACK:format(entry.id)
    end
    local name = C_Item.GetItemNameByID(entry.id)
    if not name and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(entry.id) end
    return name or L.ITEM_FALLBACK .. entry.id
end

local character = "[%z\1-\127\194-\244][\128-\191]*"

local function materialAbbreviation(material)
    if not material then return end
    local initials = {}
    for word in material:gmatch("%S+") do
        initials[#initials + 1] = word:match("^" .. character)
    end
    if #initials > 1 then return table.concat(initials):upper() end
    local firstThree = material:match("^(" .. character:rep(3) .. ")")
    if firstThree and #firstThree + 1 < #material then return firstThree .. "." end
end

local function shortName(name, kind)
    if kind == "crates" then name = name:match("^[^:]+:%s*(.+)$") or name end
    if kind ~= "recipes" and kind ~= "crates" and kind ~= "darkmoon" then return name end
    local length, endByte = 0, nil
    for start in name:gmatch("()" .. character) do
        length = length + 1
        if length == 28 then endByte = start - 1 end
        if length > 28 then break end
    end
    if length <= 28 then return name end
    local clipped = name:sub(1, endByte)
    local words = clipped:match("^(.+)%s+%S*$")
    if words and #words >= 19 then clipped = words end
    return clipped .. "…"
end

local function learnedOutputs()
    local outputs = {}
    for _, profession in pairs(addon.char and addon.char.professions or {}) do
        for id, recipe in pairs(profession.recipes or {}) do outputs[id] = recipe.output end
    end
    return outputs
end

function addon.ItemUseTooltipRows(entries, kind)
    if not entries then return end
    local rows = {total = #entries}
    local recipes = kind == "recipes"
    local itemEntries = recipes or kind == "writs" or kind == "crates"
    local outputs = recipes and learnedOutputs()
    for _, entry in ipairs(entries) do
        local output = recipes and (outputs[entry.id] or addon.itemUseData.recipeOutputs[entry.id])
        local priceID = recipes and output or not recipes and entry.id
        local price
        if itemEntries and priceID then
            price = addon.LatestPrice(priceID)
        end
        if not itemEntries or price then
            rows[#rows + 1] = {entry = entry, price = price}
        end
    end
    if #rows > 0 then return rows end
end

function addon.AddItemUseTooltip(tooltip, rows, kind, material)
    if not rows then return end
    local recipes = kind == "recipes"
    local abbreviation = (recipes or kind == "writs" or kind == "crates") and materialAbbreviation(material)
    local phrase
    if abbreviation then
        local escaped = material:lower():gsub("([%^%$%(%)%%%.%[%]%*%+%-%?])", "%%%1")
        phrase = "%f[%w\128-\255]" .. escaped .. "%f[^%w\128-\255]"
    end
    local lines = {}
    for _, row in ipairs(rows) do
        lines[#lines + 1] = {name = useName(row.entry), quantity = row.entry.quantity, price = row.price}
    end
    table.sort(lines, function(a, b)
        if recipes and a.price ~= b.price then
            return (a.price or -1) > (b.price or -1)
        end
        if a.name == b.name then return a.quantity < b.quantity end
        return a.name < b.name
    end)
    local limit = recipes and 10 or 12
    local shown = math.min(limit, #lines)
    for i = 1, shown do
        local line = lines[i]
        local value = recipes and addon.WholeMoney(line.price) or "×" .. addon.FormatQuantity(line.quantity)
        local name = line.name
        if phrase then
            local first, last = name:lower():find(phrase)
            if first then name = name:sub(1, first - 1) .. abbreviation .. name:sub(last + 1) end
        end
        addon.TooltipValue(tooltip, shortName(name, kind), value)
    end
    local remaining = rows.total - shown
    if remaining > 0 then addon.TooltipHints(tooltip, L.ITEM_USE_MORE:format(remaining)) end
end
