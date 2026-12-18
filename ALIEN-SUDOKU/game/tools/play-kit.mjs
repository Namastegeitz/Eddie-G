#!/usr/bin/env node
/* ============================================================
   Google Play kit: every step, every field and every file for putting
   Alien Protocol on Google Play, made to be done from an Android phone.

   node tools/play-kit.mjs [siteDir=../builds/site]
     <siteDir>/play-kit/index.html   phone page: Copy buttons, downloads, progress
     <siteDir>/play-kit/files/...    icon, feature graphic, screenshots, all-in-one zip
     ../store-launch/google-play/COPY-PASTE.md   the same content as one file
   build-site.mjs calls this too. Text comes from store-launch/listing/listing.json.
   ============================================================ */
import { readFileSync, writeFileSync, mkdirSync, copyFileSync, statSync, rmSync, existsSync } from 'node:fs';
import { join, dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { execFileSync } from 'node:child_process';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const kitRoot = join(root, '..');
const L = JSON.parse(readFileSync(join(kitRoot, 'store-launch', 'listing', 'listing.json'), 'utf8'));
const val = (k) => L[k].value;
const pkg = JSON.parse(readFileSync(join(root, 'package.json'), 'utf8'));
const gradle = readFileSync(join(root, 'android', 'app', 'build.gradle'), 'utf8');
const VERSION = pkg.version;
const CODE = (gradle.match(/versionCode\(\(project\.findProperty\('versionCode'\) \?: '(\d+)'\)/) || [])[1] || '?';
const SITE = 'https://namastegeitz.github.io/Eddie-G/alien-sudoku/';
const EMAIL = '{{EMAIL}}';

const fullDescription = `${val('fullDescription')}\n\n${val('mobileAdsLine')}`;
const whatsNew = val('whatsNew');
const notes = (text) => `<en-US>\n${text}\n</en-US>`;

// ---------- files the phone downloads ----------
const A = join(kitRoot, 'store-launch', 'assets');
const SCENES = ['01-menu', '02-play-easy', '03-play-cadets', '04-duel', '05-play-alien', '06-campaign', '07-win'];
const FILES = [
  { id: 'icon', src: join(A, 'graphics', 'google-icon-512x512.png'), name: 'app-icon-512.png', spec: '512 × 512 PNG' },
  { id: 'feature', src: join(A, 'graphics', 'google-feature-graphic-1024x500.jpg'), name: 'feature-graphic-1024x500.jpg', spec: '1024 × 500 JPG' },
  ...SCENES.map((s, i) => ({ id: `phone${i + 1}`, src: join(A, 'screenshots', 'google-phone', `${s}.jpg`), name: `phone-${s}.jpg`, spec: '1080 × 1920' })),
  ...SCENES.map((s, i) => ({ id: `tablet${i + 1}`, src: join(A, 'screenshots', 'google-tablet-9x16', `${s}.jpg`), name: `tablet-916-${s}.jpg`, spec: '1440 × 2560' })),
];
const ZIP = 'alien-sudoku-google-play-images.zip';
const mb = (bytes) => `${(bytes / 1048576).toFixed(1)} MB`;
const kb = (bytes) => (bytes > 1048576 ? mb(bytes) : `${Math.round(bytes / 1024)} KB`);
for (const f of FILES) f.size = statSync(f.src).size;
const fileRow = (id) => ({ type: 'file', file: FILES.find((f) => f.id === id) });
const fileRows = (prefix) => FILES.filter((f) => f.id.startsWith(prefix)).map((f) => ({ type: 'file', file: f }));

// ---------- the steps ----------
// Items: copy {label, value, limit?, note?} · do {text} · answers {rows: [question, answer]} · file · link {label, href}
const STEPS = [
  {
    id: 'ready', title: 'Get ready on your phone', where: 'This page, in Chrome on your Android phone',
    items: [
      { type: 'do', text: 'You need: your Android phone, a photo ID, a payment card in your name, and $25 (paid once).' },
      { type: 'do', text: 'Open this page in Chrome and keep it in its own tab. Open Play Console in a second tab. Copy here, switch tabs, paste there.' },
      { type: 'do', text: 'If a Play Console page looks cramped: Chrome menu ⋮ → tick "Desktop site". Untick it again for this page.' },
      { type: 'do', text: `Save the app file to your phone: in your Claude chat, open AlienProtocol-${VERSION}-v${CODE}-play.aab and save it to Downloads. (Ask Claude to send it again any time.)` },
      { type: 'link', label: `Download all store images in one zip (${mb(0)})`, href: `files/${ZIP}`, zip: true },
      { type: 'do', text: 'Or download each image in steps 5 and 6. Downloads land in your phone\'s Downloads folder, which is where Play Console\'s upload buttons look. A zip must be opened in the Files app first ("Extract").' },
    ],
  },
  {
    id: 'gmail', title: 'Make the support Gmail', where: 'gmail.com or the Gmail app',
    items: [
      { type: 'do', text: 'Create a new Google account just for the game, for example aliensudoku.help@gmail.com. It is shown publicly on Google Play.' },
      { type: 'do', text: 'Turn on 2-Step Verification: myaccount.google.com → Security → 2-Step Verification.' },
      { type: 'do', text: 'Type the new address in the box at the top of this page. Every Copy button below then includes it. (It stays on this phone only.)' },
      { type: 'do', text: 'Send the address to Claude too, so the game\'s privacy and support pages show it.' },
    ],
  },
  {
    id: 'account', title: 'Create your Play Console account', where: 'play.google.com/console/signup · sign in with your MAIN Google account',
    items: [
      { type: 'do', text: 'Before you start: you must be 18 or older; your main Google account needs 2-Step Verification on; have your photo ID and a debit or credit card in your legal name (prepaid cards are refused); make the support Gmail first (step 2), because Google texts a code to it.' },
      { type: 'do', text: 'Open play.google.com/console/signup in Chrome and sign in with your main Google account (it owns the apps and the money; the support Gmail is only for players).' },
      { type: 'do', text: 'Account type: choose "Yourself" (personal use). Read and accept the Google Play Developer Distribution Agreement.' },
      { type: 'copy', label: 'Developer name (public)', value: 'Eddie G', limit: 50 },
      { type: 'do', text: 'Payments profile: create one (or pick yours). Use your real legal name and home address exactly as on your ID. Google takes your legal name and address from it; players see your name and country, not your street address.' },
      { type: 'copy', label: 'Developer email (public, gets a code)', value: EMAIL },
      { type: 'copy', label: 'Website', value: SITE },
      { type: 'do', text: 'Contact email and contact phone: your own, private (Google uses them to reach you). Verify each, and the developer email, with the one-time code Google sends.' },
      { type: 'do', text: 'Questions about you and your plans have no wrong answers. Example: "First published app: a free puzzle game for teens and adults, funded by ads."' },
      { type: 'do', text: 'Trader status, if asked now: an app with ads counts as trading. Traders show an address and phone to users (in the EU and UK at least), so a PO box or a second phone number keeps your home private. You can also set it later in Play Console (deadline Feb 1, 2027).' },
      { type: 'do', text: 'Pay the $25 fee (Visa, Mastercard, American Express, or Discover in the US). It is paid once.' },
      { type: 'do', text: 'Verify your identity: when Play Console asks, take photos of your government ID with your phone. Review usually takes a few days; you get an email.' },
      { type: 'do', text: 'Verify your Android phone: install the "Google Play Console" app from the Play Store, sign in with the same main account, and tap Verify when it asks. Personal accounts must do this before publishing.' },
      { type: 'do', text: 'Done when Play Console\'s home page shows no red "Verify" banners. You can create the app (next step) while the ID check is still pending.' },
    ],
  },
  {
    id: 'create', title: 'Create the app', where: 'Play Console → Home → Create app',
    items: [
      { type: 'copy', label: 'App name', value: val('appName'), limit: 30 },
      { type: 'answers', rows: [['Default language', 'English (United States) – en-US'], ['App or game', 'Game'], ['Free or paid', 'Free']] },
      { type: 'copy', label: 'Package name (if asked; it can never change)', value: 'com.eddieg.aliensudoku' },
      { type: 'answers', title: 'Declarations', rows: [['Developer Program Policies', 'Tick'], ['Play App Signing Terms of Service', 'Tick'], ['US export laws', 'Tick (the game only uses standard HTTPS)']] },
      { type: 'do', text: 'Tap "Create app". The package name must match the app file exactly, so type it as shown; players never see it. The name players see is Alien Protocol.' },
    ],
  },
  {
    id: 'settings', title: 'Select an app category and provide contact details (Store settings)', where: 'Grow users → Store presence → Store settings',
    items: [
      { type: 'answers', rows: [['App category', 'Game → Puzzle'], ['Tags', 'Up to 5 that are offered and fit: Puzzle, Logic, Brain games, Casual, Board']] },
      { type: 'copy', label: 'Contact email', value: EMAIL },
      { type: 'copy', label: 'Website', value: SITE },
      { type: 'do', text: 'Phone number: leave empty. External marketing: leave on. Save.' },
    ],
  },
  {
    id: 'listing', title: 'Set up your store listing', where: 'Grow users → Store presence → Store listings → your default listing',
    items: [
      { type: 'copy', label: 'App name', value: val('appName'), limit: 30 },
      { type: 'copy', label: 'Short description', value: val('googleShortDescription'), limit: 80 },
      { type: 'copy', label: 'Full description', value: fullDescription, limit: 4000, long: true },
      { type: 'do', text: 'App icon: upload app-icon-512.png. Feature graphic: upload feature-graphic-1024x500.jpg. Video: leave empty.' },
      fileRow('icon'), fileRow('feature'),
      { type: 'do', text: 'Phone screenshots: upload all 7 in this order (1 to 7).' },
      ...fileRows('phone'),
      { type: 'do', text: '7-inch tablet screenshots AND 10-inch tablet screenshots: upload these same 7 tablet images (1440 × 2560, 9:16, the names start with tablet-916) to both, in order 1 to 7. Chromebook: leave empty. Save.' },
      ...fileRows('tablet'),
    ],
  },
  {
    id: 'content', title: 'Finish setting up your game (App content forms)', where: 'Dashboard → "Finish setting up your game" (or Monitor and improve → Policy and programs → App content)',
    items: [
      { type: 'do', text: 'Same order as Google\'s list. Items 1 to 10 are below. The last two are earlier on this page: "Select an app category and provide contact details" is step 5 (Store settings), and "Set up your store listing" is step 6.' },
      { type: 'copy', label: '1. Set privacy policy: privacy policy URL', value: val('privacyPolicyUrl') },
      { type: 'answers', title: '2. Sign in details (was "App access")', rows: [
        ['Is any part of your app restricted?', 'No'],
        ['Why', 'No sign-in anywhere, and nothing needs payment: every mode, level and puzzle is free. Hint packs only add extra hints (3 free hints per puzzle, plus ad hints)'],
      ] },
      { type: 'answers', title: '3. Ads', rows: [['Does your app contain ads?', 'Yes, my app contains ads']] },
      { type: 'copy', label: '4. Content rating: email address', value: EMAIL },
      { type: 'answers', title: '4. Content rating: questionnaire (category: Game)', rows: [
        ['Violence, blood, or gory images', 'Yes, then the mildest answers: references or threats only, cartoon fantasy aliens, nothing shown happening to anyone, no blood, no gore (the Alien-level aliens joke that you are a "snack" and that "the hunt" goes on)'],
        ['Scary or frightening content', 'Yes, the mildest option: non-realistic cartoon monsters (the Gnarly Horde, the visitors\' ship)'],
        ['Sexual content or nudity', 'No'],
        ['Bad language, crude humor', 'No'],
        ['Drugs, alcohol, tobacco', 'No'],
        ['Gambling or simulated gambling', 'No'],
        ['Users interact or share content', 'No (the name you type stays on the phone)'],
        ['Shares location with other users', 'No'],
        ['Digital purchases', 'Yes: in-app purchases (optional hint packs). The rating stays the same; the listing adds "In-app purchases"'],
        ['Unrestricted web access or search', 'No'],
        ['Expected rating', 'Everyone or Everyone 10+ / PEGI 7 / IARC 7+'],
      ] },
      { type: 'do', text: 'Content rating: Save → Next → Submit. The rating shows up straight away.' },
      { type: 'answers', title: '5. Target audience and content', rows: [
        ['Target age groups', 'Tick 13–15, 16–17 and 18 and over ONLY (no under-13 groups)'],
        ['Could the store listing unintentionally appeal to children?', 'Yes (cute cartoon art). Accept a "Not designed for children" label if offered'],
      ] },
      { type: 'answers', title: '6. Data safety: first screen', rows: [
        ['Does your app collect or share any of the required user data types?', 'Yes'],
        ['Is all of the user data collected by your app encrypted in transit?', 'Yes'],
        ['Account creation', 'My app does not allow users to create an account'],
        ['A way to request data deletion', 'No (no accounts; players can reset their advertising ID in Android settings)'],
      ] },
      { type: 'answers', title: '6. Data safety: data types to tick', rows: [
        ['Location', 'Approximate location'],
        ['App activity', 'App interactions'],
        ['App info and performance', 'Crash logs · Diagnostics (crash reports go to Sentry; players can turn them off in Settings)'],
        ['Device or other IDs', 'Device or other IDs'],
        ['Financial info', 'Purchase history (the hint packs)'],
        ['Everything else', 'Leave unticked'],
      ] },
      { type: 'answers', title: '6. Data safety: for EACH ticked type', rows: [
        ['Collected / Shared', 'Tick both, except Purchase history: Collected only (not shared)'],
        ['Processed ephemerally?', 'No'],
        ['Required or optional?', 'Collection is required'],
        ['Purposes: location, app interactions', 'Advertising or marketing · Analytics · Fraud prevention, security, and compliance'],
        ['Purposes: device IDs', 'App functionality · Advertising or marketing · Analytics · Fraud prevention, security, and compliance'],
        ['Purposes: crash logs, diagnostics', 'App functionality · Analytics · Fraud prevention, security, and compliance'],
        ['Purposes: purchase history', 'App functionality · Analytics'],
      ] },
      { type: 'do', text: 'Data safety ends on a preview: check it, then Save.' },
      { type: 'answers', title: '7. Government apps', rows: [['Is your app developed by or on behalf of a government?', 'No']] },
      { type: 'answers', title: '8. Financial features', rows: [['Choose', 'My app doesn\'t provide any financial features']] },
      { type: 'answers', title: '9. Health', rows: [['Choose', 'My app does not have any health features']] },
      { type: 'answers', title: '10. Trader status', rows: [
        ['Are you a trader?', 'I\'m a trader (the game earns money from ads and hint packs)'],
        ['What players see', 'In the EU (and UK), your name, address, phone number and email show on the listing. A PO box or a second phone number keeps your home private'],
        ['Not ready yet?', 'Leave it and come back later (Google\'s deadline: Feb 1, 2027)'],
      ] },
      { type: 'copy', label: '10. Trader status: email shown to players', value: EMAIL },
      { type: 'answers', title: 'If Google also asks', rows: [
        ['News apps', 'No'],
        ['Advertising ID', 'Yes. Purposes: Advertising or marketing · Analytics · Fraud prevention, security, and compliance'],
      ] },
      { type: 'do', text: 'Each form gets a green tick when it is done. Then do steps 5 and 6 if you haven\'t yet.' },
    ],
  },
  {
    id: 'internal', title: 'Internal test: install it from Google Play', where: 'Test and release → Testing → Internal testing',
    items: [
      { type: 'do', text: 'Tap "Create new release". If asked about app signing: "Use Google-generated key" (Play App Signing), Continue.' },
      { type: 'do', text: `Upload: tap Upload and pick AlienProtocol-${VERSION}-v${CODE}-play.aab from Downloads.` },
      { type: 'copy', label: 'Release name', value: `${VERSION} (${CODE})`, limit: 50 },
      { type: 'copy', label: 'Release notes', value: notes('First test build: the full game. Ads are test ads for now.'), limit: 500 },
      { type: 'do', text: 'Next → Save → "Start rollout to Internal testing". Then the Testers tab: Create email list, name it "Me", add your own Gmail, Save, and tick the list.' },
      { type: 'do', text: 'On the Testers tab, under "How testers join your test", tap Copy link (Google calls it the shareable link; every track has its own). Open that link on this phone, accept the invite, then install Alien Protocol from Google Play. The link can take a few hours to start working the first time. (Delete any copy you installed from a file first.)' },
    ],
  },
  {
    id: 'closed', title: 'Closed test: 12 testers for 14 days', where: 'Test and release → Testing → Closed testing',
    items: [
      { type: 'do', text: 'New personal accounts must run this before going public: at least 12 testers stay opted in for 14 days in a row. Invite 15–20 in case some drop out.' },
      { type: 'do', text: 'Use the "Alpha" track (or Create track). Countries / regions: Add countries → select all.' },
      { type: 'do', text: 'Testers: Create email list "Alien Protocol testers" and paste their Gmail addresses, separated by commas. Or tap Upload CSV file: a plain text file with one address per line, no commas, no header (uploading replaces the addresses already typed).' },
      { type: 'do', text: 'Easier for friends: a Google Group instead of collecting emails. groups.google.com → Create group "Alien Protocol testers" (alien-protocol-testers@googlegroups.com), Who can join: Anyone can join, Who can see members: Group managers. Then Testers → Google Groups → add that address. Testers join the group themselves.' },
      { type: 'copy', label: 'Feedback email for testers', value: EMAIL },
      { type: 'do', text: 'Before this step, finish steps 5 to 7 (store settings, store listing, the App content forms): Google reviews a closed test and will not send it until they are done.' },
      { type: 'do', text: 'Create new release → "Add from library" → pick the same build → release notes below → Next → Save → Start rollout (if Publishing overview lists changes, tap "Send changes for review"). Google reviews closed tests first, usually in a day or two, sometimes up to a week.' },
      { type: 'copy', label: 'Release notes', value: notes('Thanks for testing! Please play a few puzzles every couple of days for two weeks. Try the campaign, the daily puzzle and Alien Duel. Report anything odd in Settings > Send feedback.'), limit: 500 },
      { type: 'copy', label: 'Closed test join link (check it matches Copy link on the Testers tab)', value: 'https://play.google.com/apps/testing/com.eddieg.aliensudoku' },
      { type: 'do', text: 'The link works once Google has approved the closed test, and only for Google accounts on your tester list or in your group. Using a group? Add "First join this group: https://groups.google.com/g/alien-protocol-testers" to the top of the message.' },
      { type: 'copy', label: 'Message to send your testers', value: 'Hi! I made a game called Alien Protocol (Sudoku with alien glyphs) and need testers on Android before it goes public. It takes 2 minutes:\n1. Open this link on your Android phone: https://play.google.com/apps/testing/com.eddieg.aliensudoku\n2. Tap "Become a tester", then "download it on Google Play".\n3. Please keep it installed for 14 days and play a few puzzles now and then. Google counts testers who stay.\nFeedback is welcome: Settings > Send feedback in the game. Thank you!', long: true },
      { type: 'do', text: 'During the 14 days: never remove testers. Dashboard shows how many testers are opted in and for how long. Message testers on day 5 and day 10 to play again (the daily puzzle helps). Uploading a newer build to this track (the real-ads one from step 10) is fine: testers stay opted in. Note their feedback for step 11.' },
    ],
  },
  {
    id: 'admob', title: 'Real ads with AdMob (before going public)', where: 'admob.google.com (Chrome, "Desktop site" on)',
    items: [
      { type: 'do', text: 'Sign up with your MAIN Google account as an Individual (can\'t be changed later). Add payment details so the account can be verified.' },
      { type: 'do', text: 'Apps → Add app → Android → "Is the app listed on a supported app store?" No →' },
      { type: 'copy', label: 'App name in AdMob', value: 'Alien Protocol' },
      { type: 'do', text: 'In the new app, create three ad units with these names (defaults are fine; rewarded: reward amount 1, item "hint"):' },
      { type: 'copy', label: 'Ad unit 1 (Banner)', value: 'Alien Protocol banner' },
      { type: 'copy', label: 'Ad unit 2 (Interstitial)', value: 'Alien Protocol interstitial' },
      { type: 'copy', label: 'Ad unit 3 (Rewarded)', value: 'Alien Protocol rewarded' },
      { type: 'do', text: 'Privacy & messaging → GDPR → Create message (pick the app, defaults, Publish). Then US states regulations → Create message with "All current and future supported US states" → Publish.' },
      { type: 'do', text: 'Blocking controls → Content → Maximum ad content rating: PG (or G).' },
      { type: 'do', text: 'Send Claude the App ID (ca-app-pub-…~…) and the three ad unit IDs (ca-app-pub-…/…). Claude sends back a new .aab with real ads. Upload it to the closed test ("Create new release"). Never tap your own live ads.' },
    ],
  },
  {
    id: 'apply', title: 'Apply for production (after day 14)', where: 'Dashboard → Apply for production',
    items: [
      { type: 'do', text: 'Edit the bracketed parts with your real numbers before pasting.' },
      { type: 'copy', label: 'How did you recruit testers? Describe the engagement', value: 'I invited [number] friends, family members and puzzle fans by email and messaging, and [number] stayed opted in for the full 14 days. Testers played the campaign, daily puzzles, Quick Play and Alien Duel on a range of Android phones, several of them every few days.', long: true },
      { type: 'copy', label: 'Summarize the feedback you received', value: 'Testers liked the alien glyph look, the campaign map and the daily puzzle. They reported [main points, e.g. small text on small phones, an ad placement, a bug]. Feedback came through the in-game Send feedback button and messages.', long: true },
      { type: 'copy', label: 'Who is the app for, and what value does it give?', value: 'Alien Protocol is a free Sudoku puzzle game for teens and adults. It replaces numbers with alien glyphs and adds a 54-level campaign, a new puzzle every day, a race against a computer rival, hints that explain the solving technique, and a relaxing Zen mode. It plays offline and needs no account.', long: true },
      { type: 'copy', label: 'What changed after the test, and why is it ready?', value: 'Based on tester feedback I [changes, e.g. adjusted text size and fixed reported bugs], switched to real ads with a PG content limit and Google\'s consent message, and checked Android vitals: [crash and ANR rates, e.g. no crashes reported]. Every release also passes 171 unit tests and 95 automated play-through tests.', long: true },
      { type: 'do', text: 'Google usually answers within 7 days. If it asks for more, Claude can help redraft.' },
    ],
  },
  {
    id: 'production', title: 'Go live', where: 'Test and release → Production',
    items: [
      { type: 'do', text: 'Countries / regions → Add countries → select all. Then Create new release → "Add from library" → pick the build with real ads.' },
      { type: 'copy', label: 'Release notes', value: notes(whatsNew), limit: 500 },
      { type: 'do', text: 'Next → Save → "Send for review". Review usually takes a few days.' },
      { type: 'do', text: 'When Play Console asks for trader status (due Feb 1, 2027): an app with ads counts as trading. Traders show an address and phone on the listing, so use a PO box or a second number if you want privacy.' },
      { type: 'do', text: 'After it is live: AdMob → your app → App settings → "Link to app store" → pick the Play listing. Tell Claude, who then sets up app-ads.txt.' },
    ],
  },
];

// ---------- the copy-and-paste file ----------
function markdown() {
  const out = [`# Alien Protocol on Google Play: copy and paste\n`,
    `Version ${VERSION} (version code ${CODE}). Made by \`game/tools/play-kit.mjs\` from \`store-launch/listing/listing.json\`.`,
    `On your phone, the same steps with Copy buttons and image downloads: ${SITE}play-kit/\n`,
    'Replace **[your support Gmail]** with the support address you made in step 2.\n'];
  STEPS.forEach((s, n) => {
    out.push(`## ${n + 1}. ${s.title}\n\n*Where:* ${s.where}\n`);
    for (const it of s.items) {
      if (it.type === 'do') out.push(`- ${it.text}`);
      else if (it.type === 'copy') {
        const v = it.value.replaceAll(EMAIL, '[your support Gmail]');
        out.push(`\n**${it.label}**${it.limit ? ` (${v.length}/${it.limit})` : ''}\n\n\`\`\`text\n${v}\n\`\`\`\n`);
      } else if (it.type === 'answers') {
        out.push(`\n${it.title ? `**${it.title}**\n\n` : ''}| Question | Answer |\n|---|---|\n${it.rows.map(([q, a]) => `| ${q} | ${a} |`).join('\n')}\n`);
      } else if (it.type === 'file') out.push(`- File: \`${it.file.name}\` (${it.file.spec}, ${kb(it.file.size)}), from \`${it.file.src.replace(kitRoot + '/', 'ALIEN-SUDOKU/')}\``);
      else if (it.type === 'link') out.push(`- ${it.label.replace(mb(0), 'zip')}: ${SITE}play-kit/${it.href}`);
    }
    out.push('');
  });
  return out.join('\n');
}

// ---------- the phone page ----------
const esc = (s) => String(s).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');
function page(zipSize) {
  let copyId = 0;
  const item = (it) => {
    if (it.type === 'do') return `<p class="do">${esc(it.text)}</p>`;
    if (it.type === 'copy') {
      const id = `c${++copyId}`;
      return `<div class="copy${it.long ? ' long' : ''}"><div class="copy-head"><span class="copy-label">${esc(it.label)}</span>${it.limit ? `<span class="count" data-for="${id}" data-limit="${it.limit}"></span>` : ''}</div>
<pre class="copy-text" id="${id}" data-raw="${esc(it.value)}">${esc(it.value)}</pre><button class="btn copy-btn" type="button" data-copy="${id}">Copy</button></div>`;
    }
    if (it.type === 'answers') return `${it.title ? `<h4>${esc(it.title)}</h4>` : ''}<dl class="answers">${it.rows.map(([q, a]) => `<div><dt>${esc(q)}</dt><dd>${esc(a)}</dd></div>`).join('')}</dl>`;
    if (it.type === 'file') return `<a class="file" href="files/${esc(it.file.name)}" download><img src="files/${esc(it.file.name)}" alt="" loading="lazy"><span><b>${esc(it.file.name)}</b><small>${esc(it.file.spec)} · ${kb(it.file.size)}</small></span><span class="btn small">Download</span></a>`;
    if (it.type === 'link') return `<a class="btn wide" href="${esc(it.href)}" download>${esc(it.label.replace(mb(0), mb(zipSize)))}</a>`;
    return '';
  };
  const steps = STEPS.map((s, n) => `<details class="step" id="step-${s.id}" data-step="${s.id}"${n === 0 ? ' open' : ''}>
<summary><span class="num">${n + 1}</span><span class="st"><b>${esc(s.title)}</b><small>${esc(s.where)}</small></span><span class="tick" aria-hidden="true"></span></summary>
<div class="body">${s.items.map(item).join('\n')}
<label class="done-row"><input type="checkbox" class="done" data-step="${s.id}"> Done with this step</label></div></details>`).join('\n');
  return `<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<meta name="robots" content="noindex">
<meta name="theme-color" content="#05010f">
<title>Alien Protocol Play Kit</title>
<link rel="icon" href="../img/icon-192.png">
<style>
/* VOICE everyday tool for one person on a phone, calm and exact
   IDEA a mission checklist from the game: numbered stations, green when done
   PICTURE the progress ring and the step list are the page
   COLOUR the game's deep space ground, neon green for done and copy, pink for limits
   TYPE system sans for speed; monospace only inside copy boxes
   LAYOUT one column, sticky progress bar, big tap targets; same on desktop, narrower */
:root{color-scheme:dark;--bg:#07021a;--panel:#140a2e;--line:rgba(180,107,255,.3);--ink:#efeaff;--dim:#b9b3d4;--green:#39ff9c;--pink:#ff4fd8;--cyan:#3de8ff}
*{box-sizing:border-box;min-width:0}
html{scroll-padding-top:84px}
body{margin:0;background:radial-gradient(ellipse at 50% -10%,#2a0d55 0%,var(--bg) 55%) fixed,var(--bg);color:var(--ink);font:16px/1.5 system-ui,-apple-system,"Segoe UI",Roboto,sans-serif;overflow-x:clip}
main{max-width:760px;margin:0 auto;padding:0 max(16px,env(safe-area-inset-left)) 60px}
header.top{position:sticky;top:0;z-index:5;background:rgba(7,2,26,.94);border-bottom:1px solid var(--line);padding:10px max(16px,env(safe-area-inset-left));padding-top:max(10px,env(safe-area-inset-top))}
.top-in{max-width:760px;margin:0 auto;display:flex;align-items:center;gap:12px}
.top-in img{width:36px;height:36px;border-radius:9px}
.top-in h1{flex:1;margin:0;font-size:18px;line-height:1.15}
.top-in h1 small{display:block;color:var(--dim);font-weight:400;font-size:13px}
.bar{height:6px;border-radius:3px;background:rgba(255,255,255,.1);margin:8px auto 0;max-width:760px;overflow:hidden}
.bar i{display:block;height:100%;width:0;background:var(--green);transition:width .3s}
.intro{margin:18px 0 6px;color:var(--dim)}
.email{display:grid;gap:6px;margin:14px 0 18px;padding:14px;border-radius:16px;background:var(--panel);border:1px solid var(--line)}
.email label{font-weight:600}
.email input{font:16px system-ui,sans-serif;padding:12px;border-radius:10px;border:1px solid var(--line);background:#0b0420;color:var(--ink);width:100%}
.email small{color:var(--dim)}
.step{margin:12px 0;border-radius:18px;background:var(--panel);border:1px solid var(--line)}
.step[open]{border-color:color-mix(in srgb,var(--green) 55%,var(--line))}
summary{list-style:none;display:flex;align-items:center;gap:12px;padding:14px;cursor:pointer;min-height:64px}
summary::-webkit-details-marker{display:none}
.num{flex:none;display:grid;place-items:center;width:34px;height:34px;border-radius:50%;border:2px solid var(--line);font-weight:700}
.st{flex:1;display:grid}
.st small{color:var(--dim);font-size:13px}
.tick{flex:none;width:26px;height:26px;border-radius:50%;border:2px solid var(--line)}
.step.is-done .num{background:var(--green);border-color:var(--green);color:#05010f}
.step.is-done .tick{background:var(--green);border-color:var(--green);box-shadow:inset 0 0 0 5px var(--panel)}
.body{padding:0 14px 14px}
.do{margin:10px 0}
h4{margin:16px 0 6px;font-size:15px;color:var(--cyan)}
.copy{margin:12px 0;padding:12px;border-radius:14px;background:#0b0420;border:1px solid var(--line)}
.copy-head{display:flex;justify-content:space-between;gap:10px;align-items:baseline}
.copy-label{font-weight:600}
.count{font-size:13px;color:var(--dim);white-space:nowrap}
.count.over{color:var(--pink);font-weight:700}
.copy-text{margin:8px 0 10px;white-space:pre-wrap;overflow-wrap:anywhere;font:14px/1.45 ui-monospace,Menlo,Consolas,monospace;color:var(--ink);max-height:7.5em;overflow:auto}
.copy.long .copy-text{max-height:14em}
.btn{display:inline-flex;align-items:center;justify-content:center;min-height:44px;padding:0 18px;border-radius:999px;border:0;background:var(--green);color:#05010f;font:600 16px system-ui,sans-serif;text-decoration:none;cursor:pointer}
.btn.copied{background:var(--cyan)}
.btn.small{min-height:36px;padding:0 14px;font-size:14px;background:rgba(57,255,156,.15);color:var(--green);border:1px solid var(--green)}
.btn.wide{display:flex;margin:10px 0;width:100%}
.btn:focus-visible,summary:focus-visible,input:focus-visible{outline:3px solid var(--cyan);outline-offset:2px}
.answers{margin:6px 0;display:grid;gap:6px}
.answers div{display:grid;grid-template-columns:minmax(0,1fr) minmax(0,1.2fr);gap:10px;padding:10px;border-radius:12px;background:#0b0420}
.answers dt{color:var(--dim)}
.answers dd{margin:0;font-weight:600}
@media(max-width:480px){.answers div{grid-template-columns:minmax(0,1fr)}}
.file{display:flex;align-items:center;gap:12px;margin:8px 0;padding:8px;border-radius:14px;background:#0b0420;border:1px solid var(--line);color:var(--ink);text-decoration:none}
.file img{width:52px;height:52px;object-fit:cover;border-radius:8px;flex:none;background:#000}
.file span:nth-child(2){flex:1;display:grid}
.file b{font-size:14px;overflow-wrap:anywhere}
.file small{color:var(--dim);font-size:13px}
.done-row{display:flex;align-items:center;gap:10px;margin-top:14px;padding:12px;border-radius:12px;background:rgba(57,255,156,.08);font-weight:600;min-height:48px}
.done-row input{width:22px;height:22px;accent-color:var(--green)}
footer{color:var(--dim);font-size:13px;text-align:center;margin-top:30px}
footer a{color:var(--dim)}
.toast{position:fixed;left:50%;bottom:max(18px,env(safe-area-inset-bottom));transform:translateX(-50%);background:var(--green);color:#05010f;font-weight:700;padding:10px 18px;border-radius:999px;opacity:0;transition:opacity .2s;pointer-events:none}
.toast.on{opacity:1}
@media(prefers-reduced-motion:reduce){.bar i,.toast{transition:none}}
</style>
</head>
<body>
<header class="top"><div class="top-in"><img src="../img/icon-192.png" alt=""><h1>Alien Protocol on Google Play<small>Version ${esc(VERSION)} · <span id="progress-text">0 of ${STEPS.length} steps done</span></small></h1></div><div class="bar"><i id="bar"></i></div></header>
<main>
<p class="intro">Open this page in Chrome on your Android phone, next to Play Console. Tap <b>Copy</b>, switch tabs, paste. Tick each step when it's done; your ticks stay on this phone.</p>
<div class="email"><label for="support-email">Your support email (from step 2)</label><input id="support-email" type="email" inputmode="email" autocomplete="email" placeholder="aliensudoku.help@gmail.com"><small>Fills every Copy box that needs it. Saved on this phone only.</small></div>
${steps}
<footer>Alien Protocol · <a href="../privacy.html">Privacy policy</a> · <a href="../support.html">Support</a></footer>
</main>
<div class="toast" id="toast" role="status" aria-live="polite">Copied</div>
<script>
{
  const KEY = 'alien-sudoku:play-kit';
  const load = () => { try { return JSON.parse(localStorage.getItem(KEY) || '{}'); } catch (e) { return {}; } };
  const save = (s) => { try { localStorage.setItem(KEY, JSON.stringify(s)); } catch (e) {} };
  const state = load();
  state.done = state.done || {};
  const emailBox = document.getElementById('support-email');
  emailBox.value = state.email || '';
  const fill = (raw) => raw.split('{{EMAIL}}').join(state.email || '[your support Gmail]');
  const render = () => {
    for (const pre of document.querySelectorAll('.copy-text')) pre.textContent = fill(pre.dataset.raw);
    for (const c of document.querySelectorAll('.count')) {
      const n = document.getElementById(c.dataset.for).textContent.length;
      const lim = Number(c.dataset.limit);
      c.textContent = n + ' / ' + lim;
      c.classList.toggle('over', n > lim);
    }
    const steps = [...document.querySelectorAll('.step')];
    let done = 0;
    for (const s of steps) {
      const on = !!state.done[s.dataset.step];
      s.classList.toggle('is-done', on);
      s.querySelector('.done').checked = on;
      if (on) done++;
    }
    document.getElementById('progress-text').textContent = done + ' of ' + steps.length + ' steps done';
    document.getElementById('bar').style.width = (done / steps.length * 100) + '%';
  };
  emailBox.addEventListener('input', () => { state.email = emailBox.value.trim(); save(state); render(); });
  const toast = document.getElementById('toast');
  let timer = 0;
  const flash = (text) => { toast.textContent = text; toast.classList.add('on'); clearTimeout(timer); timer = setTimeout(() => toast.classList.remove('on'), 1400); };
  const fallbackCopy = (text) => {
    const t = document.createElement('textarea');
    t.value = text; t.setAttribute('readonly', ''); t.style.position = 'fixed'; t.style.opacity = '0';
    document.body.appendChild(t); t.select(); t.setSelectionRange(0, text.length);
    let ok = false; try { ok = document.execCommand('copy'); } catch (e) {}
    t.remove(); return ok;
  };
  document.addEventListener('click', async (e) => {
    const b = e.target.closest('[data-copy]');
    if (!b) return;
    const text = document.getElementById(b.dataset.copy).textContent;
    let ok = false;
    try { await navigator.clipboard.writeText(text); ok = true; } catch (err) { ok = fallbackCopy(text); }
    if (ok) { b.textContent = 'Copied'; b.classList.add('copied'); setTimeout(() => { b.textContent = 'Copy'; b.classList.remove('copied'); }, 1500); flash('Copied'); }
    else { const r = document.createRange(); r.selectNodeContents(document.getElementById(b.dataset.copy)); const s = getSelection(); s.removeAllRanges(); s.addRange(r); flash('Selected: tap Copy in the menu'); }
  });
  document.addEventListener('change', (e) => {
    const c = e.target.closest('.done');
    if (!c) return;
    state.done[c.dataset.step] = c.checked; save(state); render();
    if (c.checked) {
      const step = c.closest('.step'); step.open = false;
      const next = step.nextElementSibling;
      if (next && next.classList.contains('step')) { next.open = true; next.scrollIntoView({ block: 'start', behavior: matchMedia('(prefers-reduced-motion: reduce)').matches ? 'auto' : 'smooth' }); }
    }
  });
  render();
  // A link like play-kit/#step-content opens that step and scrolls to it.
  const target = location.hash && document.getElementById(location.hash.slice(1));
  if (target && target.classList.contains('step')) {
    document.querySelectorAll('.step[open]').forEach((d) => { if (d !== target) d.open = false; });
    target.open = true; target.scrollIntoView({ block: 'start' });
  }
}
</script>
</body>
</html>
`;
}

export function buildPlayKit(siteDir) {
  const kitDir = join(siteDir, 'play-kit');
  const files = join(kitDir, 'files');
  rmSync(kitDir, { recursive: true, force: true });
  mkdirSync(files, { recursive: true });
  for (const f of FILES) copyFileSync(f.src, join(files, f.name));
  execFileSync('zip', ['-q', '-j', '-0', join(files, ZIP), ...FILES.map((f) => join(files, f.name))]);
  const zipSize = statSync(join(files, ZIP)).size;
  writeFileSync(join(kitDir, 'index.html'), page(zipSize));
  const mdDir = join(kitRoot, 'store-launch', 'google-play');
  mkdirSync(mdDir, { recursive: true });
  writeFileSync(join(mdDir, 'COPY-PASTE.md'), markdown());
  return { kitDir, zipSize, steps: STEPS.length, files: FILES.length };
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const siteDir = resolve(process.argv[2] || join(kitRoot, 'builds', 'site'));
  if (!existsSync(siteDir)) { console.error(`No site at ${siteDir}: run tools/build-site.mjs first.`); process.exit(1); }
  const r = buildPlayKit(siteDir);
  console.log(`Play kit: ${r.steps} steps, ${r.files} images, zip ${mb(r.zipSize)} -> ${r.kitDir}`);
}
