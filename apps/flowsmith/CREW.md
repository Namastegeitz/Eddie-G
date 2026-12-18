# The FLOWSMITH Crew: the song checklist, the crew and the daily practice

The Crew (FLOWSMITH 1.10, **Prompter → Crew**) is Ed's in-house crew of agents. For every new song they talk it over
like a focus group, hand each other tasks, learn from how the song turned out, and seed the next song. There are no
rules at first. Once a few songs have taught something, the crew can propose a standard, but only with evidence and
only if Ed says yes. Every day the Coach runs a short practice: a look back, one better way to try, and three questions
for Ed with answers he can tap.

Pure logic: `assets/js/crew.js`. Screen: `assets/js/crew-ui.js`. Content: `data/crew.json` (schema in
`data/SCHEMA.md`, checked by `tests/validate-data.mjs`). Tests: `tests/crew.test.mjs` and smoke runs R and S. Agent
spec cards: `CLAUDE.md` → *Crew*. The Prompter it sits on: `PROMPTER.md`.

## Why it exists (the purpose behind every song)

1. **Every song has a reason.** Before a word is written, the crew names who it's for, the one feeling, what the
   listener should do when it ends, and the promise the title and the first 10 seconds both make.
2. **Every voice first, rules later.** Each agent gives a take. Nobody's take is wrong yet.
3. **Rules are earned.** A standard needs 3 closed songs, a check of the ratings, and Ed's yes. Any later song can
   challenge it, and a standard that keeps losing challenges can be retired.
4. **Every song starts from the last one.** Closing a song writes the seed for the next.
5. **Post with intent.** The release stage plans how the song reaches people, not just that it's posted.
6. **Better every day.** The crew keeps a journal of how it works and asks Ed sharper questions over time.

## The crew

| Member | Job | Runs as |
|---|---|---|
| Moderator | Runs each song's focus group, writes what the crew agrees on and where it differs, and hands tasks from agent to agent. **The router**: it decides who acts next. | built-in; Claude (`moderator`) on Ed's click |
| Intake reader | Reads Ed's raw words into a purpose: feeling, energy, album and thread step. | built-in |
| Pack writer | Writes the sound-first prompt and the original lyrics. | built-in; Claude (`packer`) |
| Critic | Checks every pack, and every standard, before a single Flow credit is spent. | built-in |
| Refiner | Turns what Ed heard into the next version and names the skill it used. | built-in; Claude (`refiner`) |
| Skill librarian | Remembers what worked, proposes standards once a pattern repeats, and seeds the next song. | built-in |
| Release clerk | Plans how the song reaches people with intent. Never posts anything. | built-in |
| Coach | Runs the daily practice and the how-we-work journal. | built-in; Claude (`coach`) on Ed's click |
| You (Ed) | Final say: answers, listening, Flow credits, approvals and publishing. | you |

## The song checklist (32 items in 6 stages)

Most items tick themselves from what the crew can see (the pack, the checks, the song's status, the rating). Items
marked *(you)* are Ed's to tick.

**1. Purpose: why this song exists** (Intake reader)
- [ ] Your raw words are in.
- [ ] One feeling, named in a word or two.
- [ ] Who it's for, and where they'll hear it (a walk, a drive, a Sunday morning, sleep).
- [ ] Its album and its step in the thread.
- [ ] What the listener should do when it ends: replay it, sing the hook, or play the next song.
- [ ] The promise in one line: the title and the first 10 seconds say the same thing.

**2. Focus group: every voice, no rules yet** (Moderator)
- [ ] Every crew member gave a take.
- [ ] The Moderator wrote what the crew agrees on and where it differs.
- [ ] Tasks handed out, each saying who, what and why.
- [ ] The crew's question for you is answered (or there wasn't one).

**3. Make: pack, checks, standards, queue** (Pack writer)
- [ ] v1 pack written: prompt plus lyrics, or an instrumental directive.
- [ ] Checks green: sound-first, thread, under 210 words, album rule.
- [ ] Every active standard holds, or a challenge is written down. *(appears once standards exist)*
- [ ] Queued for Flow Music.

**4. Make it in Flow and listen** (you)
- [ ] Made in Flow Music: two takes.
- [ ] Listened on two speakers: the phone and headphones. *(you)*
- [ ] Rated 1 to 5 with one line on why.
- [ ] Notes say what you heard, not what you wanted ("the chorus never lifts"). *(you)*

