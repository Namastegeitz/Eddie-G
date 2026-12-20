# Five Christmas albums: handoff

> Generated from `data/christmas-albums.json` by `node scripts/christmas-md.mjs`; `npm test` fails if it is out of date.

> **UNVERIFIED.** This file is the plan and the prompts. It makes, saves and publishes nothing. Ed's real progress (made, kept, disposed, filed) lives in his FLOWSMITH: Prompter → Christmas and Review & file. A song counts as saved only when FLOWSMITH's Review & file has read it back from the Desktop and played it.

**Promise:** Free music for the entire internet. Original only: original melodies, original words, nothing copyrighted.

## Ed's direction

- 2026-12-17, Ed: “Keep going, make all the songs one by one, in order per album. So each album is made then handed off and saved into the folder on my desktop.”
- 2026-12-17, Ed: “Similar stories, with a subtle poetic flow noticed when heard. The nature album goes creature by creature, ordered by size and nature of being, each animal its own story, melody, trance and differentiation: an esoteric experience through nature.”
- 2026-12-20, Ed: “Start Album 5 now”

## What a cloud session can and cannot reach

| Thing | From a cloud Claude session | Who does it |
|---|---|---|
| Flow Music (flowmusic.app) | No: it needs Ed's Google login, which Claude never handles | Ed, in his own browser (the Resonara Conductor helps) |
| Ed's Desktop folder | No (unless Ed shares a folder through Remote Control) | FLOWSMITH in Ed's browser, after he picks the folder |
| Ed's original thread with the album packs | No: not in this repo or this session | Ed pastes each pack into FLOWSMITH |
| The prompts, the folder plan, the manifest plan, the tests | Yes | Claude |

## The five album lanes

| # | Album | Style | Songs | Words | Prompts |
|---|---|---|---|---|---|
| 1 | Seed of Potentiality: A Christmas Eve Journey | Folk & Americana | 15 | yes | in Ed's original thread: paste them |
| 2 | Velvet Snowfall | Jazz, big band and lounge | 15 | yes | in Ed's original thread: paste them |
| 3 | Electric Reindeer Heart | Rock & indie pop | 15 | yes | in Ed's original thread: paste them |
| 4 | Aurora Over the Pines | Electronic, ambient and chill | 15 | yes | in Ed's original thread: paste them |
| 5 | Wild Songs, No Words | Instrumental: pristine solo instruments | 15 | instrumental | in FLOWSMITH (draft v1) |

Known songs:

- Album 1, track 2, “Lanterns on the Treeline”: Made in Flow Music. Ed kept both takes on 2026-12-19 (in chat). Not on the Desktop yet: Review & file → pick the album folder in Downloads (or Christmas → the song → File the kept takes) → File them on my Desktop. Verified only when FLOWSMITH reads the files back and plays them. Takes: take 1 4:02, take 2 3:31.

## Run order

Album 1 first, through Album 5. Inside an album, track 1 to the last, one track at a time. An album waiting for its pack doesn't hold up the others: on 2026-12-20 Ed started Album 5 while Album 1 waits for its pack (track 1's prompt is in the original thread).

For every song:

1. Show Ed the prompt.
2. Ed presses Generate this one (uses his Flow credits).
3. Flow makes two takes.
4. Both download as MP3.
5. Ed presses play.
6. Ed keeps or disposes each take.
7. Only kept takes are filed on the Desktop.
8. The album manifest is updated and checked.

In FLOWSMITH: Prompter → Christmas → the album → **Make this song in Flow Music** (the Conductor shows the prompt and waits for **Generate this one**), or paste the prompt into Flow yourself and press **I made it in Flow myself**. Then Prompter → **Review & file**: pick the album folder in Downloads, listen, Keep or Dispose, and **File them on my Desktop**.

When the last song of an album is kept, FLOWSMITH asks: *Album N is complete. Start its release production now?* Release production is in [RELEASE.md](RELEASE.md).

## Folders

```
Desktop/Flow Music Albums/
  Seed of Potentiality A Christmas Eve Journey/
  Velvet Snowfall/
  Electric Reindeer Heart/
  Aurora Over the Pines/
  Wild Songs, No Words/

Desktop/Flow Music Albums/Wild Songs, No Words/
  manifest.json        the album manifest (machine-readable)
  manifest.txt         the same, readable
  01 - Springtails on the Snow/
    take 1 - <Flow's title>.mp3   only the kept takes
    prompt.txt
    links.txt            the song's Flow Music link
  02 - The Winter Moth/
    ...
```

The Conductor first saves both takes into `Downloads/Flow Music Albums/<Album>/<NN - Song>/` (with prompt.txt, brief.json, links.txt). Only kept takes are copied to the Desktop; disposed takes are never deleted, they just stay in Downloads.

## The manifest

