# Canopy Crossing on Google Play: step by step

Rules checked against Google's own help pages on **14 December 2026** (sources in
[`sources.md`](sources.md)). Play Console moves menus around now and then: if a
name below doesn't match, use the search box at the top of Play Console.

**Your choices so far:** a **personal** developer account · **free** to
download, **no ads**, optional **real purchases through Google Play** · made
for **everyone, children included**.

**How long it takes:** about 4 to 5 weeks from start to the public store,
mostly waiting: identity checks (a few days), the closed test Google requires
of new personal accounts (**12 testers for 14 days in a row**), then Google's
review of your production request (usually 7 days or less).

**Cost:** US$25 once. On your first US$1 million of sales a year Google keeps
**15%**: a 10% service fee plus a 5% billing fee for buyers in the EEA, UK, US,
Australia and Japan; elsewhere 15% once you enrol in the 15% service-fee tier
(Play Console asks; without it, 30%).

Legend: 👤 **you** (needs your identity, card or decision) · 🤖 **done by Claude** (ready in this folder or the game).

---

## Step 0 · What to have ready (👤, 15 min)

- [ ] A Google account just for publishing (recommended: not your personal Gmail; it becomes the account owner).
- [ ] A credit or debit card (not prepaid) in your legal name, for the US$25 fee.
- [ ] A government photo ID (passport or driving licence) for identity checks.
- [ ] Your legal address (no PO box) and a bank account in the same country, for getting paid.
- [ ] An Android phone with Android 10 or later (not rooted), with the Play Console app, to verify the account.
- [ ] A **support email** players will see (for example a new Gmail for the game).
- [ ] A **phone number** Google may show on the store page (you sell items, so Google treats you as a *trader* and the EU/UK rules make the number and address public). A separate number (such as a Google Voice or second SIM) keeps your own private.
- [ ] The **developer name** players will see (your name or a studio name like "Aethertek").
- [ ] 12 or more people with Android phones who will test the game for 2 weeks (friends, family, a Discord or Reddit group). Ask early: see [`testing.md`](testing.md).

## Step 1 · Create the developer account (👤, 30 min + a few days of checks)

1. Go to https://play.google.com/console/signup and sign in with the publishing Google account.
2. Choose **Yourself** (personal account). Accept the Developer Distribution Agreement (you must be 18+).
3. Pay the **US$25** registration fee.
4. Create or link a **payments profile**: legal name and address come from it. Use your exact legal name.
5. **Verify your identity** with your government ID when asked (Google may also check that a card in your legal name is valid). This "may take a few days".
6. Verify your **contact email**, **contact phone** and **developer email** with the one-time codes.
7. **Trader status**: new accounts declare it straight away (Play Console > Account details > About you). Because the game sells items, choose **trader**. Google will show your name, address, phone and email on the store page in the EU and UK (from 1 March 2027).
8. **Verify a device**: install the Play Console app on your Android phone, sign in, follow the prompt (about a minute).
9. Developer verification: Google registers new apps automatically in most cases. After you create the app (step 6), check **Home** or the **Android developer verification** page; register the package `com.aethertek.canopycrossing` by hand only if it says so.

## Step 2 · Set up getting paid (👤, 15 min + up to 5 days)

You can't sell anything until this is done.

1. In Play Console open **Setup > Payments profile** (or any "Set up a merchant account" prompt, for example under **Monetize with Play**).
2. Fill in the merchant details: legal name, physical address, bank account (same country), tax details.
3. Google verifies the bank account with a small test deposit or by asking for a bank document: up to 5 days.
4. Fill in the **tax forms** it asks for (for example the US tax interview).
5. Note: the merchant account link can't be changed later, and as a trader your full address is shown on Play.
6. If you sell to Japan, complete Google's Japan authorisation when Play Console asks, or payouts are held.

## Step 3 · Make your upload key and give it to GitHub (👤 + 🤖, 15 min)

Google Play signs the game for players (Play App Signing). You sign each
upload with your own **upload key**. Keep it safe; Google can reset it if
lost, but that takes days. Full guide: [`signing-and-builds.md`](signing-and-builds.md).

1. Make the key on your own computer (not in the repo).
2. Add 3 GitHub secrets: `CANOPY_ANDROID_KEYSTORE_BASE64`, `CANOPY_ANDROID_KEY_ALIAS`, `CANOPY_ANDROID_KEY_PASSWORD`.
3. Back up the `.keystore` file and its password in two safe places.

## Step 4 · Build the Play version (🤖 ready · 👤 press the button, 40 min)

🤖 Done: the game uses real Google Play purchases (Godot Google Play Billing
3.3.0, Play Billing Library 9.1.0), has no ads, shows the privacy policy and
terms in Settings, targets Android 16 (API 36), supports 16 KB memory pages and
is version **1.0.0**. A test bundle was built and checked on 14 Dec 2026 (BILLING and INTERNET
permissions, no advertising ID, billing classes inside, target API 36, 16 KB pages).

1. GitHub > **Actions** > **Canopy Crossing release builds** > **Run workflow**.
2. When it finishes (green), download the **canopy-crossing-android-1.0.0-N** artifact. It has `CanopyCrossing.aab` (upload this to Play) and `CanopyCrossing.apk` (installs directly on a phone).
3. The step "Google Play pre-checks" must say `ANDROID CHECKS OK`.
4. If the log warns it used a **throwaway test key**, the secrets from step 3 are missing: don't upload that build.

## Step 5 · Put the privacy policy and terms online (🤖 done 15 Dec 2026 · 👤 name and email)

Google needs a **public web link** to the privacy policy (not a PDF, no sign-in),
and, because you're a trader, a link to the terms of use.

