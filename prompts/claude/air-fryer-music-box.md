# Air Fryer Music Box: build brief (Claude Code)

The request the app in `apps/air-fryer-music-box/` was built from, and what
was decided along the way, so a rebuild matches.

---

## The request

1. A photo of an opened air-fryer control board (copper PCB strip, blue 3-digit
   7-segment LED display showing "8.8.8.", spring touch keys over copper pads,
   relay, green electrolytic capacitor, silkscreen "ACL", "AC N", "TA"), plus a
   10-second clip of the board being tapped, and the words: "Music box".
2. A quick browser prototype was made (8 keys playing a C major scale, three
   sounds, six songs, record and play back), then: "make it a full app in the repo".

## Measured from the clip

- 10 taps, 10 beeps, all the same pitch: about 4,031 Hz, about 0.15 s each.
  The board's chip has one tone; the app gives each key its own note and keeps
  the real beep as the "Board beep" sound and the Learn-mode error sound.

## What was filled in

- **Platform:** web app (vanilla JS modules, no framework or libraries),
  installable and offline (manifest + service worker), plus Capacitor 8.5.3
  iOS/Android shells and a GitHub workflow, like Monkey See, Monkey Do.
- **Board:** 8 keys in two rows of 4, labelled with fryer functions (Power,
  Menu, Temp −/+, Time −/+, Shake, Start) and their notes; octave −/+ buttons
  either side of the display (octaves 4-6); red LED blinks while recording;
  "8.8.8." segment test at start (can be turned off). Multi-touch chords and
  finger slides across keys.
- **Display words:** notes ("C5", "Eb5", "b4"), speed, "rEC", "Err", "End",
  "Lrn", "LP.", "o 4/5/6", "CLr", "---" when idle.
- **Sounds:** Music box, Buzzer notes, Board beep (4,031 Hz), Kitchen bell, 8-bit.
- **Scales:** Major, Minor, Pentatonic, Blues, Japanese. Songs are written as
  keys, so they follow the scale.
- **Songs (public domain only):** Twinkle Twinkle, Mary Had a Little Lamb, Hot
  Cross Buns, Ode to Joy, London Bridge, Au Clair de la Lune (first half),
  Jingle Bells (chorus), Row Row Row Your Boat, When the Saints Go Marching In,
  Brahms' Lullaby. Speed 50-150%, repeat.
- **Learn:** next key glows, wrong key = board error beep + "Err" + miss, stars
  (3: ≤1 miss per 20 notes; 2: ≤1 per 6; else 1), best stars kept, "Hear it first".
- **My tunes:** record (exact notes and timing), play, rename, delete with
  Undo, share codes (`AFMB1-` + base64url JSON), import from a code (works
  when pasted inside a message). Limits: 50 tunes, 2,000 notes, 10 minutes.
- **Settings:** volume, key labels, vibrate, start-up test, erase tunes and stars (two taps).
- **Look:** the board drawn in SVG/CSS from the photo; charcoal plastic,
  copper PCB, LED blue accent; Barlow / Barlow Semi Condensed bundled.
- **Privacy:** no network, no accounts, everything on the device.
- **Safety note** in the README: the board is probably non-isolated; don't
  touch the springs or connect anything to it while it's plugged in.

## Version 1.1: on any phone

"make this available with any phone as well. turn it into an artifact": the
artifact saves tunes, stars and settings to the viewer's Claude account (db +
user capabilities, private per-person folder), older-iPhone fixes, an "Open on
another phone" QR code, and emulated-phone tests.

## Version 1.2: recorder and downloadable files

"Add a recorder inside the app and artifact itself. Allow for downloading these
files once recorded and create a saved list of them all in saved files. Save
them and download them as mp4, mp3 etc"

- Rec records everything heard (taps + songs/recordings playing), each note
  with its sound and length; "My tunes" became "Saved files".
- Formats: MP4 video of the board playing (720x720, H.264 + AAC/Opus), MP4
  sound only (.m4a), MP3 (160 kbps), WAV (16-bit 48 kHz); Download all = ZIP of MP3s.
- Files are rendered from the notes (OfflineAudioContext), not recorded from a
  microphone, so they're clean and quick to make.
- In the Claude artifact, Claude's download prompt only allows some file types
  (mp4, webm, zip, ...), so it offers MP4 video/sound one at a time and the MP3s
  inside the ZIP.

## Version 1.3: more buttons

"Add more buttons to press on the main page, give a slide bar to choose how many
buttons available to press and use."

- Buttons slider under the keys: 4 to 24 buttons, 8 to start.
- Extra buttons continue up the scale (scales stored as one octave of degrees),
  named after air-fryer presets; the grid adapts to the screen, keys >= 44 px.
- Octaves 2-6, limited so every note stays between C2 and C8; keyboard number
  row + Q row cover all 24; Learn raises the count when a song needs it.

## Possible next builds

- Real-board mode: an Arduino/ESP32 sketch that plays the app's songs and
  share codes through the board's own buzzer (board unplugged from the wall).
- More songs with sharps/flats (a 13-key chromatic layout).
- A metronome and a record-over-a-song (duet) mode.
- Share a recording as a link (needs hosting).
- Two-player "copy my tune" game using Learn mode with recorded tunes.
