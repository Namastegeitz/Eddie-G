# Monkey See, Monkey Do · Google Play kit

Everything needed to put the game on Google Play, in the order you'll need it.
Prepared on **14 December 2026** from Google's current rules (sources at the
bottom). Google changes Play Console often: if a button has moved, use the
search box at the top of Play Console.

## What's in this folder

| Folder | What it's for | Ready? |
|---|---|---|
| [01-account](01-account/README.md) | Creating your Google Play developer account, identity checks, trader status, payments | Guide ready; **you** do the sign-up |
| [02-app-bundle](02-app-bundle/README.md) | The Android app file (.aab) you upload, and how it's signed | Built, checked and **signed with your upload key**: ready to upload |
| [03-store-listing](03-store-listing/README.md) | App name, short and full description, release notes, category, contact details | Ready to paste |
| [04-graphics](04-graphics/README.md) | App icon, feature graphic, phone and tablet screenshots, screenshot captions | Ready to upload |
| [05-app-content](05-app-content/README.md) | Every "App content" question Google asks (privacy, ads, ratings, ages, Data safety...) with the answer to pick | Ready |
| [06-in-app-products](06-in-app-products/README.md) | The 26 Shop products to create, and how to test purchases for free | Ready (typed in by hand: Google removed file import) |
| [07-testing](07-testing/README.md) | Internal test, the required 14-day closed test with 12+ testers, tester messages, the production access application | Ready; **you** recruit testers |
| [08-release](08-release/README.md) | Going live, staged rollout, what to watch after launch, next updates | Ready |
| [sources.md](sources.md) | Every Google page this kit is based on, with dates | |

## What only you can do

- Create the developer account (it needs your legal name, ID, phone, a card
  for the $25 fee, and an Android phone for a one-minute check).
- Decide your **trader status** (read [01-account](01-account/README.md) first:
  it decides what Google shows publicly about you).
- Your **support email** is set: your usual address (your choice), shown on
  the store page and the support and terms pages.
- Keep the **upload key** safe: save the key file and its password (sent to
  you privately in the chat) in two places (see [02-app-bundle](02-app-bundle/README.md)).
- Find **12 or more testers** with Android phones and keep them in the test for
  14 days in a row.
- Press the buttons that submit things to Google.

## How long it takes

| When | What |
|---|---|
| Day 0 | Create the account; Google checks your identity (usually a few days) |
| Day 1-2 | Set up the app, upload to **internal testing**, try it on your own phone, create the Shop products, test a purchase |
| Day 2-3 | Start the **closed test** and invite 15-20 testers (12 is the minimum, extras cover drop-outs) |
| Day 17 or later | After 14 full days with 12+ testers opted in: **apply for production access** |
| + up to about 7 days | Google reviews the application, then the first production release |

About **3-4 weeks** from sign-up to the game being live, mostly the 14-day test.

## Costs

- **$25 once** for the developer account.
- Google keeps a service fee on each Shop purchase. The rates have been
  changing in some countries during 2025-2026 (court cases in the US, new rules
  in Europe), so check Google's current "Service fees" page in Play Console
  Help when you set up the payments profile. Nothing else to pay.

## Step by step

1. [ ] **Account.** Follow [01-account](01-account/README.md): sign up, verify
       your identity, phone and Android device, declare trader status, set up
       the payments profile (bank account and tax form).
2. [ ] **Create the app** in Play Console: name *Monkey See, Monkey Do*,
       default language English (United States), **Game**, **Free**. Tick the
       declarations (Developer Program Policies, US export laws).
3. [ ] **App content** (left menu: *Monitor and improve > Policy and programs >
       App content*): answer every section using
       [05-app-content](05-app-content/README.md).
4. [ ] **Store listing** (*Grow users > Store presence > Main store listing*):
       paste the text from [03-store-listing](03-store-listing/README.md) and
       upload everything from [04-graphics](04-graphics/README.md).
5. [ ] **Store settings**: category *Music*, tags, contact email, website (in
       [03-store-listing](03-store-listing/README.md)).
6. [ ] **Internal testing**: upload the signed bundle from
       [02-app-bundle](02-app-bundle/README.md), add yourself, install it from
       the test link and play a few levels and Your Move!.
7. [ ] **Shop products**: create the 26 products from
       [06-in-app-products](06-in-app-products/README.md), add yourself as a
       license tester, buy something in the internal test (no real charge),
       then Restore.
8. [ ] **Closed testing**: set it up and invite testers with the messages in
       [07-testing](07-testing/README.md). Start a calendar note for day 14.
9. [ ] **Apply for production access** with the draft answers in
       [07-testing](07-testing/production-access-answers.md) (fill in what
       actually happened in the test).
10. [ ] **Release to production** with a staged rollout:
        [08-release](08-release/README.md).

## Decisions for you

| Decision | Options | Suggestion |
|---|---|---|
| Account type | **Personal** (you as a person) or **Organization** (a business, needs a free D-U-N-S number) | Personal is quickest. Organization if you have, or want, a business: its address is shown instead of yours, and Google's 14-day/12-tester rule is written for personal accounts only |
| Trader status | Trader (selling, including in-app purchases) or non-trader | Probably **trader**, because the game sells Shop items. Your call: see [01-account](01-account/README.md) |
| Support email | Any address you check | **Done:** your usual address (14 Dec). It will be public, so expect a little spam |
| Upload key | Claude makes it here and signs the bundle, or you make it on your computer | **Done:** Claude made it and signed the bundle (14 Dec); keep the key safe |
| Countries | All, or a shorter list | All countries (leave out Japan if Google asks for the extra Japan payments authorization and you'd rather skip it) |
| Target ages | Which age groups the game is for | All ages, as planned: the game already meets the Families policy |

## Good to know before you start

- **Trader details become public.** If you declare yourself a trader on a
  personal account, Google shows your **phone number and address** on the
  store page to everyone from **1 March 2027** (and your developer name
  replaces "Google" in "Offered by" in Europe and the UK). An organization
  account shows the business's details instead.
- **Kids and families.** Because the game is for all ages (children
  included), Google's Families policy applies. The game is built for it: no
  ads, no accounts, no data collected, no advertising ID, a grown-up question
  before every purchase, and the crash-report tool is left out of the Android
  app (it stays off until you set it up, see
  [05-app-content](05-app-content/README.md)).
- **US age laws.** Texas (now), and California and Brazil (from January 2027)
  have new app-store age rules. Google handles the age checks; using Google's
  Age Signals tool in the app is optional. Ask a lawyer whether any of these
  laws asks more of you, as planned earlier. Notes in
  [05-app-content](05-app-content/README.md).
- **New quality rules from 15 February 2027.** Google will watch memory use
  (and code size, which doesn't affect this small app). Keep an eye on Android
  vitals after launch: [08-release](08-release/README.md).

## Keeping this folder up to date

The text, graphics, product list and app bundle are copied in from the game's
project folder (`apps/monkey-see-monkey-do`). After changing the game, rebuild
and refresh this folder:

```
cd apps/monkey-see-monkey-do
node scripts/set_version.mjs 1.1.1          # new version, build number + 1
cd mobile && npm run android:release && cd ..
node scripts/make_play_folder.mjs
```