Format `flowsmith.album-manifest/1`. Per album: project, album (number, title, folder), where, filedAt, and `verified` (true only when every kept take was read back from the Desktop and played). Per song: number, title, folder, status (kept, disposed, deciding, pending). Per take: file, Flow title, review (keep, dispose, pending), bytes, duration, plays, saved, verified, note. Filing again adds to it; a kept song is never downgraded. Before review, Prompter → Christmas → **Copy planned manifest** gives the plan (stage `planned`, verified false).

## Verified or unverified

- **Verified:** FLOWSMITH wrote the file to the Desktop folder Ed picked, read it back (same size) and decoded the audio from that copy (longer than 5 seconds, not silent).
- **Unverified:** everything else: this file, copied prompts, the planned manifest, a zip download (the Claude artifact can't write to a folder), anything a cloud session says about Ed's computer.

## Permission gates (only Ed passes these)

- **login:** Log in to Flow Music (Google sign-in) in his own browser. Claude never handles the login.
- **credits:** Start each album run (the confirm names the credits), then press Generate this one before every song. Each song uses his Flow credits.
- **downloads:** Allow flowmusic.app to download multiple files, once, when the browser asks.
- **extension:** Install the Resonara Conductor extension (Setup → Agent orchestration). Installing software is his click.
- **desktop:** Pick Desktop › Flow Music Albums and allow FLOWSMITH to save files there when the browser asks.
- **review:** Press play and keep or dispose each take. Only kept takes are filed.
- **publish:** Publishing, uploading and terms are outside this pipeline: the Release checklist is his, and nothing is posted for him.
- **cloud:** Optional: allow cloud sessions to use a folder on his own computer (Claude desktop app → Settings → Claude Code → Remote Control) so a cloud session can check the Desktop folder.

## Questions only Ed can answer

- **Which album is the nature album.** Is the creature-by-creature album Album 5, or a sixth album? (Now: Read as Album 5, Wild Songs, No Words: instrumental and wild, so one creature per track, one solo instrument per creature, smallest to largest. If Ed meant a sixth album, Album 5 can stay instrument-led and this creature pack becomes Album 6.)
- **The three wild seeds already in the Prompter.** Keep the size order, or keep Wild Bow first? (Now: Kept, none dropped: the wild flute (birds at first light) is track 4, the wren; Wild Bow, the wild violin, is track 9, the fox; the wild cello (river) is track 10, the otter. Their slot numbers move (violin 1 → 9, cello 2 → 10, flute 3 → 4), because size now sets the order.)
- **Ed's partial Album 5 pack from the original thread.** Paste the original Album 5 tracks so they can be merged. (Now: Not visible here, so not discarded: this draft has 15 slots and any original tracks go in by creature size. If an original track has no creature, it needs one, or a slot of its own.)
- **Similar stories and subtle flow for Albums 1-4.** Apply the shared motif to Albums 1-4 too, or leave those packs exactly as written? (Now: Not applied: their packs aren't in reach, and Lanterns on the Treeline is already made. Adding a shared motif to the other tracks now would leave track 2 without it.)
- **The uproaring, Bible-rooted album.** Which Christmas album carries the Bible-rooted songs, and is The Rising one of the 75? (Now: The Prompter's default is the rock lane, which is Album 3, Electric Reindeer Heart; the seeded song The Rising sits there. Album 3's own pack may already fill track 1, and The Rising may not belong to the Christmas albums at all.)
- **Solfeggio tuning.** Should Album 5 carry solfeggio tuning too? (Now: Album 5's prompts carry no tuning sentence; the earlier holiday album used one.)

## Album 5, Wild Songs, No Words: how it is built

- Ordered by size: a 2 mm springtail first, the 50-tonne whale last.
- Each creature has its own story, its own solo instrument, a melody shaped like how it moves, a trance figure it repeats, and one signature technique.
- The instrument grows with the creature (kalimba up to pipe organ), and the tempo slows as the creatures grow (138 BPM down to 54), so the album deepens as you listen.
- Similar stories: every track has the same shape (stillness, the creature's call, its trance, its gift to the night, stillness), set on one Christmas Eve.
- The subtle poetic flow: every track carries the seed motif, three rising notes, and hands it to the next creature in its last bar; the whale gathers them all.

| # | Song | Creature | Size | Instrument | BPM | Key |
|---|---|---|---|---|---|---|
| 1 | Springtails on the Snow | springtails (snow fleas) | about 2 mm | kalimba | 138 | E major |
| 2 | The Winter Moth | winter moth | about 3 cm wingspan | tin whistle | 132 | B minor |
| 3 | The Hive Keeps Warm | honeybee winter cluster | about 1.5 cm each, thousands as one | harmonica | 120 | C major |
| 4 | Wren at First Light | wren | about 10 cm, 10 g | flute | 116 | G major |
| 5 | Mouse Beneath the Snow | field mouse | about 10 cm, 20 g | mandolin | 112 | D minor |
| 6 | The Squirrel Plants a Forest | red squirrel | about 300 g | nylon-string guitar | 104 | A major |
| 7 | The Owl's Long Hour | tawny owl | about 500 g | clarinet | 92 | F minor |
| 8 | Hare Under the Moon | mountain hare | about 4 kg | oboe | 88 | E minor |
| 9 | Wild Bow | red fox | about 6 kg | violin | 84 | D minor |
| 10 | River Under Ice | river otter | about 10 kg | cello | 80 | G minor |
| 11 | The Wolves Sing to One Star | grey wolf pack | about 40 kg each | double bass | 72 | C minor |
| 12 | Reindeer Cross the Frozen Lake | reindeer herd | about 120 kg each | harp | 66 | D major |
| 13 | The Bear Dreams of Spring | brown bear | about 300 kg | felt piano | 60 | B-flat major |
| 14 | The Moose Lays Down His Crown | bull moose | about 500 kg | grand piano | 56 | E-flat major |
| 15 | The Whale Under the Northern Lights | bowhead whale | about 50 tonnes | pipe organ | 54 | C major |

## Every prompt, in order

Copy one at a time into Flow Music. Albums 1-4 show which tracks still need Ed's pack.

### Album 1: Seed of Potentiality: A Christmas Eve Journey

```text
ALBUM 1: Seed of Potentiality: A Christmas Eve Journey (Folk & Americana, 15 tracks)
Folder: Desktop/Flow Music Albums/Seed of Potentiality A Christmas Eve Journey/<NN - Song>/
Status: 1 of 15 made, 1 kept. UNVERIFIED: this list makes and saves nothing; each song is made only when Ed presses Generate, and filed only when he keeps it.

01. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Seed of Potentiality A Christmas Eve Journey/01 - …/
   Needs its prompt: paste Album 1's pack.

02. Lanterns on the Treeline  →  Desktop/Flow Music Albums/Seed of Potentiality A Christmas Eve Journey/02 - Lanterns on the Treeline/
   Kept by Ed on 2026-12-19 (in chat). Do not make it again unless Ed says dispose. Takes: take 1 4:02 (kept), take 2 3:31 (kept). Not filed on the Desktop yet (Review & file).

03. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Seed of Potentiality A Christmas Eve Journey/03 - …/
   Needs its prompt: paste Album 1's pack.

04. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Seed of Potentiality A Christmas Eve Journey/04 - …/
   Needs its prompt: paste Album 1's pack.

05. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Seed of Potentiality A Christmas Eve Journey/05 - …/
   Needs its prompt: paste Album 1's pack.

06. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Seed of Potentiality A Christmas Eve Journey/06 - …/
   Needs its prompt: paste Album 1's pack.

07. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Seed of Potentiality A Christmas Eve Journey/07 - …/
   Needs its prompt: paste Album 1's pack.

08. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Seed of Potentiality A Christmas Eve Journey/08 - …/
   Needs its prompt: paste Album 1's pack.

09. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Seed of Potentiality A Christmas Eve Journey/09 - …/
   Needs its prompt: paste Album 1's pack.

10. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Seed of Potentiality A Christmas Eve Journey/10 - …/
   Needs its prompt: paste Album 1's pack.

11. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Seed of Potentiality A Christmas Eve Journey/11 - …/
   Needs its prompt: paste Album 1's pack.

12. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Seed of Potentiality A Christmas Eve Journey/12 - …/
   Needs its prompt: paste Album 1's pack.

13. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Seed of Potentiality A Christmas Eve Journey/13 - …/
   Needs its prompt: paste Album 1's pack.

14. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Seed of Potentiality A Christmas Eve Journey/14 - …/
   Needs its prompt: paste Album 1's pack.

15. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Seed of Potentiality A Christmas Eve Journey/15 - …/
   Needs its prompt: paste Album 1's pack.
```

### Album 2: Velvet Snowfall

```text
ALBUM 2: Velvet Snowfall (Jazz, big band and lounge, 15 tracks)
Folder: Desktop/Flow Music Albums/Velvet Snowfall/<NN - Song>/
Status: 0 of 15 made, 0 kept. UNVERIFIED: this list makes and saves nothing; each song is made only when Ed presses Generate, and filed only when he keeps it.

01. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Velvet Snowfall/01 - …/
   Needs its prompt: paste Album 2's pack.

02. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Velvet Snowfall/02 - …/
   Needs its prompt: paste Album 2's pack.

03. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Velvet Snowfall/03 - …/
   Needs its prompt: paste Album 2's pack.

04. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Velvet Snowfall/04 - …/
   Needs its prompt: paste Album 2's pack.

05. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Velvet Snowfall/05 - …/
   Needs its prompt: paste Album 2's pack.

06. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Velvet Snowfall/06 - …/
   Needs its prompt: paste Album 2's pack.

07. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Velvet Snowfall/07 - …/
   Needs its prompt: paste Album 2's pack.

08. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Velvet Snowfall/08 - …/
   Needs its prompt: paste Album 2's pack.

09. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Velvet Snowfall/09 - …/
   Needs its prompt: paste Album 2's pack.

10. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Velvet Snowfall/10 - …/
   Needs its prompt: paste Album 2's pack.

11. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Velvet Snowfall/11 - …/
   Needs its prompt: paste Album 2's pack.

12. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Velvet Snowfall/12 - …/
   Needs its prompt: paste Album 2's pack.

13. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Velvet Snowfall/13 - …/
   Needs its prompt: paste Album 2's pack.

14. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Velvet Snowfall/14 - …/
   Needs its prompt: paste Album 2's pack.

15. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Velvet Snowfall/15 - …/
   Needs its prompt: paste Album 2's pack.
```

### Album 3: Electric Reindeer Heart

```text
ALBUM 3: Electric Reindeer Heart (Rock & indie pop, 15 tracks)
Folder: Desktop/Flow Music Albums/Electric Reindeer Heart/<NN - Song>/
Status: 0 of 15 made, 0 kept. UNVERIFIED: this list makes and saves nothing; each song is made only when Ed presses Generate, and filed only when he keeps it.

01. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Electric Reindeer Heart/01 - …/
   Needs its prompt: paste Album 3's pack.

02. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Electric Reindeer Heart/02 - …/
   Needs its prompt: paste Album 3's pack.

03. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Electric Reindeer Heart/03 - …/
   Needs its prompt: paste Album 3's pack.

04. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Electric Reindeer Heart/04 - …/
   Needs its prompt: paste Album 3's pack.

05. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Electric Reindeer Heart/05 - …/
   Needs its prompt: paste Album 3's pack.

06. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Electric Reindeer Heart/06 - …/
   Needs its prompt: paste Album 3's pack.

07. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Electric Reindeer Heart/07 - …/
   Needs its prompt: paste Album 3's pack.

08. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Electric Reindeer Heart/08 - …/
   Needs its prompt: paste Album 3's pack.

09. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Electric Reindeer Heart/09 - …/
   Needs its prompt: paste Album 3's pack.

10. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Electric Reindeer Heart/10 - …/
   Needs its prompt: paste Album 3's pack.

11. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Electric Reindeer Heart/11 - …/
   Needs its prompt: paste Album 3's pack.

12. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Electric Reindeer Heart/12 - …/
   Needs its prompt: paste Album 3's pack.

13. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Electric Reindeer Heart/13 - …/
   Needs its prompt: paste Album 3's pack.

14. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Electric Reindeer Heart/14 - …/
   Needs its prompt: paste Album 3's pack.

15. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Electric Reindeer Heart/15 - …/
   Needs its prompt: paste Album 3's pack.
```

### Album 4: Aurora Over the Pines

```text
ALBUM 4: Aurora Over the Pines (Electronic, ambient and chill, 15 tracks)
Folder: Desktop/Flow Music Albums/Aurora Over the Pines/<NN - Song>/
Status: 0 of 15 made, 0 kept. UNVERIFIED: this list makes and saves nothing; each song is made only when Ed presses Generate, and filed only when he keeps it.

01. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Aurora Over the Pines/01 - …/
   Needs its prompt: paste Album 4's pack.

02. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Aurora Over the Pines/02 - …/
   Needs its prompt: paste Album 4's pack.

03. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Aurora Over the Pines/03 - …/
   Needs its prompt: paste Album 4's pack.

04. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Aurora Over the Pines/04 - …/
   Needs its prompt: paste Album 4's pack.

05. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Aurora Over the Pines/05 - …/
   Needs its prompt: paste Album 4's pack.

06. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Aurora Over the Pines/06 - …/
   Needs its prompt: paste Album 4's pack.

07. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Aurora Over the Pines/07 - …/
   Needs its prompt: paste Album 4's pack.

08. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Aurora Over the Pines/08 - …/
   Needs its prompt: paste Album 4's pack.

09. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Aurora Over the Pines/09 - …/
   Needs its prompt: paste Album 4's pack.

10. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Aurora Over the Pines/10 - …/
   Needs its prompt: paste Album 4's pack.

11. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Aurora Over the Pines/11 - …/
   Needs its prompt: paste Album 4's pack.

12. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Aurora Over the Pines/12 - …/
   Needs its prompt: paste Album 4's pack.

13. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Aurora Over the Pines/13 - …/
   Needs its prompt: paste Album 4's pack.

14. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Aurora Over the Pines/14 - …/
   Needs its prompt: paste Album 4's pack.

15. (not in FLOWSMITH yet)  →  Desktop/Flow Music Albums/Aurora Over the Pines/15 - …/
   Needs its prompt: paste Album 4's pack.
```

### Album 5: Wild Songs, No Words

```text
ALBUM 5: Wild Songs, No Words (Instrumental: pristine solo instruments, 15 tracks)
Folder: Desktop/Flow Music Albums/Wild Songs, No Words/<NN - Song>/
Status: 0 of 15 made, 0 kept. UNVERIFIED: this list makes and saves nothing; each song is made only when Ed presses Generate, and filed only when he keeps it.

01. Springtails on the Snow  →  Desktop/Flow Music Albums/Wild Songs, No Words/01 - Springtails on the Snow/
Bright, glittering kalimba solo, a pristine classical instrumental recorded close on a moonlit snowfield on Christmas Eve. The mood is wonder, tiny and fearless. Imagery: a thousand springtails, each smaller than a snowflake, leap across the frozen crust as if the snow itself were dancing. It begins the creatures' night: the smallest beings wake first and carry the seed motif, three rising notes (root, fifth, octave). Featuring the kalimba alone, quick interlocking tine patterns with a few notes plucked so softly they barely sound. Sound-first, hear the sounds themselves: the metal tines' bright ping, thumbnails brushing steel, the wooden box humming underneath, close-miked and pristine, every note left to ring into the room. 138 BPM in E major, a light, leaping pulse. Instrumental: one ostinato hops and repeats until it becomes a trance, then scatters like specks across the snow. About 2 minutes 30 seconds long.
Timeline:
[00:00] single high pings, far apart, like the first leaps
[00:20] the leaping ostinato settles into a trance
[01:00] the seed motif rises out of the pattern, three bright notes
[01:40] hundreds of tiny leaps, the pattern doubling and scattering
[02:10] one last leap, the seed motif left ringing for the next creature

02. The Winter Moth  →  Desktop/Flow Music Albums/Wild Songs, No Words/02 - The Winter Moth/
Airy, flickering tin whistle solo, a pristine classical instrumental recorded close at a frosted cottage window on Christmas Eve. The mood is tender, wistful longing. Imagery: the winter moth, the one moth that flies in December, finds the only lit window and circles the candle flame. It continues “Springtails on the Snow”: the seed motif lifts off the snow into the air. Featuring the tin whistle alone, cuts, taps and fluttering rolls around one held note. Sound-first, hear the sounds themselves: the breath before each tone, fingers lifting off the holes, the tiny chirp of each cut, close-miked and pristine, every note left to ring into the room. 132 BPM in B minor, a fluttering, circling pulse. Instrumental: the melody circles one note like a wing around a flame, closer each time, a slow spiral trance. About 2 minutes 40 seconds long.
Timeline:
[00:00] one soft breath tone, alone in the cold
[00:15] the circling figure begins, wide loops around the flame note
[00:55] the loops tighten into a fluttering trance
[01:50] the moth touches the light: the seed motif, high and clear
[02:20] the wings slow, three rising notes drifting toward the hive

03. The Hive Keeps Warm  →  Desktop/Flow Music Albums/Wild Songs, No Words/03 - The Hive Keeps Warm/
Warm, humming harmonica solo, a pristine classical instrumental recorded close beside a wooden beehive wrapped in snow on Christmas Eve. The mood is devotion and quiet warmth. Imagery: thousands of bees cluster around their mother bee and shiver their wings to keep her warm through the longest night, the whole hive humming one golden chord. It continues “The Winter Moth”: the flame's warmth passes into the hive. Featuring the harmonica alone, breathing chords drawn in and blown out, with a fast hand tremolo like trembling wings. Sound-first, hear the sounds themselves: the reeds buzzing in their slots, the player's breath, cupped hands opening and closing, close-miked and pristine, every note left to ring into the room. 120 BPM in C major, an inner trembling pulse under slow swells. Instrumental: one chord breathes in and out until it becomes a trance, warming note by note. About 2 minutes 50 seconds long.
Timeline:
[00:00] one long breathed chord, the cluster at rest
[00:25] the hand tremolo begins, wings shivering for warmth
[01:05] in-and-out breathing chords, steady as a heartbeat
[01:55] the seed motif glows inside the chord, three rising notes
[02:30] the hum softens around the mother bee, a last warm breath out

04. Wren at First Light  →  Desktop/Flow Music Albums/Wild Songs, No Words/04 - Wren at First Light/
Wild, bright flute solo, a pristine classical instrumental recorded close in a snowy hedgerow on Christmas Eve. The mood is wild joy, small and fearless. Imagery: the wren, the tiny bird old winter tales crown king of all birds, sings louder than birds ten times its size to call up the first light. It continues “The Hive Keeps Warm”: the hive's warmth becomes a song in the air. Featuring the flute alone, flutter-tongued runs, overblown harmonics and bird-like trills. Sound-first, hear the sounds themselves: breath across the lip plate, the air before each tone, key clicks in the quiet, close-miked and pristine, every note left to ring into the room. 116 BPM in G major, a darting pulse that pushes and pulls. Instrumental: one fierce trill returns again and again, each time higher, until the run becomes a trance. About 2 minutes 45 seconds long.
Timeline:
[00:00] one loud trill out of the silence
[00:20] the wren's song, darting and wild
[00:55] overblown harmonics, the song climbing the hedgerow
[01:45] a sudden hush, the seed motif alone and barely touched
[02:15] the wildest trill, then three rising notes dropped down to the snow

05. Mouse Beneath the Snow  →  Desktop/Flow Music Albums/Wild Songs, No Words/05 - Mouse Beneath the Snow/
Nimble, hushed mandolin solo, a pristine classical instrumental recorded close in a quiet farmhouse cellar on Christmas Eve. The mood is secret, curious wonder. Imagery: beneath the snow a field mouse runs its hidden tunnels through the blue half-light between the frozen ground and the drifts above. It continues “Wren at First Light”: the wren's three notes fall through the snow and the mouse carries them below. Featuring the mandolin alone, soft tremolo picking and quick scurrying runs. Sound-first, hear the sounds themselves: the pick ticking on paired steel strings, the small round body resonating, fingertips sliding on the frets, close-miked and pristine, every note left to ring into the room. 112 BPM in D minor, a quick, scurrying pulse. Instrumental: the runs turn corners like tunnels, then circle back into one tremolo note held like a heartbeat. About 2 minutes 35 seconds long.
Timeline:
[00:00] a single tremolo note, the mouse listening
[00:20] scurrying runs, turning corner after corner
[01:00] the tunnel opens into a warm nest: slow tremolo chords
[01:45] the seed motif, small and quick, under the snow
[02:15] the runs fade down the tunnel, three notes left at the root of an oak

06. The Squirrel Plants a Forest  →  Desktop/Flow Music Albums/Wild Songs, No Words/06 - The Squirrel Plants a Forest/
Playful, warm nylon-string guitar solo, a pristine classical instrumental recorded close in an old oak's hollow on Christmas Eve. The mood is playful, generous hope. Imagery: the red squirrel digs up the seeds she buried in autumn, and every seed she forgets will become a tree; she is planting a forest by forgetting. It continues “Mouse Beneath the Snow”: the three notes reach the roots, and the seed falls into the dark ground. Featuring the nylon-string guitar alone, quick hammer-ons, playful runs and soft harmonics. Sound-first, hear the sounds themselves: fingertips on nylon, the thumb on the warm low strings, the wooden body breathing, close-miked and pristine, every note left to ring into the room. 104 BPM in A major, a bouncing, playful pulse. Instrumental: a hopping figure buries one note at a time, and the forgotten notes keep ringing underneath. About 2 minutes 40 seconds long.
Timeline:
[00:00] quick chattering harmonics high on the neck
[00:20] the hopping figure, a seed buried with each bar
[01:00] the forgotten notes ring on underneath, a forest beginning
[01:45] the seed motif in soft harmonics, planted
[02:15] one last seed tucked away, three notes left ringing

07. The Owl's Long Hour  →  Desktop/Flow Music Albums/Wild Songs, No Words/07 - The Owl's Long Hour/
Dark, velvet clarinet solo, a pristine classical instrumental recorded close in a tall pine forest at midnight on Christmas Eve. The mood is mysterious, watchful stillness. Imagery: the owl turns her head toward every sound in the snow, then crosses the clearing on wings as silent as falling snow. It continues “The Squirrel Plants a Forest”: the seed sleeps in the ground and the owl keeps watch over it. Featuring the clarinet alone, low hooting tones in the chalumeau register and long silent-wing glides up to the high notes. Sound-first, hear the sounds themselves: the reed's breathy edge, the wooden bore's hollow warmth, pads closing softly on the tone holes, close-miked and pristine, every note left to ring into the room. 92 BPM in F minor, a slow, hovering pulse. Instrumental: a two-note hoot repeats like a clock, and the long glides float above it into a trance. About 3 minutes long.
Timeline:
[00:00] two low hoots, far apart in the dark
[00:25] the hooting figure settles into a slow trance
[01:10] the silent flight: one long glide from the lowest note to the highest
[02:05] the seed motif, low and hushed, watched over
[02:35] the owl lands, three rising notes, then stillness

08. Hare Under the Moon  →  Desktop/Flow Music Albums/Wild Songs, No Words/08 - Hare Under the Moon/
Lyrical, moonlit oboe solo, a pristine classical instrumental recorded close on a high white meadow on Christmas Eve. The mood is luminous, mysterious joy. Imagery: the mountain hare, her coat turned white as the snow, dances under the full moon, and the old tales say a hare lives on the moon and dances back. It continues “The Owl's Long Hour”: the owl's watch ends as the moon rises over the meadow. Featuring the oboe alone, long singing lines broken by sudden leaping grace notes. Sound-first, hear the sounds themselves: the double reed's bright buzz, the breath held between phrases, keys tapping, close-miked and pristine, every note left to ring into the room. 88 BPM in E minor, a still pulse with sudden leaps. Instrumental: a moon melody and a leaping answer trade places until they move as one, a slow dance trance. About 2 minutes 50 seconds long.
Timeline:
[00:00] one long moonlit tone
[00:20] the moon melody, slow and singing
[01:00] sudden leaps: the hare answers, dancing
[01:50] the seed motif, three notes leaping in moonlight
[02:25] the dance slows, the melody and the leap become one

09. Wild Bow  →  Desktop/Flow Music Albums/Wild Songs, No Words/09 - Wild Bow/
Wild, untamed violin solo, a pristine classical instrumental recorded close in a frozen forest clearing on Christmas Eve. The mood is wild, free and intense. Imagery: the red fox, a flame moving across the snow, stops, listens for the mouse beneath the drifts, leaps high and dives headfirst into the white. It continues “Hare Under the Moon”: the moon dance turns into a hunter's wild leap. Featuring the violin alone, double stops, ricochet bowing, slides and fierce accents. Sound-first, hear the sounds themselves: rosin biting the strings, horsehair on gut, the bow bouncing, the open strings ringing on, close-miked and pristine, every note left to ring into the room. 84 BPM in D minor, a wild, driving pulse that pushes and pulls. Instrumental: one fierce figure stalks, freezes, then leaps, again and again, until the chase becomes a trance. About 2 minutes 45 seconds long.
Timeline:
[00:00] one fierce attack, then free, untamed rubato
[00:20] the stalking theme, driving and wild
[00:55] the leap: ricochet bowing and slides
[01:45] a frozen hush, the fox listening, the seed motif barely touched
[02:15] the wildest dive into the snow, ending on a long ringing note

10. River Under Ice  →  Desktop/Flow Music Albums/Wild Songs, No Words/10 - River Under Ice/
Playful, wild cello solo, a pristine classical instrumental recorded close on a frozen riverbank on Christmas Eve. The mood is wild, free and euphoric. Imagery: the otter slides down the snowbank on her belly, slips through a hole in the ice and swims the black river running beneath, surfacing again in the starlight. It continues “Wild Bow”: the fox's leap becomes the otter's dive into the river. Featuring the cello alone, long sliding glissandi, quick string crossings and deep pizzicato splashes. Sound-first, hear the sounds themselves: the bow's long breath on the low C string, fingers sliding down the fingerboard, the wooden body ringing like water under ice, close-miked and pristine, every note left to ring into the room. 80 BPM in G minor, a rolling, swimming pulse. Instrumental: a sliding river figure flows unbroken underneath, and the playful dives break the surface above it. About 3 minutes long.
Timeline:
[00:00] one long slide down the C string
[00:20] the river figure, rolling and unbroken
[01:00] playful dives: pizzicato splashes and quick crossings
[01:55] under the ice, the seed motif deep and slow
[02:30] surfacing in starlight, three rising notes carried downstream

11. The Wolves Sing to One Star  →  Desktop/Flow Music Albums/Wild Songs, No Words/11 - The Wolves Sing to One Star/
Haunting, wild bowed double bass solo, a pristine classical instrumental recorded close on a high ridge under the winter sky on Christmas Eve. The mood is longing, kinship and awe. Imagery: the pack howls together toward one bright star, each wolf choosing a different note so the few sound like many. It continues “River Under Ice”: the river's song climbs the mountain and becomes a howl. Featuring the double bass alone, bowed glissando howls, high harmonics and a deep open-string drone. Sound-first, hear the sounds themselves: the bow's weight on thick strings, the wood booming in its belly, harmonics whistling high above, close-miked and pristine, every note left to ring into the room. 72 BPM in C minor, a slow, swaying pulse. Instrumental: one howl rises and falls over the open-string drone, then answers itself on different notes, a whole pack from one instrument. About 3 minutes 10 seconds long.
Timeline:
[00:00] the low open-string drone, the ridge at night
[00:25] the first howl, a long glissando up to a harmonic
[01:10] answering howls on different notes, the pack gathering
[02:05] the seed motif in harmonics, sung to the star
[02:45] the pack falls quiet, one last howl and three rising notes

12. Reindeer Cross the Frozen Lake  →  Desktop/Flow Music Albums/Wild Songs, No Words/12 - Reindeer Cross the Frozen Lake/
Shimmering, steady harp solo, a pristine classical instrumental recorded close beside a frozen lake under the northern lights on Christmas Eve. The mood is uplifting awe and belonging. Imagery: the reindeer herd crosses the ice as one, knees clicking softly with every step to keep together, while green light ripples across the sky. It continues “The Wolves Sing to One Star”: the star the wolves sang to lights the herd's way. Featuring the harp alone, muted knocking notes like hooves and knees, and wide shimmering glissandi. Sound-first, hear the sounds themselves: fingertips on gut strings, palms damping a note to a soft click, the soundboard's deep bloom, close-miked and pristine, every note left to ring into the room. 66 BPM in D major, a walking, unbroken pulse. Instrumental: a clicking walking pattern walks on and on, and the glissandi ripple above it like light, a long migration trance. About 3 minutes 15 seconds long.
Timeline:
[00:00] soft muted clicks, hooves on the ice
[00:20] the walking pattern, the herd moving as one
[01:10] glissandi ripple above, the northern lights opening
[02:05] the seed motif in deep low strings, the herd carrying it
[02:50] the herd reaches the far shore, three rising notes under the light

13. The Bear Dreams of Spring  →  Desktop/Flow Music Albums/Wild Songs, No Words/13 - The Bear Dreams of Spring/
Soft, dreaming felt piano solo, a pristine classical instrumental recorded close in a quiet wooden room on Christmas Eve. The mood is peaceful, dreamy and hopeful. Imagery: under the roots of an old spruce the bear sleeps through the winter, her heart slowed to a few beats a minute, dreaming of spring and the cubs to come. It continues “Reindeer Cross the Frozen Lake”: the herd passes over the hill where the bear lies sleeping. Featuring the felt piano alone, a slow low heartbeat in the left hand and a dreaming melody drifting above. Sound-first, hear the sounds themselves: felt-covered hammers touching the strings, the soft thud of the keys, the damper pedal's breath, close-miked and pristine, every note left to ring into the room. 60 BPM in B-flat major, a slow, sleeping heartbeat pulse. Instrumental: the heartbeat slows and the dream melody widens, a sleep trance that stays just below waking. About 3 minutes 20 seconds long.
Timeline:
[00:00] two low heartbeat notes, slow and far apart
[00:30] the dream melody drifts in above the heartbeat
[01:20] the dream of spring: the melody opens and warms
[02:15] the seed motif dreamed, soft and slow
[02:55] the heartbeat slows almost to stillness, three notes held like a breath

14. The Moose Lays Down His Crown  →  Desktop/Flow Music Albums/Wild Songs, No Words/14 - The Moose Lays Down His Crown/
Majestic, deep grand piano solo, a pristine classical instrumental recorded close in a tall wooden hall on Christmas Eve. The mood is somber reverence turning to hopeful release. Imagery: the great bull moose lets his antlers fall into the snow, the crown he carried all year left as a gift for the small creatures of the forest. It continues “The Bear Dreams of Spring”: the bear sleeps on while the moose lays down his crown. Featuring the grand piano alone, heavy low chords like slow footsteps and one high theme set free. Sound-first, hear the sounds themselves: hammers on the longest bass strings, the soundboard's deep roar, the sustain pedal letting every string ring together, close-miked and pristine, every note left to ring into the room. 56 BPM in E-flat major, a heavy, walking pulse. Instrumental: weighty chords walk beneath the theme, then fall away, and the theme rises alone, lighter each time. About 3 minutes 20 seconds long.
Timeline:
[00:00] low walking chords in deep snow
[00:30] the crown theme, broad and heavy
[01:25] the antlers fall: one deep chord, then silence
[02:00] the theme rises alone, light and free, the seed motif inside it
[02:50] the moose walks on, three rising notes high and weightless

15. The Whale Under the Northern Lights  →  Desktop/Flow Music Albums/Wild Songs, No Words/15 - The Whale Under the Northern Lights/
Vast, luminous pipe organ solo, a pristine classical instrumental recorded close in a stone church by the cold sea at midnight on Christmas Eve. The mood is transcendent awe and peace. Imagery: beneath the northern lights the great whale, the largest being on earth, sings a song that travels a hundred miles through the dark sea. It continues “The Moose Lays Down His Crown”: every creature's three notes gather into one song of light. Featuring the pipe organ alone, deep pedal tones, slow swells and soft high flutes like light on water. Sound-first, hear the sounds themselves: air rushing through the pipes, the low pedals shaking the stone, close-miked and pristine, every note left to ring into the room. 54 BPM in C major, a slow, oceanic pulse. Instrumental: one long call rises from the pedals and is answered from far away, a breathing trance as wide as the sea. About 3 minutes 40 seconds long.
Timeline:
[00:00] the deepest pedal tone, the sea in darkness
[00:30] the whale's call, a slow rising swell
[01:20] answers from far away, flutes like light on water
[02:20] the seed motif in the pedals, every creature's three notes at once
[03:10] the northern lights fade into stillness, one long chord left ringing
```
