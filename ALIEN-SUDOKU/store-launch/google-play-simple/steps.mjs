/* Alien Protocol on Google Play: the simplest path, 12 steps from today to live.
   Plain words on purpose. The Go Live page (../go-live) has the long version of each step with every
   form answer and copy button; each step here links to its screen there (go: 'g3' …).
   Keep in step with ../go-live/steps.mjs (same order, same facts). Build: node build.mjs */
import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const here = dirname(fileURLToPath(import.meta.url));
const L = JSON.parse(readFileSync(join(here, '..', 'listing', 'listing.json'), 'utf8'));

export const GO = JSON.parse(readFileSync(join(here, '..', 'go-live', 'artifact.json'), 'utf8')).url;
export const CHAT = 'https://claude.ai/code/session_01QbbmFKRNJTBH2f6MDSenmD';
const SITE = 'https://namastegeitz.github.io/Eddie-G/alien-sudoku';
const GH = 'https://github.com/Namastegeitz/Eddie-G/blob/claude/peaceful-carson-qmcyku/ALIEN-SUDOKU';
const PLAY = 'https://play.google.com/console/';

// Phases for the timeline at the top (days are rough calendar days).
export const PHASES = [
  { t: 'Get ready', d: 1, s: 'Steps 1–2 · today' },
  { t: 'Google checks your ID', d: 3, s: 'Step 3 · a few days' },
  { t: 'Set up the app', d: 2, s: 'Steps 4–9 · about 2 hours of clicks' },
  { t: 'Closed test', d: 14, s: 'Step 10 · 14 days, can\'t be shortened' },
  { t: 'Google review', d: 7, s: 'Step 11 · up to 7 days' },
];