**5. Learn and re-prompt** (Skill librarian)
- [ ] One thing that worked, in your words.
- [ ] One better way to try on the next song.
- [ ] If a refine taught a skill, it waits in Skills for your yes.
- [ ] The next song's seed is written from what we learned.

**6. Release with intent (you publish, never the app)** (Release clerk), all *(you)*. Built from a study of YouTube's
10 biggest music channels (`research/youtube-top10-2026-12.md`). Above the list: your release plan (weekly slot, title
formula, era), from your answers to the Coach.
- [ ] Title, thumbnail and first 10 seconds make the same promise, and the title follows your one fixed formula with the era tag.
- [ ] A teaser Short 1 to 2 days ahead (the hook and the day it lands), then an out-now Short on release day.
- [ ] The hook Short opens on the hook in the first second, names the song, says the full song is on the channel, and runs 15 to 30 seconds.
- [ ] Its versions are planned: a lyric video around day 3, an instrumental and one genre flip around day 7 to 10, a language flip around day 30.
- [ ] It has a home: the album or era playlist and the thread, an end screen to the next song, and the channel's first link points to it.
- [ ] Released in your steady weekly slot and announced a week or two ahead: a rhythm people can count on beats posting more.
- [ ] One call to action that matches the purpose, a pinned comment asking listeners one question, and creators invited to use the song under clear terms.
- [ ] AI disclosure set (YouTube's altered or synthetic content setting), and the description credits the song and says what you chose and wrote yourself.
- [ ] Rights checked: Flow Music's terms for your plan, your licence, Content ID kept off songs you give away, and nothing imitates a real singer or another artist's song.
- [ ] After 48 hours: views, average view duration and returning viewers, one lesson logged, and a milestone Short when a number is worth celebrating.

Why these steps: every top channel turns one song into a family of uploads over about a month, teases before it
releases, uses Shorts as trailers for the full song, and keeps one title formula. Since December 4, 2026 fully AI-made
songs get no YouTube Music or Premium subscription money, and from February 1, 2027 Shorts pay only channels with 10
million Shorts views in 90 days, so the full songs and mixes are what count for a new channel. Details and sources: the
research page, and Learn → Google Flow Music → *Release with intent*.

## A song, start to finish (one round)

1. **Open a round.** Crew → type a few raw words → **New song**. Or press **Run it past the crew** under any pack
   in Intake, or **Open a round for this song** for a song already in your albums.
2. **Purpose card.** The Intake reader fills the feeling, energy, album and thread step. Fill in (or tap a suggested
   answer for) *who it's for* and *what they do when it ends*, and write the promise.
3. **Focus group.** Every agent gives a take; the Moderator writes **We agree** / **We differ** and asks you one
   question. **New takes** shuffles them. **Run the round with Claude** has the Moderator (Claude) do it from the
   real pack, standards and your notes, and add up to 4 tasks of its own.
4. **The task board.** Each task says who gave it to whom, what and why. **Do it** runs the task's own action (write
   v1, run the checks, open the song to refine, mark it made in Flow, jump to rating or release). **Hand on to…**
   passes it to another agent; **Drop** drops it; **Add a task** adds your own.
5. **Make it in Flow.** When the checks pass, the Critic hands *you* the task "Make it in Flow Music (two takes),
   then listen on your phone speaker and on headphones". Only you spend credits.
6. **Listen, then learn.** Tap the stars, say why in one line, then write one thing that worked and one better way.
   **Close the round.**
7. **Seed the next song.** The Skill librarian writes the next song's words (the next step in the thread, the
   feeling moved calmer or wilder if the rating asks for it, what to keep, what to try). Edit them and press
   **Start the next song with this**: it goes straight to Intake.

## How the agents task each other

The Moderator settles the board every time something changes: it closes a task the moment its work shows (a pack
exists, the checks ran, the song is marked made, the rating is in) and hands out whatever is due next.

