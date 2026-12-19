# FLOWSMITH data files

All content lives in plain JSON so it can be checked by `node tests/validate-data.mjs`
and edited without touching code. Text is plain text (no HTML, no Markdown); the app
renders it with `textContent`. Use straight quotes, UTF-8, and keep ids lowercase
`a-z0-9-` and unique within their file.

Prompt fragments (`prompt` fields) are written for **Google Flow Music** (Lyria 3.5 when they were written; Flow Music
runs DeepMind's Lyria 4 since December 15, 2026, and Google's Lyria 4 prompt guide keeps the same rules):

- Describe what you WANT. Lyria has no negative prompts, so never write "no X" or "without X"
  in a fragment. (The one allowed phrase is "instrumental" for no vocals.)
- No artist, band, producer or song names, no trademarked song titles. Describe the sound
  instead ("dusty SP-1200 drums" is fine: gear names are allowed; "like J Dilla" is not).
- Fragments are lowercase-first noun phrases that read well after a comma, e.g.
  `"punchy TR-808 kick with a long, tuned sub tail"`. 4 to 25 words.
- Concrete beats vague: name the instrument, its tone, its role and how it is played.

## chips-*.json (Studio buttons and Library cards)

```json
{
  "chips": [
    {
      "id": "dr-tr808",
      "cat": "drums",
      "group": "Drum machines",
      "label": "TR-808",
      "prompt": "Roland TR-808 drum machine: booming tuned kick, snappy snare, crisp closed hats and handclaps",
      "desc": "1980 analog drum machine. The sound of hip-hop, trap, Miami bass and electro. Its kick doubles as a sub bass.",
      "bpm": [70, 150],
      "pairs": ["ba-808-sub", "g-trap"]
    }
  ]
}
```

| field | required | notes |
|---|---|---|
| id | yes | prefix by category: `g-` genre, `er-` era, `mo-` mood, `en-` energy, `gr-` groove, `ke-` key/scale, `dr-` drums, `ba-` bass, `sy-` synths, `kb-` keys, `gt-` guitars, `or-` orchestral, `wo-` world, `vo-` vocals, `st-` structure, `pr-` production, `tu-` tuning, `us-` use case |
| cat | yes | one of the category ids below |
| group | yes | sub-heading inside the category (e.g. "Hip-hop", "Drum machines") |
| label | yes | button text, 1 to 4 words |
| prompt | yes | the fragment inserted into the Flow prompt |
| desc | yes | 1 to 3 plain sentences: what it is / what it sounds like / where it's used |
| bpm | no | `[min, max]` typical tempo, integers 40 to 220 |
| pairs | no | up to 6 ids of chips that go well with it (may point into other chips files) |

Category ids and where they land in Google's prompt order
(genre & style, then mood, instruments, tempo & rhythm, vocals, then structure/mix):

| cat | label | slot |
|---|---|---|
| genre | Genre & style | genre |
| era | Era | genre |
| mood | Mood | mood |
| energy | Energy | mood |
| groove | Groove & rhythm | tempo |
| key | Key, scale & mode | tempo |
| drums | Drums & percussion | instruments |
| bass | Bass | instruments |
| synths | Synths | instruments |
| keys | Keys & piano | instruments |
| guitars | Guitars | instruments |
| orchestral | Strings, brass, winds & choir | instruments |
| world | World instruments | instruments |
| vocals | Vocals | vocals |
| structure | Song structure | structure |
| production | Production & mix | production |
| tuning | Tunings | instruments |
| usecase | Use it for | genre |

## beats.json (drum patterns, shown as step grids)

```json
{
  "patterns": [
    {
      "id": "bt-boom-bap",
      "name": "Boom bap",
      "genre": "Hip-hop",
      "bpm": [84, 96],
      "timeSig": "4/4",
      "steps": 16,
      "swing": 58,
      "lanes": [
        { "inst": "Kick",  "hits": "x.....x...x....." },
        { "inst": "Snare", "hits": "....x.......x..." },
        { "inst": "Hat",   "hits": "x.x.x.x.x.x.x.x." }
      ],
      "desc": "Kick on 1 and the 'and' of 2/3, hard snare on 2 and 4, swung eighth hats.",
      "prompt": "boom bap drum groove: heavy kick, cracking snare on 2 and 4, swung eighth-note hats, about 90 BPM"
    }
  ]
}
```

`hits` is a string of exactly `steps` characters: `x` hit, `X` accent, `o` ghost/soft, `.` rest.
`swing` is 50 (straight) to 75 (heavy). `steps` is 12, 16 or 32 (12 for 6/8 and 12/8).

