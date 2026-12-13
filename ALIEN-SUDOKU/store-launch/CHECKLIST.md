# Alien Protocol: launch checklist

Made 2026-12-13 from the Go Live steps (`go-live/steps.mjs`, rebuild with `node go-live/checklist.mjs`).

## Start here (Android phone)

1. Open the Go Live page on your Android phone: https://claude.ai/artifact/UCgq13s1wsroUotYYzM4hQ . It opens in the Claude app (signed in with the same account) and starts where you left off. Press Start or Continue.
2. Every step below has its own link that opens that exact screen. The page has the buttons to the right pages, the text to copy, and boxes you can tick.
3. When a step says "Send Claude", tap Send to Claude on that screen. It wakes your Claude chat (https://claude.ai/code/session_01QbbmFKRNJTBH2f6MDSenmD), Claude does its part, and the answer shows up on the page.
4. Never type a password, key file or .p8 on the page. Attach those in the Claude chat only.

## Waiting on you now

- [ ] **R1** Make the support Gmail and send it to Claude (you are on this step). [Open R1](https://claude.ai/artifact/UCgq13s1wsroUotYYzM4hQ#r1)
- [ ] **R2** Attach alien-sudoku-upload.jks in the Claude chat and type its password there. Claude signs Alien Protocol 1.5.0 (versionCode 6) and sends you the Google Play upload file. [Open R2](https://claude.ai/artifact/UCgq13s1wsroUotYYzM4hQ#r2)
- [ ] **G1** Start the Play Console account ($25). Google's ID check takes a few days. [Open G1](https://claude.ai/artifact/UCgq13s1wsroUotYYzM4hQ#g1)
- [ ] **A1** Start the Apple Developer Program ($99 a year). Apple's check takes 1 to 2 days. Both stores can run side by side. [Open A1](https://claude.ai/artifact/UCgq13s1wsroUotYYzM4hQ#a1)

## Get ready (Both stores need these first)

### [ ] R1. Make the support Gmail

*10 min · phone or computer* · [Open R1 on the Go Live page](https://claude.ai/artifact/UCgq13s1wsroUotYYzM4hQ#r1)

Both stores show a support email to players. A separate Gmail keeps your own inbox private.

- Create a Google account: https://accounts.google.com/signup
- Turn on 2-Step Verification: https://myaccount.google.com/signinoptions/two-step-verification

- [ ] Create a new Google account, for example aliensudoku.help@gmail.com (any free name works).
- [ ] Turn on 2-Step Verification for it.
- [ ] Type the new address below and send it to Claude.

**Send Claude:** "Go Live R1 done. Support email: [Support email]"

**Claude then:** Puts the address in the game (Settings > Send feedback), the privacy policy, the support page and all store text, then updates the website.

### [ ] R2. Keep the Android upload key and file safe

*5 min · phone or computer* · [Open R2 on the Go Live page](https://claude.ai/artifact/UCgq13s1wsroUotYYzM4hQ#r2)

Every Google Play update must be signed with the same upload key. Claude sent you the key and the 1.4.0 upload file in your chat. Version 1.5.0 (hints and hint packs) is signed with it too.

- Open your Claude chat: https://claude.ai/code/session_01QbbmFKRNJTBH2f6MDSenmD

- [ ] In your Claude chat, find AlienSudoku-1.4.0-play.aab (sent Dec 3) and save it to your phone's Downloads or Google Drive.
- [ ] Find alien-sudoku-upload.jks and its password note. Save both in a password manager or a private cloud folder.
- [ ] Can't find the key? Tell Claude now. Nothing is uploaded yet, so a new key is still fine.
- [ ] For 1.5.0: attach alien-sudoku-upload.jks in your Claude chat and type its password there (not on this page). Claude signs AlienProtocol-1.5.0-play.aab and sends it back.

**Send Claude:** "Go Live R2: I have the upload key saved and attached it in the chat for 1.5.0. (Or: I can't find the key.)"

**Claude then:** Signs 1.5.0 as soon as the key is back in the chat, and every later update the same way.

### [ ] R3. Crash reports: Sentry (free)

> **Mostly done (Dec 13, 2026):** Claude created project `alien-sudoku` in your Sentry organization
> (aethertek) through the Sentry connector and turned crash reports on in the builds. **Left for you:**
> the last box below (Prevent Storing of IP Addresses), at
> https://aethertek.sentry.io/settings/projects/alien-sudoku/security-and-privacy/

*10 min · phone or computer · optional* · [Open R3 on the Go Live page](https://claude.ai/artifact/UCgq13s1wsroUotYYzM4hQ#r3)

Tells you when the game crashes on someone's phone, PC or browser. Optional, do it any time.

- Sign up at Sentry: https://sentry.io/signup/

- [ ] Sign up (plan: Developer, free).
- [ ] Create project → platform Capacitor (or Browser JavaScript) → name alien-sudoku.
- [ ] Copy the DSN it shows (https://…@o….ingest.sentry.io/…). It isn't a secret.
- [ ] Project Settings → Security & Privacy → turn on Prevent Storing of IP Addresses (the privacy policy promises this).

**Send Claude:** "Go Live R3 done. Sentry DSN: [Sentry DSN]"

**Claude then:** Turns crash reports on in the next build.

### [ ] R4. Crash reports and switches: Firebase (free)

*15 min · on a computer · optional* · [Open R4 on the Go Live page](https://claude.ai/artifact/UCgq13s1wsroUotYYzM4hQ#r4)

Crashlytics on phones, and Remote Config switches that can turn ads or the new sky off without an update. Optional.

- Open Firebase: https://console.firebase.google.com/

- [ ] Create a project named Alien Protocol. Google Analytics: off. Free Spark plan.
- [ ] Add app → Android → package com.eddieg.aliensudoku → Register → download google-services.json.
- [ ] Add app → iOS → bundle ID com.eddieg.aliensudoku → Register → download GoogleService-Info.plist.
- [ ] Left menu → Crashlytics → Enable.
- [ ] Attach both downloaded files in your Claude chat (not here).

**Send Claude:** "Go Live R4 done. I attached google-services.json and GoogleService-Info.plist in the chat."

**Claude then:** Keeps the files out of the public repository and turns both on in the next build.


## Google Play (Android · about 3 to 4 weeks)

### [ ] G1. Create your Play Console account

*20 min · $25 once · on your phone* · [Open G1 on the Go Live page](https://claude.ai/artifact/UCgq13s1wsroUotYYzM4hQ#g1)

Your developer account. Google checks your ID, which takes a few days, so start early.

- Play Console sign-up: https://play.google.com/console/signup
- Play Console app: https://play.google.com/store/apps/details?id=com.google.android.apps.playconsole

- [ ] Sign in with your main Google account (not the support Gmail).
- [ ] Choose Yourself (personal account).
- [ ] Developer name: Eddie G. Legal name and address: your real ones (kept private).
- [ ] Verify your contact email and phone with the codes they send.
- [ ] Developer email (public): the support Gmail from R1.
- [ ] Pay the $25 fee.
- [ ] Upload a photo of your ID when asked.
- [ ] Install the Play Console app on your phone, sign in, tap Verify.

**Claude then:** Nothing to do yet. You can start G2 while the ID check runs.

**Wait:** Google is checking your ID, usually about 3 days.

### [ ] G2. Create the app

*5 min · phone or computer* · after G1 · [Open G2 on the Go Live page](https://claude.ai/artifact/UCgq13s1wsroUotYYzM4hQ#g2)

Reserves Alien Protocol and the package name com.eddieg.aliensudoku in your account.

- Open Play Console: https://play.google.com/console/ (Home → All apps → Create app)

- [ ] Tap Create app.
- [ ] App name: Alien Protocol: Sudoku · Default language: English (United States) · App or game: Game · Free.
- [ ] Package name (if asked): com.eddieg.aliensudoku. It must match the app file and can never change.
- [ ] Tick all three declarations (Developer Program Policies, Play App Signing, US export laws) → Create app.
- [ ] You land on the app's Dashboard. Copy that page's address from the browser bar and paste it below. Every later Google step then opens the exact page.

**Claude then:** Uses the address only to build your links here. It is not a password.

### [ ] G3. Upload 1.5.0 to internal testing

*15 min · phone or computer* · after G2, R2 · [Open G3 on the Go Live page](https://claude.ai/artifact/UCgq13s1wsroUotYYzM4hQ#g3)

Puts the real game on your own phone through Google Play before anyone else sees it.

- Internal testing: https://play.google.com/console/ (Test and release → Testing → Internal testing)
- Open your Claude chat: https://claude.ai/code/session_01QbbmFKRNJTBH2f6MDSenmD

- [ ] Create new release.
- [ ] If asked about app signing: Use Google-generated key (Play App Signing).
- [ ] Upload AlienProtocol-1.5.0-play.aab from your chat (see R2). Not there yet? 1.4.0 works for a first look; upload 1.5.0 later the same way.
- [ ] Release name 1.5.0. Release notes: First internal test.
- [ ] Save → Review release → Start rollout to Internal testing.
- [ ] Testers tab: create an email list with your own Google account → Save.
- [ ] Copy the join link, open it on your Android phone, accept, install from Play.

**Send Claude:** "Go Live G3 done. Installed from Play on my phone. Notes: "

**Claude then:** Fixes anything that looks wrong on your phone.

### [ ] G4. Answer the App content forms

*30 min · on a computer* · after G2 · [Open G4 on the Go Live page](https://claude.ai/artifact/UCgq13s1wsroUotYYzM4hQ#g4)

Google won't release an app until every form is filled. These answers match what the game does.

- App dashboard (setup tasks): https://play.google.com/console/ (Policy and programs → App content)

- [ ] Privacy policy: paste the address below.
- [ ] App access: All functionality is available without special access.
- [ ] Ads: Yes, my app contains ads.
- [ ] Content rating: category Game. Scary content: Yes, mild cartoon (non-realistic monsters). Digital purchases (in-app purchases): Yes. Everything else No.
- [ ] Target audience: tick 13-15, 16-17 and 18+ only. "Could the listing appeal to children?" Yes (cute art). Accept "Not designed for children".
- [ ] Data safety: collects and shares data Yes, encrypted Yes, no accounts, deletion request No. Approximate location, App interactions, Device or other IDs: collected and shared, required, for Advertising, Analytics, Fraud prevention. Crash logs and Diagnostics: collected and shared, required, for App functionality, Analytics, Fraud prevention. Financial info → Purchase history: collected, not shared, required, for App functionality and Analytics. Device or other IDs: also tick App functionality.
- [ ] Advertising ID: Yes, for Advertising, Analytics, Fraud prevention.
- [ ] Government, financial, health, news: No to all.

**Claude then:** If a form asks something not covered here, send Claude a screenshot through Ask Claude below.

### [ ] G5. Fill in the store listing

*20 min · phone or computer* · after G2 · [Open G5 on the Go Live page](https://claude.ai/artifact/UCgq13s1wsroUotYYzM4hQ#g5)

The page players see: text, icon, feature graphic and screenshots, all ready to copy and download.

- Main store listing: https://play.google.com/console/ (Grow users → Store presence → Main store listing)
- Play kit: every image to download: https://namastegeitz.github.io/Eddie-G/alien-sudoku/play-kit/
- All Google images in one zip: https://namastegeitz.github.io/Eddie-G/alien-sudoku/play-kit/files/alien-sudoku-google-play-images.zip

- [ ] Paste the name, short and full description below.
- [ ] App icon: app-icon-512.png. Feature graphic: feature-graphic-1024x500.jpg.
- [ ] Phone screenshots: the 7 phone-… files. 10-inch tablet: the 7 tablet-… files.
- [ ] Category: Game → Puzzle. Contact email: the support Gmail. Website: below.
- [ ] Save.

### [ ] G6. Set up AdMob (the ads that pay you)

*30 min · on a computer* · [Open G6 on the Go Live page](https://claude.ai/artifact/UCgq13s1wsroUotYYzM4hQ#g6)

Until this is done the game shows Google's test ads, which pay nothing.

- Open AdMob: https://admob.google.com/home/

- [ ] Sign up with your main Google account as an Individual (can't change later).
- [ ] Apps → Add app → Android → listed on a store? No → name Alien Protocol → Add.
- [ ] Create 3 ad units: Banner, Interstitial, Rewarded (defaults are fine).
- [ ] Privacy & messaging → GDPR → Create message (default options) → Publish.
- [ ] Then US states regulations message, with All current and future supported US states.
- [ ] Blocking controls → Content → Maximum ad content rating: PG.
- [ ] Type the 4 IDs below and send them to Claude. Never tap your own live ads.

**Send Claude:** "Go Live G6 done. Android App ID [Android App ID], banner [Banner unit ID], interstitial [Interstitial unit ID], rewarded [Rewarded unit ID]."

**Claude then:** Builds the next update (versionCode 7) with your real ads and sends you the new upload file. It needs the upload key from R2 for that.

### [ ] G6b. Hint packs: in-app products

*45 min · on a computer · optional* · after G3 · [Open G6b on the Go Live page](https://claude.ai/artifact/UCgq13s1wsroUotYYzM4hQ#g6b)

Lets players buy 3, 5 or 10 hints ($1.99, $2.99, $4.99). Optional: until it is done the game simply hides the packs; free and ad hints still work.

- The full guide (every click): https://github.com/Namastegeitz/Eddie-G/tree/claude/peaceful-carson-qmcyku/ALIEN-SUDOKU/store-launch/iap-setup.md
- Payments profile: https://play.google.com/console/ (Settings → Payments profile)
- One-time products: https://play.google.com/console/ (Monetize with Play → Products → One-time products)
- Google Play Android Developer API: https://console.cloud.google.com/apis/library/androidpublisher.googleapis.com
- Service accounts: https://console.cloud.google.com/iam-admin/serviceaccounts
- RevenueCat: https://app.revenuecat.com/

- [ ] Settings → Payments profile: set it up with your bank details (a personal account can sell).
- [ ] Needs a build with billing uploaded first: 1.5.0 from G3.
- [ ] One-time products → Create: ID hints_3, name 3 hints, price $1.99 → Save → Activate. Then hints_5 at $2.99 and hints_10 at $4.99.
- [ ] Settings → License testing: add your own Gmail (RESPOND_NORMALLY). Your test buys then cost nothing.
- [ ] Google Cloud: turn on the Google Play Android Developer API, make a service account, download its JSON key. Keep the JSON private.
- [ ] Play Console → Users and permissions → invite the service account email: View app information, View financial data, Manage orders and subscriptions.
- [ ] RevenueCat: sign up (free) → project Alien Protocol → add a Google Play app com.eddieg.aliensudoku → upload the JSON.
- [ ] RevenueCat → Products: add hints_3, hints_5, hints_10, type Consumable (important).
- [ ] RevenueCat → API keys: copy the public Android key (starts goog_) below. Never the secret sk_ key.

**Send Claude:** "Go Live G6b done. RevenueCat Android key [RevenueCat public Android key]"

**Claude then:** Puts the key into the next Android build, then gives you a short test list (each pack, a pending payment, a cancel, airplane mode).

### [ ] G7. Run the 14-day closed test

*30 min, then 14 days · phone or computer* · after G3, G4, G5 · [Open G7 on the Go Live page](https://claude.ai/artifact/UCgq13s1wsroUotYYzM4hQ#g7)

New personal accounts must have 12 or more testers opted in for 14 days in a row before going public.

- Create a Google Group: https://groups.google.com/my-groups
- App dashboard (closed test): https://play.google.com/console/ (Test and release → Testing → Closed testing)

- [ ] Create a Google Group, e.g. alien-sudoku-testers, and invite 15 to 20 people with Android phones.
- [ ] Closed testing → Create track (or use Alpha) → Testers: add the group's email.
- [ ] Create new release with the newest upload file from Claude → countries: all → roll out.
- [ ] Send testers the join link and the message below.
- [ ] Tap "Start the 14-day clock" below on the day 12 or more have joined.

**Send Claude:** "Go Live G7: closed test started. Tester notes so far: "

**Claude then:** Ships an update during the test from your testers' notes (Google likes to see that).

**Clock:** Closed test, 14 days (the page counts down).

### [ ] G8. Apply for production and release

*30 min, then up to 7 days · on a computer* · after G7 · [Open G8 on the Go Live page](https://claude.ai/artifact/UCgq13s1wsroUotYYzM4hQ#g8)

After the 14 days, Google asks a few questions about your test, then reviews the app.

- Dashboard → Apply for production: https://play.google.com/console/ (Dashboard → Apply for production)
- Production track: https://play.google.com/console/ (Test and release → Production)

- [ ] Dashboard → Apply for production. Paste the answers Claude drafts for you.
- [ ] When approved: Production → Create new release → newest upload file → countries → Send for review.
- [ ] Trader status (due Feb 1, 2027): an app with ads counts as trading. It shows a contact address and phone on the listing; a PO box or second number keeps yours private.

**Send Claude:** "Go Live G8: please draft my production-access answers. Test notes: "

**Claude then:** Drafts the three production-access answers from your test notes.

**Wait:** Google is reviewing, usually about 7 days.

### [ ] G9. After it's live

*15 min · phone or computer* · after G8 · [Open G9 on the Go Live page](https://claude.ai/artifact/UCgq13s1wsroUotYYzM4hQ#g9)

Connects the ads to the store and sets up your developer page.

- Open AdMob: https://admob.google.com/home/
- Developer page images: https://github.com/Namastegeitz/Eddie-G/tree/claude/peaceful-carson-qmcyku/ALIEN-SUDOKU/store-launch/developer-profile

- [ ] AdMob → Alien Protocol → App settings → Link to app store → pick the Play listing.
- [ ] Send Claude your AdMob publisher ID (pub-…) for app-ads.txt.
- [ ] Optional: Play Console → Manage account → Play developer profile: icon, header and text from the folder above.

**Send Claude:** "Go Live G9: live on Google Play! AdMob publisher ID [AdMob publisher ID]."

**Claude then:** Sets up app-ads.txt on your own namastegeitz.github.io site so ads earn the most.


## App Store (iPhone and iPad · about 1 to 2 weeks)

### [ ] A1. Join the Apple Developer Program

*20 min · $99 a year · on your phone* · [Open A1 on the Go Live page](https://claude.ai/artifact/UCgq13s1wsroUotYYzM4hQ#a1)

Your Apple developer account. Apple shows your legal name as the seller.

- Apple Developer app: https://apps.apple.com/app/apple-developer/id640199958
- Enroll on the web: https://developer.apple.com/programs/enroll/

- [ ] On your iPhone install the Apple Developer app and sign in with your Apple Account (two-factor on).
- [ ] Account → Enroll now → Individual. Legal name and real address.
- [ ] Verify with your ID, then pay $99 (renews yearly).
- [ ] Wait for the welcome email.

**Wait:** Apple is checking your enrollment, usually about 2 days.

### [ ] A2. Register the app ID

*5 min · phone or computer* · after A1 · [Open A2 on the Go Live page](https://claude.ai/artifact/UCgq13s1wsroUotYYzM4hQ#a2)

Reserves com.eddieg.aliensudoku for your account.

- New identifier: https://developer.apple.com/account/resources/identifiers/add/bundleId (Certificates, Identifiers & Profiles → Identifiers → +)

- [ ] App IDs → App → Continue.
- [ ] Description: Alien Protocol. Bundle ID: Explicit, com.eddieg.aliensudoku.
- [ ] No extra capabilities → Continue → Register.

### [ ] A3. Create the app in App Store Connect

*5 min · phone or computer* · after A2 · [Open A3 on the Go Live page](https://claude.ai/artifact/UCgq13s1wsroUotYYzM4hQ#a3)

The app's home at Apple: builds, the store page and review all live here.

- App Store Connect → Apps: https://appstoreconnect.apple.com/apps (Apps → + → New App)

- [ ] Tap + → New App.
- [ ] Platform iOS · Name Alien Protocol · English (U.S.) · Bundle ID com.eddieg.aliensudoku · SKU alien-sudoku-ios · Full access → Create.
- [ ] If the name is taken, use Alien Glyph Sudoku.
- [ ] Copy the new app page's address from the browser bar and paste it below. Later Apple steps then open the exact page.

### [ ] A4. Make the API key for the cloud Mac

*5 min · on a computer* · after A1 · [Open A4 on the Go Live page](https://claude.ai/artifact/UCgq13s1wsroUotYYzM4hQ#a4)

You have no Mac. This key lets a cloud Mac (Codemagic) sign the app and upload it for you.

- App Store Connect API keys: https://appstoreconnect.apple.com/access/integrations/api (Users and Access → Integrations → App Store Connect API → Team Keys)

- [ ] Team Keys → + (request access first if asked).
- [ ] Name Codemagic, Access Admin → Generate.
- [ ] Download the .p8 file (only possible once). Note the Key ID and the Issuer ID above the list.
- [ ] Keep the .p8 private: never paste it here or in a chat.

### [ ] A5. Build the iPhone app on a cloud Mac

*15 min + 15 min build · on a computer* · after A3, A4 · [Open A5 on the Go Live page](https://claude.ai/artifact/UCgq13s1wsroUotYYzM4hQ#a5)

Codemagic builds, signs and uploads the app to TestFlight from the code Claude prepared.

- Codemagic sign-up (with GitHub): https://codemagic.io/signup
- Codemagic apps: https://codemagic.io/apps

- [ ] Sign up with GitHub → personal account.
- [ ] Add application → GitHub → Namastegeitz/Eddie-G → project type Other.
- [ ] Team settings → Integrations → Developer Portal → Connect: name it exactly as below, enter Issuer ID and Key ID, upload the .p8 → Save.
- [ ] Open the app → Start new build → branch and workflow below → Start.
- [ ] Wait about 15 minutes for green. The build shows in TestFlight a few minutes later.

**Send Claude:** "Go Live A5: Codemagic build is green. (Or the error text: …)"

**Claude then:** Fixes the build if it fails. Send the error text.

### [ ] A6. Test on your iPhone with TestFlight

*15 min · on your phone* · after A5 · [Open A6 on the Go Live page](https://claude.ai/artifact/UCgq13s1wsroUotYYzM4hQ#a6)

The real build on your own iPhone before review.

- TestFlight in App Store Connect: https://appstoreconnect.apple.com/apps (Your app → TestFlight → Internal Testing)
- TestFlight app: https://apps.apple.com/app/testflight/id899247664

- [ ] TestFlight → Internal Testing → + group Me → add yourself.
- [ ] Install TestFlight on your iPhone, accept the invite, install Alien Protocol.
- [ ] Check: the tracking question shows on first launch, ads never cover the board, music plays, Settings links work.

**Send Claude:** "Go Live A6: tested on my iPhone. Notes: "

**Claude then:** Fixes anything you spot. Describe it, or send a screenshot through Ask Claude.

### [ ] A7. AdMob for iPhone

*15 min · on a computer* · after G6 · [Open A7 on the Go Live page](https://claude.ai/artifact/UCgq13s1wsroUotYYzM4hQ#a7)

The iPhone app needs its own AdMob app and ad units.

- Open AdMob: https://admob.google.com/home/

- [ ] Apps → Add app → iOS → not listed yet → Alien Protocol.
- [ ] Three ad units again: Banner, Interstitial, Rewarded.
- [ ] Add the iOS app to the GDPR and US states messages from G6 (edit each message → apps).
- [ ] Type the 4 IDs below and send them to Claude.

**Send Claude:** "Go Live A7 done. iOS App ID [iOS App ID], banner [Banner unit ID], interstitial [Interstitial unit ID], rewarded [Rewarded unit ID]."

**Claude then:** Turns them on for the cloud build. Then you start one more Codemagic build (A5).

### [ ] A7b. Hint packs: in-app purchases

*40 min · on a computer · optional* · after A3 · [Open A7b on the Go Live page](https://claude.ai/artifact/UCgq13s1wsroUotYYzM4hQ#a7b)

The same three hint packs on iPhone and iPad. Optional: without it the iPhone app hides the packs.

- The full guide (every click): https://github.com/Namastegeitz/Eddie-G/tree/claude/peaceful-carson-qmcyku/ALIEN-SUDOKU/store-launch/iap-setup.md
- Agreements, tax and banking: https://appstoreconnect.apple.com/business (Business → Agreements)
- In-App Purchases: https://appstoreconnect.apple.com/apps (Your app → Monetization → In-App Purchases)
- In-App Purchase key: https://appstoreconnect.apple.com/access/integrations/api (Users and Access → Integrations → In-App Purchase)
- RevenueCat: https://app.revenuecat.com/

- [ ] Business → Agreements: accept Paid Apps, add bank and tax details. Products can't be bought until it is Active.
- [ ] In-App Purchases → +: Consumable, reference name 3 hints, product ID hints_3, price $1.99, all countries, display name and description below, a Supply Drop screenshot for review.
- [ ] Same for hints_5 ($2.99) and hints_10 ($4.99).
- [ ] Users and Access → Integrations → In-App Purchase: generate a key, download the .p8 once, note Key ID and Issuer ID. Keep the .p8 private.
- [ ] RevenueCat → Alien Protocol → add an App Store app com.eddieg.aliensudoku → upload the .p8 with its IDs.
- [ ] RevenueCat → Products: add the three iOS products, type Consumable.
- [ ] RevenueCat → API keys: copy the public iOS key (starts appl_) below.
- [ ] Later, on the version page (A9): tick all three under In-App Purchases before you submit.

**Send Claude:** "Go Live A7b done. RevenueCat iOS key [RevenueCat public iOS key]"

**Claude then:** Adds the key to the Codemagic build settings. Then you start one more Codemagic build (A5).

### [ ] A8. App information, age rating, privacy, price

*30 min · on a computer* · after A3 · [Open A8 on the Go Live page](https://claude.ai/artifact/UCgq13s1wsroUotYYzM4hQ#a8)

The forms Apple checks before review. These answers match what the game does.

- App information: https://appstoreconnect.apple.com/apps (Your app → App Information)
- App privacy: https://appstoreconnect.apple.com/apps (Your app → App Privacy)

- [ ] App Information: subtitle (below), category Games → Puzzle, secondary Board. Content rights: contains third-party content Yes, you have the rights.
- [ ] Age Rating: Advertising Yes, Horror/Fear Infrequent/Mild, all else No/None. Not Made for Kids → 9+.
- [ ] App Privacy: Coarse Location, Product Interaction, Advertising Data → Third-Party Advertising, Analytics → linked Yes, tracking Yes. Device ID → Third-Party Advertising, Analytics, App Functionality → linked Yes, tracking Yes. Crash, Performance, Other Diagnostic Data → Analytics, App Functionality, not linked, no tracking. Purchases → Purchase History → App Functionality, Analytics, not linked, no tracking.
- [ ] Privacy policy URL: below.
- [ ] Pricing and Availability: Free, all countries except China mainland and Vietnam. Turn off "available on Apple Silicon Mac".
- [ ] Digital Services Act: Trader (the app has ads). Verify email, phone and an address (PO box allowed).

### [ ] A9. The version page: text and screenshots

*20 min · on a computer* · after A5 · [Open A9 on the Go Live page](https://claude.ai/artifact/UCgq13s1wsroUotYYzM4hQ#a9)

What players see on the App Store.

- Version page: https://appstoreconnect.apple.com/apps (Your app → iOS App → the version under Distribution)
- iPhone 6.9" screenshots: https://github.com/Namastegeitz/Eddie-G/tree/claude/peaceful-carson-qmcyku/ALIEN-SUDOKU/store-launch/assets/screenshots/apple-iphone-6.9in
- iPad 13" screenshots: https://github.com/Namastegeitz/Eddie-G/tree/claude/peaceful-carson-qmcyku/ALIEN-SUDOKU/store-launch/assets/screenshots/apple-ipad-13in

- [ ] Promotional text, description, keywords: copy below.
- [ ] Support URL below. Marketing URL: leave empty. Copyright below.
- [ ] Screenshots: the 7 iPhone files and the 7 iPad files from the folders above (open one, tap Download).
- [ ] Build: pick the TestFlight build.
- [ ] In-App Purchases and Subscriptions (if you did A7b): select hints_3, hints_5 and hints_10.
- [ ] App Review Information: sign-in required No. Notes: copy below.
- [ ] Accessibility: leave unclaimed (or only what you tested) → Save.

### [ ] A10. Submit for review and release

*5 min, then about 2 days · phone or computer* · after A6, A8, A9 · [Open A10 on the Go Live page](https://claude.ai/artifact/UCgq13s1wsroUotYYzM4hQ#a10)

Apple reviews most apps within 48 hours. You choose when it goes live.

- Your app in App Store Connect: https://appstoreconnect.apple.com/apps (Version page → Add for Review)

- [ ] Version page → Add for Review → Submit. Choose Manually release this version.
- [ ] Rejected? Copy Apple's message to Claude.
- [ ] Approved → Release this version.
- [ ] AdMob → the iOS app → Link to app store.

**Send Claude:** "Go Live A10: submitted. (Or Apple's message: …)"

**Claude then:** Answers a rejection and fixes what Apple asks for.

**Wait:** Apple is reviewing, usually about 2 days.


## More stores (itch.io, Microsoft, Steam, Epic, GOG)

### [ ] P1. Decide the PC price

*5 min · phone or computer* · [Open P1 on the Go Live page](https://claude.ai/artifact/UCgq13s1wsroUotYYzM4hQ#m1)

Phones are free with ads; PC stores have no ads, so the PC version is sold. Comparable sudoku games cost $2.99 to $4.99.

- The full PC store research: https://github.com/Namastegeitz/Eddie-G/tree/claude/peaceful-carson-qmcyku/ALIEN-SUDOKU/store-launch/pc-and-web-stores.md

- [ ] Pick a price. Suggested: $3.99, with a 10 to 20% launch discount on Steam.
- [ ] Decide whether the free web version becomes a demo (for example Sector 1, Daily and Quick Play Easy).
- [ ] Type your choice below and send it to Claude.

**Send Claude:** "Go Live P1: PC price [PC price and web-demo choice]."

**Claude then:** Sets up the PC edition (ad-free) and the web demo to match.

### [ ] P2. itch.io

*30 min · free · on a computer* · [Open P2 on the Go Live page](https://claude.ai/artifact/UCgq13s1wsroUotYYzM4hQ#m2)

The quickest store: live in a day or two, good for first players and feedback.

- Create an itch.io account: https://itch.io/register
- New project: https://itch.io/game/new
- Game file (HTML5 zip): https://github.com/Namastegeitz/Eddie-G/raw/claude/peaceful-carson-qmcyku/ALIEN-SUDOKU/builds/itch-io/alien-sudoku-html5.zip
- Cover and graphics: https://github.com/Namastegeitz/Eddie-G/tree/claude/peaceful-carson-qmcyku/ALIEN-SUDOKU/store-launch/assets/graphics

- [ ] Sign up. Payments: "Collected by itch.io, paid later". Do the tax interview (W-9), or itch holds back 30%.
- [ ] New project → Kind: HTML → upload alien-sudoku-html5.zip → "This file will be played in the browser".
- [ ] Cover image: itch-cover-630x500.jpg. Screenshots: the PC ones.
- [ ] Genre Puzzle, tags below. AI disclosure: copy below.
- [ ] Price from P1 → Save → Public.

**Send Claude:** "Go Live P2: Alien Protocol is on itch.io: "

**Claude then:** Makes the downloadable PC builds for itch too, if you want them.

### [ ] P3. Microsoft Store

*30 min + a Windows PC · free for individuals · on a computer* · [Open P3 on the Go Live page](https://claude.ai/artifact/UCgq13s1wsroUotYYzM4hQ#m3)

Windows players, a 12% store cut, and free code signing for the Store package.

- Register as a developer: https://storedeveloper.microsoft.com/
- Partner Center: https://partner.microsoft.com/dashboard/apps-and-games/overview

- [ ] Register as an Individual: ID and a selfie, tax profile (W-9), payout account.
- [ ] Apps and games → New product → MSIX or PWA app → reserve Alien Protocol.
- [ ] Open Product identity and copy the three lines (Package/Identity/Name, Package/Identity/Publisher, Publisher display name) into the box below.

**Send Claude:** "Go Live P3: Microsoft Store name reserved. Product identity: [Product identity (3 lines)]"

**Claude then:** Sets up the Store package (MSIX). Microsoft only lets it be built on a Windows PC, so Claude gives you one command to run there.

### [ ] P4. Steam

*1 hour · $100 (paid back after $1,000 in sales) · on a computer* · [Open P4 on the Go Live page](https://claude.ai/artifact/UCgq13s1wsroUotYYzM4hQ#m4)

The main PC store. Paying the fee starts a 21-day clock, and paperwork takes 15 to 30 days, so start early.

- Steam Direct: https://partner.steamgames.com/steamdirect
- Steam partner site: https://partner.steamgames.com/
- Steam art (capsules, library): https://github.com/Namastegeitz/Eddie-G/tree/claude/peaceful-carson-qmcyku/ALIEN-SUDOKU/store-launch/assets/graphics

- [ ] Steam account with Steam Guard and a phone number.
- [ ] Steam Direct → legal name, address → sign the agreement.
- [ ] Pay the $100 fee (this starts the 21-day clock) → you get an App ID.
- [ ] Tax interview (5 to 10 minutes, can't be saved halfway) and bank account in your legal name.
- [ ] Type the App ID below and send it to Claude.

**Send Claude:** "Go Live P4: Steam fee paid. App ID [Steam App ID]."

**Claude then:** Prepares the Steam build and the store page text, and adds controller support if you want the Steam Deck badge.

**Clock:** Steam's waiting period, 21 days (the page counts down).

### [ ] P5. Epic Games Store (optional)

*1 hour · $100 (paid back after $1,000) · on a computer · optional* · [Open P5 on the Go Live page](https://claude.ai/artifact/UCgq13s1wsroUotYYzM4hQ#m5)

Keeps 100% of the first $1M a year, but small puzzle games get little traffic there. Do it after Steam.

- Epic developer portal: https://dev.epicgames.com/portal

- [ ] Create an organization, sign the agreement, pay the $100 product fee.
- [ ] Tax profile and payout (Hyperwallet). Verification can take 2 weeks.
- [ ] Tell Claude when the product exists.

**Send Claude:** "Go Live P5: Epic product created."

### [ ] P6. GOG (after Steam)

*20 min · free · on a computer · optional* · [Open P6 on the Go Live page](https://claude.ai/artifact/UCgq13s1wsroUotYYzM4hQ#m6)

GOG picks its games and often doesn't answer. Submit once Steam has reviews.

- Submit your game to GOG: https://lp.gog.com/submit-your-game/en

- [ ] Fill in the form (about 15 questions). Mention the AI disclosure.
- [ ] Wait. A "no" is common for small games.

