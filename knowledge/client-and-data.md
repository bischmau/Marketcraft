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
gilt für die Buchungen in den Tabellen. Die Fußzeile rechnet weiter mit der
gesamten Historie einschließlich der Materialzuordnung.