## recipes.json (ready-made prompts)

```json
{
  "recipes": [
    { "id": "rc-lofi-study", "title": "Lo-fi study beat", "genre": "Lo-fi hip-hop",
      "bpm": 80, "key": "F major", "vocals": false,
      "prompt": "full Flow Music prompt, 40 to 110 words, Google's order",
      "lyricsHint": "", "tags": ["chill","study"], "why": "one sentence: why it works" }
  ],
  "tunings": [
    { "id": "tn-drop-d", "label": "Drop D", "instrument": "Guitar", "notes": "D A D G B E",
      "prompt": "fragment", "desc": "1 to 2 sentences, genres that use it" }
  ],
  "edits": [
    { "id": "ed-extend-outro", "mode": "extend", "label": "Extend with an outro",
      "template": "text with {placeholders} the app fills or the user edits",
      "example": "filled-in example", "when": "one sentence" }
  ]
}
```

`mode` is one of `new`, `compose`, `extend`, `cover`, `replace`, `stems`, `lyrics`.

## learn.json (lessons)

```json
{
  "sections": [
    { "id": "theory", "title": "Music theory", "articles": [
      { "id": "th-intervals", "title": "Intervals", "summary": "one sentence",
        "body": [
          { "type": "p", "text": "..." },
          { "type": "h", "text": "Subheading" },
          { "type": "list", "items": ["...", "..."] },
          { "type": "table", "head": ["Interval", "Semitones", "Feel"], "rows": [["Minor 3rd", "3", "sad, dark"]] },
          { "type": "tip", "text": "Flow Music tip: ..." },
          { "type": "prompt", "text": "a copyable Flow Music prompt fragment" }
        ] }
    ] }
  ]
}
```

## prompter.json (the Prompter: five albums, sound-first instruments, lyric banks, refine moves, release)

Everything the Prompter (`assets/js/prompter.js`) reads. Checked by `node tests/validate-data.mjs`.
Prompt-bound text (styles, scenes, grooves, vocals, sound details, timelines, arcs, refine notes) must be
positive (no negative words) and name no artists.

```json
{
  "project": { "id": "seed-cycle", "title": "Seed of Potentiality", "thread": ["bird", "seed", "light"],
    "summary": "one sentence", "steps": ["the bird carries the seed", "... 8 steps of the thread"] },
  "soundFirst": { "directive": "Hear just the sounds being played, not just the playing of the sounds.",
    "lead": "Sound-first, hear the sounds themselves", "tail": "close-miked and pristine, ..." },
  "energy": [{ "level": 1, "id": "serene", "label": "Serene", "mood": "calm, serene and hushed", "bpmAt": 0.05, "words": ["serene", "..."] }],
  "emotions": [{ "id": "joy", "label": "joy", "mood": "...", "moodChip": "mo-joyful", "minor": false, "energy": 4, "words": ["..."] }],
  "albums": [{ "id": "folk", "title": "Folk & Americana", "short": "Folk", "lyrical": true, "solo": false, "color": "#c8873a",
    "style": ["5 strings, one per energy level"], "scene": "where it is played", "palette": ["acoustic-guitar", "... instrument ids; [0] always plays"],
    "vocal": ["5 vocal directions"], "groove": ["5 grooves"], "bpm": [72, 132], "keys": ["G major", "..."],
    "genreChips": ["g-americana"], "words": ["folk", "americana", "..."], "images": ["tree", "..."] }],
  "families": { "bow": { "pristine": "...", "wild": "...", "register": "..." } },
  "instruments": [{ "id": "violin", "name": "solo violin", "short": "violin", "family": "bow", "solo": true, "chip": "st-violin",
    "words": ["violin", "fiddle solo"], "sound": "how it physically sounds: rosin grain on the bow hair, ..." }],
  "images": [{ "id": "bird", "thread": true, "words": ["bird", "birds", "..."], "texture": "birdsong", "titles": ["4 instrumental titles"],
    "verse": [["line", "line"]], "hook": [{ "title": "Carry Me Home", "lines": ["4 lines"] }], "bridge": [["line", "line"]] }],
  "sacred": { "words": ["christ", "risen", "..."], "verse": [["line", "line"]], "hook": [{ "title": "The Rising", "lines": ["4 lines"] }], "bridge": [["line", "line"]], "titles": ["..."] },
  "pre": { "rising": [["line", "line"]], "gentle": [["line", "line"]] },
  "outro": { "gentle": ["..."], "bright": ["..."], "sacred": ["..."] },
  "arcs": { "song": ["5 arcs"], "short": ["5 short arcs"] },
  "timelines": { "calm": ["[00:00] the {inst} alone, ..."], "flowing": ["..."], "wild": ["... {technique} ... {register}"] },
  "refine": [{ "id": "more-wild", "label": "More wild", "words": ["wild", "wilder", "..."], "energy": 1, "texture": "wild",
    "note": "change note ({wild} is filled from the lead's family)", "skill": "the reusable skill this move teaches" }],
  "statuses": [{ "id": "seed", "label": "Seed", "desc": "..." }, "prompted", "generated", "listened", "kept"],
  "conductor": [{ "id": "credits", "label": "Enough Flow credits for {n} prompts (two takes each)" }],
  "release": { "channels": [{ "id": "page", "label": "...", "hint": "..." }], "states": [{ "id": "planned", "label": "Planned" }],
    "terms": [{ "id": "flow-terms", "label": "what Ed verifies", "where": "where to look" }] }
}
```

