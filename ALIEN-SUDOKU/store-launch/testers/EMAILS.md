# Tester email pipeline: Android closed test (side project)

Kept apart from the game: nothing here touches `game/`, the builds or version codes.
How to switch it on: `README.md`. The texts below are what `apps-script/Code.gs` sends (its `TEMPLATES`);
`test/pipeline.test.mjs` fails if this file and the script ever differ. Change both together.

## Flow
1. Facebook post → sign-up page (email, "I have an Android phone", consent to test emails).
2. **Email 1: confirm.** A link the tester must tap. Nothing else happens until they do.
3. **Email 2: welcome**, sent the moment they confirm: join the tester Google Group, become a tester on Play, install.
4. Day 2 install check, day 7 check-in (its "Still playing" button is the engagement signal), day 13 last stretch.
   The daily run sends at most one email per tester per day. Days count from confirming.
5. **Email 6: reward**, only for testers who are **confirmed**, tapped **Still playing** (day 7 or later),
   are **not unsubscribed**, and have reached **day 14** since confirming. No one else gets the code.
   Someone who taps "Still playing" after day 14 gets it at once.

## Rules
- The reward code is a private setting of the sending system (Script Property `REWARD_CODE`). It is **never**
  in this repo (the repo is public), on the sign-up page, in the page's replies or in emails 1-5.
  Below it is the placeholder `{{REWARD_CODE}}`.
- The reward thanks people for taking part in the test. Never tie it to a rating or review, and never ask for a
  good rating (Google Play policy: no incentivized ratings or reviews).
- Every email has an unsubscribe line. Unsubscribing stops all emails, the reward included.
- Send from the support Gmail, never the owner's personal address.
- Sign-up data is used only for the test emails. Unconfirmed sign-ups are deleted after 7 days; everyone else
  30 days after their test ends (day 14) or after they unsubscribe.
- The code unlocks premium in a web game, so a determined person could find it in that game's own code, and
  testers can pass it on. The gate controls who gets told, which is what a promo needs.

## Placeholders
| In the text | Becomes |
|---|---|
| `{{FIRST_NAME}}` | the first name they typed, or "there" |
| `{{CONFIRM_LINK}}`, `{{CHECKIN_LINK}}` | the sign-up page with `?confirm=` / `?checkin=` and their private token |
| `{{UNSUB_LINE}}` | `No more emails? Unsubscribe: ` + the page with `?unsub=` and their token |
| `{{CHECKIN_REMINDER}}` | only for testers who haven't tapped "Still playing": `Haven't tapped "Still playing" yet? Do it now to get your NeuroForge gift: {{CHECKIN_LINK}}` |
| `{{GROUP_URL}}` | https://groups.google.com/g/alien-protocol-testers |
| `{{OPTIN_URL}}` | https://play.google.com/apps/testing/com.eddieg.aliensudoku |
| `{{NEUROFORGE_URL}}` | https://neuroforged.surge.sh |
| `{{REWARD_CODE}}` | Script Property `REWARD_CODE` (reward email only) |

---

## 1. Confirm (at sign-up)
Subject: `Confirm your spot: Alien Protocol tester`
```
Hi {{FIRST_NAME}},

Thanks for signing up to test Alien Protocol on Android! Please confirm your email so we can send your invite:

{{CONFIRM_LINK}}

Didn't sign up? Ignore this email and you won't hear from us again.

{{UNSUB_LINE}}
```

## 2. Welcome (right after confirming)
Subject: `You're in! Install Alien Protocol (2 minutes)`
```
Welcome to the Alien Protocol test crew, {{FIRST_NAME}}! 👽

On your Android phone, with the same Google account as this email:
1. Join the tester group: {{GROUP_URL}}
2. Open this link and tap "Become a tester": {{OPTIN_URL}}
3. Tap "Download it on Google Play" and install.

Google needs testers to stay in for 14 days in a row before the game can go public, so please keep it installed and play a puzzle now and then.

Thank-you gift: stay in the test for the 14 days, tap "Still playing" when we check in, and you'll get full Premium in NeuroForge, my other game.

Bugs or ideas? In the game: Settings > Send feedback or report a bug.

{{UNSUB_LINE}}
```

## 3. Day 2: did it install?
Subject: `Alien Protocol: did it install?`
```
Quick check that the game installed.

If the Play link says "App not available":
- Join the group first, with the same Google account your Play Store uses: {{GROUP_URL}}
- Open the link again and tap "Become a tester": {{OPTIN_URL}}
- Wait 10 minutes and try once more.

Still stuck? Reply with a screenshot and I'll help.

{{UNSUB_LINE}}
```

## 4. Day 7: check-in (engagement)
Subject: `Alien Protocol: halfway! Still playing?`
```
Halfway there (day 7 of 14). Thank you!

Still playing? Tap here so I know (this is what keeps your NeuroForge gift on track):
{{CHECKIN_LINK}}

Worth trying this week: the Daily Transmission, Alien Duel against the computer rival, and the Campaign.
Please keep the game installed until day 14. Google only counts testers who stay.

{{UNSUB_LINE}}
```

## 5. Day 13: last stretch
Subject: `Alien Protocol: one more day`
```
One more day! Please keep the game installed: the test counts until tomorrow.
{{CHECKIN_REMINDER}}
{{UNSUB_LINE}}
```

## 6. Day 14: reward (confirmed + checked in + subscribed only)
Subject: `Thank you! Your NeuroForge Premium code`
```
You did it, {{FIRST_NAME}}! The Alien Protocol test is complete. Thank you for helping launch the game. 🛸

Your thank-you gift, full Premium in NeuroForge:
1. Open NeuroForge: {{NEUROFORGE_URL}}
2. At the bottom of the main screen, type the code: {{REWARD_CODE}}
3. Premium is unlocked.

Keep Alien Protocol installed: you'll get the public version and every update automatically.

Thanks again,
Eddie G

{{UNSUB_LINE}}
```
