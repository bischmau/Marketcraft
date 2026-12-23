# Valuable target drops

Drop counts come from the [Forever Drop Tables contributors](https://github.com/valcheffnet/DropTables)
under [CC BY-SA 4.0](https://github.com/valcheffnet/DropTables/blob/main/LICENSE-DATA).
Marketcraft reads the targeted mob through its in-game API and enumerates
corpse loot in the format 1 buckets. The provider estimates the per-kill
chance from the share of kills that leave loot and the share of looted
corpses that held the item. Some instance targets have restricted GUIDs.
Chat orders eligible drops by descending AH unit price. Price ties favor
higher drop chance, then lower item ID.

The alert reads the newest Marketcraft quote or current scan row for the
player's realm and faction, with Auctionator's public API as fallback.
Prices expire after seven days.

Settings are stored on the Marketcraft character record. On its first
initialization, the settings copy any available values from GatherWatch's
per-character SavedVariables. Update both add-ons together to avoid
duplicate alerts during the transition.
