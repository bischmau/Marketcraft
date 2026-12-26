Marketcraft 2.2.253 · Erweiterung für Auctionator
World of Warcraft: Forever 1.60.1

TARGET DROPS
- Benötigt Forever Drop Tables Data. Beim Wechsel auf einen lebenden,
  angreifbaren Gegner erscheint bei passenden Drops eine Chatmeldung.
  Sie zeigt bis zu drei passende Gegenstände nach AH-Stückpreis absteigend.
- Pro Gegnertyp müssen in Forever Drop Tables Data mindestens zehn
  gelootete Leichen erfasst sein. Der Gegenstand muss dabei auf mindestens
  zwei Leichen dieses Gegnertyps gefunden worden sein.
- Standardwerte pro Charakter: 10 % Mindestchance, 1 Gold Mindestpreis
  und 15 Minuten Wartezeit pro Gegnertyp. 0 deaktiviert die jeweilige
  Schwelle oder Wartezeit. Komma und Punkt sind als Dezimalzeichen möglich.
- Chat, Ton und das Ausblenden in Dungeons und Raids sind standardmäßig
  aktiv. Die lokale Raidwarnung ist optional und hat eine eigene Dauer.
- Die Ignorierliste unter Target Drops blendet Gegner aus Zielmeldungen
  und der Beute-Rangliste aus. Vollständige Gegnernamen aus der Rangliste
  oder NPC-IDs mit Komma trennen. NPC-IDs stehen im Gegner-Tooltip.
  Die Liste ist pro Charakter gespeichert und standardmäßig leer.
- Marketcraft bevorzugt AH-Preise der letzten sieben Tage. Fehlen sie, nutzt
  es den letzten verfügbaren AH-Preis und markiert ihn im Chat mit
  „(alter Preis)“.
- Das maximale Preisalter lässt sich pro Charakter einstellen. 0 bedeutet
  unbegrenzt (Standard). Bei 7 werden nur Preise jünger als sieben Tage genutzt.
  Der Testbutton zeigt Beispieldaten ohne Ziel, Preisdaten oder Datenaddon.
- /mc drops öffnet die Rangliste mit allen Gegnern, die den Preis- und
  Beutefiltern entsprechen. Sie zeigt die häufigste erfasste Zone, den
  teuersten passenden Drop, seine Dropchance, den AH-Stückpreis und Gold
  pro Kill. Klick auf eine Spaltenüberschrift sortiert die Liste.
  Standardmäßig steht der höchste Wert pro Kill oben und „Nur Freiland“
  ist aktiv. Ein Klick auf den Top-Drop öffnet den Preisverlauf. Der
  Gegner-Tooltip zeigt Stufe, Zone, NPC-ID, die Loot-Stichprobe und, mit
  verfügbaren QuestieDB-Rangdaten, den Rang.
  Neue Preise für das eigene Fraktions-AH und geänderte Filter aktualisieren
  die Tabelle. Der Instanzfilter gilt für Meldungen beim Zielwechsel.
- Beim ersten Laden werden vorhandene Beute-Einstellungen pro Charakter
  aus GatherWatch übernommen, sofern GatherWatch beim Login geladen ist.

INSTALLATION
- Preisaktualisierung und Scan benötigen Auctionator für WoW: Forever. Fehlt
  Auctionator, lässt sich die MC-Ansicht über die Schaltfläche am AH öffnen. Die
  Integration ist gegen die Scan-Schnittstelle von Auctionator 357 geprüft.
- Ersetze den alten Marketcraft-Ordner durch den Ordner aus diesem ZIP.
  Der Pfad lautet _forever_/Interface/AddOns/Marketcraft/Marketcraft.toc.
- Starte WoW neu. Führe einen Vollscan über Auctionator aus. Marketcraft
  hört auf abgeschlossene direkte und schrittweise Auctionator-Vollscans. Es sendet keine AH-Anfragen.

Das Münzsymbol unten rechts in der Preishistorie öffnet den Vergleich für
Allianz, Horde und das neutrale AH desselben Realms. Er zeigt je AH den
niedrigsten Stückpreis, die Stückzahl und den Vollscan-Zeitpunkt. Die
Abweichung bezieht sich auf das aktuelle Fraktions-AH (außerhalb eines
Fraktions-AHs auf das AH des Charakters), sofern dort ein Preis vorliegt.
Sonst dient das erste AH mit Preis als Bezug. Neutrale Vollscans speichert
Marketcraft ausschließlich für diesen Vergleich. Unter Optionen → Preisverlauf
→ Diagrammanzeige blendet „Auktionshausvergleich anzeigen“ das Münzsymbol und
die Vergleichstabelle ein oder aus. Die Option ist standardmäßig aktiv.
Am neutralen AH startet der Scan-Knopf einen Auctionator-Vollscan. Alt-Linksklick
auf einen Gegenstand öffnet dort die Preishistorie auch ohne vorhandene Scandaten.
- Öffne einmal das Herstellungsfenster deines Hauptberufs. Wenn du mehrere
  Herstellungsberufe erfasst hast, wechsle im AH-Reiter „MC“ über den Berufsnamen
  den Beruf. Die Auswahl wird pro Charakter gespeichert.