Rules the validator enforces: exactly 5 albums, exactly one of them instrumental (`lyrical: false`), every
palette id is an instrument, a solo album's palette is solo instruments, every `chip` / `genreChips` /
`moodChip` is a real pad id, keys are like `F# minor`, every hook has a title and 4 lines, couplets have 2 lines,
each image has 3+ verse couplets, 2+ hooks, 2+ bridges and 4 titles, the thread images exist, the five statuses
are in order, 8+ release terms. Refine moves may carry `energy`, `texture`, `sparse`, `bpm` (fraction),
`mode` (`minor` / `major`), `arc`, `vocal`, `lyrics: "trim"`, `instrumental` (true / false).

## prompter-seeds.json (Ed's existing packs, placed on first run)

```json
{ "tracks": [{ "id": "rising-of-christ", "album": "@bible", "slot": 1, "title": "The Rising", "status": "prompted",
  "intake": "uproaring cheerful, rising of Christ", "pack": "The Rising of Christ",
  "prompt": "(optional) Ed's original prompt, saved word for word as v1", "lyrics": "(optional)", "suggested": false }] }
```

`album` is an album id or `@bible` (whichever album Setup names as the Bible-rooted one). `status: "seed"` places
the words without a version. No two seeds share an album slot.

## crew.json (the Crew: focus-group rounds, agents tasking agents, the song checklist, standards, daily questions)

Everything the Crew (`assets/js/crew.js`, Prompter → Crew) reads. Checked by `node tests/validate-data.mjs`.
Placeholders in `{braces}` are filled by the engine; the validator only allows the ones the engine fills.

```json
{
  "settings": { "standardAfter": 3, "questionsPerDay": 3, "maxTasks": 8, "maxHops": 3, "staleDays": 2, "keepDays": 21 },
  "agents": [{ "id": "moderator", "name": "Moderator", "kind": "router", "job": "one sentence", "who": "built in · Claude on your click" }],
  "takes": [{ "agent": "packer", "when": "open | standards | worked (optional)", "text": "I'd open on the {lead} alone..." }],
  "moves": { "low": "the Refiner's first move for calm songs", "mid": "...", "high": "..." },
  "handoffs": [{ "id": "check", "when": "unchecked", "from": "packer", "to": "critic", "task": "Check v{v} of {title}...", "why": "...", "run": "check" }],
  "stages": [{ "id": "purpose", "label": "...", "who": "intake", "items": [{ "id": "p-feeling", "label": "...", "auto": "feeling", "phase": "standards (optional)" }] }],
  "topics": [{ "id": "intro", "label": "The first seconds", "words": ["intro", "opening"] }],
  "better": { "intro": ["2+ better ways to try, one sentence each"] },
  "questions": [{ "id": "q-after", "topic": "purpose", "when": "no-after", "effect": "after", "ask": "plain wording", "sharper": "sharper wording", "suggestions": ["2-3 tap answers"] }]
}
```

Rules the validator enforces: the nine agents in order (`moderator, intake, packer, critic, refiner, librarian, release,
coach, ed`); every taker has an unconditional take (the librarian's are conditional); hand-offs name real agents, never the
same one twice, with a known `when` (`no-pack, unchecked, checks-fail, has-pack, checks-pass, generated, rated, closed`) and
`run`; the six stages in order (`purpose, focus, make, listen, learn, release`), unique item ids, known `auto` checks, 10
release steps (from the top-10 channel research, `research/youtube-top10-2026-12.md`); every topic has better ways and every
better-way bank is a topic; questions have both wordings, a known `when` and `effect`, and 2-3 suggestions. Effects
`cadence`, `formula` and `era` fill Ed's release plan (`releasePlan`: weekly slot, one title formula, the era's name), shown
in the release stage and sent to the Moderator.

