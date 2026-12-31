# In-app products (Monetize with Play > Products > One-time products)

The game looks each product up by its **product ID**, so the IDs below must be
typed exactly. The same list as a spreadsheet: [`in-app-products.csv`](in-app-products.csv)
(made from the game's catalog, `apps/CANOPY-CROSSING/content/store/catalog.json`).

Google retired CSV import of products in May 2025, so each product is created
by hand in Play Console (about 2 minutes each, roughly an hour for all 35), or
with the Play Developer API if you ever automate it.

**Before you can create products** a build with Google Play Billing must be
uploaded to a testing track (step 9 of the guide). The bundle from the release
workflow has it.

## How to create one

1. **Monetize with Play > Products > One-time products > Create one-time product.**
2. **Product ID**: copy from the table (lowercase, underscores and dots only; it can never be changed or reused).
3. **Name** and **Description**: copy from the table (players see them on Google Play's payment sheet).
4. **Purchase options**: add one purchase option of type **Buy** (ID, for example, `buy`), set the **US price**, then **Set prices** for other countries: let Google convert them (or use a pricing template so you can change all prices at once later).
5. If Play Console asks about age ratings for the product (some US states), give it the game's rating.
6. **Save** and **Activate**. Only active products can be bought.

You don't mark products as "consumable" in Play Console: the game itself uses
up Diamond packs after giving the Diamonds, and keeps the rest forever.

The four Diamond packs keep the product IDs `amber_100` ... `amber_3000` on
purpose: the game's premium currency was called Amber when these IDs were
chosen, a Play product ID can never be changed, and players never see it
(they see the Name). Use the IDs exactly as in the table.

## The 35 products

| # | Product ID (exact) | Name | Description | US price | Kind |
|---|---|---|---|---|---|
| 1 | `starter_bundle` | Starter Bundle | 300 Diamonds, 3 animals and the Congo Basin map. | $4.99 | Bought once, kept forever |
| 2 | `mega_bundle` | Mega Bundle | Every current map and every animal. | $24.99 | Bought once, kept forever |
| 3 | `expedition_pass.expedition_borneo` | Expedition Pass (Borneo Expedition) | Unlock the premium reward track for this season. | $7.99 | Bought once per season (2026-12-01 to 2027-01-31) |
| 4 | `animals_amazon` | Amazon Animal Pack | Every animal from the Amazon pack. | $3.99 | Bought once, kept forever |
| 5 | `animals_congo` | Congo Animal Pack | Every animal from the Congo pack. | $3.99 | Bought once, kept forever |
| 6 | `animals_borneo` | Borneo Animal Pack | Every animal from the Borneo pack. | $3.99 | Bought once, kept forever |
| 7 | `animals_daintree` | Daintree Animal Pack | Every animal from the Daintree pack. | $3.99 | Bought once, kept forever |
| 8 | `animals_masoala` | Madagascar Animal Pack | Every animal from the Madagascar pack. | $3.99 | Bought once, kept forever |
| 9 | `animals_monteverde` | Central America Animal Pack | Every animal from the Central America pack. | $3.99 | Bought once, kept forever |
| 10 | `animals_sundarbans` | Sundarbans Animal Pack | Every animal from the Sundarbans pack. | $3.99 | Bought once, kept forever |
| 11 | `map_congo` | Congo Basin Map Pack | The Congo Basin scene: 10 levels, its hazards and its native pack animals. | $2.99 | Bought once, kept forever |
| 12 | `map_borneo` | Borneo Map Pack | The Borneo scene: 10 levels, its hazards and its native pack animals. | $2.99 | Bought once, kept forever |
| 13 | `map_daintree` | Daintree Map Pack | The Daintree scene: 10 levels, its hazards and its native pack animals. | $2.99 | Bought once, kept forever |
| 14 | `map_masoala` | Masoala Map Pack | The Masoala scene: 10 levels, its hazards and its native pack animals. | $2.99 | Bought once, kept forever |
| 15 | `map_monteverde` | Monteverde Map Pack | The Monteverde scene: 10 levels, its hazards and its native pack animals. | $2.99 | Bought once, kept forever |
| 16 | `map_sundarbans` | Sundarbans Map Pack | The Sundarbans scene: 10 levels, its hazards and its native pack animals. | $2.99 | Bought once, kept forever |
| 17 | `map_western_ghats` | Western Ghats Map Pack | The Western Ghats scene: 10 levels, its hazards and its native pack animals. | $2.99 | Bought once, kept forever |
| 18 | `map_bwindi` | Bwindi Map Pack | The Bwindi scene: 10 levels, its hazards and its native pack animals. | $2.99 | Bought once, kept forever |
| 19 | `map_new_guinea` | New Guinea Highlands Map Pack | The New Guinea Highlands scene: 10 levels, its hazards and its native pack animals. | $2.99 | Bought once, kept forever |
| 20 | `map_atlantic_forest` | Atlantic Forest Map Pack | The Atlantic Forest scene: 10 levels and its hazards. | $2.99 | Bought once, kept forever |
| 21 | `map_xishuangbanna` | Xishuangbanna Map Pack | The Xishuangbanna scene: 10 levels and its hazards. | $2.99 | Bought once, kept forever |
| 22 | `map_taman_negara` | Taman Negara Map Pack | The Taman Negara scene: 10 levels and its hazards. | $2.99 | Bought once, kept forever |
| 23 | `map_sinharaja` | Sinharaja Map Pack | The Sinharaja scene: 10 levels and its hazards. | $2.99 | Bought once, kept forever |
| 24 | `map_yasuni` | Yasuní Map Pack | The Yasuní scene: 10 levels and its hazards. | $2.99 | Bought once, kept forever |
| 25 | `map_choco` | Chocó Map Pack | The Chocó scene: 10 levels and its hazards. | $2.99 | Bought once, kept forever |
| 26 | `map_tai` | Taï Forest Map Pack | The Taï Forest scene: 10 levels and its hazards. | $2.99 | Bought once, kept forever |
| 27 | `map_palawan` | Palawan Map Pack | The Palawan scene: 10 levels and its hazards. | $2.99 | Bought once, kept forever |
| 28 | `map_maya_forest` | Maya Forest Map Pack | The Maya Forest scene: 10 levels and its hazards. | $2.99 | Bought once, kept forever |
| 29 | `map_khao_sok` | Khao Sok Map Pack | The Khao Sok scene: 10 levels and its hazards. | $2.99 | Bought once, kept forever |
| 30 | `map_cardamom` | Cardamom Mountains Map Pack | The Cardamom Mountains scene: 10 levels, its waterfalls, hazards and wildlife. | $2.99 | Bought once, kept forever |
| 31 | `map_el_yunque` | El Yunque Map Pack | The El Yunque scene: 10 levels, its waterfalls, hazards and wildlife. | $2.99 | Bought once, kept forever |
| 32 | `amber_100` | 100 Diamonds | Diamonds: the game's premium currency. Spend them or trade them for Gold. | $0.99 | Consumable (the game uses it up: can be bought again) |
| 33 | `amber_550` | 550 Diamonds | Diamonds: the game's premium currency. Spend them or trade them for Gold. | $4.99 | Consumable (the game uses it up: can be bought again) |
| 34 | `amber_1200` | 1200 Diamonds | Diamonds: the game's premium currency. Spend them or trade them for Gold. | $9.99 | Consumable (the game uses it up: can be bought again) |
| 35 | `amber_3000` | 3000 Diamonds | Diamonds: the game's premium currency. Spend them or trade them for Gold. | $19.99 | Consumable (the game uses it up: can be bought again) |

Not on the list: **Remove Ads** (the game has no ads, so it isn't sold).

## The Expedition Pass

Google never lets a product ID be reused, and the pass is bought again each
season, so **every season has its own product**: `expedition_pass.<season pass id>`.
The game picks the current season's product by date from
`apps/CANOPY-CROSSING/content/store/live_ops.json`.

- Today only one season is current or upcoming: **Borneo Expedition**, 1 Dec 2026 to 31 Jan 2027 → `expedition_pass.expedition_borneo`.
- 👤 **Before launch:** decide the next seasons (for example a Congo season from February 2027). Claude adds them to `live_ops.json` with their reward tracks (`content/season/`) and ships them in an update; you create the matching `expedition_pass.<pass id>` product in Play Console **before** each season starts. Until a product exists for the current season, the game shows the pass as unavailable rather than charging for the wrong one.
- After a season ends the old product can stay active (Google keeps it for refunds and records); the game no longer offers it.

## Prices

The US prices come from the game's catalog. Google converts them to local
prices and adds local taxes where the price includes tax (for example the EU).
You can change prices any time in Play Console without a new build; the game
always shows Google's price, never a price of its own.

## Testing purchases

Add your Google account under **Settings > License testing**. On a phone
signed in with that account, Google Play offers test cards ("always approves",
"always declines", "slow test card, approves after a few minutes") and no money
moves. Check: a map pack unlocks its jungle, a Diamond pack adds Diamonds once,
**Settings > Restore purchases** brings back packs after a reinstall, and a
slow-card purchase unlocks once it's approved.