TOOLTIPS
Unter /mc → Tooltips → Gegenstände lassen sich die Marketcraft-Zusätze
für Handelskisten und Handelsverträge getrennt abschalten. Beide sind
standardmäßig aktiv. Alt+RMB für die Materialsuche bleibt verfügbar.

PREISVERLAUF
Scanpreise, Preisverläufe und frische Suchpreise stehen allen Charakteren
desselben Accounts auf demselben Realm und in derselben Fraktion zur Verfügung.
Alt+LMB auf einen Gegenstand in den Taschen, in Blizzards AH-Trefferliste
oder im Reiter „MC“ öffnet den Graphen. Shift+LMB auf das Item-Icon
im Preisverlauf startet bei geöffnetem AH die Suche nach diesem Gegenstand.
Das Verlaufsfenster bleibt dabei geöffnet. Auch /mc <Item-ID oder Link> geht.
Wenn bei gedrückter Alt-Taste in den Taschen der Tooltip verschwindet und
Alt+LMB keinen Preisverlauf öffnet, kann die Verschiebefläche von BankTabs
den Klick abfangen. Öffne /banktabs und setze die Option
„Hold this key to drag a window from anywhere“ auf „Off“ oder wähle eine
andere Taste. Die Taschen lassen sich weiterhin an der Titelleiste
verschieben. Erkennt Marketcraft den Konflikt, erscheint einmal pro Sitzung
ein Hinweis.

