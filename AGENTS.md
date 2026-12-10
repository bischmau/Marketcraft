# Marketcraft

Marketcraft ist ein Lua-Addon für World of Warcraft: Forever. Es erweitert das Auktionshaus mit Auctionator-Daten für Preise, Rezepte und Verkaufsauswertungen. Der auslieferbare Addon-Ordner ist `Marketcraft/`. Die Projektübersicht steht in `README.md`, die Bedienungsanleitung in `Marketcraft/README.txt`.


## Arbeitskopie

- Entwickle im separaten Git-Checkout. Behandle die Installation unter `D:\Games\WOW\World of Warcraft\_forever_\Interface\AddOns\Marketcraft` als schreibgeschützt. Kopiere Änderungen erst auf ausdrücklichen Auftrag in die Spielinstallation.
- Ändere die Versionsnummer in `Marketcraft/Marketcraft.toc` nur bei einem beauftragten Release oder einer ausdrücklich gewünschten Versionsänderung.

## Änderungen am Addon

- `Marketcraft/Marketcraft.toc` legt die Lua-Ladereihenfolge fest. Prüfe bei neuen oder verschobenen Modulen, dass jede Abhängigkeit vor ihrem ersten Zugriff geladen wird.
- Verwende die vorhandenen WoW- und Auctionator-API-Zugriffe als Ausgangspunkt. Prüfe neue APIs auf Kompatibilität mit WoW: Forever. Auctionator ist in der TOC als optionale Abhängigkeit deklariert. Berücksichtige bei Änderungen an der Integration fehlende oder noch nicht geladene Auctionator-Funktionen und Daten.
- Nutze für Einstellungen und gespeicherte Daten die vorhandenen Zugriffe in `Preferences.lua` und `Data.lua`. Änderungen an `MarketcraftDB` müssen auch mit vorhandenen SavedVariables funktionieren und die Nutzerdaten erhalten.
- Pflege neue oder geänderte sichtbare Texte in `Locale.lua` auf Englisch und Deutsch. Prüfe bei Texten mit Platzhaltern, dass Anzahl, Typ und Reihenfolge zum jeweiligen Formatierungsaufruf passen.

## Prüfung

- Prüfe den Diff mit `git diff --check`. Prüfe geänderte Lua-Dateien mit einem kompatiblen Lua-Parser, falls verfügbar.
- Prüfe Laufzeitänderungen bei verfügbarer Testinstallation nach `/reload` im betroffenen Spielablauf. Für Änderungen an der Auktionshaus-Integration öffne das Auktionshaus und den Reiter **MC**. Für Rezeptänderungen öffne zusätzlich das Berufsfenster. Berücksichtige fehlende Preisdaten, wenn die Änderung Preise oder Berechnungen betrifft.
- Halte fest, wenn der WoW-Laufzeittest aussteht.


## Entwicklungsgrundsätze

- Bevorzuge gezielte, möglichst kleine Änderungen. Verwende vorhandene Funktionen und Strukturen, bevor neue eingeführt werden.
- Behebe Ursachen statt Symptome. Vermeide Workarounds, unnötige Abstraktionen und nicht beauftragte Refactorings.
- Erhalte bestehende Funktionen, Einstellungen, UI-Verhalten und bewusste Designentscheidungen.
- Überschreibe keine fremden oder nicht zur Aufgabe gehörenden Änderungen.

## Performance

- Vermeide blockierende Operationen, insbesondere bei Auktionshaus-Scans, Historienverarbeitung und UI-Aktualisierungen.
- Vermeide unnötige Berechnungen, Tabellenallokationen, API-Abfragen und wiederholte UI-Refreshs.
- Berücksichtige große Datenbestände und lange Spielsitzungen.
- Stelle bei Caches eine zuverlässige Invalidierung sicher.
- Führe Performance-Optimierungen nur bei nachvollziehbarem Nutzen durch.

## Datenintegrität und Berechnungen

- Verwende Copper als interne Einheit für Geldbeträge.
- Berücksichtige Mengen, Preisstaffeln, Händlerpreise, Gebühren und fehlende Preisdaten bei Berechnungen.
- Unterscheide geschätzte von tatsächlich erfassten Marktdaten.
- Verhindere Datenverluste bei überlappenden Importen, Migrationen und asynchronen Verarbeitungsvorgängen.

## Code-Reviews

- Unterscheide bestätigte Fehler, potenzielle Risiken, bewusste Designentscheidungen und reine Verbesserungsvorschläge.
- Bewerte Auffälligkeiten anhand ihrer tatsächlichen Auswirkungen und nicht ausschließlich anhand allgemeiner Best Practices.
- Nimm bei reinen Prüfaufträgen keine Codeänderungen vor.


## Repository

- GitHub: https://github.com/bischmau/Marketcraft
- Verwende den lokalen Git-Checkout als primäre Arbeitsgrundlage.
- Greife nur bei Bedarf auf das Remote-Repository zu.
- Führe keine automatischen Pulls, Commits oder Pushes ohne ausdrücklichen Auftrag durch.