---
type: calculation
title: Preisvergleich
---

# Preisvergleich

Der Vergleichswert für Favoriten ist der Median aus bis zu 14 verfügbaren Tagestiefs vor dem Tag des zu bewertenden Preises. Tage ohne verfügbares Tagestief gehen nicht in den Median ein. So bleibt der Vergleichswert vom Preis des bewerteten Tages unabhängig.

Die öffentliche Version baut ihre Preishistorie aus den eigenen Auctionator-Scans auf. Scanlücken begrenzen daher die Datenbasis für den Vergleich.

Der Vergleich der Auktionshäuser verwendet pro Realm und AH den letzten angenommenen Vollscan. Die Abweichung berechnet sich aus der Differenz der niedrigsten Stückpreise geteilt durch den Bezugspreis. Als Bezug dient das aktuelle Fraktions-AH beziehungsweise das AH des Charakters. Fehlt dort ein Preis, gilt der erste verfügbare Preis in der Reihenfolge Allianz, Horde, Neutral. Neutrale Snapshots liegen getrennt von den Fraktionsmärkten und dienen ausschließlich der Vergleichsansicht.
