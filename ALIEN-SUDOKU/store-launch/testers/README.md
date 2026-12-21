# Android tester sign-up pipeline (side project)

Facebook post → sign-up page → confirm email → install emails → day 7 "Still playing" → day 14 NeuroForge Premium code.
Nothing here touches the game, its builds or version codes.

| Part | File | Lives at |
|---|---|---|
| Sign-up page (also opens the email links) | `signup/index.html` | https://namastegeitz.github.io/Eddie-G/alien-sudoku/testers/ (gh-pages `alien-sudoku/testers/index.html`) |
| Sender: Google Sheet + Apps Script web app | `apps-script/Code.gs` | the support Gmail's Google Drive |
| The 6 emails, the rules | `EMAILS.md` | |
| Facebook post | `FACEBOOK-POST.md` | |
| Tests | `test/` | `node --test store-launch/testers/test/*.test.mjs` and `node store-launch/testers/test/page-e2e.mjs [shotsDir]` |

**Who gets the code:** confirmed their email + tapped "Still playing" + not unsubscribed + 14 days since confirming.
The code lives only in the script's settings (Script Property `REWARD_CODE`), never in this repo: the repo is public.

---

## Eddie: switch it on (about 10 minutes, on a computer)

**Before you start:** the Google Group `alien-protocol-testers` exists with "Anyone on the web can join", and it is
on the Play Console closed test (Testing → Closed testing → Alpha → Testers). The welcome email sends people there.

1. Sign in to Google with the **support Gmail** (the developer email Play shows). Use its own Chrome profile or a
   private window so the script belongs to that account, not your personal one.
2. Open **sheets.new**. Name the sheet `Alien Protocol testers`.
3. **Extensions → Apps Script.** Name the project `Alien Protocol testers`.
4. Delete everything in `Code.gs`. Paste the whole script from
   https://raw.githubusercontent.com/Namastegeitz/Eddie-G/claude/peaceful-carson-qmcyku/ALIEN-SUDOKU/store-launch/testers/apps-script/Code.gs
   (Ctrl+A, Ctrl+C on that page). Save with Ctrl+S.
5. **Project Settings** (gear, left) → set **Time zone** to yours → **Script Properties → Add script property**, three times:

   | Property | Value |
   |---|---|
   | `REWARD_CODE` | the NeuroForge premium code |
   | `OWNER_EMAIL` | your own email: previews, test emails and the daily summary go there |
   | `DRY_RUN` | `true` |

   Save script properties.
6. **Editor** (`< >`, left). In the function menu at the top pick **setup** → **Run**.
   Google asks for permission: **Review permissions** → pick the support Gmail → "Google hasn't verified this app" →
   **Advanced** → **Go to Alien Protocol testers (unsafe)** → **Allow**. That warning is normal for your own script.
   The log shows `Setup done`. A `Testers` tab appears in the sheet.
7. Pick **previewAllEmails** → **Run**. Your OWNER_EMAIL inbox gets the 6 emails marked `[PREVIEW 1/6]` … `6/6`.
   Read them. The last one should show your NeuroForge code.
8. **Deploy → New deployment** → gear next to "Select type" → **Web app**.
   Description `v1`. Execute as: **Me**. Who has access: **Anyone**. **Deploy**. Copy the **Web app URL** (it ends in `/exec`).
9. Send Claude: **"Tester pipeline URL: [the /exec URL]"**. Claude puts it in the page and asks you before publishing the page.
10. **Dry run** (DRY_RUN is still `true`): open the page, sign up with any address. Every email goes to OWNER_EMAIL
    with `[DRY RUN for …]` in the subject. Tap its confirm link: the page says "You're in!" and the welcome email arrives.
    Delete that test row from the sheet afterwards.
11. **Go live:** Project Settings → Script Properties → `DRY_RUN` = `false`. Post `FACEBOOK-POST.md` on your page.

## Day to day
- The sheet has one row per tester. Leave the `token` column alone. To remove someone, delete their row.
- Every morning (about 10:00 in the script's time zone) the daily run sends the day 2, 7 and 13 emails and the rewards,
  deletes old rows (privacy promise on the page), and emails you a summary on days something happened.
- A free Gmail can send about 100 emails a day. Each tester gets at most 6 over two weeks, so about 40 new
  testers a day is fine. If the limit is hit, the rest wait for the next day; the summary says how many.
- Sign-ups are capped at 40 an hour (bots). Change it with a Script Property `MAX_SIGNUPS_PER_HOUR`.
- New NeuroForge code? Change `REWARD_CODE`. Rewards already sent keep the old one.

## Updating the script later
Paste the new `Code.gs`, save, then **Deploy → Manage deployments → pencil → Version: New version → Deploy**.
That keeps the same URL, so the page keeps working. ("New deployment" would make a new URL.)

## How it works (for Claude)
- `doPost` = sign-up (JSON text/plain body or form fields); `doGet?a=confirm|checkin|unsub&t=TOKEN` = link actions.
  Both return JSON. The page calls them with `fetch` (no preflight); if the reply can't be read it sends the request
  again with `no-cors` and carries on.
- Emails link to the page (`?confirm=`, `?checkin=`, `?unsub=`), never straight to the script, so an email
  scanner that opens links can't check someone in or unsubscribe them: those two wait for a button tap.
  Confirm runs on page load (it only sends the install steps).
- The rules are pure functions at the top of `Code.gs` (`rewardEligible`, `pickEmail`, `sentUpdates`, `linkDecision`,
  `retentionDue`, `signupDecision`, `validateSignup`, `renderEmail`). `test/gas-stubs.mjs` runs the whole script
  in node with an in-memory sheet, mail, cache and locks.
- `DRY_RUN=true` sends every email to OWNER_EMAIL. Missing `REWARD_CODE`: the reward waits and the summary says why.
- Abuse: honeypot field `website`, one row per email, a repeat sign-up re-sends the confirm email at most once an hour,
  40 sign-ups an hour, names and sources stripped of anything a sheet would read as a formula.
- Retention: unconfirmed rows go after 7 days; unsubscribed after 30; the rest 30 days after day 14
  (or 30 days after a late reward).
- Publishing the page: copy `signup/index.html` with `ENDPOINT` set to the `/exec` URL to gh-pages
  `alien-sudoku/testers/index.html` (it uses `../img/`, `../privacy.html`, `../support.html` there). Ask Eddie first.
