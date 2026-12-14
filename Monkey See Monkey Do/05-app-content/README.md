# 05 · App content: every question and the answer to pick

Play Console: *Monitor and improve > Policy and programs > App content*.
Each section must be finished before the first release. The answers below
describe **this build** (1.1.0, build 2): no ads, no accounts, no data
collected, crash reports off. If any of that changes, these answers change too.

## Privacy policy

`https://namastegeitz.github.io/Eddie-G/monkey-see-monkey-do/privacy.html`

The page covers the Android app, the Shop (payments handled by Google Play),
children, and on-device saves. It's regenerated to match the build (see
"Crash reports" below), and its 14 December 2026 update (the Android app
doesn't contain the crash-report tool) goes live with the next beta-site
update.

## App access

**All functionality in my app is available without any access restrictions.**
(No login, no account, nothing locked behind a code.)

## Ads

**No, my app does not contain ads.**

## Content rating (IARC questionnaire)

- Email for the rating certificate: your contact email.
- Category: **Game**.

| Topic | Answer | Why |
|---|---|---|
| Violence (any kind, including cartoon) | **No** | The monkey trips and sees cartoon stars on a mistake; nobody is hurt, no fighting |
| Fear / horror | **No** | Vampire, skeleton and pumpkin costumes are cute, no scary scenes |
| Sexuality or nudity | **No** | |
| Bad language | **No** | |
| Drugs, alcohol, tobacco | **No** | |
| Gambling or simulated gambling | **No** | |
| Crude humour | **No** | |
| Can users interact or exchange content (chat, sharing)? | **No** | |
| Does the app share the user's location with others? | **No** | No location at all |
| Can users buy digital goods? | **Yes** | Optional Shop (packs, bundles, skin sets) |
| Random items bought with real money (loot boxes)? | **No** | Every pack says exactly what you get |
| Unrestricted internet / web browser? | **No** | |

Expected rating: **Everyone / PEGI 3 / USK 0 / IARC 3+**, with the note
"In-Game Purchases".

## Target audience and content

| Question | Answer |
|---|---|
| Target age groups | **5 and under, 6-8, 9-12, 13-15, 16-17, 18 and over** (it's made for the whole family) |
| Appeal to children | (not asked once children are in the target audience) |
| Families policy | Confirm you'll follow it: the game already does (list below) |
| Teacher Approved | Optional. Saying yes lets Google's teacher reviewers look at it for the Kids tab; it doesn't affect approval |

If you'd rather not include the very young, untick **5 and under**: the
Families policy still applies as long as any group under 13 is ticked.

### How the game meets the Families policy

| Families rule | This game |
|---|---|
| Content suitable for children everywhere in the app | Yes: cartoon dancing, no violence, no chat, no web browser |
| No advertising ID, no device identifiers (IMEI, MAC and so on) | None in the app (checked on the bundle) |
| No location | None |
| Only SDKs approved for children | Only Google's own Android, billing and in-app review libraries. The crash-report SDK is left out of the Android app while crash reports are off |
| Ads only from Google's Families self-certified ad networks | No ads at all |
| In-app purchases: clear difference between game coins and real money; no pressure tactics | Real prices shown in the Shop; bananas are earned by playing; no timers or "last chance" offers; a grown-up question before every purchase; optional monthly limit |
| No real or simulated gambling | None; no random prize boxes |
| Accurate privacy policy, rating and Data safety answers | Yes (this page) |
| Follows children's privacy laws (COPPA in the US, GDPR in Europe) | Nothing personal is collected from anyone |

## Data safety

| Question | Answer |
|---|---|
| Does your app collect or share any of the required user data types? | **No** |
| Does your app allow users to create an account? | **No** |
| (Encryption and deletion questions) | Not asked when nothing is collected |

Why "No" is right:

- Progress, settings and the purchase list stay in the app's storage on the
  phone (Settings > Your data shows, copies or deletes it).
- Purchases go through Google Play Billing. The app only gets the product ID
  and a purchase token from Google, uses it once to give the item, and keeps a
  local note (product, price, date) on the phone. Google's billing library is
  part of Google Play, covered by Google's own privacy policy, and isn't data
  the app collects.
- The app lists internet access only because Google's billing library needs
  it; the game's own code sends nothing.

Play then shows "No data collected" and "No data shared" on the store page.

## Advertising ID

**Does your app use advertising ID? No.** (The permission isn't in the app.)

## Government apps

**No.**

## Financial features

**My app doesn't provide any financial features.** (Buying items in a game
doesn't count.)

## Health

**My app does not have any health features.**

## News

**No, my app is not a news app.**

## Trader status (for this app)

Confirm the status you declared for your account (see
[01-account](../01-account/README.md)). If you're a trader, add the terms of
use link: `https://namastegeitz.github.io/Eddie-G/monkey-see-monkey-do/terms.html`.

## Anything else Play Console shows

Google adds sections now and then (for example declarations for location,
contacts, health data or VPNs). The game uses none of those, so the answer is
"No" or "doesn't apply". If a new section asks something not covered here,
ask Claude before answering.

## Crash reports (later, if you want them)

Crash reports (Sentry and Firebase Crashlytics) are built in but **off**. If
you switch them on later, before releasing that version:

1. Data safety changes to "Yes": *App info and performance: Crash logs,
   Diagnostics* and *Device or other IDs* (Crashlytics), collected, not
   shared, optional (players can turn it off), purpose: App functionality.
   The full answers are in `apps/monkey-see-monkey-do/release/03-google-play/data-safety.md`.
2. The privacy page updates itself when the game is rebuilt.
3. Because children are in the audience, check the Families policy first:
   Firebase Crashlytics would be back inside the Android app.

## US age laws and Google's Age Signals

- **Texas** (now): Google verifies the ages of some Texas users and can share an
  age range with apps through its Age Signals tool.
- **California and Brazil** (from **January 2027**): Google will share age
  ranges with apps for users there.
- Google says it doesn't require apps to use these tools; it's up to each
  developer to decide whether a law applies to them.
- The game collects nothing, shows the same child-safe content to everyone,
  and asks a grown-up question before purchases, which is the conservative
  setup. Whether any of these laws asks more of you (for example parental
  consent for purchases in Texas) is a **question for a lawyer**, as noted
  earlier in the project.
