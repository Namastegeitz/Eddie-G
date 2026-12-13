# Hint packs: in-app purchase setup (1.5.0)

Alien Protocol 1.5.0 sells three **consumable** hint packs in the Supply Drop (the "+" next to Hint).
The game reads prices from the store, so the amounts below are what you type into Google Play and
App Store Connect; players see their own currency.

| Product ID (same on both stores) | Type | What the player gets | Price to set (USD) | Name / short description |
|---|---|---|---|---|
| `hints_3` | Consumable | 3 hints in the Hint Bank | **$1.99** | 3 hints · "3 hints for any puzzle. They never expire." |
| `hints_5` | Consumable | 5 hints | **$2.99** | 5 hints · "5 hints for any puzzle. They never expire." |
| `hints_10` | Consumable | 10 hints ("Best value" in the game) | **$4.99** | 10 hints · "10 hints for any puzzle. They never expire." |

How it works in the app (`game/src/platform/billing.js`): RevenueCat confirms each purchase with the
store, the game adds the hints to the Hint Bank once (a ledger of transaction IDs blocks double
grants), and RevenueCat then consumes (Android) or finishes (iOS) the purchase so the pack can be
bought again. Pending payments arrive when they clear, even days later at the next launch.
Web and desktop builds sell nothing. No key in the build = no paid packs on that platform (free hints
and ad hints still work), so nothing breaks if you ship before this is set up.

Do the steps in this order: **1 Google Play → 2 App Store → 3 RevenueCat → 4 keys → 5 forms → 6 test.**

---

## 1. Google Play Console

1. **Payments profile.** Play Console → Settings → Payments profile. A personal account can sell;
   it needs a payments (merchant) profile with your bank details. Without it the Products page stays locked.
2. **Upload a build that contains billing first.** Google only lets you create in-app products after a
   bundle with the Billing Library is uploaded to any track. Upload the 1.5.0 `.aab` (versionCode 6) to
   **Internal testing** (Release → Testing → Internal testing → Create new release). It carries
   `com.android.vending.BILLING` and Play Billing Library 9.1.0 (from RevenueCat 11.5.0).
3. **Create the three products.** Monetize with Play → Products → **One-time products** → Create:
   - Product ID `hints_3` (it can never be changed or reused), name "3 hints", description from the table.
   - Purchase option: "Buy", price **$1.99** (Set price → USD 1.99 → let Play convert the other countries).
   - Save, then **Activate**.
   Repeat for `hints_5` ($2.99) and `hints_10` ($4.99).