- 🤖 Ready: `policy/privacy-policy.html` and `policy/terms-of-use.html` (the same text the game shows in Settings).
- 👤 Fill in your developer name and support email first: tell Claude, or set `legal/developer` and `legal/email` under `[canopy]` in `apps/CANOPY-CROSSING/project.godot` and run `python3 tools/legal_pages.py --out ../../CANOPY-CROSSING/google-play/policy`. The game shows the same values.
- 🤖 Live on GitHub Pages (this repo's site, the `gh-pages` branch, folder `canopy-crossing/`):
  - Privacy policy: https://namastegeitz.github.io/Eddie-G/canopy-crossing/privacy-policy.html
  - Terms of use: https://namastegeitz.github.io/Eddie-G/canopy-crossing/terms-of-use.html
- Until you give a name and email, the pages point readers to the developer name and contact email on the game's Google Play page, which Play shows anyway. Once you give them, Claude rebuilds both pages and pushes them to the same links (the links don't change).

## Step 6 · Create the app in Play Console (👤, 10 min)

**Home > Create app**:

| Field | Answer |
|---|---|
| App name | Canopy Crossing |
| Default language | English (United States), or English (United Kingdom) |
| App or game | **Game** |
| Free or paid | **Free** |
| Declarations | Tick the Developer Program Policies and US export laws boxes |

## Step 7 · Fill in "App content" (👤, 45 min, answers ready 🤖)

**Monitor and improve > Policy and programs > App content** (older menus:
**Policy > App content**). Every answer is in
[`app-content-answers.md`](app-content-answers.md):

- [ ] Privacy policy (the link from step 5)
- [ ] App access: all features available without special access
- [ ] Ads: **No, my app does not contain ads**
- [ ] Content rating (IARC questionnaire)
- [ ] Target audience and content: all age groups, including under 13 (brings the Families policy)
- [ ] Data safety
- [ ] Advertising ID: No
- [ ] Government apps, financial features, health, news: No / none
- [ ] Terms of service link (trader)
- [ ] AI-generated content labels on store graphics, if Play asks

## Step 8 · Store listing and graphics (👤 paste, 20 min · 🤖 ready)

**Grow users > Store presence > Store listings > Main store listing**: paste the
text from [`store-listing.md`](store-listing.md) and upload the pictures in
[`graphics/`](graphics/). Then **Store settings**: category **Arcade**, tags,
contact email (and website, phone if you like).

## Step 9 · Internal testing and in-app products (👤, 1 to 2 hours)

The products can only be created after a build with Play Billing is uploaded,
so internal testing comes first.

1. **Test and release > Testing > Internal testing > Create new release.**
2. When asked, accept **Play App Signing** (Google holds the app signing key; your upload key from step 3 signs uploads).
3. Upload `CanopyCrossing.aab`. Release name: `1.0.0 (N)`. Release notes: from [`store-listing.md`](store-listing.md). Save, review, **roll out to internal testing**.
4. **Testers** tab: create an email list with your own Google account (and a few others), copy the **opt-in link**, open it on your phone and install from Play.
5. **Settings > License testing** (in Play Console's main settings): add the same Google accounts. License testers buy with test cards: no money moves.
6. **Monetize with Play > Products > One-time products**: create the **35 products** in [`in-app-products.md`](in-app-products.md) (exact IDs matter: the game looks them up by ID). Each one needs one **Buy** purchase option with a price, then **Activate**.
7. On the phone: open the game > Store. Prices show in your currency. Buy a map pack and a Diamond pack with the test card ("Test card, always approves"), check they unlock, then **Settings > Restore purchases**, uninstall, reinstall, restore again. Try "Test card, always declines" and a slow test card (pending) too.

## Step 10 · Closed test: 12 testers for 14 days (👤, 2+ weeks)

Required for personal accounts made after 13 Nov 2023. Details, the invite
message and the feedback questions: [`testing.md`](testing.md).

1. **Test and release > Testing > Closed testing > Create track** (or use "Alpha").
2. Testers: a **Google Group** (easiest) or an email list. Add **at least 12, better 15 to 20** (people drop out; Google counts those who stay opted in for all 14 days).
3. Countries: the ones you plan to launch in. Upload the same `.aab` (or a newer one), roll out.
4. Send testers the opt-in link. They must **opt in and install from Play**, and keep it installed for 14 days. Ask them to play a few times a week and send feedback.
5. Fix what they find: a new build (higher build number, Actions does this) goes to the same track.
6. The Dashboard shows the count of opted-in testers and the days.

## Step 11 · Apply for production (👤, 30 min + about 7 days)

When the Dashboard shows 12+ testers for 14 days, **Dashboard > Apply for
production**. Draft answers for every question: [`testing.md`](testing.md#production-application-answers).
Google may ask for more testing if too few testers stayed or they barely played.

## Step 12 · Release to everyone (👤, 20 min)

1. **Test and release > Production > Countries/regions**: add countries.
2. **Create new release**: promote the tested build (or upload the newest), release notes, **Review release** > **Start rollout to Production**.
3. For the very first release the whole app is reviewed (from a few hours to 7 days). Updates later can use a **staged rollout** (5% > 20% > 50% > 100%, see `apps/CANOPY-CROSSING/store-kit/release-plan.md`).
4. Before launch: add the next Expedition seasons (see [`in-app-products.md`](in-app-products.md#the-expedition-pass)).

## After launch

See [`after-launch.md`](after-launch.md): updates, deadlines (16 KB pages
and trader status 1 Feb 2027, memory limits 15 Feb 2027), seasons, reviews,
refunds.
