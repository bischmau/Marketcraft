# Valuable target drops

Drop counts come from the [Forever Drop Tables contributors](https://github.com/valcheffnet/DropTables)
under [CC BY-SA 4.0](https://github.com/valcheffnet/DropTables/blob/main/LICENSE-DATA).
Marketcraft reads the targeted mob through its in-game API and enumerates
corpse loot in the format 1 buckets. The provider estimates the per-kill
chance from the share of kills that leave loot and the share of looted
corpses that held the item. The alert requires at least ten looted corpses
for the NPC ID and two corpses with the item in the provider's shared
dataset. Counts are summed across group sizes. Some instance targets
have restricted GUIDs.
Chat shows up to three eligible drops by descending AH unit price. Price ties favor
higher drop chance, then lower item ID.

The ranking opened with `/mc drops` sums the expected AH value per kill of all eligible
drops. For each item it multiplies the per-kill chance by the mean stack
size per find and the AH unit price. It shows the highest unit-price drop
and the map with the most recorded kills, preferring a zone map. Known
instance assignments override the surrounding map, and QuestieDB fills
missing zone names for supported dungeon areas. The
open-world view requires a recorded zone map and excludes known instance
NPCs whose drops were attributed to the surrounding zone. The provider
does not always distinguish instanced spawns, so the classification is
limited by the recorded map. The alert's instance filter still uses the
player's actual instance type. NPC rank in the tooltip comes from the
optional QuestieDB contract 7. Observed levels and looted corpses come from Drop Tables
when available.

The alert prefers Marketcraft auction prices from the last seven days for
the player's realm and faction. If none are available, it compares the
last retained Marketcraft price with Auctionator's cache. Auctionator
reports age in days and wins same-day ties. Both sources keep their
existing retention limits. A positive maximum price age excludes prices
at or above that age and prices with unknown age. Zero disables this filter.

Settings are stored on the Marketcraft character record. On its first
initialization, the settings copy any available values from GatherWatch's
per-character SavedVariables. Update both add-ons together to avoid
duplicate alerts during the transition.

Both views match ignored NPC IDs and full names from Drop Tables. Target
alerts also match the current client's target name. NPC IDs work across
client languages.