4. **License testers.** Settings (left menu, under the developer account) → **License testing** → add the
   Gmail address of every phone you test on, "License response: RESPOND_NORMALLY". Testers pay nothing:
   Google offers test cards ("Test card, always approves", "always declines", "slow test card, approves
   after a few minutes" for a **pending** payment, "slow test card, declines after a few minutes").
   The tester must also be on the internal-testing list and have opened the opt-in link.
5. **Service account for RevenueCat** (RevenueCat must be able to check purchases, or Google refunds
   them after 3 days because they are never acknowledged):
   Google Cloud console (same project as Play) → enable **Google Play Android Developer API** →
   IAM → Service accounts → create one (no roles) → Keys → Add key → JSON (download it; it is a
   secret: keep it out of the repository). Play Console → Users and permissions → Invite new users →
   the service account's email → App permissions: Alien Protocol → **View app information**,
   **View financial data**, **Manage orders and subscriptions**. Upload the JSON in RevenueCat (step 3).
   Google can take up to 36 hours to accept new credentials: do this a day before testing.

## 2. App Store Connect

1. **Paid Apps agreement.** Business → Agreements: accept **Paid Apps**, fill in banking and tax.
   Until it is active, products show "Missing metadata" and can't be bought, not even in sandbox.
2. **Create the products.** Apps → Alien Protocol → Monetization → **In-App Purchases** → "+":
   - Type **Consumable**, Reference name "3 hints", Product ID `hints_3`.
   - Price schedule: **$1.99** (USD base; Apple fills in the other storefronts).
   - Availability: all countries. App Store localization (English): display name "3 hints",
     description from the table.
   - Review information: a screenshot of the Supply Drop (`npm run test:visual` makes one, or take
     it in the simulator/TestFlight) and a note: "Tap Hint four times in any puzzle, or the + next to
     Hint, to open the Supply Drop."
   Repeat for `hints_5` ($2.99) and `hints_10` ($4.99).
3. **First purchases go with an app version.** On the 1.5.0 version page, section "In-App Purchases
   and Subscriptions", select all three before you submit for review.
4. **In-App Purchase capability.** Already on: the Xcode project enables it (`SystemCapabilities` →
   `com.apple.InAppPurchase`), and App IDs have it by default. Codemagic's automatic signing needs no change.
5. **Sandbox testers.** Users and Access → Sandbox → Test accounts → "+" (use an email address that is
   not an Apple Account yet). On the iPhone: Settings → Developer (or App Store) → Sandbox Apple
   Account → sign in. TestFlight builds also buy for free with your own account.
   For a **pending** test: in the sandbox account settings turn on **Ask to Buy** (or "interrupted
   purchases") and approve it later.
6. **In-App Purchase key for RevenueCat.** Users and Access → Integrations → **In-App Purchase** →
   generate a key, download the `.p8` once (a secret: keep it out of the repository), note the
   Key ID and the Issuer ID. Upload them in RevenueCat (step 3).

## 3. RevenueCat dashboard (app.revenuecat.com)

The free plan covers a game this size (RevenueCat is free up to a monthly revenue threshold; check
their pricing page). No backend of ours is involved.

1. Sign up → create project **Alien Protocol**.
2. **Apps** → add **Google Play** app: package `com.eddieg.aliensudoku`, upload the service-account JSON
   from step 1.5. Add **App Store** app: bundle ID `com.eddieg.aliensudoku`, upload the In-App Purchase
   key (`.p8`, Key ID, Issuer ID) from step 2.6.
3. **Products** → New → for each store add `hints_3`, `hints_5`, `hints_10` (or "Import" them) and set
   the type to **Consumable**. This matters: RevenueCat consumes/finishes only products it treats as
   consumable, and a non-consumable pack could be bought only once.
4. Entitlements and Offerings: **not needed** (hint packs unlock nothing permanent; the game loads the
   three products by ID).
5. **API keys** (Project settings → API keys): copy the **public** app-specific SDK keys:
   Android `goog_…`, iOS `appl_…`. Never use the secret `sk_…` key in the app.

## 4. Put the keys in the builds

- Local builds: `ALIEN-SUDOKU/game/.env` (git-ignored), from `.env.example`:
  `VITE_REVENUECAT_ANDROID_KEY=goog_…` and `VITE_REVENUECAT_IOS_KEY=appl_…`
- Codemagic: environment group **alien-sudoku** → add the same two variables, then turn on the
  `groups:` lines in `codemagic.yaml` (already explained at the top of that file).
- The public keys are not passwords, but they stay out of the source code so another build of the
  code can't report purchases into your RevenueCat project.

## 5. Store forms that change because of purchases

**Google Play → App content → Data safety** (update the form you filled from
`google-play-and-admob.md` §5.6). Add one row and one purpose:

| Data type | Collected | Shared | Optional? | Purposes |
|---|---|---|---|---|
| **Financial info → Purchase history** (new) | Yes | No (RevenueCat processes it for us as a service provider) | Required | App functionality; Analytics (sales totals in RevenueCat) |
| **Device or other IDs** (already declared for ads) | Yes | Yes | Required | add **App functionality** (the random installation ID RevenueCat uses) |

Everything stays **encrypted in transit**; still no account creation. The game does not call
RevenueCat's `collectDeviceIdentifiers` or set attributes, so no advertising ID goes to RevenueCat.
I could not open RevenueCat's own disclosure pages from this environment (their site is blocked
here): before you submit, compare with "Google Play's Data Safety" and "Apple App Privacy" in
RevenueCat's documentation and add anything they list that is missing above.

**App Store Connect → App Privacy** (edit, then publish with 1.5.0):
- **Purchases → Purchase History**: collected; used for **App Functionality** and **Analytics**;
  **not** used for tracking. Linked to the user: **No** (anonymous installation ID, no account).
- Identifiers: unchanged (Device ID from AdMob stays as it is).
- RevenueCat's SDK ships its own privacy manifest, so `PrivacyInfo.xcprivacy` needs no edit.

**Content rating.**
- Google Play: Policy → App content → **Content rating** → start a new questionnaire (or edit) and answer
  **Yes** to "Does the app allow users to purchase digital goods?" (in-app purchases). The rating itself
  doesn't change; the listing will show "In-app purchases" next to "Contains ads".
- Apple: no age-rating question changes; the App Store adds "In-App Purchases" to the listing by itself.

**Listing text.** If the description says "free", keep "free to play" and don't promise "no purchases".
Apple's rule for consumables: no "Restore purchases" button is required (only for non-consumables and
subscriptions), and the hints never expire, which the product descriptions say.

**Privacy policy.** Updated in 1.5.0 (`game/src/data/privacy-policy.md`, section "Purchases"): republish
the website (`node tools/build-site.mjs`, gh-pages `/alien-sudoku/`) so the public page matches the app.

## 6. Test before you release

Use the manual test list in `UPGRADE_REPORT.md` → "1.5.0 — Hints" → "Manual tests for you":
each pack as a license tester, a pending payment, a cancelled purchase, airplane mode, and a rewarded
ad on a Samsung phone with gesture navigation. Only then promote the build to production, with your go.

---

### Not done (optional items from the prompt)

- **Firebase Analytics events** (`hint_used`, `shop_opened`, `pack_bought`, `ad_hint_earned`,
  `ad_closed_early`): the game calls `track()` at each of these moments (`game/src/platform/analytics.js`),
  but it sends nothing, because the privacy policy and your earlier choice say "no analytics". To turn
  them on: add `@capacitor-firebase/analytics`, call `FirebaseAnalytics.logEvent` inside `track()`,
  then update the privacy policy (new "Analytics" section), the Data safety form (App activity → App
  interactions: Analytics) and the App Privacy label (Usage Data → Product Interaction: Analytics).
- **Hint Bank on RevenueCat's side (virtual currency)**: spending a RevenueCat virtual currency has to
  happen from a server with the secret API key; the app has no server, and putting the secret key in
  the app would let anyone give themselves hints. The Hint Bank stays on the device (kept through
  "Reset all progress", lost on uninstall). If you add a small server later, this can move.
