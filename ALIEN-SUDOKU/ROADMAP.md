# Alien Protocol: what comes after 1.5.0

Owner decisions (Dec 17, 2026). Each phase ships as a normal update with a higher version code; the Play
listing stays live while they are built. Nothing is uploaded without Eddie's go.

| Phase | What | Status | Eddie's part |
|---|---|---|---|
| 1 | **Power-ups**, earned by playing (no purchases): Probe Scan, Glyph Radar, Force Shield, Chrono Freeze (Stasis Field in Duel), Warp Combo, Quantum Sweep. Salvage Crate on every win. | built, in the next update | none |
| 2 | **New difficulties**: ULTRA (Alien + 1/4: average grade score about 167 vs Alien 134) and Quantum Entanglements (2.5 × Alien: about 334, needs new "entanglement" solving steps that hints also explain). Measured: ULTRA 1.26×, Quantum 2.49× Alien. ULTRA opens after an Alien win, Quantum after an ULTRA win. | built, in the next update | none |
| 3 | **ULTRA and Quantum aliens**: Void Sovereigns (ULTRA), The Entangled (Quantum), with their own board looks. | built, in the next update | none |
| 4 | **New species**: 3 new 9-alien lineups per difficulty, one difficulty per update, unlocked by 3 / 10 / 25 wins. Wave 1 = Easy (Bloomlings, Puff Drifters, Moonmallows). Wave 2 = Medium (Pixel Pests, Jelly Reef, Tinker Bots). | waves 1-2 built; Hard next | none |
| 5 | **New locations**: campaign chapter 2, six places (Frost Comet Field, Ember Moon, Tidal Ocean World, Storm Giant, Crystal Asteroid Belt, The Dark Gate). The last two climb into ULTRA and Quantum. | built, in the next update | none |
| 6 | **Alien holidays**: Haunted Nebula (Oct 24 – Nov 1), Frostlight Festival (Dec 15–30), Comet New Year (Dec 31 – Jan 3), Pulsar Hearts (Feb 9–15). Each brings its own lineup, board look and sky; the Daily plays in it, a menu banner starts event puzzles, 3 event wins keep the crew. Crews: Spooklings, Frostlings, Countdown Crew, Sweetheart Pulsars. Remote Config `holidays_enabled`. | built, in the next update | none (holidays picked Dec 18) |
| 7 | **Accounts**: optional email + password sign-in with Firebase Authentication (free; Firebase sends the secure reset links), cloud save of progress, stars, power-ups and bought hints. Guests keep playing as today. In-app "Delete account" plus a web deletion page (Google requires both). | waits on Eddie | create the Firebase project (steps below) |
| 8 | **Support email agent**: reads the support inbox and drafts answers about game errors for Eddie to send. | waits on Eddie | support Gmail address |

Every new game gets the same accounts setup (repo `CLAUDE.md`, "New app").

## Google Play forms when accounts ship (not before)
The forms must describe the build that is live, so keep today's answers until the accounts update goes out:
- Data safety: account creation "Username and password"; data deletion "Yes" with the web page link;
  data types add Personal info → Email address, and Device or other IDs / User IDs for the account id
  (collected, not shared; App functionality, Account management).
- Sign in details: still "No" while sign-in is optional (all content works without an account).
- Privacy policy: add the account, cloud save and deletion paragraphs.

## Firebase project (Eddie, about 10 minutes, also unlocks Crashlytics)
1. console.firebase.google.com → Add project → "Alien Protocol" → Google Analytics **off** (the privacy
   policy promises no analytics).
2. Build → Authentication → Get started → Email/Password → Enable → Save.
3. Build → Firestore Database → Create database → Production mode → a US location.
4. Project settings → Your apps → Android: package `com.eddieg.aliensudoku` → download
   `google-services.json` and send it in the chat (never commit it).
5. Same page → Add app → Web → copy the `firebaseConfig` block and paste it in the chat (it is public).
6. Authentication → Templates → Password reset: sender name "Alien Protocol", reply-to your support Gmail.

## Next store update (1.6.0, version code 9)
Built only after version 8 is live on Play (Eddie's call, Dec 18). It carries everything above marked "built",
plus the holidays and the Medium species once merged. Before building: real AdMob ids (planned for code 9),
the Play forms that change with it (none until accounts ship), and Eddie's upload key password.
