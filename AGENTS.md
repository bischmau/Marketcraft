# Marketcraft

Marketcraft ist ein Lua-Addon für World of Warcraft: Forever. Es erweitert das Auktionshaus mit Auctionator-Daten für Preise, Rezepte und Verkaufsauswertungen.

Der auslieferbare Addon-Ordner ist `Marketcraft/`. Die Projektübersicht steht in `README.md`, die Bedienungsanleitung in `Marketcraft/README.txt`.

## Arbeitskopie

- Entwickle im separaten Git-Checkout. Behandle `D:\Games\WOW\World of Warcraft\_forever_\Interface\AddOns\Marketcraft` als schreibgeschützt.
- Installiere Änderungen nur auf ausdrücklichen Auftrag.
- Führe bei einem beauftragten Update der Spielinstallation `.\Update-Marketcraft.ps1` aus dem Repository-Stamm aus. Das Skript vergleicht `Marketcraft/` mit der Spielinstallation, bevor es geänderte Dateien kopiert.

## Versionierung

- Erhöhe die Patch-Version einmal pro abgeschlossener funktionaler Änderung oder zusammengehörigem Änderungspaket, einschließlich Bugfixes und Performance-Optimierungen.
- Andere Versionsänderungen nur auf ausdrücklichen Auftrag.
- Keine Versionserhöhung bei reinen Analysen, Dokumentationsänderungen oder Refactorings ohne funktionale Auswirkungen.
- Halte Versionsangaben in TOC und Dokumentation konsistent.
- Erstelle Tags und GitHub-Releases nur auf ausdrücklichen Auftrag.

## Code und Kompatibilität

- `Marketcraft/Marketcraft.toc` definiert die Lua-Ladereihenfolge. Stelle sicher, dass Abhängigkeiten vor dem ersten Zugriff geladen werden.
- Nutze bestehende WoW- und Auctionator-API-Zugriffe. Prüfe neue APIs auf Kompatibilität mit WoW: Forever.
- Auctionator ist eine optionale Abhängigkeit. Berücksichtige fehlende oder noch nicht geladene Funktionen und Daten.
- Pflege sichtbare Texte in `Locale.lua` auf Englisch und Deutsch. Prüfe Anzahl, Typ und Reihenfolge der Platzhalter.

## Dokumentation und Projektwissen

- Aktualisiere `Marketcraft/README.txt` bei Änderungen an Befehlen, Einstellungen oder Standardwerten.
- Aktualisiere `README.md` bei Änderungen der Funktionsübersicht oder Installation.
- Verwende das Open Knowledge Format (OKF) unter `knowledge/` mit `index.md` als Einstiegspunkt. Falls der Ordner oder die Datai noch nicht existieren erstelle es selbstständig.
- Dokumentiere relevantes, nicht unmittelbar aus dem Code ersichtliches Wissen, insbesondere Designentscheidungen, Berechnungsregeln und technische Einschränkungen.
- Halte Wissensdateien kompakt, thematisch getrennt, redundanzfrei und aktuell.
- Lies Wissensdateien nur bei konkretem Bedarf. Aktualisiere sie nur bei tatsächlichen Wissensänderungen.

## Performance

- Vermeide blockierende Operationen sowie unnötige Berechnungen, Tabellenallokationen, API-Abfragen und UI-Aktualisierungen.
- Berücksichtige große Datenbestände und lange Spielsitzungen, insbesondere bei Auktionshaus-Scans, Historienverarbeitung und UI-Aktualisierungen.
- Stelle eine zuverlässige Cache-Invalidierung sicher.
- Optimiere nur bei nachvollziehbarem Nutzen.

## Datenintegrität

- Erhalte bestehende Nutzerdaten und Einstellungen bei Änderungen und Migrationen.
- Nutze für Einstellungen und gespeicherte Daten die vorhandenen Zugriffe in `Preferences.lua` und `Data.lua`.
- Stelle bei Änderungen an `MarketcraftDB` die Kompatibilität mit bestehenden SavedVariables sicher.
- Verwende Copper als interne Einheit für Geldbeträge.
- Berücksichtige Mengen, Preisstaffeln, Händlerpreise, Gebühren und fehlende Preisdaten bei Berechnungen.
- Unterscheide geschätzte von tatsächlich erfassten Marktdaten.
- Verhindere Datenverluste bei überlappenden Importen, Migrationen und asynchronen Verarbeitungsvorgängen.

## Prüfung

- Führe `.\Check-Marketcraft.ps1` für Git-Diff, Versionsangaben und Lua-5.1-Syntax aus.
- Prüfe Laufzeitänderungen nach ausdrücklich beauftragter Testinstallation mit `/reload` im betroffenen Spielablauf.
- Nenne ausstehende WoW-Laufzeitprüfungen.
- Prüfe Änderungen an Preisen, Rezepten, Verkaufsauswertungen und Datenverarbeitung anhand konkreter Zahlenbeispiele.

## Code-Reviews

- Unterscheide bestätigte Fehler, potenzielle Risiken, bewusste Designentscheidungen und Verbesserungsvorschläge.
- Bewerte Auffälligkeiten anhand ihrer tatsächlichen Auswirkungen im Forever-Client.
- Nimm bei reinen Prüfaufträgen keine Codeänderungen vor.

## Repository

- GitHub: https://github.com/bischmau/Marketcraft
- Verwende den lokalen Git-Checkout als primäre Arbeitsgrundlage.
- Greife nur bei Bedarf auf das Remote-Repository zu.
- Pushe keine sensiblen oder privaten Daten.
- Führe Pulls, Commits und Pushes nur auf ausdrücklichen Auftrag durch.
- Führe bei einem beauftragten Git-Push `./Push-Marketcraft.ps1 -Message '<Commit-Nachricht>'` aus dem Repository-Stamm aus. Das Skript committet den aktuellen lokalen Stand bei Änderungen und pusht auf den konfigurierten Upstream.