Das Fernrohrsymbol neben der Preisalarm-Glocke öffnet den Gegenstandsvergleich.
Wähle den zweiten Gegenstand per Alt-Linksklick oder gib seine Item-ID bzw.
seinen Link ein. Die Tabelle zeigt beide Stückpreise und den Median für den
gewählten Diagrammzeitraum. Darunter steht je Spalte die Differenz aus dem
oberen minus dem unteren Wert. Ein normaler Verlaufsaufruf oder /mc <Item-ID>
schließt den Vergleich und öffnet den gewählten Gegenstand.
Unter 1 Gold wird auf ganze Kupfer gerundet, ab 1 Gold auf ganze Silber.
Die 7-Tage-Kerzen zeigen den ersten und letzten gewichteten Scanwert eines Tags
sowie das Tief und Hoch der beobachteten Sofortkaufpreise. Die 14-Tage-Linie
zeigt den einfachen gleitenden Durchschnitt (SMA) der jüngsten Tagestiefs. Standard sind sieben Werte. Zeitraum und Linienfarbe lassen sich unter Diagrammstil ändern. Die Punkte markieren die einzelnen Tagestiefs. Bei Gruppenminima ist das
tatsächliche Angebotshoch und der Angebotsdurchschnitt unbekannt. Orange
Kerzen zeigen die Spanne der gemessenen Scan-Mindestpreise. Ältere Werte
ohne solche Messpunkte erscheinen als Punkte. Das Fenster zeigt den
Durchschnitt der zuletzt gemessenen Tagesminima in beiden Ansichten mit Anzahl der erfassten Tage sowie die Stückzahl im jüngsten Vollscan.
Das Raster zeigt Preisstufen und die Zeitachse. In der 7-Tage-Ansicht
stehen darunter die abgekürzten Wochentage. Unter dem Preisdiagramm zeigt eine
Linie die Stückzahl je Tag auf einer eigenen Skala. Tage ohne Messwert bleiben als Lücken sichtbar.
Die Titelzeile kennzeichnet die Preisquelle. Eine frische AH-Einzelsuche
hat Vorrang. Sonst nutzt MC Auctionator als führende Preisquelle, sofern
dessen Preis nach Vergleich der Scan-Tage mindestens ebenso aktuell ist.
Für Auctionator-Preise steht nur der Tag der letzten Erfassung zur Verfügung.
MC liest diese Daten direkt aus Auctionator, ohne sie zu kopieren.
Die Händlerlinie erscheint standardmäßig bei bis zu 10 % über dem Händlerwert.
Symbole im Preisverlauf zeigen bekannte Verwendungen als Rezeptmaterial,
bei Klassenzaubern, in Handelsverträgen und Handelskisten sowie bei Abgaben
am Dunkelmond-Jahrmarkt. Der Rezept-Tooltip zeigt bis zu zehn Produkte nach
AH-Stückpreis sortiert. Die übrigen Symbole zeigen die benötigten Mengen.
Kauf- und Verkaufsempfehlung sind im Preisverlauf standardmäßig deaktiviert.
Für eine Kaufempfehlung im Verlauf vergleicht MC den jüngsten Scanpreis
mit dem Median aus bis zu 14 verfügbaren Tagestiefs vor dem Preistag. Der Vollscan-Rhythmus bestimmt den Zielwert für den Hinweis auf fehlende Preisdaten. Dazu zählen
auch importierte Auctionator-Tage.
Der Scan darf höchstens 24 Stunden alt sein. Mindestens drei frühere
Tageswerte sind nötig. Der Preis-Tooltip zeigt Median und Abweichung
für den jeweils betrachteten Tag.
Die Verkaufsempfehlung nutzt den Tiefstpreis einer vollständigen Einzelsuche
der letzten 15 Minuten und denselben Vergleichsmedian. Über der oberen
Vergleichsschwelle erscheint „Attraktiver Preis“, an oder unter der unteren
Schwelle „Warten“, dazwischen „Fair“. Drei oder vier Preistage ergeben einen
vorläufigen Vergleich.
Der Tooltip zeigt die aktuelle Stückzahl zum Tiefstpreis und den geschätzten
Absatz pro Tag im eigenen Auktionshaus. Die Schätzung rechnet beobachtete
Mengenrückgänge am Tiefstpreis auf einen Tag hoch. Sie nutzt vollständige
Einzelsuchen mit 15 Minuten bis zwei Stunden Abstand und mindestens zwei
Stunden vergleichbarer Beobachtungszeit aus den letzten sieben Kalendertagen.
Bei einem neu unterbotenen Tiefstpreis wird das Intervall übersprungen.
Rücknahmen und abgelaufene Auktionen können die Schätzung erhöhen. Bei
zu wenig Beobachtungszeit steht im Tooltip „Absatz unbekannt“.
Fehlende Tage zwischen vorhandenen Werten werden in der SMA- und Mengenlinie
gerade überbrückt. Geschätzte Abschnitte verwenden standardmäßig die Farbe
#4C5A63 in derselben Linienstärke. Beide Schätzfarben sind
unter Diagrammstil separat einstellbar. Die Mengenlinie bleibt am Wechsel zwischen Archiv- und
Live-Daten getrennt.

Der Tooltip über der Mengenlinie zeigt Wochentag und Datum, Stückzahl mit
verfügbarer Scan-Uhrzeit sowie die prozentuale Änderung zum Vortag.
Beim Überfahren eines Tages im Preisdiagramm siehst du den ersten und letzten Scanwert,
Tagestief, Tageshoch und den stückzahlgewichteten Tagesdurchschnitt. Bei langsamen Scans ist dieser eine Schätzung aus den Gruppenmindestpreisen. Uhrzeiten stehen, sofern gespeichert, in Wiener Ortszeit dabei (MEZ/MESZ). Die Historie beginnt
mit den Auctionator-Vollscans nach Installation dieser Erweiterung.

AH-REITER MC
Über Icon und Name erscheint der WoW-Gegenstandstooltip. Die letzte
Spalte zeigt den MC-Detailtooltip. Ein Klick auf einen Spaltenkopf sortiert die Liste. Ein weiterer Klick
kehrt die Reihenfolge um. Fehlende Werte stehen am Ende.
„Scan“ startet den langsamen, schrittweisen Scan in Auctionator. Daneben
steht der von Auctionator gemeldete Fortschritt. Die Liste zeigt Rezepte ab
dem eingestellten Mindestgewinn sowie Rezepte, deren Gewinn noch unbekannt ist.
Bei aktivierter Option „Herstellkosten“ unter „Verkäufe“ zeigt der
Gewinn-Tooltip auch den bisherigen Gewinn aus erfassten Verkäufen des
hergestellten Gegenstands. Rezepte mit demselben Ergebnis teilen sich
diesen Betrag. Enthaltene Schätzungen sind mit ≈ markiert.
LMB öffnet das Rezept im Berufsfenster. Shift+LMB startet die
AH-Suche nach dem Produkt. Alt+LMB öffnet den Verlauf. Alt+RMB
legt die Materialien für eine Herstellung in einer Auctionator-Einkaufsliste zum Rezept ab.
„Rezepte“ und „Favoriten“ zeigen je 13 Einträge pro Seite. Rohe Leder-Handelswaren können als
Händlergeschäft erscheinen. Dafür wird der Sofortkauf eines tatsächlich
erfassten ganzen Stapels mit dessen Händlerwert verglichen. Dazu ist ein
direkter Auctionator-Scan mit Einzelangeboten nötig. Die Rezepttabelle zeigt
Materialkosten, AH-Stückpreis des Produkts, angebotene Stückzahl, Provision
und Gewinn pro Herstellung. Mit der passenden Auctionator-Version nutzt MC
deren Rezeptkalkulation und Preise. Im Berufsfenster zählen die ausgewählten
Reagenzien. Die automatische Provision folgt Auctionator. Individuelle
Provisionsvorgaben und die Kautionsreserve können den Gewinn verändern.
Stückzahlen stammen aus Scans oder Einzelsuchen und können Gebotsangebote enthalten.
Fehlt ein aktueller Material- oder Produktpreis, verwendet die Rezeptliste
den letzten gespeicherten Preis desselben Auktionshauses als Schätzung.

