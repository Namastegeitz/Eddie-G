RESONARA CONDUCTOR (for FLOWSMITH)
==================================

What it does
  FLOWSMITH's Agent orchestration tab plans an album (1-20 songs). The Conductor then makes it in
  Flow Music for you: for each song it pastes the prompt into Flow Music's "Let's create..." box,
  waits for both takes, picks Download > MP3 for each, and files everything here:

    Downloads\Flow Music Albums\<Album>\01 - <Song>\
        take 1 - <Flow's title>.mp3
        take 2 - <Flow's title>.mp3
        prompt.txt   brief.json   links.txt
    Downloads\Flow Music Albums\<Album>\album.txt, manifest.json and receipts.jsonl

Install (Microsoft Edge or Google Chrome on your computer)
  1. Right-click the zip > Extract All.
  2. Open edge://extensions (or chrome://extensions) and switch on Developer mode.
  3. Press "Load unpacked" and choose this resonara-conductor folder. Pin it from the puzzle menu.
  4. Edge Settings > Downloads: switch off "Ask me what to do with each download".
  5. Open https://namastegeitz.github.io/Eddie-G/flowsmith/#studio > Agent orchestration.
     The Conductor light turns green. When the Flow Music window opens, log in if it asks.

Ask before each song (version 0.2.0)
  Album jobs from FLOWSMITH's Christmas lane ask before every song: the bar at the top of the Flow
  Music window (and the Conductor icon) shows the song's prompt and waits for "Generate this one"
  (it uses your Flow credits) or "Skip". Nothing is sent to Flow until you press it. Running the same
  album again reuses its folder, and manifest.json lists every song and take made so far.

While it runs
  - A bar at the top of the Flow Music window shows what it's doing, with Pause and Stop.
  - If it can't find a button, the bar asks you to click it once; it remembers it.
  - It pauses if Flow Music mentions credits or limits, and waits for you if Flow asks you to
    prove you're a person. It never touches your sign-in.
  - Keep the Flow Music window visible (side by side with FLOWSMITH is fine).
  - From the Claude version of FLOWSMITH: press "Copy job", click the Conductor icon, paste, Start.

Settings (click the Conductor icon)
  Real clicks: turn on if Flow Music ignores the Conductor's clicks (Edge shows a notice while on).
  Pause between songs, how long to wait per song, and a daily limit (40 prompts).
  "Copy page notes for Claude": copies a list of the buttons on the Flow page (no passwords or text
  you typed) so Claude can fix the Conductor if Flow Music changes its design.

Fair use
  Automating clicks on Flow Music may go against its terms. The Conductor goes one song at a time at a
  human pace, only while you watch, and every song uses your own Flow Music credits.
