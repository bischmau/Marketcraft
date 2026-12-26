local _, addon = ...
local L = addon.L
local warning = addon.raidWarningDuration
local de

local function tr(english, german)
    return de and german or english
end

local function choice(value, english, german)
    return {value, tr(english, german)}
end

local function option(key, english, german, kind, a, b)
    return {key = key, label = tr(english, german), kind = kind, a = a, b = b}
end

local function section(english, german)
    return {heading = tr(english, german)}
end

local function settingsPages()
local archives = addon.db.auctionatorArchives or {}
local factionArchive = archives[addon.regionRealm .. ":" .. (addon.playerHouse or "")]
local archiveHeading = factionArchive and next(factionArchive) and tr("Auctionator archive", "Auctionator-Archiv")
    or tr("Auctionator archive (no data)", "Auctionator-Archiv (keine Daten)")
local smaPeriods = {}
for period = 2, 14 do smaPeriods[#smaPeriods + 1] = {period, tostring(period)} end
local alertPlaceholders = tr("Placeholders: %item%, %price%, %target%, %direction%",
    "Platzhalter: %item%, %price%, %target%, %direction%")
return {
    {title = "Marketcraft",
        intro = tr("A trading GUI for the WoW Auction House. Track prices, spot deals, and check if your next craft is worth the materials. The stock market, but with more leather.",
            "Eine Handelsoberfläche für das WoW-Auktionshaus. Verfolge Preise, finde Schnäppchen und prüfe, ob sich die Herstellung lohnt. Börse mit etwas mehr Leder."),
        disclaimer = tr("Marketcraft was developed with AI assistance from OpenAI Codex. All formulas and calculations are provided without guarantee of accuracy.",
            "Marketcraft wurde mit KI-Unterstützung durch OpenAI Codex entwickelt. Alle Formeln und Berechnungen sind ohne Gewähr."),
        info = {
            {tr("Chat commands", "Chatbefehle"), bullets = true,
                tr("/mc — open Marketcraft options", "/mc — Marketcraft-Optionen öffnen"),
                tr("/mc <item name, ID or link> — open price history", "/mc <Itemname, ID oder Link> — Preisverlauf öffnen"),
                tr("/mc status — show scan status", "/mc status — Scanstatus anzeigen"),
                tr("/mc drops — open the target drop ranking", "/mc drops — Beute-Rangliste öffnen"),
                tr("/mc alerts — list active price alerts", "/mc alerts — aktive Preisalarme anzeigen"),
                tr("/mc alerts triggered — list triggered alerts", "/mc alerts triggered — ausgelöste Alarme anzeigen"),
                tr("/mc del alerts — delete all active price alerts", "/mc del alerts — alle aktiven Preisalarme löschen"),
                tr("/mc ack alerts — acknowledge triggered alerts", "/mc ack alerts — ausgelöste Alarme bestätigen")},
            {tr("Mouse shortcuts", "Mauskürzel"), bullets = true,
                tr("Alt+LMB on an item — open price history", "Alt+LMB auf einen Gegenstand — Preisverlauf öffnen"),
                tr("Alt+RMB on a recipe — add materials to Auctionator", "Alt+RMB auf ein Rezept — Zutaten zur Einkaufsliste"),
                tr("Alt+RMB on a writ or trade crate — search for materials", "Alt+RMB auf Vertrag oder Handelskiste — Materialien suchen")},
            {tr("Median and recommendation", "Median und Empfehlung"),
                tr("Marketcraft keeps 30 calendar days. Standard uses up to 14 daily lows from the last 20 calendar days. Short uses only the seven calendar days before the quote day. Both need at least three daily lows and exclude the quote day.",
                    "Marketcraft speichert 30 Kalendertage. Standard nutzt bis zu 14 Tagestiefs aus den letzten 20 Kalendertagen. Kurz nutzt nur die sieben Kalendertage vor dem Preistag. Beide brauchen mindestens drei Tagestiefs und lassen den Preistag aus."),
                tr("Difference = (price ÷ median − 1) × 100. Favorites and price history use the same thresholds.",
                    "Abweichung = (Preis ÷ Median − 1) × 100. Favoriten und Preisverlauf verwenden dieselben Schwellen."),
                tr("With three or four price days, comparisons are provisional. Buy opportunities require at least five price days.",
                    "Mit drei oder vier Preistagen ist der Vergleich vorläufig. Kaufgelegenheiten erfordern mindestens fünf Preistage.")},
            {tr("Selling assessment", "Verkaufseinschätzung"),
                tr("Uses the lowest buyout from an item search in the past 15 minutes.",
                    "Verwendet den günstigsten Sofortkauf aus einer Einzelsuche der letzten 15 Minuten."),
                tr("Compares the price with the comparison median. Repeated item searches in the same auction house provide a separate sales estimate.",
                    "Vergleicht den Preis mit dem Vergleichsmedian. Wiederholte Einzelsuchen im selben Auktionshaus liefern eine separate Absatzschätzung.")},
            {tr("Chart and medians", "Diagramm und Mediane"),
                tr("Click a chart day to exclude it from historical calculations. Click the gray candle or point to include it again.",
                    "Klicke auf einen Diagrammtag, um ihn von Verlaufsberechnungen auszuschließen. Klicke erneut auf die graue Kerze oder den Punkt, um den Tag wieder aufzunehmen."),
                tr("The footer shows the median of the daily lows in the selected view.",
                    "Die Fußzeile zeigt den Median der Tagestiefs im gewählten Zeitraum."),
                tr("The 14-day line shows the simple moving average (SMA) of the latest daily lows. Each new value replaces the oldest. The default uses seven lows.",
                    "Die 14-Tage-Linie zeigt den einfachen gleitenden Durchschnitt (SMA) der jüngsten Tagestiefs. Jeder neue Wert ersetzt den ältesten. Standard sind sieben Werte."),
                tr("Missing days stay blank. The SMA needs the full number of lows set under Chart Style. Buy recommendations use the median.",
                    "Tage ohne Daten bleiben leer. Der SMA braucht so viele Tagestiefs, wie unter Diagrammstil eingestellt sind. Kaufempfehlungen verwenden den Median."),
                tr("Blue points come from the Auctionator archive. Hover over a day to see its rolling median when available.",
                    "Blaue Punkte stammen aus dem Auctionator-Archiv. Beim Drüberfahren über einen Tag siehst du seinen gleitenden Median, sofern vorhanden."),
                tr("Daily average: weighted by quantities. Grouped scans give an estimate.", "Tagesdurchschnitt: nach Stückzahl gewichtet. Gruppenscans liefern eine Schätzung."),
                tr("Candle body: first to last scan value. Wick: day’s low to high.", "Kerzenkörper: erster bis letzter Scanwert. Docht: Tagestief bis Tageshoch.")},
            {tr("Crafting profit", "Herstellungsgewinn"),
                tr("Profit = sale price × output − materials − enabled cut and deposit reserve.", "Gewinn = Verkaufspreis × Ausbeute − Materialkosten − aktivierte Provision und Kautionsreserve."),
                tr("The recipe list requires the auction proceeds after the enabled cut to exceed the vendor sell value.",
                    "Die Rezeptliste setzt voraus, dass der Auktionserlös nach aktivierter Provision über dem Händlerverkaufswert liegt."),
                tr("The profession window uses the selected reagents. Custom fee and deposit settings can change MC’s profit.",
                    "Im Berufsfenster zählen die ausgewählten Zutaten. Eigene Provisions- und Kautionseinstellungen können den MC-Gewinn verändern."),
                tr("A blank minimum profit uses 1 silver below level 40 and 5 silver from level 40.",
                    "Ein leerer Mindestgewinn nutzt 1 Silber unter Stufe 40 und 5 Silber ab Stufe 40.")},
        },
    },
    {title = tr("General", "Allgemein"),
        note = tr("Changing the AddOn language requires a UI reload.", "Nach einem Wechsel der AddOn-Sprache ist ein UI-Neuladen nötig."),
        section("Interface", "Oberfläche"),
        option("openMarketcraftOnAH", "Marketcraft as default tab", "Marketcraft als Standardreiter", "flag"),
        option("showSalesTab", "Show trade tab", "Handelsreiter anzeigen", "flag"),
        option("language", "Language (AddOn)", "Sprache (AddOn)", "dropdown", {
            choice("auto", "Game language", "Spielclient"),
            choice("enUS", "English", "Englisch"), choice("deDE", "German", "Deutsch"),
        }),
        option("startTab", "Start view", "Startansicht", "dropdown", {
            choice("last", "Last used tab", "Zuletzt verwendeter Reiter"),
            {"recipes", L.RECIPES}, {"favorites", L.FAVORITES},
        }),
        section("Date and time", "Datum und Uhrzeit"),
        option("dateFormat", "Date format", "Datumsformat", "dropdown", {
            choice("auto", "AddOn language", "AddOn-Sprache"),
            {"dayDot", "31.12."}, {"monthSlash", "12/31"}, {"daySlash", "31/12"},
        }),
        option("timeFormat", "Time format", "Uhrzeitformat", "dropdown", {
            choice("24h", "24-hour", "24 Stunden"),
            choice("12h", "12-hour (AM/PM)", "12 Stunden (AM/PM)"),
        }),
    },
    {title = "Tooltips",
        note = tr("Price times and averages appear when recorded.", "Uhrzeiten und Durchschnitte erscheinen, wenn Daten vorliegen."),
        section("Items", "Gegenstände"),
        option("itemPriceAlertHint", "Show price alert status", "Preisalarmstatus anzeigen", "flag"),
        option("itemHistoryHint", "Show price history shortcut", "Mauskürzel für den Preisverlauf anzeigen", "flag"),
        option("itemCraftingCosts", "Show material costs", "Materialkosten anzeigen", "flag"),
        option("itemAuctionQuantities", "Show quantities bought and sold", "Gekaufte und verkaufte Stückzahl anzeigen", "flag"),
        option("crateTooltips", L.SHOW_CRATE_TOOLTIPS, L.SHOW_CRATE_TOOLTIPS, "flag"),
        option("writTooltips", L.SHOW_WRIT_TOOLTIPS, L.SHOW_WRIT_TOOLTIPS, "flag"),
        section("Recipes and favorites", "Rezepte und Favoriten"),
        option("recipeTooltips", "Show on recipes", "Bei Rezepten anzeigen", "flag"),
        option("professionQuote", "Show prices in profession window", "Preise im Berufsfenster anzeigen", "flag"),
        option("favoriteTooltips", "Show on favorites", "Bei Favoriten anzeigen", "flag"),
        section("Price history", "Preisverlauf"),
        option("historyTooltips", "Show in price history", "Im Preisverlauf anzeigen", "flag"),
        option("firstScan", "Show first scan", "Ersten Scan anzeigen", "flag"),
        option("priceTimes", "Show price times", "Uhrzeiten zu Preisen anzeigen", "flag"),
        option("dailyAverage", "Show daily average", "Tagesdurchschnitt anzeigen", "flag"),
    },
    {title = L.RECIPES,
        note = tr("Set which recipes appear and how auction fees affect profit.",
            "Lege fest, welche Rezepte erscheinen und wie Auktionsgebühren in den Gewinn einfließen."),
        section("Profit thresholds", "Gewinngrenzen"),
        option("manualProfit", "Minimum profit", "Mindestgewinn", "optionalSilver", 0, 100000),
        option("useBagMaterials", "Use materials in bags", "Material aus Taschen einrechnen", "flag"),
        section("Auction fees", "Auktionsgebühren"),
        option("includeCut", "Include auction cut", "AH-Provision berücksichtigen", "flag"),
        option("cutPercent", "Auction cut (%)", "AH-Provision (%)", "number", -1, 100),
        option("depositDuration", "Deposit reserve", "Kaution als Reserve", "dropdown", {
            choice(0, "None", "Keine"),
            {1, AUCTION_DURATION_ONE or tr("Short", "Kurz")},
            {2, AUCTION_DURATION_TWO or tr("Medium", "Mittel")},
            {3, AUCTION_DURATION_THREE or tr("Long", "Lang")},
        }),
        section("Professions", "Berufe"),
        option("secondary", "Include learned secondary professions", "Gelernte Nebenberufe berücksichtigen", "flag"),
        option("gathering", "Include learned gathering professions", "Gelernte Sammelberufe berücksichtigen", "flag"),
    },
    {title = L.FAVORITES,
        note = tr("These settings apply to buy recommendations in Favorites and Price History.",
            "Diese Einstellungen gelten für Kaufempfehlungen in den Favoriten und im Preisverlauf."),
        section("Recommendation", "Empfehlung"),
        option("comparisonPeriod", "Median period", "Median-Zeitraum", "dropdown", {
            choice("standard", "Standard (14 days)", "Standard (14 Tage)"),
            choice("short", "Short (7 days)", "Kurz (7 Tage)"),
        }),
        option("favoriteBuy", "Buy at or below (%)", "Kaufen bis einschließlich (%)", "number", -100, 0),
        option("favoriteWait", "Wait above (%)", "Warten über (%)", "number", 0, 1000),
    },
    {title = tr("Price history", "Preisverlauf"),
        note = tr("Set how Marketcraft evaluates prices and uses archive data. Set the median period and buy thresholds under Favorites.",
            "Lege fest, wie Marketcraft Preise bewertet und Archivdaten nutzt. Median-Zeitraum und Kaufschwellen stehen unter Favoriten."),
        section("Chart display", "Diagrammanzeige"),
        option("showCraftComparison", "Show crafting comparison", "Herstellungsvergleich anzeigen", "flag"),
        option("showAuctionHouseComparison", L.HOUSE_COMPARE_OPTION, L.HOUSE_COMPARE_OPTION, "flag"),
        option("showHistoryBuyRecommendation", "Show buy recommendation (Beta)", "Kaufempfehlung anzeigen (Beta)", "flag"),
        option("showHistorySaleRecommendation", "Show sell recommendation (Beta)", "Verkaufsempfehlung anzeigen (Beta)", "flag"),
        {heading = archiveHeading},
        option("showArchive", "Show archive in chart", "Archiv im Diagramm anzeigen", "flag"),
        option("useArchiveForRecommendations", "Use archive for recommendations", "Archiv für Empfehlungen nutzen", "flag"),
        section("Item use icons", "Verwendungssymbole"),
        option("showItemUses", "Show item uses", "Verwendung anzeigen", "flag"),
        option("showRecipeUses", L.ITEM_USE_RECIPES, L.ITEM_USE_RECIPES, "flag"),
        option("showSpellUses", L.ITEM_USE_SPELLS, L.ITEM_USE_SPELLS, "flag"),
        option("showWritUses", L.ITEM_USE_WRITS, L.ITEM_USE_WRITS, "flag"),
        option("showCrateUses", L.ITEM_USE_CRATES, L.ITEM_USE_CRATES, "flag"),
        option("showDarkmoonUses", L.ITEM_USE_DARKMOON, L.ITEM_USE_DARKMOON, "flag"),
    },
    {title = tr("Alerts", "Alarme"),
        note = tr("Choose how Marketcraft notifies you when a price alert triggers.",
            "Lege fest, wie Marketcraft dich bei einem ausgelösten Preisalarm benachrichtigt."),
        section("Behavior", "Verhalten"),
        option("priceAlertResetOnTrigger", "Reset alert after triggering", "Alarm nach dem Auslösen zurücksetzen", "flag"),
        section("Screen", "Bildschirm"),
        option("priceAlertScreen", "Show on screen", "Bildschirmmeldung anzeigen", "flag"),
        option("priceAlertScreenText", "Screen message", "Text der Bildschirmmeldung", "text", 80, alertPlaceholders),
        option("priceAlertScreenDuration", "Raid warning duration", "Raidwarnungsdauer", "number", warning.minimum, warning.maximum),
        section("Chat and sound", "Chat und Ton"),
        option("priceAlertChat", "Show in chat", "Chatmeldung anzeigen", "flag"),
        option("priceAlertChatText", "Chat message", "Text der Chatmeldung", "text", 160, alertPlaceholders),
        option("priceAlertWarningSound", "Play a warning sound", "Warnton abspielen", "flag"),
        {action = addon.TestPriceAlert, label = L.PRICE_ALERT_TEST},
    },
    {title = tr("Chart Style", "Diagrammstil"),
        note = tr("Click a swatch to change its color.", "Klicke auf ein Farbfeld, um die Farbe zu ändern."),
        section("Candles", "Kerzen"),
        option("candleMinimum", "Minimum-price candles", "Kerzen für Scan-Mindestpreise", "color"),
        option("candleUp", "Rising candles", "Steigende Kerzen", "color"),
        option("candleDown", "Falling candles", "Fallende Kerzen", "color"),
        section("Wicks", "Dochte"),
        option("wickMinimum", "Minimum scan wicks", "Dochte der Scanminima", "color"),
        option("wickDetailed", "Detailed scan wicks", "Dochte der Angebotsdaten", "color"),
        option("wickClipped", "Clipped wick marks", "Markierung gekürzter Dochte", "color"),
        option("wickRatio", "Clip extreme wicks above (%)", "Extreme Dochte kürzen ab (%)", "number", 116, 10000),
        section("SMA line", "SMA-Linie"),
        option("smaPeriod", "SMA period (daily lows)", "SMA-Zeitraum (Tagestiefs)", "dropdown", smaPeriods),
        option("averagePoint", "SMA line color", "Farbe der SMA-Linie", "color"),
        option("estimatedSMALine", L.HISTORY_ESTIMATED_SMA_COLOR, L.HISTORY_ESTIMATED_SMA_COLOR, "color"),
        option("medianLineWidth", "SMA line width (px)", "Stärke der SMA-Linie (px)", "number", 0.5, 6),
        section("Price points", "Preispunkte"),
        option("archivePoint", "Archive price point color", "Farbe der Archiv-Preispunkte", "color"),
        option("pricePointSize", "Price point size (px)", "Größe der Preispunkte (px)", "number", 1, 12),
        section("Vendor price line", "Händlerpreislinie"),
        option("vendorLine", "Vendor price line color", "Farbe der Händlerpreislinie", "color"),
        option("vendorLineWidth", "Vendor price line width (px)", "Stärke der Händlerpreislinie (px)", "number", 0.5, 6),
        option("historyVendorRange", "7-day price distance (%) · 0 = off", "7-Tage-Preisabstand (%) · 0 = aus", "number", 0, 1000),
        section("Quantity line", "Mengenlinie"),
        option("quantityLine", "Quantity line color", "Farbe der Mengenlinie", "color"),
        option("estimatedQuantityLine", L.HISTORY_ESTIMATED_QUANTITY_COLOR, L.HISTORY_ESTIMATED_QUANTITY_COLOR, "color"),
        option("quantityLineWidth", "Quantity line width (px)", "Stärke der Mengenlinie (px)", "number", 0.5, 6),
        section("Quantity points", "Mengenpunkte"),
        option("quantityPoint", "Quantity point color", "Farbe der Mengenpunkte", "color"),
        option("archiveQuantity", "Archive quantity point color", "Farbe der Archiv-Mengenpunkte", "color"),
        option("quantityPointSize", "Quantity point size (px)", "Größe der Mengenpunkte (px)", "number", 1, 12),
    },
    {title = "Target Drops", preferences = addon.lootPreferences,
        note = tr("Requires the Forever Drop Tables Data add-on.", "Benötigt das Addon Forever Drop Tables Data."),
        option("valuableLoot", "Show valuable target drops in chat", "Wertvolle Beute im Chat anzeigen", "flag"),
        option("valuableLootRaid", "Show as a raid warning", "Als Raidwarnung anzeigen", "flag"),
        option("lootAlertSound", "Play alert sound", "Warnton abspielen", "flag"),
        option("lootHideInInstances", "Hide in dungeons and raids", "In Dungeons und Raids ausblenden", "flag"),
        option("lootRaidDuration", "Raid warning duration (seconds)", "Dauer der Raidwarnung (Sekunden)", "number", warning.minimum, warning.maximum),
        {key = "lootRepeatDelay", label = L.LOOT_REPEAT_DELAY, kind = "number", a = 0, b = 99999 / 60},
        section("Minimums", "Mindestwerte"),
        option("lootMinChance", "Drop chance (%)", "Beutechance (%)", "number", 0, 100),
        option("lootMinPrice", "AH price per item (gold)", "AH-Stückpreis (Gold)", "number", 0, 99999),
        {key = "lootMaxPriceAge", label = L.LOOT_MAX_PRICE_AGE, kind = "number", a = 0, b = 99999},
        {key = "lootIgnoredMobs", label = L.LOOT_IGNORED_MOBS, kind = "text", a = 1024, help = L.LOOT_IGNORED_MOBS_HELP},
        {action = addon.TestValuableLoot, label = L.PRICE_ALERT_TEST},
    },

}

end

local function text(parent, value, font, x, y, width)
    local line = parent:CreateFontString(nil, "OVERLAY", font)
    line:SetPoint("TOPLEFT", x, y)
    line:SetWidth(width)
    line:SetJustifyH("LEFT")
    line:SetText(value)
    return line
end

local function settingsDivider(parent, y)
    local divider = parent:CreateTexture(nil, "ARTWORK")
    divider:SetSize(420, 1)
    divider:SetPoint("TOPLEFT", 19, y)
    divider:SetColorTexture(0.52, 0.46, 0.34, 0.35)
end

local function command(parent, caption, width, x, y)
    local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    button:SetSize(width, 24)
    button:SetPoint("TOPLEFT", x, y)
    button:SetText(caption)
    return button
end

local buyThresholdHelp = {
    "Price difference from the median. −20% means Buy at 20% below the median or cheaper.",
    "Abweichung vom Median. Bei −20 % gilt Kaufen ab 20 % unter dem Median.",
}
local waitThresholdHelp = {
    "Price difference from the median. At +5%, Wait applies only above that limit.",
    "Abweichung vom Median. Bei +5 % gilt Warten erst oberhalb dieser Grenze.",
}
local optionHelp = {
    priceAlertScreenDuration = {
        ("Sets how long Marketcraft raid warnings stay on screen. Enter %d to %d seconds. Default: %d seconds."):format(warning.minimum, warning.maximum, warning.default),
        ("Legt fest, wie lange Marketcraft-Raidwarnungen sichtbar bleiben. Eingabe: %d bis %d Sekunden. Standard: %d Sekunden."):format(warning.minimum, warning.maximum, warning.default),
    },
    useBagMaterials = {"Only missing materials count toward crafting costs. Bag stock counts as free.",
        "Nur fehlendes Material zählt zu den Herstellungskosten. Taschenbestände werden mit null angesetzt."},
    priceAlertResetOnTrigger = {"If disabled, the alert can trigger again after the price leaves and re-enters the target range.",
        "Ist die Option aus, kann der Alarm erneut auslösen, wenn der Preis die Schwelle erneut in Alarmrichtung überschreitet."},
    cutPercent = {"−1 uses Auctionator’s crafting cut when available. Otherwise the faction AH default is 5%.",
        "−1 übernimmt für Rezepte die Auctionator-Provision, sofern verfügbar. Sonst gelten im Fraktions-AH 5 %."},
    depositDuration = {"Reserves the deposit for one failed listing. Profit needs a known deposit.",
        "Reserviert die Kaution für eine erfolglose Auktion. Der Gewinn setzt einen bekannten Kautionswert voraus."},
    favoriteBuy = buyThresholdHelp,
    favoriteWait = waitThresholdHelp,
    comparisonPeriod = {"Standard uses up to 14 lows from 20 days. Short uses the seven days before the price date.",
        "Standard nutzt bis zu 14 Tagestiefs aus 20 Tagen. Kurz nutzt die sieben Tage vor dem Preistag."},
    showHistorySaleRecommendation = {"Uses a complete item search from the last 15 minutes and the comparison median. Repeated searches estimate local sales.",
        "Nutzt eine vollständige Einzelsuche der letzten 15 Minuten und den Vergleichsmedian. Wiederholte Suchen schätzen den lokalen Absatz."},
    useArchiveForRecommendations = {"Allows archive prices to fill gaps in the comparison median.",
        "Ergänzt fehlende Tagestiefs im Vergleichsmedian mit Archivpreisen."},
    smaPeriod = {"Number of available daily lows to average. Days without a price do not count.",
        "Anzahl verfügbarer Tagestiefs für den Durchschnitt. Tage ohne Preis zählen nicht mit."},
    wickRatio = {"250% clips extreme wicks above 2.5× the next-highest wick or highest body.",
        "250 % kürzt extreme Dochte ab dem 2,5-Fachen des nächsthöchsten Dochts oder höchsten Körpers."},
    historyVendorRange = {"Maximum distance from the vendor sell price for the line to appear in the 7-day chart.",
        "Maximaler Abstand zum Händlerverkaufspreis, bei dem die Linie im 7-Tage-Chart erscheint."},
}

local function makeControl(panel, spec, y, prefs)
    local key, kind = spec.key, spec.kind
    text(panel, spec.label, "GameFontHighlight", 19, y - 5, 270)
    local control, sync
    local function save(value)
        local changed = prefs[key] ~= value
        prefs[key] = value
        sync()
        addon.Refresh()
        if changed and prefs == addon.lootPreferences and addon.RefreshTargetDropRanking
            and (key == "lootMinPrice" or key == "lootMinChance" or key == "lootMaxPriceAge"
                or key == "lootIgnoredMobs") then
            addon.RefreshTargetDropRanking()
        end
    end
    if kind == "flag" then
        control = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
        control:SetSize(25, 25)
        control:SetPoint("TOPLEFT", 302, y)
        control:SetScript("OnClick", function(self) save(not not self:GetChecked()) end)
        sync = function() control:SetChecked(prefs[key]) end
    elseif kind == "number" or kind == "optionalSilver" then
        control = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
        control:SetSize(70, 23)
        control:SetPoint("TOPLEFT", 307, y)
        control:SetAutoFocus(false)
        control:SetMaxLetters(10)
        control:SetFontObject(GameFontHighlight)
        control:SetTextInsets(8, 8, 0, 0)
        local valueLabel = control:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        valueLabel:SetPoint("LEFT", control, "LEFT", 8, 0)
        valueLabel:SetPoint("RIGHT", control, "RIGHT", -8, 0)
        valueLabel:SetJustifyH("LEFT")
        valueLabel:SetWordWrap(false)
        local optional = kind == "optionalSilver"
        if optional then
            local silver = tr("silver", "Silber")
            text(panel, silver, "GameFontHighlight", 388, y - 5, 58)
        end
        sync = function()
            local value = prefs[key]
            if key == "lootRepeatDelay" then value = math.floor(value / 60 * 10000 + 0.5) / 10000 end
            value = value == nil and "" or tostring(value)
            local editing = control:HasFocus()
            valueLabel:SetText(value)
            valueLabel:SetShown(not editing)
            control:SetText(editing and value or "")
        end
        control:SetScript("OnEditFocusGained", sync)
        control:SetScript("OnEditFocusLost", function(self)
            local value = strtrim(self:GetText())
            if optional and value == "" then save(nil); return end
            local number = tonumber((value:gsub(",", ".")))
            if key == "cutPercent" and number and number < 0 and number ~= -1 then
                sync()
            elseif number and number >= spec.a and number <= spec.b then
                if key == "lootRepeatDelay" then number = number * 60 end
                local scale = key == "lootMinPrice" and 10000 or key == "lootMinChance" and 100
                    or (key == "lootRepeatDelay" or key == "lootRaidDuration" or key == "lootMaxPriceAge") and 1
                if scale then number = math.floor(number * scale + 0.5) / scale end
                save(number)
            else
                sync()
            end
        end)
        control:SetScript("OnEnterPressed", control.ClearFocus)
        control:SetScript("OnEscapePressed", function(self) sync(); self:ClearFocus() end)
    elseif kind == "text" then
        control = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
        control:SetSize(144, 23)
        control:SetPoint("TOPLEFT", 307, y)
        control:SetAutoFocus(false)
        control:SetMaxLetters(spec.a)
        control:SetFontObject(GameFontHighlight)
        control:SetTextInsets(8, 8, 0, 0)
        sync = function() control:SetText(prefs[key]) end
        control:SetScript("OnEditFocusLost", function(self)
            local value = strtrim(self:GetText())
            save(value ~= "" and value or nil)
        end)
        control:SetScript("OnEnterPressed", control.ClearFocus)
        control:SetScript("OnEscapePressed", function(self) sync(); self:ClearFocus() end)
    elseif kind == "dropdown" then
        control = CreateFrame("DropdownButton", nil, panel, "WowStyle1DropdownTemplate")
        control:SetSize(144, 24)
        control:SetPoint("TOPLEFT", 300, y)
        control:SetupMenu(function(_, menu)
            for _, row in ipairs(spec.a) do
                local value, caption = row[1], row[2]
                menu:CreateRadio(caption, function() return prefs[key] == value end, function() save(value) end)
            end
        end)
        sync = function() control:GenerateMenu() end
    else
        control = command(panel, "", 76, 302, y)
        local swatch = control:CreateTexture(nil, "ARTWORK")
        swatch:SetPoint("TOPLEFT", 8, -6)
        swatch:SetPoint("BOTTOMRIGHT", -8, 6)
        sync = function()
            local rgb = prefs[key]
            swatch:SetColorTexture(rgb[1], rgb[2], rgb[3], 1)
        end
        control:SetScript("OnClick", function()
            if not ColorPickerFrame or not ColorPickerFrame.SetupColorPickerAndShow then return end
            local old = prefs[key]
            local saved = rawget(prefs, key)
            local picker = ColorPickerFrame
            local content = picker.Content
            local hex = content and content.HexBox
            picker:SetupColorPickerAndShow({
                r = old[1], g = old[2], b = old[3], hasOpacity = false,
                swatchFunc = function()
                    local r, g, b = picker:GetColorRGB()
                    -- The wheel updates HexBox before this callback. Okay also
                    -- calls it, even when typed text has not reached the wheel.
                    local value = hex and strtrim(hex:GetText()):gsub("^#", "")
                    if value and #value == 6 and value:match("^%x+$") then
                        local wheelHex = CreateColor and CreateColor(r, g, b):GenerateHexColorNoAlpha()
                            or ("%02X%02X%02X"):format(
                            math.floor(r * 255 + 0.5),
                            math.floor(g * 255 + 0.5),
                            math.floor(b * 255 + 0.5))
                        if value:upper() ~= wheelHex:upper() then
                            r = tonumber(value:sub(1, 2), 16) / 255
                            g = tonumber(value:sub(3, 4), 16) / 255
                            b = tonumber(value:sub(5, 6), 16) / 255
                        end
                    end
                    save({r, g, b})
                end,
                cancelFunc = function() save(saved) end,
            })
        end)
    end
    local help = optionHelp[key]
    if help or kind == "optionalSilver" or kind == "text" then
        local function show(owner)
            if kind == "dropdown" and owner.IsMenuOpen and owner:IsMenuOpen() then return end
            GameTooltip:SetOwner(owner, "ANCHOR_BOTTOM")
            if kind == "optionalSilver" then
                local silver = tr("silver", "Silber")
                GameTooltip:AddLine(tr("Automatic minimum profit", "Automatischer Mindestgewinn"))
                addon.TooltipValue(GameTooltip, tr("Below level 40", "Unter Stufe 40"), addon.DefaultProfitThreshold(39) .. " " .. silver)
                addon.TooltipValue(GameTooltip, tr("Level 40 and above", "Ab Stufe 40"), addon.DefaultProfitThreshold(40) .. " " .. silver)
            else
                GameTooltip:AddLine(spec.label)
                if spec.help then
                    GameTooltip:AddLine(spec.help, 1, 1, 1, true)
                elseif help then
                    GameTooltip:AddLine(tr(help[1], help[2]), 1, 1, 1, true)
                else
                    if spec.b then GameTooltip:AddLine(spec.b, 1, 1, 1, true) end
                    addon.TooltipHints(GameTooltip, tr("Leave empty for the default text.", "Leer lassen für den Standardtext."))
                end
            end
            GameTooltip:Show()
        end
        local function hide(owner)
            if GameTooltip:IsOwned(owner) then GameTooltip:Hide() end
        end
        control:HookScript("OnEnter", show)
        control:HookScript("OnLeave", hide)
        control:HookScript("OnHide", hide)
        if kind == "dropdown" then
            control:HookScript("OnClick", hide)
        end
    end
    return sync
end

local attachSettingsSearch

local targetDropWindow

-- Drop Tables can omit dungeon maps or record them against the surrounding zone.
local instanceDropNPCs = {}
for area, ids in pairs({
    [1477] = {5263, 5269}, -- Temple of Atal'Hakkar
    [16544] = {245999, 246003, 246008, 246016, 246017, 246020, 246600, 246602, 246664,
        246683, 246888, 246890, 246990, 246992, 246993, 247001, 247003, 247016, 247032, 247126,
        255065, 255066, 255068, 255069, 255070, 255071, 255072, 269134}, -- City of Dalaran
    [16732] = {260804}, -- Excavation Site: Wetlands
    [16871] = {260152}, -- The Barrow Deeps
}) do
    for _, id in ipairs(ids) do instanceDropNPCs[id] = area end
end

local function questieNpcData()
    local questie = GetLibQuestieDB and GetLibQuestieDB(7, "Marketcraft")
    return questie and questie.Npc
end

local function showMobTooltip(owner, entry)
    if not entry then return end
    local records = DropTablesData and DropTablesData.GetMob and DropTablesData.GetMob(entry.npc)
    local npc = questieNpcData()
    local rank = npc and npc.rank and npc.rank(entry.npc)
    local low = records and records.minLevel or npc and npc.minLevel and npc.minLevel(entry.npc)
    local high = records and records.maxLevel or npc and npc.maxLevel and npc.maxLevel(entry.npc)
    local level = low and high and low ~= high and ("%d–%d"):format(low, high)
        or low or high or L.LOOT_MOB_UNKNOWN
    local opened = 0
    if records then
        for _, bucket in pairs(records.buckets) do opened = opened + bucket.opened end
    end
    GameTooltip:SetOwner(owner, "ANCHOR_CURSOR")
    GameTooltip:AddLine(entry.name)
    GameTooltip:AddDoubleLine(L.LOOT_MOB_LEVEL, tostring(level))
    GameTooltip:AddDoubleLine(L.LOOT_MOB_RANK, L.LOOT_MOB_RANKS[rank] or L.LOOT_MOB_UNKNOWN)
    if entry.zone ~= "—" then GameTooltip:AddDoubleLine(L.LOOT_ZONE, entry.zone) end
    GameTooltip:AddDoubleLine("NPC-ID", tostring(entry.npc))
    if records then GameTooltip:AddDoubleLine(L.LOOT_MOB_LOOTED, tostring(opened)) end
    GameTooltip:Show()
end

local function makeTargetDropRanking()
    local frame = CreateFrame("Frame", "MarketcraftTargetDropRanking", UIParent, "BackdropTemplate")
    frame:SetSize(636, 396)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    frame:SetBackdrop({bgFile="Interface/Tooltips/UI-Tooltip-Background",
        edgeFile="Interface/Tooltips/UI-Tooltip-Border", edgeSize=14,
        insets={left=5,right=5,top=5,bottom=5}})
    frame:SetBackdropColor(0.055, 0.075, 0.10, 0.98)
    frame:SetBackdropBorderColor(0.35, 0.48, 0.55)
    frame:Hide()
    tinsert(UISpecialFrames, "MarketcraftTargetDropRanking")
    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -4, -4)
    text(frame, L.LOOT_RANKING_TITLE, "GameFontNormalLarge", 19, -18, 425)
    local openWorld = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
    openWorld:SetSize(22, 22)
    openWorld:SetPoint("TOPLEFT", 452, -14)
    text(frame, L.LOOT_OPEN_WORLD_ONLY, "GameFontHighlightSmall", 477, -19, 122)

    local headings = {L.LOOT_MOB, L.LOOT_ZONE, L.LOOT_DROP, L.LOOT_CHANCE, L.LOOT_GOLD, L.LOOT_GOLD_PER_KILL}
    local widths = {136, 108, 146, 55, 59, 77}
    local contentWidth, rowHeight = 581, 26
    local status = text(frame, "", "GameFontHighlight", 19, -81, contentWidth)
    local scroll = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 19, -71)
    scroll:SetPoint("BOTTOMRIGHT", -36, 16)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(contentWidth, 1)
    scroll:SetScrollChild(content)

    local rows, headers = {}, {}
    local sortColumn, ascending = 6, false
    local updateView
    local x = 0
    for column, width in ipairs(widths) do
        local header = CreateFrame("Button", nil, frame)
        header:SetSize(width, 20)
        header:SetPoint("TOPLEFT", 19 + x, -47)
        header:SetHighlightTexture("Interface/QuestFrame/UI-QuestTitleHighlight", "ADD")
        header.caption = text(header, headings[column], "GameFontNormalSmall", 0, -5, width - 6)
        if column >= 4 then header.caption:SetJustifyH("RIGHT") end
        header.arrow = header:CreateTexture(nil, "OVERLAY")
        header.arrow:SetTexture("Interface/Buttons/UI-SortArrow")
        header.arrow:SetSize(9, 8)
        header:SetScript("OnClick", function()
            if sortColumn == column then ascending = not ascending
            else sortColumn, ascending = column, column <= 3 end
            updateView(true)
        end)
        headers[column] = header
        x = x + width
    end
    for rank = 1, math.ceil(309 / rowHeight) + 1 do
        local row = CreateFrame("Frame", nil, content)
        row:SetSize(contentWidth, rowHeight)
        row:Hide()
        local shade = row:CreateTexture(nil, "BACKGROUND")
        shade:SetAllPoints()
        row.shade = shade
        row.cells = {}
        x = 0
        for column, width in ipairs(widths) do
            local parent, left = row, x
            if column == 1 then
                local mob = CreateFrame("Frame", nil, row)
                mob:SetPoint("TOPLEFT", x, 0)
                mob:SetSize(width, rowHeight)
                mob:EnableMouse(true)
                mob:SetScript("OnEnter", function(self) showMobTooltip(self, row.entry) end)
                mob:SetScript("OnLeave", function() GameTooltip:Hide() end)
                parent, left = mob, 0
            elseif column == 3 then
                local drop = CreateFrame("Button", nil, row)
                drop:SetPoint("TOPLEFT", x, 0)
                drop:SetSize(width, rowHeight)
                drop:SetHighlightTexture("Interface/QuestFrame/UI-QuestTitleHighlight", "ADD")
                drop:SetScript("OnClick", function()
                    if row.entry then addon.OpenHistory(row.entry.drop.id) end
                end)
                drop:SetScript("OnEnter", function(self)
                    if not row.entry then return end
                    GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
                    GameTooltip:SetItemByID(row.entry.drop.id)
                    GameTooltip:Show()
                end)
                drop:SetScript("OnLeave", function() GameTooltip:Hide() end)
                parent, left = drop, 0
            end
            local cell = text(parent, "", "GameFontHighlightSmall", left, -7, width - 6)
            cell:SetWordWrap(false)
            if column >= 4 then cell:SetJustifyH("RIGHT") end
            row.cells[column] = cell
            x = x + width
        end
        rows[rank] = row
    end

    local allResults, results, displayedOffset, generation, pending = nil, nil, nil, 0, false
    local itemRequests, itemSortPending = {}, false
    local function itemName(id, request)
        local name = C_Item.GetItemNameByID(id)
        if not name and request and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
        return name or L.LOOT_ITEM:format(id)
    end
    local function renderRows()
        local offset = math.floor(scroll:GetVerticalScroll() / rowHeight)
        if offset == displayedOffset then return end
        displayedOffset = offset
        for index, row in ipairs(rows) do
            local rank = offset + index
            local entry, cells = results and results[rank], row.cells
            row:SetShown(entry ~= nil)
            row.entry = entry
            if entry then
                row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -(rank - 1) * rowHeight)
                row.shade:SetColorTexture(0.35, 0.48, 0.55, rank % 2 == 0 and 0.12 or 0)
                cells[1]:SetText(entry.name)
                cells[2]:SetText(entry.zone)
                cells[3]:SetText(itemName(entry.drop.id, true))
                cells[4]:SetFormattedText("%.1f%%", entry.drop.chance)
                cells[5]:SetText(addon.Money(entry.drop.price))
                local value = addon.Money(entry.value)
                cells[6]:SetText(value ~= "" and value or "<1|TInterface\\MoneyFrame\\UI-CopperIcon:12|t")
            end
        end
    end
    scroll:HookScript("OnVerticalScroll", renderRows)
    updateView = function(resetScroll)
        local filter = addon.lootPreferences.lootRankingOpenWorld
        openWorld:SetChecked(filter)
        for column, header in ipairs(headers) do
            local sorted = sortColumn == column
            header.caption:SetWidth(widths[column] - (sorted and 18 or 6))
            if sorted then
                header.arrow:ClearAllPoints()
                header.arrow:SetPoint("LEFT", header.caption, "LEFT", column >= 4 and widths[column] - 15
                    or math.min(header.caption:GetStringWidth() + 4, widths[column] - 13), 0)
                local top = ascending and 1 or 0
                header.arrow:SetTexCoord(0, 0.5625, top, 1 - top)
            end
            header.arrow:SetShown(sorted)
        end
        results = allResults and {}
        local itemKeys = {}
        for _, entry in ipairs(allResults or {}) do
            if not filter or entry.openWorld then
                local drop = entry.drop
                if sortColumn == 1 then entry.sortKey = entry.name:lower()
                elseif sortColumn == 2 then entry.sortKey = entry.zone ~= "—" and entry.zone:lower() or nil
                elseif sortColumn == 3 then
                    if itemKeys[drop.id] == nil then
                        local name = C_Item.GetItemNameByID(drop.id)
                        itemKeys[drop.id] = name and name:lower() or false
                        if not name and not itemRequests[drop.id] and C_Item.RequestLoadItemDataByID then
                            itemRequests[drop.id] = true
                            C_Item.RequestLoadItemDataByID(drop.id)
                        end
                    end
                    entry.sortKey = itemKeys[drop.id] or nil
                elseif sortColumn == 4 then entry.sortKey = drop.chance
                elseif sortColumn == 5 then entry.sortKey = drop.price
                else entry.sortKey = entry.value end
                results[#results + 1] = entry
            end
        end
        if results then
            table.sort(results, function(a, b)
                local av, bv = a.sortKey, b.sortKey
                if av == bv then return a.npc < b.npc end
                if av == nil then return false end
                if bv == nil then return true end
                if ascending then return av < bv end
                return av > bv
            end)
        end
        displayedOffset = nil
        status:SetText(not results and L.LOOT_DATA_UNAVAILABLE or #results == 0 and L.LOOT_NO_MATCHES or "")
        content:SetHeight(math.max(1, (results and #results or 0) * rowHeight))
        scroll:UpdateScrollChildRect()
        scroll:SetVerticalScroll(resetScroll and 0 or math.min(scroll:GetVerticalScroll(), scroll:GetVerticalScrollRange()))
        renderRows()
    end
    openWorld:SetScript("OnClick", function(self)
        addon.lootPreferences.lootRankingOpenWorld = not not self:GetChecked()
        updateView(true)
    end)
    local function render(list)
        allResults = list
        local maps = {}
        local zoneType = Enum and Enum.UIMapType and Enum.UIMapType.Zone
        local npc = list and questieNpcData()
        local function mapInfo(id)
            if not id then return end
            if maps[id] == nil then maps[id] = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(id) or false end
            return maps[id]
        end
        for _, entry in ipairs(list or {}) do
            local instance = instanceDropNPCs[entry.npc]
            local bestMap, bestCount, outdoorMap, outdoorCount
            for id, observations in pairs(entry.maps or {}) do
                if not bestCount or observations > bestCount or (observations == bestCount and id < bestMap) then
                    bestMap, bestCount = id, observations
                end
                local info = mapInfo(id)
                if not instance and zoneType and info and info.mapType == zoneType
                    and (not outdoorCount or observations > outdoorCount or (observations == outdoorCount and id < outdoorMap)) then
                    outdoorMap, outdoorCount = id, observations
                end
            end
            entry.openWorld = outdoorMap ~= nil
            if not instance and not entry.openWorld and npc and npc.zoneID then instance = npc.zoneID(entry.npc) end
            local info = mapInfo(outdoorMap or bestMap)
            entry.zone = L.LOOT_INSTANCE_ZONES[instance] or (info and info.name) or "—"
            entry.name = entry.name or (npc and npc.name and npc.name(entry.npc)) or L.LOOT_NPC:format(entry.npc)
        end
        updateView()
    end
    function addon.RefreshTargetDropRanking()
        if not frame:IsVisible() then return end
        generation = generation + 1
        if pending then return end
        pending = true
        if not results then status:SetText(L.LOOT_RANKING_LOADING) end
        C_Timer.After(0.15, function()
            pending = false
            if not frame:IsVisible() then return end
            local current = generation
            addon.FindTargetDropRanking(function()
                return current == generation and frame:IsVisible()
            end, render)
        end)
    end
    frame:SetScript("OnShow", function()
        updateView()
        addon.RefreshTargetDropRanking()
    end)
    frame:SetScript("OnHide", function() generation = generation + 1 end)
    frame:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    frame:RegisterEvent("ADDON_LOADED")
    frame:SetScript("OnEvent", function(_, event, id, success)
        if not frame:IsVisible() then return end
        if event == "ADDON_LOADED" then
            if id == "Auctionator" or id == "DropTables_Data" or id == "QuestieDB" then addon.RefreshTargetDropRanking() end
        else
            local requested = itemRequests[id]
            itemRequests[id] = nil
            if not success then return end
            if requested and sortColumn == 3 and not itemSortPending then
                itemSortPending = true
                C_Timer.After(0.15, function()
                    itemSortPending = false
                    if frame:IsVisible() and sortColumn == 3 then updateView() end
                end)
            end
            for _, row in ipairs(rows) do
                if row.entry and row.entry.drop.id == id then row.cells[3]:SetText(itemName(id)) end
            end
        end
    end)
    return frame
end

function addon.OpenTargetDropRanking()
    if not addon.lootPreferences then return end
    targetDropWindow = targetDropWindow or makeTargetDropRanking()
    if targetDropWindow:IsShown() then
        targetDropWindow:Raise()
        addon.RefreshTargetDropRanking()
    else
        targetDropWindow:Show()
    end
end

local function makePage(definition, pages)
    local prefs = definition.preferences or addon.preferences
    local canvas = CreateFrame("Frame")
    local scroll = CreateFrame("ScrollFrame", nil, canvas, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 0, definition.info and -49 or 0)
    scroll:SetPoint("BOTTOMRIGHT", -26, definition.info and 0 or 46)
    local panel = CreateFrame("Frame", nil, scroll)
    panel:SetWidth(465)
    scroll:SetScrollChild(panel)
    if definition.info then
        local logo = canvas:CreateTexture(nil, "ARTWORK")
        logo:SetTexture("Interface\\AddOns\\Marketcraft\\HelpLogo")
        logo:SetSize(34, 34)
        logo:SetPoint("TOPLEFT", 19, -11)
    end
    local titleX = definition.info and 61 or 19
    text(definition.info and canvas or panel, definition.title, "GameFontNormalLarge", titleX, -20, 429 - titleX)
    local y = definition.info and -9 or -58
    if definition.info then
        local intro = text(panel, definition.intro, "GameFontHighlight", 19, y, 420)
        y = y - intro:GetStringHeight() - 13
        settingsDivider(panel, y)
        y = y - 16
        for _, group in ipairs(definition.info) do
            text(panel, group[1], "GameFontNormal", 19, y, 420)
            y = y - 18
            for i = 2, #group do
                local x = group.bullets and 35 or 19
                if group.bullets then text(panel, "•", "GameFontHighlightSmall", 21, y, 12) end
                local body = text(panel, group[i], "GameFontHighlight", x, y, 439 - x)
                y = y - body:GetStringHeight() - (group.bullets and 4 or 7)
            end
            y = y - 10
        end
        if definition.disclaimer then
            y = y - 12
            settingsDivider(panel, y)
            text(panel, tr("Disclaimer", "Haftungshinweis"), "GameFontNormal", 19, y - 11, 420)
            local body = text(panel, definition.disclaimer, "GameFontHighlightSmall", 19, y - 30, 420)
            body:SetTextColor(0.73, 0.73, 0.73)
            y = y - 30 - body:GetStringHeight()
        end
    else
        if definition.note then
            local note = text(panel, definition.note, "GameFontHighlightSmall", 19, y, 420)
            y = y - note:GetStringHeight() - 13
            settingsDivider(panel, y)
            y = y - 16
        end
        local controls = {}
        local function refresh()
            for _, sync in ipairs(controls) do sync() end
        end
        for _, spec in ipairs(definition) do
            if spec.heading then
                if #controls > 0 then y = y - 9 end
                text(panel, spec.heading, "GameFontNormal", 19, y, 420)
                y = y - 20
            elseif spec.action then
                local actionButton = command(panel, spec.label, 144, 302, y)
                actionButton:SetScript("OnClick", spec.action)
                y = y - 29
            else
                controls[#controls + 1] = makeControl(panel, spec, y, prefs)
                y = y - 29
            end
        end
        local restore = command(canvas, tr("Restore", "Zurücksetzen"), 105, 0, 0)
        restore:ClearAllPoints()
        restore:SetPoint("BOTTOMLEFT", canvas, "BOTTOMLEFT", 19, 12)
        restore:SetScript("OnClick", function()
            for _, spec in ipairs(definition) do
                if spec.key then prefs[spec.key] = nil end
            end
            refresh()
            addon.Refresh()
            if prefs == addon.lootPreferences and addon.RefreshTargetDropRanking then addon.RefreshTargetDropRanking() end
        end)
        refresh()
        canvas:SetScript("OnShow", refresh)
    end
    panel:SetHeight(-y + 22)
    if definition.info then attachSettingsSearch(canvas, scroll, pages) end
    return canvas
end

local function searchText(value)
    return value:lower():gsub("Ä", "ä"):gsub("Ö", "ö"):gsub("Ü", "ü"):gsub("ẞ", "ß")
end

attachSettingsSearch = function(canvas, helpScroll, pages)
    local search = CreateFrame("EditBox", nil, canvas, "SearchBoxTemplate")
    search:SetPoint("TOPLEFT", 225, -16)
    search:SetSize(214, 24)
    search:SetAutoFocus(false)
    search:SetMaxLetters(80)

    local scroll = CreateFrame("ScrollFrame", nil, canvas, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 0, -49)
    scroll:SetPoint("BOTTOMRIGHT", -26, 0)
    local panel = CreateFrame("Frame", nil, scroll)
    panel:SetWidth(465)
    scroll:SetScrollChild(panel)

    local status = text(panel, "", "GameFontHighlight", 19, -4, 420)
    status:SetText(tr("No matching settings.", "Keine passenden Einstellungen."))
    local results = {}
    for _, page in ipairs(pages) do
        local prefs = page.preferences or addon.preferences
        local heading = ""
        for _, spec in ipairs(page) do
            if spec.heading then
                heading = spec.heading
            elseif spec.key or spec.action then
                local row = CreateFrame("Frame", nil, panel)
                row:SetSize(465, 49)
                text(row, page.title .. " / " .. heading, "GameFontNormalSmall", 19, -2, 420)
                local sync
                if spec.action then
                    command(row, spec.label, 144, 19, -18):SetScript("OnClick", spec.action)
                else
                    sync = makeControl(row, spec, -18, prefs)
                end
                local keywords = {page.title, heading, spec.label}
                if spec.kind == "dropdown" then
                    for _, item in ipairs(spec.a) do keywords[#keywords + 1] = item[2] end
                end
                results[#results + 1] = {row = row, sync = sync, keywords = searchText(table.concat(keywords, " "))}
            end
        end
    end

    local function refresh()
        local query = strtrim(searchText(search:GetText()))
        local y = 0
        for _, result in ipairs(results) do
            local matches = query ~= ""
            for word in query:gmatch("%S+") do
                if not result.keywords:find(word, 1, true) then
                    matches = false
                    break
                end
            end
            if matches then
                result.row:ClearAllPoints()
                result.row:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -y)
                if result.sync then result.sync() end
                y = y + 49
            end
            result.row:SetShown(matches)
        end
        helpScroll:SetShown(query == "")
        scroll:SetShown(query ~= "")
        status:SetShown(query ~= "" and y == 0)
        panel:SetHeight(math.max(y + 8, 30))
        scroll:SetVerticalScroll(0)
    end

    search:HookScript("OnTextChanged", refresh)
    canvas:SetScript("OnShow", refresh)
    refresh()
end

function addon.RegisterSettings()
    if not Settings or not Settings.RegisterCanvasLayoutCategory
        or not Settings.RegisterCanvasLayoutSubcategory then return end
    de = addon.isGerman
    local pages = settingsPages()
    local overview = makePage(pages[1], pages)
    local parent = Settings.RegisterCanvasLayoutCategory(overview, "Marketcraft")
    Settings.RegisterAddOnCategory(parent)
    addon.settingsCategory = parent
    for index = 2, #pages do
        local def = pages[index]
        local child = Settings.RegisterCanvasLayoutSubcategory(parent, makePage(def), def.title)
        Settings.RegisterAddOnCategory(child)
    end
end