„Favoriten“ übernimmt Blizzard-AH-Favoriten aus den verfügbaren Markt- und
Suchdaten. Öffne bei fehlenden Favoriten einmal Blizzards Favoritensuche.
Die Favoriten nutzen dieselbe Empfehlung wie der Preisverlauf. Standardmäßig
zählen bis zu 14 verfügbare Tagestiefs aus dem 20-Kalendertage-Fenster. Der
Preistag bleibt außen vor. Der kurze Modus nutzt die sieben Tage vor dem Preistag.
Das AddOn führt keinen Kauf aus.

Die Preise stammen aus dem jüngsten abgeschlossenen Auctionator-Vollscan.
Der Reiter zeigt den Zeitpunkt an. Vor der ersten Übernahme können die
Rezeptpreise aus Auctionators bestehendem Preisspeicher angezeigt werden.
Diesen gespeicherten Preisen fehlen Angebotsmengen und ein eigener Verlauf.
Schrittweise Browse-Scans liefern Angebotsgruppen mit Mindestpreisen.
Materialkosten und Verlaufswerte daraus sind entsprechend Näherungen. Die Reichweite und Vollständigkeit
richten sich nach den vom Client an Auctionator gelieferten Daten.

Prüfstatus: Scan-Übernahme, Preisstaffeln, Gewinnberechnung, Favoriten-Logik,
AH-Reiter und beide Chart-Modi wurden offline mit simulierten Schnittstellen
getestet. Der Test im laufenden Forever-Client steht noch aus.


Die Oberflächensprache folgt dem WoW-Client (Deutsch oder Englisch).

ENGLISH QUICK START
Install and enable Auctionator for WoW: Forever, then copy the Marketcraft
folder into _forever_/Interface/AddOns/. Open the Auction House and select MC.
Open your crafting profession window once to load its recipes. Run a full
Auctionator scan to update prices. Alt+LMB on an item to open its price history.
The AddOn uses German in a German client and English in other clients.


HÄNDLER-TRACKING
Marketcraft erfasst bestätigte Auktionshauskäufe direkt, wenn der Client die
Kaufdaten liefert. Beim Öffnen des Briefkastens gleicht es Kaufbelege ab
und erfasst Verkäufe sowie Käufe, die bisher nur als Postbeleg vorliegen.

Die Taschenuhr in „Verkäufe“ und „Käufe“ öffnet den gemeinsamen
Zeitraumfilter. Ohne aktiven Zeitraum ist der heutige Tag vorausgewählt.
Übernimm ihn oder wähle einen Start- und Endtag und klicke auf „Übernehmen“.
Mit einem ausgewählten Tag lässt sich ein einzelner Tag anzeigen.
„Alle Zeiträume“ setzt den Filter zurück und zeigt auch undatierte Buchungen.
Die Fußzeile zeigt die Summen für den gewählten Zeitraum. Bei älteren
Händlerbuchungen fließen nur Vorgänge mit gespeichertem Datum ein.