export const STEPS = [
  {
    id: 's1', go: 'r1', phase: 0, t: 'Make a support Gmail', time: '10 min', where: 'Phone',
    why: 'Google shows players an email address for help. A new Gmail keeps your own inbox private.',
    do: [
      'Make a new Google account, for example aliensudoku.help@gmail.com.',
      'Turn on 2-Step Verification for it.',
      'Tell Claude the new address.',
    ],
    links: [
      { t: 'Make a Google account', u: 'https://accounts.google.com/signup' },
      { t: 'Turn on 2-Step Verification', u: 'https://myaccount.google.com/signinoptions/two-step-verification' },
    ],
    tell: 'Go Live R1 done. Support email: ',
  },
  {
    id: 's2', go: 'r2', phase: 0, t: 'Send Claude your upload key', time: '5 min', where: 'Phone or computer',
    why: 'Every Google Play file must be signed with the same key. Claude needs it once to sign version 1.5.0 for you.',
    do: [
      'Find alien-sudoku-upload.jks and its password. Claude sent both to you in the chat on Dec 3.',
      'Open your Claude chat, attach the .jks file and type its password there. Never on any web page.',
      'Claude sends back AlienProtocol-1.5.0-play.aab. Save it to your phone or Google Drive.',
      'Can\'t find the key? Say so in the chat. Nothing is uploaded yet, so a new key costs nothing.',
    ],
    links: [{ t: 'Open your Claude chat', u: CHAT }],
    tell: 'Here is my Alien Protocol upload key (attached). Its password is: ',
  },
  {
    id: 's3', go: 'g1', phase: 1, t: 'Open your Google Play developer account', time: '20 min, then a few days', where: 'Phone', cost: '$25 once',
    why: 'This is your account on Google Play. Google checks your ID, so start early.',
    do: [
      'Sign in with your main Google account (not the support Gmail).',
      'Choose “Yourself” (a personal account).',
      'Developer name: Eddie G. Your legal name and address stay private.',
      'Developer email: the support Gmail from step 1.',
      'Pay $25 and upload a photo of your ID.',
      'Install the Play Console app on your Android phone, sign in, tap Verify.',
      'Wait for Google\'s email that your ID is checked. You can do step 4 meanwhile.',
    ],
    links: [
      { t: 'Play Console sign-up', u: 'https://play.google.com/console/signup' },
      { t: 'Play Console app', u: 'https://play.google.com/store/apps/details?id=com.google.android.apps.playconsole' },
    ],
  },
  {
    id: 's4', go: 'g2', phase: 2, t: 'Create the app', time: '5 min', where: 'Phone or computer',
    why: 'Reserves the name Alien Protocol in your account.',
    do: [
      'Play Console → Create app.',
      'Name: Alien Protocol: Sudoku. Language: English (United States). Game. Free.',
      'Package name, if asked: com.eddieg.aliensudoku',
      'Tick all three declarations → Create app.',
    ],
    links: [{ t: 'Open Play Console', u: PLAY }],
  },
  {
    id: 's5', go: 'g3', phase: 2, t: 'Upload the game and try it on your phone', time: '15 min', where: 'Phone or computer',
    why: 'The real game on your own phone, through Google Play, before anyone else.',
    do: [
      'Test and release → Testing → Internal testing → Create new release.',
      'If asked about signing: "Use Google-generated key".',
      'Upload AlienProtocol-1.5.0-play.aab (from step 2). Release name: 1.5.0.',
      'Save → Review release → Start rollout.',
      'Testers tab: make a list with your own Gmail → Save.',
      'Copy the join link, open it on your phone, install Alien Protocol from Play.',
    ],
    links: [{ t: 'Open Play Console', u: PLAY }],
    tell: 'Go Live G3 done. Installed from Play on my phone. Notes: ',
  },
  {
    id: 's6', go: 'g4', phase: 2, t: 'Answer Google\'s forms about the app', time: '30 min', where: 'Computer is easier',
    why: 'Google won\'t publish until every form is filled. Claude already wrote every answer.',
    do: [
      'Open step G4 on the Go Live page: it lists each form with the answer to tap.',
      'Privacy policy: paste the address below.',
      'Ads: Yes. In-app purchases (digital purchases): Yes.',
      'Content rating, target audience (13 and up), Data safety: copy the answers from G4.',
      'A question G4 doesn\'t cover? Send Claude a screenshot.',
    ],
    links: [{ t: 'Open Play Console', u: PLAY }],
    copy: L.privacyPolicyUrl.value,
  },
  {
    id: 's7', go: 'g5', phase: 2, t: 'Fill in the store page', time: '20 min', where: 'Phone or computer',
    why: 'What players see on Google Play. The text and every picture are ready.',
    do: [
      'Grow users → Store presence → Main store listing.',
      'Copy the name, short and full description from step G5 on the Go Live page.',
      'Download the picture pack below: icon, feature graphic, phone and tablet screenshots.',
      'Category: Game → Puzzle. Contact email: the support Gmail. Save.',
    ],
    links: [
      { t: 'All Google Play pictures (zip)', u: `${SITE}/play-kit/files/alien-sudoku-google-play-images.zip` },
      { t: 'Play kit page', u: `${SITE}/play-kit/` },
    ],
  },
  {
    id: 's8', go: 'g6', phase: 2, t: 'Set up AdMob so ads pay you', time: '30 min', where: 'Computer',
    why: 'Until this is done the game shows Google\'s test ads, which pay nothing.',
    do: [
      'Sign up at AdMob as an Individual.',
      'Apps → Add app → Android → not listed yet → Alien Protocol.',
      'Make 3 ad units: Banner, Interstitial, Rewarded.',
      'Privacy & messaging: publish the GDPR message and the US states message.',
      'Send Claude the app ID and the 3 ad unit IDs. Claude builds the next version with your real ads.',
    ],
    links: [{ t: 'Open AdMob', u: 'https://admob.google.com/home/' }],
    tell: 'Go Live G6 done. Android App ID ca-app-pub-…~…, banner …, interstitial …, rewarded …',
  },
  {
    id: 's9', go: 'g6b', phase: 2, t: 'Hint packs (optional, can wait)', time: '45 min', where: 'Computer', opt: true,
    why: 'Lets players buy hints for $1.99 to $4.99. Skip it for now if you like: the game hides the packs until it\'s done.',
    do: [
      'Settings → Payments profile: add your bank details.',
      'Monetize → Products → One-time products: hints_3 $1.99, hints_5 $2.99, hints_10 $4.99.',
      'Connect RevenueCat and send Claude its Android key. Every click is in the guide below.',
    ],
    links: [{ t: 'Hint pack guide', u: `${GH}/store-launch/iap-setup.md` }],
    tell: 'Go Live G6b done. RevenueCat Android key goog_…',
  },
  {
    id: 's10', go: 'g7', phase: 3, t: 'Run the 14-day test with 12 people', time: '30 min, then 14 days', where: 'Phone or computer',
    why: 'New personal accounts must have at least 12 testers for 14 days in a row before going public.',
    do: [
      'Make a Google Group (e.g. alien-sudoku-testers) and invite 15–20 people with Android phones.',
      'Play Console: Testing → Closed testing → Create track → Testers: add the group\'s email.',
      'Create new release with the newest file from Claude → all countries → roll out.',
      'Send your testers the join link and the message from step G7 on the Go Live page.',
      'Keep 12 or more in the test for 14 days. Pass their notes to Claude.',
    ],
    links: [
      { t: 'Make a Google Group', u: 'https://groups.google.com/my-groups' },
      { t: 'Open Play Console', u: PLAY },
    ],
    tell: 'Go Live G7: closed test started. Tester notes so far: ',
  },
  {
    id: 's11', go: 'g8', phase: 4, t: 'Apply for production and release', time: '30 min, then up to 7 days', where: 'Computer',
    why: 'After the 14 days Google asks a few questions about your test, then reviews the app.',
    do: [
      'Dashboard → Apply for production. Claude writes the answers from your test notes.',
      'When Google approves: Production → Create new release → newest file → Send for review.',
      'Google reviews it, usually within 7 days.',
    ],
    links: [{ t: 'Open Play Console', u: PLAY }],
    tell: 'Go Live G8: please draft my production-access answers. Test notes: ',
  },
  {
    id: 's12', go: 'g9', phase: 4, t: 'You\'re live! Two last clicks', time: '15 min', where: 'Computer',
    why: 'Connect the ads to the store listing so they earn the most.',
    do: [
      'AdMob → Alien Protocol → App settings → Link to app store → pick the Play listing.',
      'Send Claude your AdMob publisher ID (pub-…). Claude sets up app-ads.txt.',
    ],
    links: [{ t: 'Open AdMob', u: 'https://admob.google.com/home/' }],
    tell: 'Go Live G9: live on Google Play! AdMob publisher ID pub-',
  },
];
