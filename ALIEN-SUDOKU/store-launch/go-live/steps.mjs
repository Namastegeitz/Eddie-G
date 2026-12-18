/* Go Live: every step from "nothing set up" to Alien Protocol live on Google Play, the App Store,
   then the PC stores. One step = one screen of the Go Live page.

   Fields
     id, code      plain id (also the page's #link), short code shown to you (G3, A5 …)
     track         ready | google | apple | more
     title, why    what you do, and why it matters (one line)
     time, cost    rough time, money (if any)
     where         'phone' | 'computer' | 'either'
     needs         steps that must be done first (shown, not enforced)
     links         { t: label, u: url, k: kind, m: menu path if the link lands elsewhere }
                   kind: web (a site) | app (an app store page) | folder (files on GitHub) | file | chat (your Claude chat)
                   {play} {playDev} {asc} in a url are filled in from the address you paste in G2 / A3
     todo          the clicks, one per line; each can be ticked off
     copy          { l: label, v: text } with a Copy button
     inputs        { k: key, l: label, ph: example, parse: 'play' | 'asc' } saved for Claude and for links
     claude        what Claude did already (did) and does after you send this step (next)
     send          a message for Claude; {key} is filled from the inputs
     wait          a wait you can't speed up: { l: label, d: usual days }
     clock         a countdown that must run out: { d: days, l: label }
     opt           optional step
   Text comes from ../listing/listing.json where it exists, so the store text stays in one place. */
import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const here = dirname(fileURLToPath(import.meta.url));
const L = JSON.parse(readFileSync(join(here, '..', 'listing', 'listing.json'), 'utf8'));
const val = (k) => L[k].value;

const SITE = 'https://namastegeitz.github.io/Eddie-G/alien-sudoku';
const GH = 'https://github.com/Namastegeitz/Eddie-G/tree/claude/peaceful-carson-qmcyku/ALIEN-SUDOKU';
const GHRAW = 'https://github.com/Namastegeitz/Eddie-G/raw/claude/peaceful-carson-qmcyku/ALIEN-SUDOKU';
const CHAT = 'https://claude.ai/code/session_01QbbmFKRNJTBH2f6MDSenmD';
const chat = { t: 'Open your Claude chat', u: CHAT, k: 'chat' };

export const TRACKS = [
  { id: 'ready', name: 'Get ready', short: 'Do first', note: 'Both stores need these first' },
  { id: 'google', name: 'Google Play', short: 'Android', note: 'Android · about 3 to 4 weeks' },
  { id: 'apple', name: 'App Store', short: 'iPhone, iPad', note: 'iPhone and iPad · about 1 to 2 weeks' },
  { id: 'more', name: 'More stores', short: 'PC', note: 'itch.io, Microsoft, Steam, Epic, GOG' },
];

const fullGoogle = `${val('fullDescription')}\n\n${val('mobileAdsLine')}`;
const reviewNotes = 'Alien Protocol is an offline Sudoku game that uses alien glyph symbols. No account or login; all progress is stored on the device. Ads: Google AdMob banner, an interstitial between finished games (never in the first 3 minutes, at most every 2 games), and optional rewarded videos for an extra hint or a second chance. In-app purchases: three optional consumable hint packs (3, 5 and 10 hints) in the Supply Drop. To see it, start any puzzle and tap the + on the Hint button (or use the 3 free hints; the Supply Drop opens by itself). Purchases are never needed to finish a puzzle. On first launch the Google consent message appears where required, then the App Tracking Transparency prompt. Settings has the privacy policy, Ad privacy choices and Report an ad. Not designed for children; rated 9+ for mild cartoon monster imagery.';
const aiDisclosure = 'Pre-generated content: The alien glyph artwork and the visual themes were created with the help of AI tools (Anthropic\'s Claude) and then selected and edited by the developer. The music and sound effects are synthesized live by the game\'s own code; that code was written with AI assistance, but no AI audio model and no AI-generated recordings are used. Some in-game text and some store artwork were drafted with AI assistance and edited by the developer.\n\nLive-generated content: None. The game does not use AI while you play. Puzzles come from a pre-built, algorithmically checked set, and the Alien Duel rival is a scripted computer opponent.';

