FLOWSMITH Filer
===============

Every Flow Music song you download is filed into:
  Desktop > Flow Music Albums > <Album> > <NN - Song> > Review > take 1 - <Flow title>.mp3
You keep or dispose each take on the FLOWSMITH Dashboard. A kept take moves into the song folder as
"<NN - Song> (take 1).mp3"; a disposed one goes to Review > Disposed. Nothing is ever deleted or overwritten.

INSTALL ON WINDOWS (about 2 minutes)
1. Right-click the zip > Extract All > Extract.
2. In the extracted folder, double-click "Install FLOWSMITH Filer".
   Windows may say "Windows protected your PC" or "Do you want to run this file?": click More info > Run anyway
   (or Run). That is the one click Windows needs, because the file came from the internet.
3. If Node.js isn't installed, the installer asks first. Type Y, and click Yes when Windows asks
   "Do you want to allow this app to make changes?" (the Node.js installer). Type N to stop instead.
4. A "FLOWSMITH Dashboard" window opens, and a shortcut with that name appears on your Desktop.
5. Optional: type Y to pair, so Claude sessions can send songs to this computer from anywhere. You'll see a
   code like ABC-DEF: tell Claude "approve FLOWSMITH pairing code ABC-DEF" within 10 minutes.

INSTALL ON A MAC
Right-click "Install FLOWSMITH Filer (Mac)" > Open > Open. Needs Node.js 18+ (nodejs.org). When macOS asks
whether node may use your Downloads and Desktop folders, click Allow.

WHAT IT DOES AND DOESN'T DO
- It watches your Downloads folder (and Downloads > Flow Music Albums, where the Resonara Conductor saves).
- It waits until a download is finished (no .crdownload, the size has stopped changing) before touching it.
- It COPIES: your download stays in Downloads. It reads every copy back to check it, byte for byte.
- It knows a song by evidence only: the Conductor's folders, an exact song title, a title you assigned before,
  or the song you said you're making now. A Flow song it can't name goes to Flow Music Albums > Unsorted, and
  the Dashboard asks you which song it is. A song file with no record of where it came from: it asks you.
  Files from other sites are left alone.
- It writes only inside Desktop > Flow Music Albums. Its notes live in Flow Music Albums > _filer
  (ledger.jsonl lists every file it wrote or moved, hash-chained; events.jsonl feeds the Dashboard).
- The Dashboard is served only to this computer (127.0.0.1). No port is opened to the network.
- Paired: it checks the relay every 30 seconds for songs sent from Claude sessions (sealed so only this
  computer can open them) and reports its status. Switch it off any time: "Pair FLOWSMITH Filer" again, or
  tell Claude "revoke my FLOWSMITH computer".

STOP OR REMOVE IT
- Stop:   powershell -File "%LOCALAPPDATA%\FLOWSMITH Filer\app\filer\windows\stop.ps1"
- Remove: stop it, then delete "%LOCALAPPDATA%\FLOWSMITH Filer", the "FLOWSMITH Filer" shortcut in
          shell:startup and "FLOWSMITH Dashboard" on the Desktop. Your songs stay in Flow Music Albums.
