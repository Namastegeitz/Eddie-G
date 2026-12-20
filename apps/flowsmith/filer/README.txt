FLOWSMITH Filer 0.2
===================

Every Flow Music song you download is filed into:
  Desktop > Flow Music Albums > <Album> > <NN - Song> > Review > take 1 - <Flow title>.mp3
You keep or dispose each take on the FLOWSMITH Dashboard. A kept take moves into the song folder as
"<NN - Song> (take 1).mp3"; a disposed one moves out of sight (kept, never deleted). Nothing is overwritten.

YOUR DESKTOP STAYS CLEAN
Desktop > Flow Music Albums holds album folders, song folders and songs. Nothing else: no notes, manifests,
logs, installers or shortcuts. Everything the filer keeps (song list, manifests, album packs, Unsorted songs,
disposed takes, prompts, its logs and settings) lives in %LOCALAPPDATA%\FLOWSMITH Filer\data (Mac:
~/Library/Application Support/FLOWSMITH Filer/data), and a copy of the song list, manifests and packs goes to
FLOWSMITH's backend database when the computer is paired. Updating from 0.1 moves 0.1's notes off the Desktop.

INSTALL OR UPDATE ON WINDOWS (about 2 minutes)
1. Right-click the zip > Extract All > Extract.
2. In the extracted folder, double-click "Install FLOWSMITH Filer".
   Windows may say "Windows protected your PC" or "Do you want to run this file?": click More info > Run anyway
   (or Run). That is the one click Windows needs, because the file came from the internet.
3. If Node.js isn't installed, the installer asks first. Type Y, and click Yes when Windows asks
   "Do you want to allow this app to make changes?" (the Node.js installer). Type N to stop instead.
4. The FLOWSMITH Dashboard opens. It lives in the Start menu (FLOWSMITH Dashboard), not on the Desktop.
5. Already paired? It is kept. Not yet: type Y to pair, so Claude sessions can send songs and instructions to
   this computer from anywhere. You'll see a code like ABC-DEF: tell Claude "approve FLOWSMITH pairing code
   ABC-DEF" within 10 minutes.
6. Last question: type Y to remove the installer folder and its zip (they aren't needed any more).

INSTALL ON A MAC
Right-click "Install FLOWSMITH Filer (Mac)" > Open > Open. Needs Node.js 18+ (nodejs.org). When macOS asks
whether node may use your Downloads and Desktop folders, click Allow.

ALBUM ZIPS AND ALBUM PACKS
- Put an album zip in Downloads ("Album 1 - Seed of Potentiality.zip", "Album 2 - Velvet Snowfall.zip", or a
  zip of a whole "Flow Music Albums" folder). The filer reads it in place and files every song in it into its
  album and song folders, keeping the takes. The zip stays where it is; nothing else is unpacked anywhere.
- Put an album pack in Downloads (a .md file with "album" in its name, like christmas-album1-complete-15-v2.md).
  Its "Track N - Title" headings become the song names; songs waiting in Unsorted with those titles are filed,
  and "NN - Track N" folders take their real names.
- The same song twice is filed once (each file's SHA-256 fingerprint is checked).

WHAT IT DOES AND DOESN'T DO
- It watches your Downloads folder (and Downloads > Flow Music Albums, where the Resonara Conductor saves).
- It waits until a download is finished (no .crdownload, the size has stopped changing) before touching it.
- It COPIES: your download stays in Downloads. It reads every copy back to check it, byte for byte.
- It knows a song by evidence only: the Conductor's folders, an album zip's song folders, an exact song title, a
  title you assigned before, or the song you said you're making now. A Flow song it can't name waits in
  Unsorted (behind the scenes) and the Dashboard asks you which song it is. A song file with no record of where
  it came from: it asks you. Files from other sites are left alone.
- It writes songs only inside Desktop > Flow Music Albums. ledger.jsonl (in its data folder) lists every file it
  wrote or moved, hash-chained; events.jsonl feeds the Dashboard.
- The Dashboard is served only to this computer (127.0.0.1). No port is opened to the network.
- Paired: it checks the relay every 30 seconds for songs and instructions from Claude sessions (songs are sealed
  so only this computer can open them; instructions are only: the song list, the song being made now, keep or
  dispose a take, which song an Unsorted file is). Switch it off any time: tell Claude "revoke my FLOWSMITH
  computer".

STOP OR REMOVE IT
- Stop:   powershell -File "%LOCALAPPDATA%\FLOWSMITH Filer\app\filer\windows\stop.ps1"
- Remove: stop it, then delete "%LOCALAPPDATA%\FLOWSMITH Filer", the "FLOWSMITH Filer" shortcut in
          shell:startup and "FLOWSMITH Dashboard" in the Start menu. Your songs stay in Flow Music Albums.
