# Marketcraft

<img src="marketcraft-logo.png" alt="Marketcraft logo with an anvil and two candlesticks" width="96">

**Auction House & Crafting Expansion**

A trading GUI for the WoW Auction House. Track prices, spot deals, and check if your next craft is worth the materials. The stock market, but with more leather.

Marketcraft is an extension for Auctionator in World of Warcraft: Forever.

Target Drops combines recent AH prices with estimated drop chances from [Forever Drop Tables Data](https://www.curseforge.com/wow/addons/forever-drop-tables-data). Configure chat, local raid warnings, sound and the mob ignore list in Marketcraft's settings. Use `/mc drops` to rank matching mobs by expected auction value per kill.

## Installation

1. Install and enable [Auctionator](https://www.curseforge.com/wow/addons/auctionator) for WoW: Forever.
2. Copy the `Marketcraft` folder into `_forever_/Interface/AddOns/`.
3. Reload the WoW interface, open the Auction House, and select **MC**.
4. Open your profession window once, to load learned recipes, then run an Auctionator full scan.

## Features

- **Recipes** shows material cost, sale price, auction cut, and profit using Auctionator’s crafting calculation. You can set a minimum profit and margin.
- **Favorites** compares Auction House favorites with the median of earlier daily lows and offers a **Buys only** filter. By default, the median uses up to 14 daily lows from the 20-day history window and excludes the price date. Short mode uses the seven days before the price date.
- **Price History** opens with Alt-left-click. It offers 7-day candles, a 14-day line chart, a side-by-side item price comparison, an optional selling assessment (beta), and a comparison of the latest Alliance, Horde, and neutral Auction House scans on the same realm.

  If the item tooltip disappears when you hold Alt in your bags and Alt-left-click fails to open Price History, BankTabs may be intercepting the click to move the bag window. Open `/banktabs` and set **Hold this key to drag a window from anywhere** to **Off** or choose a different key. You can still drag bags by their title bar.
- **Trade Crates and Craftsman’s Writs** show material costs in item tooltips. For Trade Crates, Marketcraft shows how many filling options could be priced.
- **MC – Trade** records confirmed Auction House purchases and reconciles them with mailbox receipts. It also tracks vendor purchases, vendor sales, and repairs. Each vendor category has its own include-in-totals checkbox and recent-transaction tooltip.

Marketcraft supports English and German and follows your WoW client language by default. The public version builds its history from your own Auctionator scans. See the [add-on guide](Marketcraft/README.txt) for more details.

## Screenshots

### Recipes

![Marketcraft recipe list with material costs, auction prices, and profit](screenshots/rezepte.png)

### Favorites

![Marketcraft favorites with prices, a median of earlier daily lows, and buying recommendations](screenshots/favoriten.png)

### Price History

![Marketcraft seven-day candlestick chart and quantity history](screenshots/preisverlauf.png)

### Profession Window

![Marketcraft crafting cost, auction cut, sale price, and profit in the profession window](screenshots/berufsfenster.png)

## Development

Run `.\Check-Marketcraft.ps1` from the repository root to verify Lua 5.1 syntax, the 200-local limit per Lua function or file, version consistency, and Git diff whitespace. The check needs Node.js on PATH and uses the bundled luaparse 0.3.1 parser offline. The push script runs it before committing.

Marketcraft was developed with assistance from OpenAI Codex.
