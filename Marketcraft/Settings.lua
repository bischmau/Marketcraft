local _, addon = ...
local L = addon.L
local prefs, de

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
                tr("/mc — open the MC tab", "/mc — MC-Reiter öffnen"),
                tr("/mc <item ID or link> — open price history", "/mc <Item-ID oder Link> — Preisverlauf öffnen"),
                tr("/mc profession — switch profession", "/mc beruf — Beruf wechseln")},
            {tr("Mouse shortcuts", "Mauskürzel"), bullets = true,
                tr("Alt+LMB on an item — open price history", "Alt+LMB auf einen Gegenstand — Preisverlauf öffnen"),
                tr("Alt+RMB on a recipe — add materials to Auctionator", "Alt+RMB auf ein Rezept — Zutaten zur Einkaufsliste"),
                tr("Alt+RMB on a writ or trade crate — search for materials", "Alt+RMB auf Vertrag oder Handelskiste — Materialien suchen")},
            {tr("Median and recommendation", "Median und Empfehlung"),
                tr("Marketcraft keeps 30 calendar days. Standard uses up to 14 daily lows from the last 20 calendar days. Short uses only the seven calendar days before the quote day. Both need at least three daily lows and exclude the quote day.",
                    "Marketcraft speichert 30 Kalendertage. Standard nutzt bis zu 14 Tagestiefs aus den letzten 20 Kalendertagen. Kurz nutzt nur die sieben Kalendertage vor dem Preistag. Beide brauchen mindestens drei Tagestiefs und lassen den Preistag aus."),
                tr("Difference = (price ÷ median − 1) × 100. Favorites and history have separate thresholds.",
                    "Abweichung = (Preis ÷ Median − 1) × 100. Favoriten und Verlauf haben eigene Schwellen.")},
            {tr("Selling assessment", "Verkaufseinschätzung"),
                tr("Uses the lowest buyout from an item search in the past 15 minutes. Net per item deducts the configured AH cut.",
                    "Verwendet den günstigsten Sofortkauf aus einer Einzelsuche der letzten 15 Minuten. Der Nettoerlös pro Stück berücksichtigt die eingestellte AH-Provision."),
                tr("Competition is high if at least 5 units and at least 10% of all buyout units share the lowest price. This measures competition, not sales.",
                    "Die Konkurrenz gilt als hoch, wenn mindestens 5 Stück und mindestens 10 % aller Sofortkauf-Stück zum günstigsten Preis angeboten werden. Die Einschätzung misst Konkurrenz, keine Verkäufe.")},
            {tr("Chart and medians", "Diagramm und Mediane"),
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
                tr("Margin = profit ÷ gross sale price × 100. The minimum margin applies to recipes alongside the minimum profit.",
                    "Marge = Gewinn ÷ Bruttoverkaufserlös × 100. Für Rezepte gelten Mindestmarge und Mindestgewinn gemeinsam."),
                tr("Profit = sale price × output − materials − enabled cut and deposit reserve.", "Gewinn = Verkaufspreis × Ausbeute − Materialkosten − aktivierte Provision und Kautionsreserve."),
                tr("The profession window uses the selected reagents. Custom fee and deposit settings can change MC’s profit.",
                    "Im Berufsfenster zählen die ausgewählten Zutaten. Eigene Provisions- und Kautionseinstellungen können den MC-Gewinn verändern."),
                tr("A blank minimum profit uses 1 silver below level 40 and 5 silver from level 40. A 0% margin turns that filter off.",
                    "Ein leerer Mindestgewinn nutzt 1 Silber unter Stufe 40 und 5 Silber ab Stufe 40. 0 % Marge deaktiviert den Margenfilter.")},
        },
    },
    {title = tr("General", "Allgemein"),
        note = tr("Changing the AddOn language requires a UI reload.", "Nach einem Wechsel der AddOn-Sprache ist ein UI-Neuladen nötig."),
        section("Interface", "Oberfläche"),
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
        option("itemHistoryHint", "Show price history shortcut", "Mauskürzel für den Preisverlauf anzeigen", "flag"),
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
        note = tr("−1 uses Auctionator’s cut for recipes when available. Reserving a deposit covers one failed listing.",
            "−1 übernimmt für Rezepte die Auctionator-Provision, sofern verfügbar. Die Kautionsreserve deckt eine erfolglose Auktion ab."),
        section("Profit thresholds", "Gewinngrenzen"),
        option("manualProfit", "Minimum profit", "Mindestgewinn", "optionalSilver", 0, 100000),
        option("minimumMargin", "Minimum margin (%) · 0 = off", "Mindestmarge (%) · 0 = aus", "number", 0, 100),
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
        note = tr("Between the two thresholds, the recommendation is Fair.", "Zwischen beiden Schwellen gilt Normalpreis."),
        section("Recommendation", "Empfehlung"),
        option("favoriteBuy", "Buy at or below (%)", "Kaufen bis einschließlich (%)", "number", -100, 0),
        option("favoriteWait", "Wait above (%)", "Warten über (%)", "number", 0, 1000),
    },
    {title = tr("Price history", "Preisverlauf"),
        section("Buy recommendation", "Kaufempfehlung"),
        option("showHistoryBuyRecommendation", "Show buy recommendation", "Kaufempfehlung anzeigen", "flag"),
        option("comparisonPeriod", "Median period (incl. Favorites)", "Median-Zeitraum (inkl. Favoriten)", "dropdown", {
            choice("standard", "Standard (14 days)", "Standard (14 Tage)"),
            choice("short", "Short (7 days)", "Kurz (7 Tage)"),
        }),
        option("historyBuy", "Buy at or below (%)", "Kaufen bis einschließlich (%)", "number", -100, 0),
        option("historyWait", "Wait above (%)", "Warten über (%)", "number", 0, 1000),
        section("Sale recommendation", "Verkaufsempfehlung"),
        option("showHistorySaleRecommendation", "Show sale recommendation (Beta)", "Verkaufsempfehlung anzeigen (Beta)", "flag"),
        section("Price alerts", "Preisalarme"),
        option("priceAlertScreen", "Show on screen", "Bildschirmmeldung anzeigen", "flag"),
        option("priceAlertScreenText", "Screen message", "Text der Bildschirmmeldung", "text", 80, alertPlaceholders),
        option("priceAlertChat", "Show in chat", "Chatmeldung anzeigen", "flag"),
        option("priceAlertChatText", "Chat message", "Text der Chatmeldung", "text", 160, alertPlaceholders),
        option("priceAlertSound", "Alert sound", "Alarmton", "dropdown", {
            choice("raid", "Raid warning", "Schlachtzugswarnung"),
            choice("ready", "Ready check", "Bereitschaftscheck"),
            choice("none", "Off", "Aus"),
        }),
        {action = addon.TestPriceAlert, label = L.PRICE_ALERT_TEST},
        section("Auctionator archive", "Auctionator-Archiv"),
        option("showArchive", "Show archive in chart", "Archiv im Diagramm anzeigen", "flag"),
        option("useArchiveForRecommendations", "Use archive for recommendations", "Archiv für Empfehlungen nutzen", "flag"),
        section("Item use icons", "Verwendungssymbole"),
        option("showRecipeUses", L.ITEM_USE_RECIPES, L.ITEM_USE_RECIPES, "flag"),
        option("showSpellUses", L.ITEM_USE_SPELLS, L.ITEM_USE_SPELLS, "flag"),
        option("showWritUses", L.ITEM_USE_WRITS, L.ITEM_USE_WRITS, "flag"),
        option("showCrateUses", L.ITEM_USE_CRATES, L.ITEM_USE_CRATES, "flag"),
        option("showDarkmoonUses", L.ITEM_USE_DARKMOON, L.ITEM_USE_DARKMOON, "flag"),
    },
    {title = tr("Chart Style", "Diagrammstil"),
        note = tr("Click a swatch to change its color. A wick threshold of 250 means 2.5× the next plotted high or highest body.",
            "Klicke auf ein Farbfeld, um die Farbe zu ändern. 250 % kürzt einen Docht ab dem 2,5-Fachen des nächsthöchsten Werts oder höchsten Kerzenkörpers."),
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
        option("quantityLineWidth", "Quantity line width (px)", "Stärke der Mengenlinie (px)", "number", 0.5, 6),
        section("Quantity points", "Mengenpunkte"),
        option("quantityPoint", "Quantity point color", "Farbe der Mengenpunkte", "color"),
        option("archiveQuantity", "Archive quantity point color", "Farbe der Archiv-Mengenpunkte", "color"),
        option("quantityPointSize", "Quantity point size (px)", "Größe der Mengenpunkte (px)", "number", 1, 12),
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

local function makeControl(panel, spec, y)
    local key, kind = spec.key, spec.kind
    text(panel, spec.label, "GameFontHighlight", 19, y - 5, 270)
    local control, sync
    local function save(value)
        prefs[key] = value
        sync()
        addon.Refresh()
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
            control:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
                GameTooltip:AddLine(tr("Automatic minimum profit", "Automatischer Mindestgewinn"))
                addon.TooltipValue(GameTooltip, tr("Below level 40", "Unter Stufe 40"), addon.DefaultProfitThreshold(39) .. " " .. silver)
                addon.TooltipValue(GameTooltip, tr("Level 40 and above", "Ab Stufe 40"), addon.DefaultProfitThreshold(40) .. " " .. silver)
                GameTooltip:Show()
            end)
            control:SetScript("OnLeave", function(self)
                if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
            end)
        end
        sync = function()
            local value = prefs[key] == nil and "" or tostring(prefs[key])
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
        control:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:AddLine(spec.label)
            if spec.b then GameTooltip:AddLine(spec.b, 1, 1, 1, true) end
            addon.TooltipHints(GameTooltip, tr("Leave empty for the default text.", "Leer lassen für den Standardtext."))
            GameTooltip:Show()
        end)
        control:SetScript("OnLeave", function(self)
            if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
        end)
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
                cancelFunc = function() save(old) end,
            })
        end)
    end
    return sync
