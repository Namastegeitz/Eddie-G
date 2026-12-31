# App content answers (Play Console > Monitor and improve > Policy and programs > App content)

Answers for the build made from this repo with **no ads** and **no crash-report
keys** (the recommended first release: see "Crash reports" at the end).
Checked against the game's code on 14 Dec 2026. Answer the real forms
honestly on the day; if the game changes, the answers change.

## Privacy policy

https://namastegeitz.github.io/Eddie-G/canopy-crossing/privacy-policy.html
(the same text as `policy/privacy-policy.html`; step 5 of the guide). The
game also shows it in **Settings > Privacy policy**, which Google requires.

## App access

**All functionality is available without any special access.** No login, no
account, no code. (Purchases are optional; reviewers can play every jungle by
playing.)

## Ads

**No, my app does not contain ads.** (The ad code is switched off for good in
this build: `[canopy] ads/enabled=false`; no ad SDK is included.)

## Content rating (IARC questionnaire)

- Email for the rating certificate: your support email.
- Category: **Game**.

| Question topic | Answer | Why |
|---|---|---|
| Violence | **Yes, cartoon or fantasy violence, mild, not realistic.** No blood, no gore, no violence against people. | Cartoon animals get "snapped up" by crocodiles, "bitten" by snakes or "flattened" by trucks; the animal flashes and the run restarts. No people on screen. |
| Fear / scary scenes | Mild startling moments only | Crocodiles bursting from water, eagles swooping |
| Sexuality, nudity | No | |
| Language (swearing) | No | |
| Controlled substances (drugs, alcohol, tobacco) | No | |
| Crude humour | No (animals pull silly faces; nothing crude) | |
| Gambling, simulated gambling, loot boxes | **No** | No random paid items: every product says exactly what it gives before you buy |
| Users can interact or exchange content | **No** | No chat, no user content, no friends list |
| Shares the user's location | No | |
| Lets users buy digital goods | **Yes** | Diamonds, map and animal packs, bundles, Expedition Pass |
| Unrestricted internet access / web browser | No | |

Expected result: ESRB **Everyone**, PEGI **3** or **7**, with the
**In-Game Purchases** notice.

## Target audience and content

- Target age groups: tick **all of them**, including **5 and under, 6 to 8, 9 to 12**, 13 to 15, 16 to 17 and 18+.
  (If you'd rather not be under the Families policy, choose 13+ only, but then the store page must not mainly appeal to children; a cartoon frog game is likely to be judged as appealing to children, so all ages is the honest answer.)
- "Could your store listing unintentionally appeal to children?": not asked once children are in the target audience.
- **Families policy commitments** (Google asks you to accept them). The build meets them:
  - No ads, so no ad SDK rules apply.
  - No advertising ID, no Android ID, no device identifiers or location are collected or sent (checked: the bundle asks for no `AD_ID` permission).
  - No third-party SDK that collects data (crash reporting is not built in; see the end).
  - Purchases: no pressure tactics; prices in real money are shown by Google Play's own sheet; Diamonds and Gold are clearly game currencies.
  - A privacy policy that covers children.
- Teacher Approved: the game may be reviewed for it automatically; nothing to do.

## Data safety

**Does your app collect or share any of the required user data types?** **No.**

Why that is correct for this build:

| Data | What happens | Declare? |
|---|---|---|
| Purchases and payment details | Google Play's billing collects them directly; the game never sees card details. Google's FAQ: no need to declare data the payment service collects when the app never accesses it. The game only receives "you own item X" and keeps that on the phone. | No |
| Progress, settings, game event log | Stored only on the phone, never sent | No (on-device data isn't "collected") |
| Settings check (remote switches) | The game downloads a small public file from GitHub Pages; it sends nothing about the player | No |
| Crash reports | Not built in to this release | No (see below) |

Other answers on the form:

- Is all user data encrypted in transit? There's nothing collected; if asked, **Yes** (the only connection, the settings check, uses HTTPS).
- Do you provide a way for users to request that their data be deleted? There's nothing stored by you; choose the option for apps that don't collect data. Players can wipe everything on the phone: **Settings > Reset all progress**.
- Independent security review: No.

## Advertising ID

**No**, the app doesn't use an advertising ID.

## Government apps, financial features, health, news, COVID-19

- Government app: **No**.
- Financial features: **My app doesn't provide any financial features** (selling items inside a game isn't a financial feature).
- Health apps: **My app does not have any health features**.
- News app: **No**.

## Terms of service (trader)

https://namastegeitz.github.io/Eddie-G/canopy-crossing/terms-of-use.html
(the same text as `policy/terms-of-use.html`), and tick the self-certification
that you comply with EU law (Google asks traders for both).

## AI-generated content in store graphics

The screenshots and feature graphic are captured from the game. Some 3D animal
models were first made with an AI text-to-3D tool (Meshy) and then adjusted. If
Play Console offers an **AI label** on store graphics, tick it for the pictures
that show those 3D models (the "from behind" and first-person screenshots), or
for all of them if you prefer to be safe. Also check which Meshy plan made the
models: free-plan models need a credit line (Settings > Credits; tell Claude).

## Crash reports (only if you turn them on later)

The game can send crash reports (Sentry and Firebase Crashlytics) when their
keys are added as GitHub secrets (`SENTRY_DSN`, `FIREBASE_ANDROID_CONFIG`). For
the first release **leave those secrets unset**: with children in the audience,
Google requires every non-ad SDK to be approved for child-directed use or to
collect nothing from children, and neither could be confirmed for Sentry or
Crashlytics. Without the keys the game contains neither SDK, shows no crash
switch in Settings, and its privacy policy says nothing is sent.

If you add them later:

1. Check each service's terms allow use in apps for children; set Crashlytics and Sentry to collect no identifiers.
2. Rebuild the policy pages with `python3 tools/legal_pages.py --crash-reports` and push them to the `canopy-crossing/` folder of the `gh-pages` branch, so the same links show the new text (the game switches its own text automatically).
3. Data safety: **Yes**, collects **App info and performance > Crash logs** and **Diagnostics**, plus **Device or other IDs** if Crashlytics is used (it sends a Firebase installation ID). Collected, not shared (service providers), processed off the device, **optional** (Settings switch), purpose **Analytics** (Google's own example: "to monitor app health, to diagnose and fix bugs or crashes").
