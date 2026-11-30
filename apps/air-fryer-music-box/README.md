# Air Fryer Music Box

An opened air-fryer control board, turned into a music box you can play. Its 8
spring touch keys each play a note, the blue 3-digit LED display shows what's
playing, and the keys glow and squash down when pressed. It works on phones,
tablets and computers, installs to the home screen and works with no connection.

It started from a 10-second clip of the real board: 10 taps, and every one was
the same beep, about **4,031 Hz for 0.15 s** (measured from the clip's audio).
The board's chip only knows that one tone. This app gives each key its own note.

![Songs, Learn and My tunes on a phone](docs/screenshots/strip.png)

## Play

- **Keys.** Tap a key, or slide a finger across several. Several fingers at
  once play a chord. On a keyboard: `1`–`8` or `A S D F G H J K`.
- **Octave.** The `−` and `+` buttons beside the display (or `Z` / `X`) move
  the keys between octaves 4, 5 and 6. The display shows `o 4`, `o 5`, `o 6`.
- **Sound.** Five sounds, all made live (no sound files):
  - *Music box*: a comb tine with the metallic overtone real tines have
  - *Buzzer notes*: the board's piezo buzzer playing real notes
  - *Board beep*: exactly what the real board does, 4,031 Hz for 0.15 s on every key
  - *Kitchen bell*: a timer bell
  - *8-bit*: an old game-console pulse wave
- **Scale.** Major, Minor, Pentatonic, Blues or Japanese. Songs follow the
  scale too, so Twinkle in Minor works.

## Songs

Ten public-domain tunes that fit the 8 keys: Twinkle, Twinkle, Little Star;
Mary Had a Little Lamb; Hot Cross Buns; Ode to Joy (Beethoven); London Bridge;
Au Clair de la Lune; Jingle Bells (Pierpont, 1857); Row, Row, Row Your Boat;
When the Saints Go Marching In; and Brahms' Lullaby. Tap a song to play it,
tap again to stop. **Speed** runs from 50% to 150%; **repeat** loops songs and
your own tunes. The display shows each note as it plays.

## Learn

Pick a song and tap **Start lesson**. The key to press next glows blue and the
display shows its note. Press it and the song moves on. A wrong key gets the
board's own error beep (two short beeps), `Err` on the display and a red ring,
and counts as a miss; the song never ends early. At the end you get stars:
3 for no misses (or one slip per 20 notes), 2 for up to one miss in 6, 1
otherwise. **Hear it first** plays the song for you. Best stars are kept per
song and shown on the song list.

## My tunes

Tap **Rec** (the red LED on the board blinks), play, and tap **Stop**. The tune
is saved on the device with the exact notes and timing you played. Each tune
can be played, renamed, deleted (with Undo) or shared as a **code**: **Copy code**
puts a code starting with `AFMB1-` on the clipboard. Paste it into a message;
on the other phone, open **Add a tune from a code** and paste it there. Up to
50 tunes of up to 2,000 notes (10 minutes) each.

## Settings

Volume; key labels (fryer button names, note names or keyboard keys); vibrate
on each tap (Android, and the phone apps); the `8.8.8.` segment test at start,
like the real board; erase tunes and stars (asks twice; settings are kept);
where your tunes are saved; and **Open on another phone**, a QR code any
phone's camera can scan to open the music box.

## On any phone

The quickest way onto any phone is the Claude artifact:
**https://claude.ai/artifact/HKQxGiwMgUp1drt5NEF6ht**. It plays in the phone's
own browser (iPhone, Android, tablets), with nothing to install.

- **Your tunes follow you.** Opened there while signed in to Claude, your
  tunes, stars and settings are saved to your Claude account (a private
  folder nobody else can read, the artifact's owner included), so they're on
  every phone and computer you open it on. A tune deleted on one phone stays
  deleted on the others. People who can only view the page, or who aren't
  signed in, still play; their tunes stay on their own phone.
- **Letting other people open it.** The artifact starts private. Its owner
  shares it from the artifact page's **Share** menu (people, your
  organization, or anyone with the link). Give someone Contributor access if
  their tunes should save to their own account too.
- **Offline and home-screen icon:** use the hosted web app or the phone apps
  below; a Claude artifact needs a connection.

## Run it

| Way | How |
|---|---|
| Claude artifact | The link above, on any phone or computer. Built from `dist/artifact/index.html`. |
| Single file | Open `dist/air-fryer-music-box.html` in any browser. Everything is inside it. |
| From this folder | `node tests/serve.mjs . 8080`, then open http://127.0.0.1:8080/ |
| Host it | Upload `dist/www` to any HTTPS static host. On a phone, open it once, then **Add to Home Screen** (iPhone) or **Install app** (Android). |
| Phone apps | iOS and Android shells in `mobile/` ([phones guide](mobile/README.md)); built on GitHub by `.github/workflows/air-fryer-music-box.yml`. |

## Build and test

Needs Node 22+. Playwright with Chromium is needed for the browser tests,
icons and screenshots.

```
node tests/unit.mjs                 # 211 logic checks (no browser), account sync included
node scripts/build_web.mjs          # dist/www (bundled with esbuild, offline list updated)
node scripts/build_single.mjs       # dist/air-fryer-music-box.html + dist/artifact/index.html
node tests/acceptance.mjs           # 76 checks in Chromium: every feature, saving, offline, 6 screen sizes, single file
node tests/acceptance.mjs dist/www  # the same play-through on the built app
node tests/devices.mjs              # 119 phone checks: 10 emulated iPhones/Androids/tablets by touch,
                                    #   the artifact in a locked-down frame, two phones sharing one account
node scripts/build_sw.mjs           # after adding or changing app files: refresh sw.js's offline list
python3 scripts/make_qr.py          # the "Open on another phone" QR code (pip install qrcode)
node scripts/make_icons.mjs         # app icons, Android/iOS icons and splash screens
node scripts/make_screenshots.mjs   # docs/screenshots
```

On GitHub, every push that touches this folder runs the logic checks, both
builds, the browser play-through and the phone checks. Phone builds run when
started by hand or on a `music-box-v*` tag.

The phone checks use Chromium's phone emulation (screen sizes, touch, phone
browsers' user agents). They don't run Safari's engine, so a real iPhone is
still the final word on sound.

## How it's made

Plain JavaScript modules, no framework, no libraries in the app. Sound is Web
Audio, scheduled on the audio clock so songs stay in time. The board and icon
are drawn in SVG and CSS.

| File | What it does |
|---|---|
| `js/music.js` | scales, octaves, note names, key labels, the board's beep |
| `js/songs.js` | the songbook and its note format |
| `js/segments.js` | the 7-segment display font and drawing |
| `js/tunes.js` | recorded tunes: cleaning, share codes |
| `js/lesson.js` | Learn mode rules and stars |
| `js/save.js` | settings, tunes and stars on the device |
| `js/audio.js` | the five sounds |
| `js/player.js` | plays songs and tunes on time |
| `js/native.js` | vibration, install button, offline worker, phone app extras |
| `js/cloud.js` | saving to your Claude account when opened as a Claude artifact |
| `js/main.js` | the screen: board, tabs, recording, Learn |

Fonts: Barlow and Barlow Semi Condensed (SIL Open Font License, `assets/fonts/OFL.txt`).

## Privacy

No ads, no tracking. The web app and phone apps use no network and keep
settings, tunes and stars on the device. The Claude artifact also saves them to
the viewer's own Claude account folder. See [PRIVACY.md](PRIVACY.md).

## The real board

The clip shows a finger on the touch springs while the board is plugged in.
Boards like this usually have no transformer, so their low-voltage side (springs
included) can sit at mains voltage. Unplug it before touching it, and never
connect a USB device or a microcontroller to it while it's on wall power.