Unter MC – Handel stehen die Checkboxen neben der Suche. „Verkäufe“ zeigt
Herstellkosten und Händlerverkäufe, „Käufe“ Händlereinkäufe und Reparaturkosten.
Die Optionen für Händlerbeträge sind standardmäßig aus und steuern nur die
Summen. Zuordenbare Vorgänge werden unabhängig von den Häkchen erfasst.
Bei aktiver Option fließen alle erfassten Händlerverkäufe
in die Einnahmen ein. Ausgaben enthalten AH-Käufe, aktivierte Händlerausgaben
und Herstellkosten. Für Materialmengen, die ein passender erfasster Kauf bis
zum Verkaufsdatum abdeckt, zählt der Kaufpreis. Die Schätzung deckt die
Restmenge ab. Erfasste Weiterverkäufe im AH oder an Händler verringern die
ab ihrem Verkaufszeitpunkt verfügbare Kaufmenge. Jede Kaufmenge wird nur
einmal zugeordnet. Manuelle Kosten
und ältere Käufe mit fehlenden Einzeldaten lassen sich nicht abgleichen.
Der Goldfluss entspricht den Einnahmen abzüglich der Ausgaben. ≈ kennzeichnet
Summen mit berücksichtigten Herstellkostenschätzungen. Der Tooltip zeigt je
Händlerkategorie die letzten zehn Vorgänge und die Gesamtsumme.
Fehlende Herstellkostenschätzungen können nachgeholt werden, sobald Gegenstand
und Materialpreise bekannt sind. Der Tooltip zeigt das Datum der Schätzung.
Der Herstellungsgewinn summiert die AH-Nettoerlöse abzüglich der geschätzten
oder manuell erfassten Herstellkosten. Es zählen nur Verkäufe mit
berücksichtigten Herstellkosten. Auch weiterverkaufte Artikel können einfließen.
Erfasst werden zuordenbare Goldkäufe direkt beim Händler und per Mauszeiger,
Goldverkäufe mit erkennbarem Rückkaufeintrag und selbst bezahlte Reparaturen.
Bei zusammenfallenden oder ungeklärten Änderungen können Einträge fehlen.

HANDELSKISTEN UND VERTRÄGE
Handelskisten zeigen die günstigste berechenbare Fülloption mit Gesamtkosten und bei
fehlenden Preisen die Anzahl der vergleichbaren Optionen.
Alt+RMB bei geöffnetem AH sucht die Vertragswaren oder die günstigste
Füllung der Handelskiste. Ohne Preisvergleich sucht Auctionator alle Fülloptionen.
Verträge zeigen die Preise der benötigten Waren und die bekannte Abgabezone.
Preise aus Gruppenminima oder dem Auctionator-Preisspeicher sind Schätzungen.
Die Abgabezone erscheint, wenn eine bestätigte Zone hinterlegt ist.

Datenquellen für TradeData.lua
- Kistenoptionen, Item-IDs und Karten-IDs aus den WoW-Forever-Spieldaten:
  https://everlookdb.com/data.html
- Vertragsgegenstände aus Efficient Games, EG Link, Build 1.60.1.71139
  (CC BY 4.0). Auszug aus quests.enUS.json, reduziert auf IDs und Stückzahlen:
  https://github.com/JIVESCORP/eg-link-output-wowf
  https://creativecommons.org/licenses/by/4.0/
- Abgabeorte als Karten-IDs aus Everfor, abgeleitet aus den Abgabepositionen:
  https://everfor.gg/quests/data/
Die vier Verträge für Kzixx verwenden die in den Questdaten bestätigte Zone Dämmerwald (https://db.icy-veins.com/wow-forever/quests/94241).

MC behält den heutigen Tag und die 29 vorherigen Kalendertage. Für die Kaufempfehlung bleibt der Standard-Rückblick bei 20 Kalendertagen. Auctionators Speicher wird dabei nicht geändert.

EINSTELLUNGEN
Optionen → AddOns → Marketcraft öffnet die Hilfe. Die Unterseiten Allgemein,
Rezepte, Favoriten, Preisverlauf und Diagrammfarben lassen sich einzeln auf
Standard zurücksetzen. Die Sprache wird nach /reload angewendet. Wird eine
Kautionsreserve ausgewählt, ist der Gewinn nur verfügbar, wenn der Client den
Kautionsbetrag für das Produkt berechnen kann. Die Standardeinstellung rechnet
ohne Kaution. Die Anzeige des Archivs und seine Nutzung für Kaufempfehlungen lassen sich getrennt einstellen.
Ein leerer manueller Mindestgewinn nutzt die automatische Level-Schwelle.

Datenquellen für die Gegenstandsverwendungen
- Rezept- und Zauberreagenzien aus dem EverlookDB-Export des WoW-Forever-Clients
  (Build 1.60.1.71139): https://everlookdb.com/data.html
- Abgaben beim Dunkelmond-Jahrmarkt, WoW Forever:
  https://azeroth.wiki/forever/currencies/darkmoon-tickets
