# 08 · Going live, and after

## Release to production

When Google approves production access (email + Play Console dashboard):

1. [ ] *Test and release > Production > Countries/regions*: add the countries
       (all, or your list).
2. [ ] *Create new release*: *Add from library* (the build your testers
       played, e.g. `1.1.0 (2)` or a later build), release notes from
       [4-release-notes.txt](../03-store-listing/4-release-notes.txt).
3. [ ] **Staged rollout**: start at **20%** of players.
4. [ ] *Save > Review release > Start rollout to Production*. Google reviews
       the release (often a few days for a new app; it can take up to about a
       week). You get an email when it's live.
5. [ ] Check the store page on a phone: name, icon, screenshots, "Contains
       in-app purchases", rating "Everyone", "No data collected".

## Raise the rollout

| When | Do |
|---|---|
| 2-3 days at 20% with no new crash or 1-star pattern | Raise to **50%** (*Production > Manage rollout*) |
| 2-3 more days, still healthy | **100%** |
| Something bad shows up | *Halt rollout*, fix, upload a build with a higher version code, resume |

## What to watch after launch

*Monitor and improve > Android vitals* (Google's "bad behaviour" lines; above
them, Google shows the game less and may add a warning on its page):

| Measure | Keep it under |
|---|---|
| User-perceived crash rate | **1.09%** of daily users |
| User-perceived "app not responding" rate | **0.47%** |
| On any single phone model | 8% |
| Memory use (new rule from **15 February 2027**) | Google's P90 memory thresholds for phones and tablets; the daily figures are on the Android vitals overview |

The game is light on memory for a 3D game (it lowers its own graphics on
struggling phones), but keep an eye on the memory figures once enough players
are in.

Also:

- **Ratings and reviews**: reply kindly, especially to problems. The game asks
  for a rating only after a good level and at most a few times a year.
- **Pre-launch report** for each new build.
- **Policy emails** from Google: they come to the account owner's email; read
  them, they often have deadlines.

## Next updates

1. Change the game, then in `apps/monkey-see-monkey-do`:
   `node scripts/set_version.mjs 1.1.1` (or ask Claude).
2. Build and sign the new bundle, refresh this folder
   (`node scripts/make_play_folder.mjs`).
3. Upload to internal testing first, then promote to production with new
   release notes (500 characters max).

New personal accounts only need the 14-day closed test **once**, for the
first production release.

## Optional extras later

- A 30-second **preview video** on YouTube (unlisted, ads off) for the store
  page: Google says it helps games get featured. Claude can make one from
  real gameplay.
- **Translations** of the listing (Spanish, Portuguese, German, French...):
  more countries find the game.
- **Google Play Games on PC**: the game already supports keyboard and
  controllers.