end

local function makePage(definition)
    local canvas = CreateFrame("Frame")
    local scroll = CreateFrame("ScrollFrame", nil, canvas, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT")
    scroll:SetPoint("BOTTOMRIGHT", -26, definition.info and 0 or 46)
    local panel = CreateFrame("Frame", nil, scroll)
    panel:SetWidth(465)
    scroll:SetScrollChild(panel)
    text(panel, definition.title, "GameFontNormalLarge", 19, -20, 410)
    local y = -58
    if definition.info then
        local intro = text(panel, definition.intro, "GameFontHighlight", 19, y, 420)
        y = y - intro:GetStringHeight() - 15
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
                controls[#controls + 1] = makeControl(panel, spec, y)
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
        end)
        refresh()
        canvas:SetScript("OnShow", refresh)
    end
    panel:SetHeight(-y + 22)
    return canvas
end

local function searchText(value)
    return value:lower():gsub("Ä", "ä"):gsub("Ö", "ö"):gsub("Ü", "ü"):gsub("ẞ", "ß")
end

local function makeSearchPage(pages, title)
    local canvas = CreateFrame("Frame")
    text(canvas, title, "GameFontNormalLarge", 19, -20, 410)
    local note = text(canvas, tr("Enter a setting or category.", "Einstellung oder Kategorie eingeben."),
        "GameFontHighlightSmall", 19, -58, 420)
    local dividerY = -58 - note:GetStringHeight() - 13
    settingsDivider(canvas, dividerY)
    local searchY = dividerY - 16

    local search = CreateFrame("EditBox", nil, canvas, "SearchBoxTemplate")
    search:SetPoint("TOPLEFT", 19, searchY)
    search:SetSize(275, 24)
    search:SetAutoFocus(false)
    search:SetMaxLetters(80)

    local scroll = CreateFrame("ScrollFrame", nil, canvas, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 0, searchY - 35)
    scroll:SetPoint("BOTTOMRIGHT", -26, 0)
    local panel = CreateFrame("Frame", nil, scroll)
    panel:SetWidth(465)
    scroll:SetScrollChild(panel)

    local status = text(panel, "", "GameFontHighlight", 19, -4, 420)
    status:SetText(tr("No matching settings.", "Keine passenden Einstellungen."))
    local results = {}
    for _, page in ipairs(pages) do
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
                    sync = makeControl(row, spec, -18)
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
        status:SetShown(query ~= "" and y == 0)
        panel:SetHeight(math.max(y + 8, 30))
        scroll:SetVerticalScroll(0)
    end

    search:HookScript("OnTextChanged", refresh)
    canvas:SetScript("OnShow", refresh)
    refresh()
    return canvas
end

function addon.RegisterSettings()
    if not Settings or not Settings.RegisterCanvasLayoutCategory
        or not Settings.RegisterCanvasLayoutSubcategory then return end
    prefs = addon.preferences
    de = L.NORMAL_PRICE == "Normalpreis"
    local pages = settingsPages()
    local parent = Settings.RegisterCanvasLayoutCategory(makePage(pages[1]), "Marketcraft")
    Settings.RegisterAddOnCategory(parent)
    for index = 2, #pages do
        local def = pages[index]
        local child = Settings.RegisterCanvasLayoutSubcategory(parent, makePage(def), def.title)
        Settings.RegisterAddOnCategory(child)
    end
    local searchTitle = tr("Search", "Suche")
    local search = Settings.RegisterCanvasLayoutSubcategory(parent, makeSearchPage(pages, searchTitle), searchTitle)
    Settings.RegisterAddOnCategory(search)
end
