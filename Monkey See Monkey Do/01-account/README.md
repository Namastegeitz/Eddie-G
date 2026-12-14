# 01 · Your Google Play developer account

Do this first: everything else happens inside the account. Allow a few days
for Google's identity check.

## What you need

- A Google account to own the developer account (a new Gmail just for your
  games keeps things tidy, and it is what Play Console shows as the owner).
- Your legal name and home address (or your business details), and a phone number.
- A government photo ID (Google may ask for it during identity verification).
- A card for the **$25** one-time registration fee.
- An **Android phone running Android 10 or newer** (not rooted), for a
  one-minute device check. A family member's phone is fine; it only needs the
  Play Console app for a moment.
- For an organization account only: a **D-U-N-S number** (free from Dun &
  Bradstreet, can take a week or more) and the business's website.

## Steps

1. [ ] Go to **play.google.com/console/signup** and sign in with the Google
       account that will own it.
2. [ ] Choose **Yourself** (personal account) or **An organization or business**
       (see "Personal or organization?" below).
3. [ ] Fill in the developer profile:
       - **Developer name**: shown under the game's name on Google Play (your
         own name or a studio name). You
         can change it later.
       - **Contact email and phone**: Google uses these to reach you; they're
         separate from the public support email you add per app later.
4. [ ] Pay the **$25** fee.
5. [ ] **Verify your identity** when asked (legal name, address, sometimes a
       photo of your ID). Google emails you when it's done.
6. [ ] **Verify your phone and contact email** (codes sent by text and email).
7. [ ] **Verify an Android device**: in Play Console on the web, open
       *Home > Verify that you have access to an Android mobile device > View
       details*, scan the QR code with the Android phone to install the **Play
       Console** app, sign in as the account owner, pick the developer account
       and tap **Verify**. Google says it takes under a minute; the phone's
       number isn't used.
8. [ ] **Declare your trader status** (required for new accounts straight
       away): *Manage account > Account details > About you*. Read "Trader or
       non-trader?" below first.
9. [ ] **Payments profile** (needed before the Shop products can be sold):
       *Setup > Payments profile* (or Settings > Payments profile). Enter the
       business name (your own name is fine for a personal account), legal
       address (no PO box), primary contact. It links to Play Console
       automatically. Then add:
       - [ ] a **bank account** for payouts (Google sends a small test deposit
             to confirm it), and
       - [ ] **tax information** (in the US: a W-9 with your SSN or EIN, filled
             in inside the payments profile).
10. [ ] **Japan (only if asked).** Google announced that developers who sell
        into or out of Japan had to complete an extra payments authorization by
        1 December 2026, or their payments are held. If the Payments center
        asks you for it, either complete it or leave Japan out of the
        countries list when you release.

## Personal or organization?

| | Personal | Organization |
|---|---|---|
| Who it's for | You as a person | A registered business (LLC, company) |
| Extra paperwork | None | D-U-N-S number, business website |
| Google's 14-day test with 12+ testers | **Required** (written for personal accounts created after 13 Nov 2023) | Google's page doesn't list it for organizations |
| What's shown publicly if you're a trader (from 1 March 2027) | **Your phone number and home address** | The business's contact details |

Personal is the quickest way to start. If you'd rather not have your home
address on the store page, an organization account (with a business address)
avoids that, but needs a registered business first.

## Trader or non-trader?

Since November 2026 every new account must say whether it is a **trader**: a
person or business "acting for purposes relating to their trade, business,
craft or profession". Google lists receiving money from apps, **including
in-app purchases**, as a sign of being a trader. Monkey See, Monkey Do has an
optional Shop, so the answer is most likely **trader**. It is a legal choice
that only you can make; declaring the wrong one on purpose can get the account
suspended.

If you are a trader:

- You confirm (self-certify) that what you sell follows the law.
- You give a link to your **terms of service**. The game now has one, ready to
  publish next to the privacy policy:
  `https://namastegeitz.github.io/Eddie-G/monkey-see-monkey-do/terms.html`
  (it goes live with the next beta-site update; read it first).
- Personal accounts must give a **contact phone number**.
- From **1 March 2027** Google shows traders' contact details to everyone. For
  a personal account that means your **phone number and address**. In Europe
  and the UK, your developer name also replaces "Google" in "Offered by".
- After creating the app, confirm trader status for it too: *Monitor and
  improve > Policy and programs > App content > Trader status*.

## Developer verification (Android-wide)

Google is rolling out developer verification for all Android apps in
2026-2027. Developers who publish only through Google Play are verified
through the Play Console identity check above, so there's nothing extra to do.

## Keep safe

- The Google account that owns the developer account: turn on 2-step
  verification.
- Add a second person you trust later if you like (*Users and permissions*),
  instead of sharing your password.