## genres.json (Library → Genres: a folder for every genre and subgenre, and the Lyria 4 remix moves)

Read by `assets/js/atlas.js` (`indexAtlas`, `subPrompt`, `remixText`, `fileSongs`, `atlasFiles`). One subgenre per line.

```json
{
  "version": 1, "updated": "2026-12-18", "model": "Lyria 4 (Flow Music, December 15, 2026)",
  "genres": [{ "id": "hip-hop", "label": "Hip-hop & rap", "albums": ["rock (optional: Prompter album ids it feeds)"], "about": "one line",
    "subs": [{ "id": "boom-bap", "label": "Boom bap", "bpm": [84, 96], "feel": "nostalgic, gritty and head-nodding",
      "sounds": "dusty sampled drum breaks, a chopped soul loop...", "groove": "swung hi-hats with a hard cracking snare on 2 and 4",
      "vocals": "confident rap verses with a chanted hook", "mix": "punchy, mono-leaning mix with vinyl crackle",
      "flip": { "to": "jazz-rap", "how": "swap the soul loop for upright bass, brushed drums and a muted trumpet line" }, "pad": "g-boom-bap (optional)" }] }],
  "moves": [{ "id": "genre-flip", "label": "Genre flip", "what": "one line", "needs": ["target"], "template": "Turn the whole song into {target}: ... {sound}, {bpm} BPM.", "tip": "one line" }]
}
```

The prompt for a subgenre is built, never stored: `<label (+ genre when the label isn't a genre name)>, <feel>. <Sounds>.
<Groove>, <middle of the bpm range> BPM. <Vocals>. <Mix>, a full song of about 3 minutes.` (Google's order; one tempo,
clamped to Lyria 4's 50-200 BPM). So the text fields are fragments: no BPM numbers in them (the validator checks), no
negative words, no artist names; `vocals` starts with "instrumental" for instrumental styles. `flip.to` is another
subgenre; `pad` is a genre pad in the chip files, and no pad is linked twice. The nine `moves` are fixed (`genre-flip,
cover, stem-swap, reorchestrate, section, lyrics, translate, build, extract`); a template's `{placeholders}` are its
`needs` plus `sound` and `bpm` (filled from the target subgenre). `remixText` flags a section window under 10 seconds or
past 5:00, a language Google doesn't list, and negative words. Every subgenre prompt passes the critic (the a cappella
barbershop prompt has no instruments on purpose): `tests/atlas.test.mjs`.

## sparks.json (⚡ Sparks: three short ideas a day)

Read by `assets/js/sparks.js` (`sparksForDay`) in the app (the ⚡ button) and by `npm run sparks` for the daily report.

```json
{
  "version": 1, "updated": "2026-12-18",
  "lanes": [{ "id": "add", "label": "Add this", "about": "one line" }, { "id": "remix", "label": "Remix it" }, { "id": "lyria4", "label": "Lyria 4 move" }],
  "sparks": [{ "id": "r-lofi", "lane": "remix", "title": "The 2 a.m. version (8 words max)", "text": "why it's good, 6-30 words",
    "prompt": "the paste-ready line, 4-60 words", "tags": ["flip"], "move": "genre-flip (optional)", "to": "lofi-hiphop (optional subgenre id)" }]
}
```

Lanes are exactly `add, remix, lyria4`, each with 8+ sparks; every `remix` spark names a `move`; `to` is a subgenre in
genres.json. A genre-flip, cover or build spark with a `to` must paste exactly what the remix builder writes for it (the
test checks). The day's three come from one weighted chain anchored before 2026-12-01, so every device shows the same
three, none repeats within 7 days, and "Not for me" (stored per person in the `sparks` doc) hides one and makes its tags
rarer.

## christmas-albums.json (the five Christmas albums, made one song at a time, in order)

