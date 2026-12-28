---
name: phase-builder
description: Run any build or upgrade as a series of small finished phases, moving from one to the next without waiting, with a check, a picture and a commit after each, and with clear limits that make Claude stop and ask Eddie first. Use for every build job on any of Eddie's projects (games, apps, sites, 3D models, music tools, agents), and whenever Eddie says build, upgrade, add detail, make it more realistic, level up, keep going, continue the next phase, do the next step, or sends a picture of something to improve, even if the word "phase" never comes up.
---

# Phase builder

Eddie wants builds that keep moving: find every step a job needs, finish one phase, start the next,
and stop only for things that could cost Eddie, or anyone else, something. Small finished phases do that: the
project works after each one, so the job can pause anywhere and nothing is half done.

## 1. Look before planning

- Read the request and study any picture closely. Write down what is actually holding the result
  back ("the text is 5 pixels tall", not "make it nicer").
- Read the project's CLAUDE.md, notes and the code involved. Standing rules there win over this skill.
- Take "before" pictures or measurements with the same view, sizes and settings you'll use for "after".
- Check which skills, tools and connections could help. Free and already connected comes first.

## 2. Write the phase plan

Make 3 to 7 phases and put them in a plan file in the project (for example `<PART>_PHASES.md`) and in
the task list. For each phase:

| Part | What to write |
| --- | --- |
| Goal | What Eddie will see or feel that is different |
| Steps | The work, in order |
| Done when | A check that can fail: a test, a number, a picture that shows it |
| Undo | How to go back (a setting, a branch, one commit) |

Order them so the biggest visible gain comes first and risky work comes early, while it's cheap to
change course. The last phase is always "check everything and hand over".

Work on a new branch. New looks and behaviour go behind a setting, so the old version stays one switch away.

Tell Eddie the plan in a few lines, then start. Don't wait for a yes unless a limit in section 4 applies.

## 3. Run each phase

1. **Build** it.
2. **Check** it: run the "done when" check and the project's fast tests, and measure speed and
   download size now (a surprise is cheap to fix today and expensive in the last phase). Look at real pictures of the
   result, next to the "before". If it doesn't look clearly better, it isn't done.
3. **Fix** what the check shows. The same failure three times: stop, write down what was tried, ask.
4. **Save** it: commit and push the branch, with the plan file updated (done, numbers, what changed).
5. **Ask "what would make this better still?"** Add the ideas to the plan's list. Pull one into the
   next phase if it serves the request and fits the limits; leave the rest on the list for Eddie.
6. **Go on** to the next phase. A short line to Eddie at each phase change is enough.

Stop adding phases when the request is met and the next idea would be a small gain. Polishing forever
costs Eddie time and tokens too.

## 4. Stop and ask first

These protect Eddie, players, customers and anyone else involved. Reaching one means: finish what
is safe, keep the work saved, and ask one plain question that says what, how much and why. Keep
going on anything that doesn't depend on the answer.

| Watch | Ask before |
| --- | --- |
| Money | Spending anything: paid credits, subscriptions, ads, orders. Say the exact cost and what's left after |
| Size of the job | More than 7 phases, or twice the work in the plan |
| Helpers | Starting more than 5 helper agents, or any long-running or scheduled job |
| Speed | The result runs more than 10 % slower than before on the slowest supported device setting |
| Weight | A download or app grows by more than 10 % or 20 MB, whichever comes first |
| Downloads | Pulling in more than 1 GB, or any code from a source that isn't well known |
| Public | Publishing, uploading, posting, sending, sharing or making anything public |
| Can't be undone | Deleting files, data or branches; changing a save or database format; rewriting history |
| Access | New accounts, add-ons, keys, certificates or permissions |
| People | Real people's faces, voices or private details; other people's art, music or brands |
| Safety | Mains power, batteries, heat, moving parts, food, health claims, anything used by children |

A project's own rules can be stricter; use the stricter one. An approval covers the thing asked about,
not the next one like it. Never put keys, passwords or personal details in code, logs, commits or
requests to outside services.

## 5. Hand over

Run the project's full checks once more, then report in plain words:

- What's different now, with before and after pictures.
- What was checked, with the real numbers, and anything that failed or was skipped.
- What it cost (credits, size, speed), even when that is nothing.
- Where to switch it off.
- The ideas left on the list, best first.
- One question, if a decision is needed, in a paragraph of its own.
