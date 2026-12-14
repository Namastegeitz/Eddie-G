# 06 · Shop products (in-app purchases)

The game's Shop sells 26 products. Each must exist in Play Console with
**exactly** the same product ID, or the Shop can't find it. The full list is in
[products.csv](products.csv) (opens in Excel, Numbers or Google Sheets).

Google removed file import for products on 19 May 2025, so they're created
one by one in Play Console (about 1-2 minutes each). Claude can create them
for you through Google's Play Developer API later, if you set up API access
(a service account) and would rather not type them.

## Before you start

1. [ ] Your **payments profile** is set up
       ([01-account](../01-account/README.md), step 9).
2. [ ] The bundle has been **uploaded to internal testing** (step 6 of
       [START-HERE](../START-HERE.md)). Play Console only opens the products
       page once it has seen an uploaded build that uses Google Play Billing.

## Create each product

Play Console: *Monetize with Play > Products > One-time products > Create
one-time product*. For each row of [products.csv](products.csv):

| Field | What to enter |
|---|---|
| Product ID | The **Product ID** column, copied exactly (e.g. `com.namastegeitz.monkeydo.starter`). It can never be changed or reused |
| Name | The **Name** column (e.g. *Starter Pack*) |
| Description | The **Description** column (e.g. *1,000 bananas, 15 golden + 2 items*) |
| Icon | Leave empty (optional) |
| Tax, compliance and programs | Leave Google's defaults (it's a digital item used inside the game) |
| Purchase option ID | `buy` |
| Purchase type | **Buy** (not Rent) |
| Advanced options | Leave as they are (one item per purchase) |
| Price | Set the **US price** from the list, then let Play fill in the other countries (*Set prices > Bulk edit pricing*, or accept the converted prices) |

Then press **Activate**. Both the product and its purchase option must say
**Active**; drafts are invisible to the game.

Give each product **one** purchase option (the "Buy" option above) and no
extra offers or discounts. Google automatically marks the first Buy option
"backwards compatible", which is the one the game's Shop reads; extra options
or offers would need a game update first.

Google Play doesn't have a "consumable" switch: the game itself uses up the
packs after giving the bananas, so packs can be bought again, while bundles,
sets and the Starter Pack stay owned and come back with *Restore*. The last
column of the list says which is which, just for reference.

## The 26 products at a glance

- **Starter Pack** (once): $0.99
- **Party Pack**, **Mega Party Pack**: $2.99, $7.99
- **Bananas**: 500 / 1,200 / 3,500 / 8,000 for $0.99 / $1.99 / $4.99 / $9.99
- **Golden bananas**: 12 / 30 / 85 / 190 for $0.99 / $1.99 / $4.99 / $9.99
- **Bundles** (skin + 4 matching items, once each): Space Explorer, Pirate
  Captain, Rock Legend, Royal Court, Beach Day, Spooky Night, Party Animal:
  $2.99 each
- **Skin sets** (once each): Precious Metals, Cosmic, Elements, Mythic, Spooky,
  Tech, Party & Music: $4.99 each

## Test purchases without paying

1. [ ] Play Console (all apps view): *Settings > License testing*: add the
       Gmail address you use on your Android phone (and any helpers), set
       the response to **RESPOND_NORMALLY**, save.
2. [ ] Install the game from the **internal testing** link with that account.
3. [ ] In the game: *Shop* > buy a **pack** and a **bundle**. Google shows a
       test card ("Test card, always approves"); no money is taken.
4. [ ] Check the bananas arrived, the bundle's skin is in the Wardrobe, and
       *Stats > Purchases* lists both.
5. [ ] Uninstall, reinstall, then *Settings > Purchases > Restore*: the bundle
       comes back, the bananas from the pack don't (that's correct).
6. [ ] Try the grown-up question and the monthly limit once.

If a product doesn't show in the Shop: check the ID matches exactly, the
product and its purchase option are Active, and the phone's Play Store account
is a license tester in the test. New products can take a few hours to appear.
