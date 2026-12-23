---
type: architecture
title: Client und Datenhaltung
---

# Client und Datenhaltung

- Auctionator ist eine optionale Abhängigkeit. Funktionen und Preisdaten können beim Laden fehlen oder erst später verfügbar werden. Zugriffe müssen beide Fälle berücksichtigen.
- Geldbeträge werden intern in Kupfer geführt. Schätzungen und tatsächlich erfasste Marktdaten behalten ihre jeweilige Bedeutung.
- Änderungen an `MarketcraftDB` müssen bestehende SavedVariables weiter verarbeiten und Nutzerdaten erhalten. Für Einstellungen und gespeicherte Daten sind die vorhandenen Zugriffe in `Preferences.lua` und `Data.lua` vorgesehen.

## Zeitraum im Handel

Der Filter verwendet für AH-Buchungen den Eingang der Auktionshauspost aus dem
Ablaufzeitpunkt abzüglich 30 Tagen. Als Rückfall dient das Erfassungsdatum.
Kalendertage gelten einschließlich beider Grenzen in Wiener Zeit. Der Filter
gilt für Tabellen und Fußzeile. Die Materialzuordnung verarbeitet auch
ältere Käufe und Verkäufe, damit Materialbestände zum Verkaufszeitpunkt
stimmen. Nur Deckungsbeträge für Verkäufe im Zeitraum mindern dort die Kosten.
Händlerbeträge werden je Wiener Kalendertag gespeichert. Beim ersten Zugriff
werden die datierten Vorgänge aus der begrenzten Händlerhistorie übernommen.
Ältere Beträge ohne Einzeldatum bleiben in der Gesamtsumme erhalten.

Der Forever-Client kann bei Folgescans dieselbe Restlaufzeit einer
Auktionspost melden, obwohl die Serverzeit weiterläuft. Marketcraft behält
bei einem wiedererkannten Postbeleg dessen Ablaufzeit bei. Jeder Beleg
wird pro Scan höchstens einmal zugeordnet. Bei Verkäufen bleibt die
Toleranz für den Verlauf der geschätzten Ablaufzeit bei 10 Sekunden, bei
Käufen für den Abgleich gespeicherter Belege bei fünf Minuten. Fehlt ein
vorher sichtbarer Verkaufsbeleg in einer vollständig geladenen Liste,
bleibt seine Buchung erhalten und steht späteren Belegen nicht zur Zuordnung
zur Verfügung. Teilverkäufe mit separaten Postbelegen werden einzeln gebucht.

Bestätigte AH-Käufe werden als eigene Einträge mit Kaufzeit gespeichert.
Warenkäufe verwenden die bestätigte Menge und den Gesamtpreis des Angebots.
Einzelauktionen werden über die Auktions-ID und den bestätigten Sofortkauf
zugeordnet. Die Kaufpost ergänzt diese Einträge und kann sich bei Warenkäufen
auf mehrere Belege verteilen. Pro Scan wird jeder bereits zugeordnete Beleg
höchstens einmal verwendet. Fehlen die Kaufdaten beim AH-Ereignis, greift
die Erfassung anhand der Post. Alte Einträge bleiben lesbar.

Fehlt beim Erfassen eines Verkaufs die Item-ID oder ein Materialpreis, kann
die Kostenansicht die Schätzung später mit den dann verfügbaren Preisen
nachholen. Der Tooltip nennt das Schätzdatum. Gespeicherte Schätzungen und
manuell erfasste Kosten behalten Vorrang.

## BankTabs und Taschen-Klicks

BankTabs legt beim Fenster-Verschieben eine Mausfläche über die Taschen.
Marketcraft prüft beim Alt-Linksklick den Mausfokus auf die BankTabs-Fläche,
da der darunterliegende Item-Button in diesem Fall keinen Klick erhält.
