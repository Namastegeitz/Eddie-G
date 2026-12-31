# Canopy Crossing economy: Gold and Diamonds (2026-12-31)

## In short

- **Gold** is earned by playing. You spend it on animals, looks, power-ups,
  skill upgrades, and on opening levels and jungles before you reach them.
- **Diamonds** are the premium currency, bought with real money in four
  packs. You can trade them for Gold at any time, or spend them directly on
  looks, revives and power-ups.
- **Berries and Amber** are what you pick up on the trail. You trade them
  for Gold at the Trading Post. A jar shows how close you are to the next
  trade.
- Old saves convert once, and nothing is lost. Each player on a device has
  their own Gold and Diamonds (`docs/ACCOUNTS.md`).

## Rates and prices (all in `content/store/catalog.json`)

### Earning Gold

| What | Gold |
|---|---|
| A level's first clear | 20 |
| Clearing a level again | 5 |
| Distance, any mode | 1 per 10 rows |
| Daily allowance | Replays, endless and daily runs share 250 Gold a day; after that they pay a quarter. First clears always pay in full |
| Weekends (Sat-Sun) | 2x |
| Gold Doubler (40 Diamonds, 24 h) | 2x |
| Welcome gift (first run) | 150 Gold + 10 Diamonds |
| Daily challenge (first finish each day) | 25 |
| Daily rewards, days 1-7 | 25 Gold, 38 Gold, extra life, 50 Gold, shield totem, 75 Gold, 5 Diamonds |
| Finishing a jungle (each of 22, once) | 10 Diamonds |

### Trading Post (Berries and Amber for Gold)

| Give | Get |
|---|---|
| 20 Berries | 10 Gold |
| 200 Berries | 110 Gold (10% bonus) |
| 1 Amber | 25 Gold |
| 10 Amber | 275 Gold (10% bonus) |

Trail pickups by Berry value: berry 1, fig 2 (new), beetle 3, passion fruit 4
(new), mango 5 (new), cacao pod 6 (new), golden fruit. Amber turns up about
five times as often as before (weight 0.06 to 0.3). On average a pickup is
now worth about 2.4 Berries, up from 1.8. The pickup is still chosen by a
single random draw, so hazards and level layouts are identical. The 220
Journey levels stay the same, and the level sweep plays them all.

### Diamonds

| Real money (US price) | Diamonds | Play / App Store product id |
|---|---|---|
| $0.99 | 100 | `amber_100` (kept from before; players never see it) |
| $4.99 | 550 | `amber_550` |
| $9.99 | 1,200 | `amber_1200` |
| $19.99 | 3,000 | `amber_3000` |
| Starter Bundle $4.99 | 300 + 3 animals + Congo Basin | `starter_bundle` |

Google Play and the App Store show their own price in the player's currency.
Test builds (the beta link, desktop, the test APK) show a "Test purchase - no
real money" sheet and charge nothing. They show the same tier in local
currency (EUR, GBP, CAD, AUD, NZD, INR, JPY, BRL, MXN, else USD), picked
from the device's language and region.

### Diamonds for Gold

| Diamonds | Gold | Bonus |
|---|---|---|
| 10 | 100 | none (the base rate: 1 Diamond = 10 Gold) |
| 50 | 550 | +50 |
| 120 | 1,400 | +200 |
| 300 | 3,750 | +750 |

There is no Gold-to-Diamonds trade: Diamonds only come from money and the
free gifts above.

### Spending

| What | Gold | Diamonds |
|---|---|---|
| Common animal | 125 | |
| Rare animal | 300 | |
| Epic animal | | 150 |
| Legendary animal | 2,000 | 400 |
| Pack animal on its own (or its $3.99 pack) | 1,500 | 150 |
| Open the next locked level early | 60 | 6 |
| Open a locked jungle early (or its map pack) | 750 | 75 |
| Extra life / shield totem / vine grapple / time slow | 60 / 75 / 50 / 50 | 5 / 6 / 4 / 4 |
| Revive (bag item) | 150 | 1 |
| Revive during a run | | 1 |
| Looks (skins, trails) | 10x the Diamond price (600-1,500) | 60-150 |
| Skill upgrades, levels 2-5 | 60, 130, 240, 400 | |

## How long things take (measured)

A bot played all 220 Journey levels (`tools/economy_probe`, now removed). It
won every one, averaging 84.5 rows and 17.2 seconds per level, and picked up
9.8 Berries' worth per level at the old values. The bot doesn't go out of
its way for pickups, so people will collect more.

- **First clear of a level**: about 20 + 8 (distance) + 6-7 (about 13
  Berries traded) = **about 34-35 Gold**. On weekends, about 60 (the 2x
  applies to the clear and distance, not to trades).
- **The whole Journey, first clears only**: about 7,600 Gold, plus 220
  Diamonds from the 22 jungle gifts. With the old Berry economy it was about
  10,000 Berries, which is 5,000 Gold at the conversion rate.
- **A Common animal (125 Gold)**: the welcome gift, or about 4 levels.
- **A Rare (300)**: about 9 levels.
- **Opening the next level early (60)**: about 2 levels' earnings.
- **A jungle early (750)**: about 22 levels. The free route (clearing the
  jungle before it) is still the normal way.
- **A look (600-1,500)**: about 18-44 levels.
- **$0.99 = 100 Diamonds = 1,000 Gold**: about 30 levels of first clears.
- **Replays and endless**: up to 250 Gold a day at full rate (about an
  hour's play), then a quarter, so one easy level can't be farmed.

## Saves (existing players)

Old saves convert once (save version 1 to 2, `Save._to_gold_and_diamonds`):

- Amber becomes the same number of Diamonds. Amber was bought with money,
  so it keeps its value one for one.
- Berries become Gold at the old shop rate: 2 Berries = 1 Gold. An odd
  Berry stays as a Berry.
- A running Berry Doubler becomes the Gold Doubler, for the time it has left.
- Animals, looks, power-ups, levels and purchases stay as they are.
- A copy of the old save is kept as `canopy_save.v1.json`, and a one-time
  card on Home says what changed.

## Safety rules (all tested)

- You can't spend what you don't have, and balances never go below zero.
- Unknown currencies, empty prices and negative amounts are refused.
- A look or animal is never charged twice.
- A look shows only if the player owns it (`Economy.worn_skin`).
- Only the next locked level can be opened early, never further ahead. A
  level opened early and won counts as won, and the levels before it still
  open in order.
- Restoring purchases never gives Diamonds again, because they were used up
  when they were added.
- With several players, Diamonds stay with the player who bought them, and
  jungle and animal packs bought with money open for every player.

## Remote switches

`trading_post`, `diamond_exchange`, `early_unlocks`, `more_collectibles`,
`free_diamonds` (see `docs/REMOTE_CONFIG.md`). Each only turns its feature
off. Nothing already bought or earned is taken away.

## Tests

`godot --headless --path . res://tests/phase_audit.tscn -- --only=economy`
(51 checks) covers every rate above, earning and the allowance, weekends and
the doubler, the safety rules, the Trading Post and jar, the Diamond trades,
early unlocks and their switch, Diamond packs (including old Amber product
ids), the old-save conversion (once only), the new fruit with identical
layouts, and the Gold page and top bar on a 720-pixel-wide screen. Older
checks (phases 4-6, onboarding, Google Play billing) were updated to Gold and
Diamonds.

## Still to decide (Eddie)

- Looks: purely cosmetic (as now), or small stat boosts?
- Power-up upgrades: should Gold make power-ups stronger (longer time slow,
  a longer grapple), or keep them as they are?
