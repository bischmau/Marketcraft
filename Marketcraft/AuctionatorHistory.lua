local _, addon = ...
local DAY = 86400

function addon.HistoryWindow(points, days)
    local cutoff = math.floor(GetServerTime() / DAY) - days + 1
    local result = {}
    for _, point in ipairs(points) do
        if point.day >= cutoff then result[#result + 1] = point end
    end
    return result
end

function addon.VisibleHistory(id, days, forAnalysis, decoded)
    local points = decoded and addon.HistoryWindow(decoded, days) or addon.History(id, days)
    if not addon.IsFactionAuctionHouse(addon.lastHouse) then return points end
    local preferences = addon.preferences
    if forAnalysis then
        if not preferences.useArchiveForRecommendations then return points end
    elseif not preferences.showArchive then
        return points
    end
    local archives = addon.db.auctionatorArchives
    local items = archives and archives[addon.regionRealm .. ":" .. addon.lastHouse]
    local series = items and items[id]
    if not series then return points end

    local today = math.floor(GetServerTime() / DAY)
    local occupied = {}
    for _, point in ipairs(points) do occupied[point.day] = true end
    for date, low, high, quantity in series:gmatch("(%d+),([%d.]+),([%d.]+),(%d*);") do
        local day = tonumber(date)
        if day > today - days and day <= today and not occupied[day] then
            points[#points + 1] = {
                day = day, low = tonumber(low), minHigh = tonumber(high),
                available = tonumber(quantity), archived = true,
            }
        end
    end
    table.sort(points, function(a, b) return a.day < b.day end)
    return points
end
