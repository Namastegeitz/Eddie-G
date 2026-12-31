# Testing: internal, closed (12 testers x 14 days), and the production application

## 1. Internal testing (you and a few helpers, 1 to 3 days)

- **Test and release > Testing > Internal testing**: up to 100 testers, builds are available within minutes, no review wait.
- Add the same accounts under **Settings > License testing** so purchases use test cards.
- What to check on a real phone:
  - [ ] It installs from the Play link and starts; the tutorial plays.
  - [ ] All three views (eye button): bird's-eye, from behind, first person.
  - [ ] Store: prices show in your currency (not "Unavailable"; if so, the products aren't created or active yet).
  - [ ] Buy a map pack, an animal pack and a Diamond pack with "Test card, always approves"; each unlocks once.
  - [ ] "Always declines" shows a friendly message and unlocks nothing.
  - [ ] "Slow test card" says the purchase is waiting, then unlocks a few minutes later (reopen the game).
  - [ ] Settings > Restore purchases after uninstalling and reinstalling brings back the packs (Diamonds aren't restored: they were used up when they were added).
  - [ ] Settings > Privacy policy and Terms of use open and read well.
  - [ ] Leaving the app mid-run (a call, the home button) pauses it.
  - [ ] Play Console > **Pre-launch report** (runs automatically on Google's test phones): no crashes, no accessibility blockers.

## 2. Closed test: the 12 x 14 rule

Personal developer accounts created after 13 November 2023 must run a closed
test with **at least 12 testers who stay opted in for 14 days in a row** before
they can apply for production. Google counts testers who opted in **and kept
the opt-in** for the whole 14 days; engagement matters too (people who never
open the game look like a weak test).

**Set up:**

1. Create a **Google Group** (groups.google.com), for example `canopy-crossing-testers`, set to "anyone can ask to join" or add people yourself. Testers must use the Google account that's on their Android phone.
2. **Test and release > Testing > Closed testing > Create track** (or use "Alpha"). Testers tab: add the Google Group's email. Countries: where you'll launch. Feedback channel: your support email or a form.
3. Release the `.aab` to the track. The first closed release is reviewed by Google (usually under a day or two).
4. Copy the **opt-in link** (Testers tab) and send it with the message below.
5. Recruit **15 to 20** people: some always drop out, and if fewer than 12 stay for 14 days the clock effectively restarts.
6. Update the test build when you fix things (the build number goes up automatically in the GitHub workflow). Keep a short log of what you changed: Google asks.

### Invite message (copy, fill in the two links)

> Hi! I've made a game called **Canopy Crossing**: hop real rainforest animals
> across 22 jungles. Before it goes on Google Play, Google needs a group of
> testers to play it for **two weeks**. Would you help?
>
> 1. Join the test group: **[Google Group link]**
> 2. On your Android phone, open this link and tap "Become a tester", then install it from Google Play: **[opt-in link]**
> 3. Play a few minutes, **3 or 4 times a week**, for 14 days, and **keep it installed until [date]**.
> 4. Tell me anything odd, confusing or fun: **[feedback form or email]**
>
> It's free, has no ads, and nothing you buy in the test costs money if I add
> you as a license tester (just ask). Thank you!

### Feedback questions (a short Google Form works)

1. Which phone do you have? (make and model)
2. How many times did you play this week?
3. Which views did you try? (from above / from behind / first person)
4. Which jungle and level did you reach?
5. Was anything confusing? Where did you get stuck?
6. Did anything break, freeze or look wrong? (a screenshot helps)
7. What did you like most? What would you change?
8. Did you look at the shop? Did the prices and items make sense?
9. Would you recommend it to a friend? (0 to 10)

Tip: the live launch page (https://claude.ai/artifact/W8GbYN7jifz6X6fRE4QSNR)
already collects bug reports; testers can use it too, and Claude reads it.

## 3. Production application answers

When the Dashboard shows 12+ testers for 14 days: **Dashboard > Apply for
production**. Google's help page lists these questions (the live wording can
differ a little; a "Preview questions" link on the Dashboard shows it). Fill
in the [brackets] with what really happened: Google reads these, and invented
answers are easy to spot.

**Part 1: About your closed test**

- *How easy was it to recruit testers?* Choose honestly (for example "Somewhat easy").
- *How did you recruit testers?* (if asked) "Friends, family and members of [community], invited by email with a Google Group."
- *Tester engagement: did testers use all features? Did usage match what you expect in production?*
  > Testers played the Journey mode across [N] jungles, tried all three camera views (bird's-eye, from behind and first person), Endless mode and the Daily Challenge, and [N] testers bought items with test cards, including Restore purchases after reinstalling. Sessions were short and frequent ([about N] a week each), which matches how we expect people to play a casual arcade game on their phone. Differences: testers explored more jungles than new players will, because we asked them to try everything.
- *Summarise the feedback and how you collected it.*
  > We collected feedback through a Google Form and email. Testers liked [X] and [Y]. They reported [bugs, for example: a level that was too hard, a button that was hard to reach], asked for [requests], and found [N] crashes or none.

**Part 2: About your app or game**

- *Target audience (be specific):*
  > Casual mobile players of all ages, including children and families, who enjoy quick arcade games and animals. The game has no ads, no chat and no accounts, and collects no personal data; purchases are optional and go through Google Play, where parents can require approval.
- *What makes your game unique?*
  > Canopy Crossing is a hop-and-dodge arcade game set in 22 real rainforests with 50 real animals, each with its own ability. Players switch between a bird's-eye view, a view from behind their animal and first person at any time; under thick canopy the ground can only be seen from below. Each jungle has real fun facts, its own hazards and music, and the game plays offline with accessibility options (colour-blind markers, left-handed controls, reduced motion).
- *Expected installs in the first year:* choose your honest estimate (for a first game with little marketing, the lowest ranges are normal).

**Part 3: About your production readiness**

- *Changes made because of the closed test:*
  > [List the real fixes, for example: made level 3 of the Congo easier, moved the view button, fixed a crash on [phone], clearer purchase messages.]
- *How did you decide the game is ready?*
  > All testers could install and play from Google Play; the pre-launch report shows no crashes; purchases and restoring them work with test cards; [N] days without new bugs reported; the game passes our automated tests (every level played through by a bot, performance limits, all three views) on every build.

Google answers within about 7 days. If it asks for more testing, keep the test
running, recruit a few more people, and apply again.