```json
{ "version": 1,
  "project": { "id": "christmas-2026", "title": "Five Christmas albums", "root": "Flow Music Albums",
    "desktop": "Desktop/Flow Music Albums", "order": "Album 1 first ... one track at a time.", "loop": ["..."], "direction": ["Ed's words"] },
  "seedMotif": "three rising notes: root, fifth, octave",
  "albums": [{ "no": 1, "lane": "folk", "title": "Seed of Potentiality: A Christmas Eve Journey", "genre": "folk",
    "tracks": 15, "lyrical": true, "pack": "original", "packNote": "...",
    "known": [{ "no": 2, "title": "Lanterns on the Treeline", "status": "kept", "review": "kept",
      "decided": { "by": "Ed", "on": "2026-12-19", "how": "in chat", "keep": [1, 2], "dispose": [] },
      "doNotRegenerate": true, "takes": [{ "k": 1, "duration": "4:02", "review": "keep" }], "note": "..." }] },
    { "no": 5, "lane": "pristine", "pack": "here", "design": ["..."],
      "songs": [{ "no": 1, "title": "Springtails on the Snow", "creature": "...", "size": "...", "being": "...",
        "instrument": "kalimba", "bpm": 138, "key": "E major", "seedId": "(optional) prompter-seeds id",
        "story": "...", "prompt": "the full Flow prompt with its [mm:ss] timeline" }] }],
  "reconcile": [{ "id": "nature-album", "topic": "...", "decision": "...", "conflict": "...", "askEd": "..." }],
  "gates": [{ "id": "login", "who": "Ed", "what": "..." }] }
```

- Albums are numbered 1..N in run order; each uses a different Prompter lane (`prompter.json` album id). A title may
  hold a colon (the folder name is made safe by `safeSegment`), never a slash.
- `pack: "original"` means Ed's pack lives in the original thread: paste it in the Prompter (Christmas → Paste Album N's
  pack). `pack: "here"` means the prompts are in this file (`songs`).
- `known` lists songs already made in Flow Music. `doNotRegenerate` keeps them out of every job until Ed says dispose.
  `decided` records a keep/dispose Ed gave outside the Review tab (in chat): `by` "Ed", the date, and the take numbers.
  `status: "kept"` needs `decided.keep`; each take's `review` must match it. `applyChristmas` puts the decision on the
  track (`t.decided`, `keptAt`); Review & file carries it onto the takes when Ed opens the song's files
  (`carryDecisions`), and anything he decides in the app (a keep, or a dispose that day or later) wins over the data.
- Album 5 songs: numbered in order, titles unique and folder-safe, tempo never rises as the creatures grow, each
  prompt 60-210 words with the sound-first sentence, an "It continues “<previous title>”" / "It begins" sentence,
  "instrumental", a `[mm:ss]` timeline, no lyrics, no negative wording, no artist names.
- `gates` are Ed's alone (`who: "Ed"`): nothing in FLOWSMITH or the Conductor passes them for him.

## release-plan.json (release production: platforms, distributors and the itinerary)

```json
{ "version": 1, "checkedOn": "2026-12-19", "summary": "... what FLOWSMITH never does ...", "honesty": ["..."],
  "timing": { "today": "2026-12-19", "note": "...", "plan": "..." },
  "platforms": [{ "id": "spotify", "name": "Spotify", "how": "direct | distributor | closed", "listeners": "...",
    "ai": "the platform's AI rule in plain words", "cost": "(optional)", "artists": { "label": "...", "url": "https://..." },
    "links": [{ "label": "...", "url": "https://..." }] }],
  "distributors": [{ "id": "routenote-free", "name": "...", "fit": "yes | no | ...", "cost": "...", "ai": "...", "url": "https://...", "links": [] }],
  "phases": [{ "id": "once", "title": "...", "when": "once | album" }],
  "steps": [{ "id": "flow-rights", "phase": "once", "who": "ed | agent | both", "gate": true, "route": ["B", "C"],
    "lyrical": true, "offset": -21, "title": "...", "simple": "8-90 words, plain", "how": ["short steps"], "links": [] }] }
```

- `checkedOn` is the day the rules were researched; AI rules change often, so every platform and step links the page to
  re-check. `summary` says what FLOWSMITH and Claude never do (sign up, log in, upload, publish, pay).
- `gate: true` means Ed's permission: only `who: "ed"` steps can be gates. `route` hides a step unless Ed's route (A free
  channels, B RouteNote Free, C DistroKid) is listed; no route chosen shows everything. `lyrical` steps are skipped for the
  instrumental album. `offset` is whole days from the store release date (the itinerary shows "by <date>").
- The platforms must include Spotify, Apple, Amazon, YouTube, YouTube Music, SoundCloud, Deezer, TIDAL and Bandcamp; every
  link is https. Checked by `node tests/validate-data.mjs` and `tests/release.test.mjs`.