export const STEPS = [
  // ---------------- Get ready ----------------
  {
    id: 'r1', code: 'R1', track: 'ready', title: 'Make the support Gmail', time: '10 min', where: 'either',
    why: 'Both stores show a support email to players. A separate Gmail keeps your own inbox private.',
    links: [
      { t: 'Create a Google account', u: 'https://accounts.google.com/signup', k: 'web' },
      { t: 'Turn on 2-Step Verification', u: 'https://myaccount.google.com/signinoptions/two-step-verification', k: 'web' },
    ],
    todo: [
      'Create a new Google account, for example aliensudoku.help@gmail.com (any free name works).',
      'Turn on 2-Step Verification for it.',
      'Type the new address below and send it to Claude.',
    ],
    inputs: [{ k: 'supportEmail', l: 'Support email', ph: 'aliensudoku.help@gmail.com', type: 'email' }],
    claude: { next: 'Puts the address in the game (Settings > Send feedback), the privacy policy, the support page and all store text, then updates the website.' },
    send: 'Go Live R1 done. Support email: {supportEmail}',
  },
  {
    id: 'r2', code: 'R2', track: 'ready', title: 'Keep the Android upload key and file safe', time: '5 min', where: 'either',
    why: 'Every Google Play update must be signed with the same upload key. Claude sent you the key and the 1.4.0 upload file in your chat. Version 1.5.0 (hints and hint packs) is signed with it too.',
    links: [chat],
    todo: [
      'In your Claude chat, find AlienSudoku-1.4.0-play.aab (sent Dec 3) and save it to your phone\'s Downloads or Google Drive.',
      'Find alien-sudoku-upload.jks and its password note. Save both in a password manager or a private cloud folder.',
      'Can\'t find the key? Tell Claude now. Nothing is uploaded yet, so a new key is still fine.',
      'For 1.5.0: attach alien-sudoku-upload.jks in your Claude chat and type its password there (not on this page). Claude signs AlienProtocol-1.5.0-play.aab and sends it back.',
    ],
    claude: { did: 'Built and signed the 1.4.0 upload file (versionCode 5) with this key. Built 1.5.0 (versionCode 6): the Hint system and the Supply Drop shop.', next: 'Signs 1.5.0 as soon as the key is back in the chat, and every later update the same way.' },
    send: 'Go Live R2: I have the upload key saved and attached it in the chat for 1.5.0. (Or: I can\'t find the key.)',
  },
  {
    id: 'r3', code: 'R3', track: 'ready', title: 'Crash reports: Sentry (free)', time: '10 min', where: 'either', opt: true,
    why: 'Tells you when the game crashes on someone\'s phone, PC or browser. Optional, do it any time.',
    links: [{ t: 'Sign up at Sentry', u: 'https://sentry.io/signup/', k: 'web' }],
    todo: [
      'Sign up (plan: Developer, free).',
      'Create project → platform Capacitor (or Browser JavaScript) → name alien-sudoku.',
      'Copy the DSN it shows (https://…@o….ingest.sentry.io/…). It isn\'t a secret.',
      'Project Settings → Security & Privacy → turn on Prevent Storing of IP Addresses (the privacy policy promises this).',
    ],
    copy: [{ l: 'Project name', v: 'alien-sudoku' }],
    inputs: [{ k: 'sentryDsn', l: 'Sentry DSN', ph: 'https://abc@o123.ingest.sentry.io/456' }],
    claude: { did: 'Sentry is built into the game, switched off until this exists.', next: 'Turns crash reports on in the next build.' },
    send: 'Go Live R3 done. Sentry DSN: {sentryDsn}',
  },
  {
    id: 'r4', code: 'R4', track: 'ready', title: 'Crash reports and switches: Firebase (free)', time: '15 min', where: 'computer', opt: true,
    why: 'Crashlytics on phones, and Remote Config switches that can turn ads or the new sky off without an update. Optional.',
    links: [{ t: 'Open Firebase', u: 'https://console.firebase.google.com/', k: 'web' }],
    todo: [
      'Create a project named Alien Protocol. Google Analytics: off. Free Spark plan.',
      'Add app → Android → package com.eddieg.aliensudoku → Register → download google-services.json.',
      'Add app → iOS → bundle ID com.eddieg.aliensudoku → Register → download GoogleService-Info.plist.',
      'Left menu → Crashlytics → Enable.',
      'Attach both downloaded files in your Claude chat (not here).',
    ],
    copy: [{ l: 'Package / bundle ID', v: 'com.eddieg.aliensudoku' }, { l: 'Project name', v: 'Alien Protocol' }],
    claude: { did: 'Crashlytics and Remote Config are built in, switched off until these files exist.', next: 'Keeps the files out of the public repository and turns both on in the next build.' },
    send: 'Go Live R4 done. I attached google-services.json and GoogleService-Info.plist in the chat.',
  },

  // ---------------- Google Play ----------------
  {
    id: 'g1', code: 'G1', track: 'google', title: 'Create your Play Console account', time: '20 min', cost: '$25 once', where: 'phone',
    why: 'Your developer account. Google checks your ID, which takes a few days, so start early.',
    links: [
      { t: 'Play Console sign-up', u: 'https://play.google.com/console/signup', k: 'web' },
      { t: 'Play Console app', u: 'https://play.google.com/store/apps/details?id=com.google.android.apps.playconsole', k: 'app' },
    ],
    todo: [
      'Sign in with your main Google account (not the support Gmail).',
      'Choose Yourself (personal account).',
      'Developer name: Eddie G. Legal name and address: your real ones (kept private).',
      'Verify your contact email and phone with the codes they send.',
      'Developer email (public): the support Gmail from R1.',
      'Pay the $25 fee.',
      'Upload a photo of your ID when asked.',
      'Install the Play Console app on your phone, sign in, tap Verify.',
    ],
    copy: [{ l: 'Developer name', v: 'Eddie G' }],
    wait: { l: 'Google is checking your ID', d: 3 },
    claude: { next: 'Nothing to do yet. You can start G2 while the ID check runs.' },
  },
  {
    id: 'g2', code: 'G2', track: 'google', title: 'Create the app', time: '5 min', where: 'either', needs: ['g1'],
    why: 'Reserves Alien Protocol and the package name com.eddieg.aliensudoku in your account.',
    links: [{ t: 'Open Play Console', u: '{playDev}/app-list', fb: 'https://play.google.com/console/', k: 'web', m: 'Home → All apps → Create app' }],
    todo: [
      'Tap Create app.',
      'App name: Alien Protocol: Sudoku · Default language: English (United States) · App or game: Game · Free.',
      'Package name (if asked): com.eddieg.aliensudoku. It must match the app file and can never change.',
      'Tick all three declarations (Developer Program Policies, Play App Signing, US export laws) → Create app.',
      'You land on the app\'s Dashboard. Copy that page\'s address from the browser bar and paste it below. Every later Google step then opens the exact page.',
    ],
    copy: [{ l: 'App name', v: val('appName') }, { l: 'Package name', v: 'com.eddieg.aliensudoku' }],
    inputs: [{ k: 'playUrl', l: 'Address of your app\'s Dashboard', ph: 'https://play.google.com/console/u/0/developers/…/app/…/app-dashboard', parse: 'play' }],
    claude: { next: 'Uses the address only to build your links here. It is not a password.' },
  },
  {
    id: 'g3', code: 'G3', track: 'google', title: 'Upload 1.5.0 to internal testing', time: '15 min', where: 'either', needs: ['g2', 'r2'],
    why: 'Puts the real game on your own phone through Google Play before anyone else sees it.',
    links: [
      { t: 'Internal testing', u: '{play}/tracks/internal-testing', fb: 'https://play.google.com/console/', k: 'web', m: 'Test and release → Testing → Internal testing' },
      chat,
    ],
    todo: [
      'Create new release.',
      'If asked about app signing: Use Google-generated key (Play App Signing).',
      'Upload AlienProtocol-1.5.0-play.aab from your chat (see R2). Not there yet? 1.4.0 works for a first look; upload 1.5.0 later the same way.',
      'Release name 1.5.0. Release notes: First internal test.',
      'Save → Review release → Start rollout to Internal testing.',
      'Testers tab: create an email list with your own Google account → Save.',
      'Copy the join link, open it on your Android phone, accept, install from Play.',
    ],
    copy: [{ l: 'Release name', v: '1.5.0' }, { l: 'Release notes', v: 'First internal test.' }],
    claude: { did: 'Signs each upload file and checks it: version number, 16 KB-aligned, same key as before. 1.5.0 is versionCode 6 and carries Google Play Billing (needed before G6b).', next: 'Fixes anything that looks wrong on your phone.' },
    send: 'Go Live G3 done. Installed from Play on my phone. Notes: ',
  },
  {
    id: 'g4', code: 'G4', track: 'google', title: 'Answer the App content forms', time: '30 min', where: 'computer', needs: ['g2'],
    why: 'Google won\'t release an app until every form is filled. These answers match what the game does.',
    links: [{ t: 'App dashboard (setup tasks)', u: '{play}/app-dashboard', fb: 'https://play.google.com/console/', k: 'web', m: 'Policy and programs → App content' }],
    todo: [
      'Privacy policy: paste the address below.',
      'App access: All functionality is available without special access.',
      'Ads: Yes, my app contains ads.',
      'Content rating: category Game. Scary content: Yes, mild cartoon (non-realistic monsters). Digital purchases (in-app purchases): Yes. Everything else No.',
      'Target audience: tick 13-15, 16-17 and 18+ only. "Could the listing appeal to children?" Yes (cute art). Accept "Not designed for children".',
      'Data safety: collects and shares data Yes, encrypted Yes, no accounts, deletion request No. Approximate location, App interactions, Device or other IDs: collected and shared, required, for Advertising, Analytics, Fraud prevention. Crash logs and Diagnostics: collected and shared, required, for App functionality, Analytics, Fraud prevention. Financial info → Purchase history: collected, not shared, required, for App functionality and Analytics. Device or other IDs: also tick App functionality.',
      'Advertising ID: Yes, for Advertising, Analytics, Fraud prevention.',
      'Government, financial, health, news: No to all.',
    ],
    copy: [{ l: 'Privacy policy', v: val('privacyPolicyUrl') }],
    claude: { did: 'Worked out every answer from the game\'s code and its ad and crash-report SDKs.', next: 'If a form asks something not covered here, send Claude a screenshot through Ask Claude below.' },
  },
  {
    id: 'g5', code: 'G5', track: 'google', title: 'Fill in the store listing', time: '20 min', where: 'either', needs: ['g2'],
    why: 'The page players see: text, icon, feature graphic and screenshots, all ready to copy and download.',
    links: [
      { t: 'Main store listing', u: '{play}/main-store-listing', fb: 'https://play.google.com/console/', k: 'web', m: 'Grow users → Store presence → Main store listing' },
      { t: 'Play kit: every image to download', u: `${SITE}/play-kit/`, k: 'folder' },
      { t: 'All Google images in one zip', u: `${SITE}/play-kit/files/alien-sudoku-google-play-images.zip`, k: 'file' },
    ],
    todo: [
      'Paste the name, short and full description below.',
      'App icon: app-icon-512.png. Feature graphic: feature-graphic-1024x500.jpg.',
      'Phone screenshots: the 7 phone-… files. 7-inch and 10-inch tablet: the same 7 tablet-916-… files in both (9:16).',
      'Category: Game → Puzzle. Contact email: the support Gmail. Website: below.',
      'Save.',
    ],
    copy: [
      { l: 'App name', v: val('appName') },
      { l: 'Short description', v: val('googleShortDescription') },
      { l: 'Full description', v: fullGoogle },
      { l: 'Website', v: val('website') },
    ],
    claude: { did: 'Wrote the text and drew every image with the new living cosmos (1.4.0).' },
  },
  {
    id: 'g6', code: 'G6', track: 'google', title: 'Set up AdMob (the ads that pay you)', time: '30 min', where: 'computer',
    why: 'Until this is done the game shows Google\'s test ads, which pay nothing.',
    links: [{ t: 'Open AdMob', u: 'https://admob.google.com/home/', k: 'web' }],
    todo: [
      'Sign up with your main Google account as an Individual (can\'t change later).',
      'Apps → Add app → Android → listed on a store? No → name Alien Protocol → Add.',
      'Create 3 ad units: Banner, Interstitial, Rewarded (defaults are fine).',
      'Privacy & messaging → GDPR → Create message (default options) → Publish.',
      'Then US states regulations message, with All current and future supported US states.',
      'Blocking controls → Content → Maximum ad content rating: PG.',
      'Type the 4 IDs below and send them to Claude. Never tap your own live ads.',
    ],
    inputs: [
      { k: 'admobAndroidApp', l: 'Android App ID', ph: 'ca-app-pub-…~…' },
      { k: 'admobAndroidBanner', l: 'Banner unit ID', ph: 'ca-app-pub-…/…' },
      { k: 'admobAndroidInter', l: 'Interstitial unit ID', ph: 'ca-app-pub-…/…' },
      { k: 'admobAndroidReward', l: 'Rewarded unit ID', ph: 'ca-app-pub-…/…' },
    ],
    claude: { next: 'Builds the next update (versionCode 7) with your real ads and sends you the new upload file. It needs the upload key from R2 for that.' },
    send: 'Go Live G6 done. Android App ID {admobAndroidApp}, banner {admobAndroidBanner}, interstitial {admobAndroidInter}, rewarded {admobAndroidReward}.',
  },
  {
    id: 'g6b', code: 'G6b', track: 'google', title: 'Hint packs: in-app products', time: '45 min', where: 'computer', needs: ['g3'], opt: true,
    why: 'Lets players buy 3, 5 or 10 hints ($1.99, $2.99, $4.99). Optional: until it is done the game simply hides the packs; free and ad hints still work.',
    links: [
      { t: 'The full guide (every click)', u: `${GH}/store-launch/iap-setup.md`, k: 'folder' },
      { t: 'Payments profile', u: '{play}/app-dashboard', fb: 'https://play.google.com/console/', k: 'web', m: 'Settings → Payments profile' },
      { t: 'One-time products', u: '{play}/app-dashboard', fb: 'https://play.google.com/console/', k: 'web', m: 'Monetize with Play → Products → One-time products' },
      { t: 'Google Play Android Developer API', u: 'https://console.cloud.google.com/apis/library/androidpublisher.googleapis.com', k: 'web' },
      { t: 'Service accounts', u: 'https://console.cloud.google.com/iam-admin/serviceaccounts', k: 'web' },
      { t: 'RevenueCat', u: 'https://app.revenuecat.com/', k: 'web' },
    ],
    todo: [
      'Settings → Payments profile: set it up with your bank details (a personal account can sell).',
      'Needs a build with billing uploaded first: 1.5.0 from G3.',
      'One-time products → Create: ID hints_3, name 3 hints, price $1.99 → Save → Activate. Then hints_5 at $2.99 and hints_10 at $4.99.',
      'Settings → License testing: add your own Gmail (RESPOND_NORMALLY). Your test buys then cost nothing.',
      'Google Cloud: turn on the Google Play Android Developer API, make a service account, download its JSON key. Keep the JSON private.',
      'Play Console → Users and permissions → invite the service account email: View app information, View financial data, Manage orders and subscriptions.',
      'RevenueCat: sign up (free) → project Alien Protocol → add a Google Play app com.eddieg.aliensudoku → upload the JSON.',
      'RevenueCat → Products: add hints_3, hints_5, hints_10, type Consumable (important).',
      'RevenueCat → API keys: copy the public Android key (starts goog_) below. Never the secret sk_ key.',
    ],
    copy: [
      { l: 'Product IDs', v: 'hints_3, hints_5, hints_10' },
      { l: 'Description (3 hints)', v: '3 hints for any puzzle. They never expire.' },
      { l: 'Description (5 hints)', v: '5 hints for any puzzle. They never expire.' },
      { l: 'Description (10 hints)', v: '10 hints for any puzzle. They never expire.' },
    ],
    inputs: [{ k: 'revenuecatAndroidKey', l: 'RevenueCat public Android key', ph: 'goog_…' }],
    claude: { did: 'Built the Supply Drop shop, the purchase checks (each purchase counted once, pending payments arrive later) and wrote the full guide.', next: 'Puts the key into the next Android build, then gives you a short test list (each pack, a pending payment, a cancel, airplane mode).' },
    send: 'Go Live G6b done. RevenueCat Android key {revenuecatAndroidKey}',
  },
  {
    id: 'g7', code: 'G7', track: 'google', title: 'Run the 14-day closed test', time: '30 min, then 14 days', where: 'either', needs: ['g3', 'g4', 'g5'],
    why: 'New personal accounts must have 12 or more testers opted in for 14 days in a row before going public.',
    links: [
      { t: 'Create a Google Group', u: 'https://groups.google.com/my-groups', k: 'web' },
      { t: 'App dashboard (closed test)', u: '{play}/app-dashboard', fb: 'https://play.google.com/console/', k: 'web', m: 'Test and release → Testing → Closed testing' },
    ],
    todo: [
      'Create a Google Group, e.g. alien-sudoku-testers, and invite 15 to 20 people with Android phones.',
      'Closed testing → Create track (or use Alpha) → Testers: add the group\'s email.',
      'Create new release with the newest upload file from Claude → countries: all → roll out.',
      'Send testers the join link and the message below.',
      'Tap "Start the 14-day clock" below on the day 12 or more have joined.',
    ],
    copy: [{ l: 'Message for testers', v: 'Hi! I\'m testing my game Alien Protocol on Google Play before it goes public, and Google needs testers for 14 days. 1) Join the test group: [group link] 2) Open this link on your Android phone and tap "Become a tester": [join link] 3) Install it from Play and play a few times over the two weeks. Please stay in the test for 14 days. Thank you!' }],
    clock: { d: 14, l: 'Closed test' },
    claude: { next: 'Ships an update during the test from your testers\' notes (Google likes to see that).' },
    send: 'Go Live G7: closed test started. Tester notes so far: ',
  },
  {
    id: 'g8', code: 'G8', track: 'google', title: 'Apply for production and release', time: '30 min, then up to 7 days', where: 'computer', needs: ['g7'],
    why: 'After the 14 days, Google asks a few questions about your test, then reviews the app.',
    links: [
      { t: 'Dashboard → Apply for production', u: '{play}/app-dashboard', fb: 'https://play.google.com/console/', k: 'web', m: 'Dashboard → Apply for production' },
      { t: 'Production track', u: '{play}/tracks/production', fb: 'https://play.google.com/console/', k: 'web', m: 'Test and release → Production' },
    ],
    todo: [
      'Dashboard → Apply for production. Paste the answers Claude drafts for you.',
      'When approved: Production → Create new release → newest upload file → countries → Send for review.',
      'Trader status (due Feb 1, 2027): an app with ads counts as trading. It shows a contact address and phone on the listing; a PO box or second number keeps yours private.',
    ],
    wait: { l: 'Google is reviewing', d: 7 },
    claude: { next: 'Drafts the three production-access answers from your test notes.' },
    send: 'Go Live G8: please draft my production-access answers. Test notes: ',
  },
  {
    id: 'g9', code: 'G9', track: 'google', title: 'After it\'s live', time: '15 min', where: 'either', needs: ['g8'],
    why: 'Connects the ads to the store and sets up your developer page.',
    links: [
      { t: 'Open AdMob', u: 'https://admob.google.com/home/', k: 'web' },
      { t: 'Developer page images', u: `${GH}/store-launch/developer-profile`, k: 'folder' },
    ],
    todo: [
      'AdMob → Alien Protocol → App settings → Link to app store → pick the Play listing.',
      'Send Claude your AdMob publisher ID (pub-…) for app-ads.txt.',
      'Optional: Play Console → Manage account → Play developer profile: icon, header and text from the folder above.',
    ],
    inputs: [{ k: 'admobPub', l: 'AdMob publisher ID', ph: 'pub-1234567890123456' }],
    claude: { next: 'Sets up app-ads.txt on your own namastegeitz.github.io site so ads earn the most.' },
    send: 'Go Live G9: live on Google Play! AdMob publisher ID {admobPub}.',
  },

  // ---------------- App Store ----------------
  {
    id: 'a1', code: 'A1', track: 'apple', title: 'Join the Apple Developer Program', time: '20 min', cost: '$99 a year', where: 'phone',
    why: 'Your Apple developer account. Apple shows your legal name as the seller.',
    links: [
      { t: 'Apple Developer app', u: 'https://apps.apple.com/app/apple-developer/id640199958', k: 'app' },
      { t: 'Enroll on the web', u: 'https://developer.apple.com/programs/enroll/', k: 'web' },
    ],
    todo: [
      'On your iPhone install the Apple Developer app and sign in with your Apple Account (two-factor on).',
      'Account → Enroll now → Individual. Legal name and real address.',
      'Verify with your ID, then pay $99 (renews yearly).',
      'Wait for the welcome email.',
    ],
    wait: { l: 'Apple is checking your enrollment', d: 2 },
  },
  {
    id: 'a2', code: 'A2', track: 'apple', title: 'Register the app ID', time: '5 min', where: 'either', needs: ['a1'],
    why: 'Reserves com.eddieg.aliensudoku for your account.',
    links: [{ t: 'New identifier', u: 'https://developer.apple.com/account/resources/identifiers/add/bundleId', k: 'web', m: 'Certificates, Identifiers & Profiles → Identifiers → +' }],
    todo: [
      'App IDs → App → Continue.',
      'Description: Alien Protocol. Bundle ID: Explicit, com.eddieg.aliensudoku.',
      'No extra capabilities → Continue → Register.',
    ],
    copy: [{ l: 'Description', v: 'Alien Protocol' }, { l: 'Bundle ID', v: 'com.eddieg.aliensudoku' }],
  },
  {
    id: 'a3', code: 'A3', track: 'apple', title: 'Create the app in App Store Connect', time: '5 min', where: 'either', needs: ['a2'],
    why: 'The app\'s home at Apple: builds, the store page and review all live here.',
    links: [{ t: 'App Store Connect → Apps', u: 'https://appstoreconnect.apple.com/apps', k: 'web', m: 'Apps → + → New App' }],
    todo: [
      'Tap + → New App.',
      'Platform iOS · Name Alien Protocol · English (U.S.) · Bundle ID com.eddieg.aliensudoku · SKU alien-sudoku-ios · Full access → Create.',
      'If the name is taken, use Alien Glyph Sudoku.',
      'Copy the new app page\'s address from the browser bar and paste it below. Later Apple steps then open the exact page.',
    ],
    copy: [{ l: 'Name', v: val('appName') }, { l: 'SKU', v: 'alien-sudoku-ios' }, { l: 'Bundle ID', v: 'com.eddieg.aliensudoku' }],
    inputs: [{ k: 'ascUrl', l: 'Address of the app in App Store Connect', ph: 'https://appstoreconnect.apple.com/apps/1234567890/…', parse: 'asc' }],
  },
  {
    id: 'a4', code: 'A4', track: 'apple', title: 'Make the API key for the cloud Mac', time: '5 min', where: 'computer', needs: ['a1'],
    why: 'You have no Mac. This key lets a cloud Mac (Codemagic) sign the app and upload it for you.',
    links: [{ t: 'App Store Connect API keys', u: 'https://appstoreconnect.apple.com/access/integrations/api', k: 'web', m: 'Users and Access → Integrations → App Store Connect API → Team Keys' }],
    todo: [
      'Team Keys → + (request access first if asked).',
      'Name Codemagic, Access Admin → Generate.',
      'Download the .p8 file (only possible once). Note the Key ID and the Issuer ID above the list.',
      'Keep the .p8 private: never paste it here or in a chat.',
    ],
    copy: [{ l: 'Key name', v: 'Codemagic' }],
  },
  {
    id: 'a5', code: 'A5', track: 'apple', title: 'Build the iPhone app on a cloud Mac', time: '15 min + 15 min build', where: 'computer', needs: ['a3', 'a4'],
    why: 'Codemagic builds, signs and uploads the app to TestFlight from the code Claude prepared.',
    links: [
      { t: 'Codemagic sign-up (with GitHub)', u: 'https://codemagic.io/signup', k: 'web' },
      { t: 'Codemagic apps', u: 'https://codemagic.io/apps', k: 'web' },
    ],
    todo: [
      'Sign up with GitHub → personal account.',
      'Add application → GitHub → Namastegeitz/Eddie-G → project type Other.',
      'Team settings → Integrations → Developer Portal → Connect: name it exactly as below, enter Issuer ID and Key ID, upload the .p8 → Save.',
      'Open the app → Start new build → branch and workflow below → Start.',
      'Wait about 15 minutes for green. The build shows in TestFlight a few minutes later.',
    ],
    copy: [
      { l: 'Integration name', v: 'Alien Protocol ASC key' },
      { l: 'Branch', v: 'claude/peaceful-carson-qmcyku' },
      { l: 'Workflow', v: 'Alien Protocol iOS (TestFlight)' },
    ],
    claude: { did: 'Wrote codemagic.yaml: tests, build, signing and TestFlight upload.', next: 'Fixes the build if it fails. Send the error text.' },
    send: 'Go Live A5: Codemagic build is green. (Or the error text: …)',
  },
  {
    id: 'a6', code: 'A6', track: 'apple', title: 'Test on your iPhone with TestFlight', time: '15 min', where: 'phone', needs: ['a5'],
    why: 'The real build on your own iPhone before review.',
    links: [
      { t: 'TestFlight in App Store Connect', u: '{asc}/testflight/ios', fb: 'https://appstoreconnect.apple.com/apps', k: 'web', m: 'Your app → TestFlight → Internal Testing' },
      { t: 'TestFlight app', u: 'https://apps.apple.com/app/testflight/id899247664', k: 'app' },
    ],
    todo: [
      'TestFlight → Internal Testing → + group Me → add yourself.',
      'Install TestFlight on your iPhone, accept the invite, install Alien Protocol.',
      'Check: the tracking question shows on first launch, ads never cover the board, music plays, Settings links work.',
    ],
    claude: { next: 'Fixes anything you spot. Describe it, or send a screenshot through Ask Claude.' },
    send: 'Go Live A6: tested on my iPhone. Notes: ',
  },
  {
    id: 'a7', code: 'A7', track: 'apple', title: 'AdMob for iPhone', time: '15 min', where: 'computer', needs: ['g6'],
    why: 'The iPhone app needs its own AdMob app and ad units.',
    links: [{ t: 'Open AdMob', u: 'https://admob.google.com/home/', k: 'web' }],
    todo: [
      'Apps → Add app → iOS → not listed yet → Alien Protocol.',
      'Three ad units again: Banner, Interstitial, Rewarded.',
      'Add the iOS app to the GDPR and US states messages from G6 (edit each message → apps).',
      'Type the 4 IDs below and send them to Claude.',
    ],
    inputs: [
      { k: 'admobIosApp', l: 'iOS App ID', ph: 'ca-app-pub-…~…' },
      { k: 'admobIosBanner', l: 'Banner unit ID', ph: 'ca-app-pub-…/…' },
      { k: 'admobIosInter', l: 'Interstitial unit ID', ph: 'ca-app-pub-…/…' },
      { k: 'admobIosReward', l: 'Rewarded unit ID', ph: 'ca-app-pub-…/…' },
    ],
    claude: { next: 'Turns them on for the cloud build. Then you start one more Codemagic build (A5).' },
    send: 'Go Live A7 done. iOS App ID {admobIosApp}, banner {admobIosBanner}, interstitial {admobIosInter}, rewarded {admobIosReward}.',
  },
  {
    id: 'a7b', code: 'A7b', track: 'apple', title: 'Hint packs: in-app purchases', time: '40 min', where: 'computer', needs: ['a3'], opt: true,
    why: 'The same three hint packs on iPhone and iPad. Optional: without it the iPhone app hides the packs.',
    links: [
      { t: 'The full guide (every click)', u: `${GH}/store-launch/iap-setup.md`, k: 'folder' },
      { t: 'Agreements, tax and banking', u: 'https://appstoreconnect.apple.com/business', k: 'web', m: 'Business → Agreements' },
      { t: 'In-App Purchases', u: '{asc}/distribution/iaps', fb: 'https://appstoreconnect.apple.com/apps', k: 'web', m: 'Your app → Monetization → In-App Purchases' },
      { t: 'In-App Purchase key', u: 'https://appstoreconnect.apple.com/access/integrations/api', k: 'web', m: 'Users and Access → Integrations → In-App Purchase' },
      { t: 'RevenueCat', u: 'https://app.revenuecat.com/', k: 'web' },
    ],
    todo: [
      'Business → Agreements: accept Paid Apps, add bank and tax details. Products can\'t be bought until it is Active.',
      'In-App Purchases → +: Consumable, reference name 3 hints, product ID hints_3, price $1.99, all countries, display name and description below, a Supply Drop screenshot for review.',
      'Same for hints_5 ($2.99) and hints_10 ($4.99).',
      'Users and Access → Integrations → In-App Purchase: generate a key, download the .p8 once, note Key ID and Issuer ID. Keep the .p8 private.',
      'RevenueCat → Alien Protocol → add an App Store app com.eddieg.aliensudoku → upload the .p8 with its IDs.',
      'RevenueCat → Products: add the three iOS products, type Consumable.',
      'RevenueCat → API keys: copy the public iOS key (starts appl_) below.',
      'Later, on the version page (A9): tick all three under In-App Purchases before you submit.',
    ],
    copy: [
      { l: 'Product IDs', v: 'hints_3, hints_5, hints_10' },
      { l: 'Description (3 hints)', v: '3 hints for any puzzle. They never expire.' },
      { l: 'Review note', v: 'Start any puzzle and tap the + on the Hint button to open the Supply Drop.' },
    ],
    inputs: [{ k: 'revenuecatIosKey', l: 'RevenueCat public iOS key', ph: 'appl_…' }],
    claude: { did: 'Turned on the In-App Purchase capability in the iPhone project.', next: 'Adds the key to the Codemagic build settings. Then you start one more Codemagic build (A5).' },
    send: 'Go Live A7b done. RevenueCat iOS key {revenuecatIosKey}',
  },
  {
    id: 'a8', code: 'A8', track: 'apple', title: 'App information, age rating, privacy, price', time: '30 min', where: 'computer', needs: ['a3'],
    why: 'The forms Apple checks before review. These answers match what the game does.',
    links: [
      { t: 'App information', u: '{asc}/distribution/info', fb: 'https://appstoreconnect.apple.com/apps', k: 'web', m: 'Your app → App Information' },
      { t: 'App privacy', u: '{asc}/distribution/privacy', fb: 'https://appstoreconnect.apple.com/apps', k: 'web', m: 'Your app → App Privacy' },
    ],
    todo: [
      'App Information: subtitle (below), category Games → Puzzle, secondary Board. Content rights: contains third-party content Yes, you have the rights.',
      'Age Rating: Advertising Yes, Horror/Fear Infrequent/Mild, all else No/None. Not Made for Kids → 9+.',
      'App Privacy: Coarse Location, Product Interaction, Advertising Data → Third-Party Advertising, Analytics → linked Yes, tracking Yes. Device ID → Third-Party Advertising, Analytics, App Functionality → linked Yes, tracking Yes. Crash, Performance, Other Diagnostic Data → Analytics, App Functionality, not linked, no tracking. Purchases → Purchase History → App Functionality, Analytics, not linked, no tracking.',
      'Privacy policy URL: below.',
      'Pricing and Availability: Free, all countries except China mainland and Vietnam. Turn off "available on Apple Silicon Mac".',
      'Digital Services Act: Trader (the app has ads). Verify email, phone and an address (PO box allowed).',
    ],
    copy: [{ l: 'Subtitle', v: val('appleSubtitle') }, { l: 'Privacy policy URL', v: val('privacyPolicyUrl') }],
  },
  {
    id: 'a9', code: 'A9', track: 'apple', title: 'The version page: text and screenshots', time: '20 min', where: 'computer', needs: ['a5'],
    why: 'What players see on the App Store.',
    links: [
      { t: 'Version page', u: '{asc}/distribution/ios/version/inflight', fb: 'https://appstoreconnect.apple.com/apps', k: 'web', m: 'Your app → iOS App → the version under Distribution' },
      { t: 'iPhone 6.9" screenshots', u: `${GH}/store-launch/assets/screenshots/apple-iphone-6.9in`, k: 'folder' },
      { t: 'iPad 13" screenshots', u: `${GH}/store-launch/assets/screenshots/apple-ipad-13in`, k: 'folder' },
    ],
    todo: [
      'Promotional text, description, keywords: copy below.',
      'Support URL below. Marketing URL: leave empty. Copyright below.',
      'Screenshots: the 7 iPhone files and the 7 iPad files from the folders above (open one, tap Download).',
      'Build: pick the TestFlight build.',
      'In-App Purchases and Subscriptions (if you did A7b): select hints_3, hints_5 and hints_10.',
      'App Review Information: sign-in required No. Notes: copy below.',
      'Accessibility: leave unclaimed (or only what you tested) → Save.',
    ],
    copy: [
      { l: 'Promotional text', v: val('applePromoText') },
      { l: 'Description', v: fullGoogle },
      { l: 'Keywords', v: val('appleKeywords') },
      { l: 'Support URL', v: val('supportUrl') },
      { l: 'Copyright', v: val('copyright') },
      { l: 'App Review notes', v: reviewNotes },
    ],
    claude: { did: 'Wrote the text and drew the screenshots for both sizes with the living cosmos.' },
  },
  {
    id: 'a10', code: 'A10', track: 'apple', title: 'Submit for review and release', time: '5 min, then about 2 days', where: 'either', needs: ['a6', 'a8', 'a9'],
    why: 'Apple reviews most apps within 48 hours. You choose when it goes live.',
    links: [{ t: 'Your app in App Store Connect', u: '{asc}', fb: 'https://appstoreconnect.apple.com/apps', k: 'web', m: 'Version page → Add for Review' }],
    todo: [
      'Version page → Add for Review → Submit. Choose Manually release this version.',
      'Rejected? Copy Apple\'s message to Claude.',
      'Approved → Release this version.',
      'AdMob → the iOS app → Link to app store.',
    ],
    wait: { l: 'Apple is reviewing', d: 2 },
    claude: { next: 'Answers a rejection and fixes what Apple asks for.' },
    send: 'Go Live A10: submitted. (Or Apple\'s message: …)',
  },

  // ---------------- More stores ----------------
  {
    id: 'm1', code: 'P1', track: 'more', title: 'Decide the PC price', time: '5 min', where: 'either',
    why: 'Phones are free with ads; PC stores have no ads, so the PC version is sold. Comparable sudoku games cost $2.99 to $4.99.',
    links: [{ t: 'The full PC store research', u: `${GH}/store-launch/pc-and-web-stores.md`, k: 'folder' }],
    todo: [
      'Pick a price. Suggested: $3.99, with a 10 to 20% launch discount on Steam.',
      'Decide whether the free web version becomes a demo (for example Sector 1, Daily and Quick Play Easy).',
      'Type your choice below and send it to Claude.',
    ],
    inputs: [{ k: 'pcPrice', l: 'PC price and web-demo choice', ph: '$3.99, web version becomes a demo' }],
    claude: { next: 'Sets up the PC edition (ad-free) and the web demo to match.' },
    send: 'Go Live P1: PC price {pcPrice}.',
  },
  {
    id: 'm2', code: 'P2', track: 'more', title: 'itch.io', time: '30 min', cost: 'free', where: 'computer',
    why: 'The quickest store: live in a day or two, good for first players and feedback.',
    links: [
      { t: 'Create an itch.io account', u: 'https://itch.io/register', k: 'web' },
      { t: 'New project', u: 'https://itch.io/game/new', k: 'web' },
      { t: 'Game file (HTML5 zip)', u: `${GHRAW}/builds/itch-io/alien-sudoku-html5.zip`, k: 'file' },
      { t: 'Cover and graphics', u: `${GH}/store-launch/assets/graphics`, k: 'folder' },
    ],
    todo: [
      'Sign up. Payments: "Collected by itch.io, paid later". Do the tax interview (W-9), or itch holds back 30%.',
      'New project → Kind: HTML → upload alien-sudoku-html5.zip → "This file will be played in the browser".',
      'Cover image: itch-cover-630x500.jpg. Screenshots: the PC ones.',
      'Genre Puzzle, tags below. AI disclosure: copy below.',
      'Price from P1 → Save → Public.',
    ],
    copy: [
      { l: 'Short description', v: val('googleShortDescription') },
      { l: 'Tags', v: 'sudoku, logic, aliens, space, relaxing' },
      { l: 'AI disclosure', v: aiDisclosure },
    ],
    claude: { did: 'Built the browser version as a ready-to-upload zip (2.0 MB).', next: 'Makes the downloadable PC builds for itch too, if you want them.' },
    send: 'Go Live P2: Alien Protocol is on itch.io: ',
  },
  {
    id: 'm3', code: 'P3', track: 'more', title: 'Microsoft Store', time: '30 min + a Windows PC', cost: 'free for individuals', where: 'computer',
    why: 'Windows players, a 12% store cut, and free code signing for the Store package.',
    links: [
      { t: 'Register as a developer', u: 'https://storedeveloper.microsoft.com/', k: 'web' },
      { t: 'Partner Center', u: 'https://partner.microsoft.com/dashboard/apps-and-games/overview', k: 'web' },
    ],
    todo: [
      'Register as an Individual: ID and a selfie, tax profile (W-9), payout account.',
      'Apps and games → New product → MSIX or PWA app → reserve Alien Protocol.',
      'Open Product identity and copy the three lines (Package/Identity/Name, Package/Identity/Publisher, Publisher display name) into the box below.',
    ],
    inputs: [{ k: 'msIdentity', l: 'Product identity (3 lines)', ph: 'Name … · Publisher CN=… · Display name …' }],
    claude: { next: 'Sets up the Store package (MSIX). Microsoft only lets it be built on a Windows PC, so Claude gives you one command to run there.' },
    send: 'Go Live P3: Microsoft Store name reserved. Product identity: {msIdentity}',
  },
  {
    id: 'm4', code: 'P4', track: 'more', title: 'Steam', time: '1 hour', cost: '$100 (paid back after $1,000 in sales)', where: 'computer',
    why: 'The main PC store. Paying the fee starts a 21-day clock, and paperwork takes 15 to 30 days, so start early.',
    links: [
      { t: 'Steam Direct', u: 'https://partner.steamgames.com/steamdirect', k: 'web' },
      { t: 'Steam partner site', u: 'https://partner.steamgames.com/', k: 'web' },
      { t: 'Steam art (capsules, library)', u: `${GH}/store-launch/assets/graphics`, k: 'folder' },
    ],
    todo: [
      'Steam account with Steam Guard and a phone number.',
      'Steam Direct → legal name, address → sign the agreement.',
      'Pay the $100 fee (this starts the 21-day clock) → you get an App ID.',
      'Tax interview (5 to 10 minutes, can\'t be saved halfway) and bank account in your legal name.',
      'Type the App ID below and send it to Claude.',
    ],
    inputs: [{ k: 'steamAppId', l: 'Steam App ID', ph: '1234560' }],
    clock: { d: 21, l: 'Steam\'s waiting period' },
    claude: { did: 'Drew every Steam image (capsules, library art, hero, logo).', next: 'Prepares the Steam build and the store page text, and adds controller support if you want the Steam Deck badge.' },
    send: 'Go Live P4: Steam fee paid. App ID {steamAppId}.',
  },
  {
    id: 'm5', code: 'P5', track: 'more', title: 'Epic Games Store (optional)', time: '1 hour', cost: '$100 (paid back after $1,000)', where: 'computer', opt: true,
    why: 'Keeps 100% of the first $1M a year, but small puzzle games get little traffic there. Do it after Steam.',
    links: [{ t: 'Epic developer portal', u: 'https://dev.epicgames.com/portal', k: 'web' }],
    todo: [
      'Create an organization, sign the agreement, pay the $100 product fee.',
      'Tax profile and payout (Hyperwallet). Verification can take 2 weeks.',
      'Tell Claude when the product exists.',
    ],
    send: 'Go Live P5: Epic product created.',
  },
  {
    id: 'm6', code: 'P6', track: 'more', title: 'GOG (after Steam)', time: '20 min', cost: 'free', where: 'computer', opt: true,
    why: 'GOG picks its games and often doesn\'t answer. Submit once Steam has reviews.',
    links: [{ t: 'Submit your game to GOG', u: 'https://lp.gog.com/submit-your-game/en', k: 'web' }],
    todo: [
      'Fill in the form (about 15 questions). Mention the AI disclosure.',
      'Wait. A "no" is common for small games.',
    ],
    copy: [{ l: 'AI disclosure', v: aiDisclosure }],
  },
];