| When | From → to | Task |
|---|---|---|
| no pack yet | Moderator → Pack writer | Write v1 from the purpose card. |
| v1 written, not checked | Pack writer → Critic | Check it: sound-first, thread, word count, album rule, standards. |
| checks found problems | Critic → Refiner | Fix vN: the problems found. |
| a pack exists | Moderator → Release clerk | Plan the release with intent: the teaser, the hook Short, the versions, its home and the slot. |
| checks pass | Critic → you | Make it in Flow Music (two takes), then listen on two speakers. |
| made in Flow | Moderator → you | Rate it from 1 to 5 and say why. |
| rated | Moderator → Skill librarian | Log what worked and one better way, then close the round. |
| closed | Skill librarian → Intake reader | Seed the next song from what this one taught us. |

Rules of the board (these keep it from looping, not from thinking):
- Every assign, hand-off, done, drop and close is a log entry chained by SHA-256. **Check the log** proves nothing
  was changed after the fact.
- A task can be handed on at most 3 times, never straight back to the agent that just handed it over, and never to
  the same agent. A round holds at most 8 open tasks.
- Any task that publishes, posts, uploads, spends credits, pays, buys, sends, emails, deletes, signs up or
  subscribes goes to you, marked "Your call:". Claude's tasks follow the same rule, and Claude can fill at most half
  the board.
- A task left 2 days becomes a question for you: do it today, hand it on, or drop it.

## From no rules to standards

| Phase | When | What happens |
|---|---|---|
| Open rounds | the first 3 songs | Every voice, no rules. Each closed song records what worked, by topic. |
| Learning | 3+ songs closed | A topic that worked in 3 or more songs becomes a **candidate standard**, shown with its evidence: the songs, their average rating with it, and the average without it. The Critic's check passes when the songs with it rated at least as well as the songs without (or averaged 3.5+ when there's nothing to compare). |
| Standards | after your yes | **Make it a standard** (you can reword it): it joins the checklist and becomes an approved lesson, so every Claude agent follows it. **Not yet** waits 2 more songs; **No** waits 5. |

Each new song either **holds** every standard or **challenges** one. A challenge that still rates well counts against
the standard; after two, the Coach asks whether to keep it, keep it for one album, or **Retire** it.

The 11 topics the crew learns by: the first seconds, hook and chorus, sound-first detail, tempo and groove, lyrics,
voice, space and dynamics, energy, the thread, mix and tone, release.

## The daily practice (Coach)

The first time the Crew opens each day, **Today's practice** shows:
- **Looking back**: what worked in the songs closed since last time, and what's stuck (tasks open a day or more).
- **One better way to try today**: your latest note to the crew, else a better way for the weakest topic, else one
  from the bank. **Put it on the board** turns it into a task for the right agent.
- **Questions for you**: three questions, each with 2 or 3 suggested answers to tap (or type your own). Answers
  change things: the song's listener or ending, a Refiner task, a standard, a stuck task, the Bible album, songs per
  album, your release plan (weekly slot, one title formula, the era's name), the next song's energy, or a note every
  agent reads.
- **How we work (the crew's journal)**: first-pass check rate, problems caught before Flow, refines that ended at 4
  stars or more, tasks done and how long they took, release steps ticked, questions answered and how many changed
  something, standards in force, and the slowest hand-off.

**How the questions get better (question research).** Every question has a plain wording and a sharper one
("What was wrong with it?" vs "At what second did you stop believing it, and what did you hear right then?"). Each
wording is asked twice; after that the one whose answers changed something wins. A question nobody finds useful
retires itself. **Sharpen with Claude** has the Coach (Claude) write today's three questions from the real numbers;
**👍 Good question** keeps a Claude question in the bank for good, **👎 Not useful** counts against it.

The Coach's questions come from what's actually going on: a song without a listener, a low or a perfect rating this
week, a candidate standard, a challenged standard, a stuck task, the open Bible-album and songs-per-album decisions,
no weekly slot, title formula or era name yet, a closed song not yet seeded, and every day "What would make the crew more
useful tomorrow?".

## Safety

- Nothing in the Crew spends Flow credits, publishes, posts, uploads, sends or deletes. Those tasks are yours.
- Claude is only called on your click (**Run the round with Claude**, **Sharpen with Claude**), within the daily cap
  and the loop guard. `enforceModeration` and `enforceCoach` clean every answer: unknown agents are dropped, risky
  tasks go to you, at most 3 questions are kept, and your words are fenced as data.
- Standards are quarantined until you approve them; the crew can propose, never decide.
- Everything stays in your storage (the artifact's db or this device) and in the backup.
