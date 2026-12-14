# 07 · Testing: internal test, the 14-day closed test, production access

New **personal** developer accounts can't publish to everyone straight away.
Google first wants a **closed test with at least 12 testers who stay opted in
for 14 days in a row**. Only then does the *Apply for production* button work.
Until then, Production is greyed out in Play Console.

## Step 1 · Internal testing (you and family, today)

Play Console: *Test and release > Testing > Internal testing*.

1. [ ] *Testers* tab: create an email list with your own Gmail (and up to 100
       people if you like). Copy the **join link**.
2. [ ] *Create new release*: upload the signed bundle from
       [02-app-bundle](../02-app-bundle/README.md) (accept Play App Signing
       the first time). Release name: `1.1.0 (2)`. Release notes: from
       [4-release-notes.txt](../03-store-listing/4-release-notes.txt).
3. [ ] *Next > Save and publish*. Internal tests are available within minutes.
4. [ ] On your Android phone: open the join link, accept, install from the
       Play Store page it shows.
5. [ ] Play: the tutorial, levels 1-5, Your Move!, Free Dance, the Wardrobe, the
       Shop with a test purchase ([06-in-app-products](../06-in-app-products/README.md)),
       turn the phone off and on mid-level (the game should pause), and the back
       button on each screen.

## Step 2 · Closed testing (14 days, 12+ testers)

Play Console: *Test and release > Testing > Closed testing* (use the ready-made
track, or *Create track*).

1. [ ] Finish **all** of [05-app-content](../05-app-content/README.md) and the
       store listing first: closed tests need the app set up.
2. [ ] *Countries/regions*: the countries your testers live in (or all).
3. [ ] *Testers*: an **email list** of your testers' Gmail addresses (the
       Google account they use in the Play Store), or a Google Group they join.
       Invite **15-20** people so you stay above 12 even if a few drop out.
4. [ ] *Feedback URL or email*: your support email.
5. [ ] *Create new release*: add the same bundle (or *Promote release* from
       internal testing), the same release notes. *Save > Send for review /
       Start rollout*. The first closed release is reviewed by Google (often
       a day or two).
6. [ ] Send testers the message in [tester-invite-message.txt](tester-invite-message.txt)
       with the **opt-in link** (from the *Testers* tab).
7. [ ] Put your testers' Gmail addresses in **License testing** too (*Settings >
       License testing*): then any Shop purchase they try is a free test
       purchase, not a real one.
8. [ ] Write the start date in the calendar. Day 14 = the earliest day to apply.

### During the 14 days

- Check *Closed testing > Testers*: the number opted in must never drop below
  12. Someone who leaves and rejoins restarts their own 14 days.
- Send a short nudge in week 1 and week 2 ([tester-nudge-message.txt](tester-nudge-message.txt)):
  Google looks at whether testers really used the app.
- Write down every piece of feedback (date, who, what, what you did): you'll
  summarise it in the application. A notes app or a simple table is enough.
- Look at the **pre-launch report** (*Test and release > Testing > Pre-launch
  report*): Google runs the game on real phones and lists crashes, warnings
  and screenshots. Fix anything red.
- Fixing something? Make a new build (version code 3) and add it to the same
  closed track. Testers stay opted in; the 14 days keep counting.

### Finding testers

Real people who'll actually play: family, friends, neighbours, parents from
school, coworkers, a local club, your social media. Tell them it takes 5
minutes a few times over two weeks. Google's rule needs Android phones
(iPhones can't join). Paid "12 testers" services are risky: Google can refuse
production access for "insufficient tester engagement".

## Step 3 · Apply for production

After 14 days with 12+ testers opted in: Play Console *Dashboard > Apply for
production*. Draft answers: [production-access-answers.md](production-access-answers.md)
(fill in the bracketed parts with what really happened). Google usually
replies within **7 days** by email. If it asks for more testing, keep the test
running, gather more feedback, and apply again.
