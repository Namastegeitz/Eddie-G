# Windows: ✅ Built (unsigned)

## What's here
- `files/AlienSudoku-1.5.0-win-portable.exe`: runs without installing (built Dec 8, 2026, 105 MB).
- `files/AlienSudoku-1.5.0-win-x64.zip`: the same app as a folder; unzip and run `Alien Sudoku.exe` (144 MB).
- **No 1.5.0 installer:** the NSIS installer step runs Wine, and Wine crashes in this cloud machine
  (`wine process failed`), as it did for 1.3.0. The portable exe and the zip don't need it. To make the
  installer, run `npm run dist:win` on a Windows PC. The 1.2.0 installer is still in `files/`.
- `files/` is not in git (about 100 MB each). It exists on the machine that built it; ask Claude to send the files.

## How to build it
```bash
cd ALIEN-SUDOKU/game && npm run build
cd desktop && npm install && npm run dist:win          # installer + portable (needs Windows or a working Wine)
npx electron-builder --win portable zip --x64          # what this cloud machine can build
```

## What the store needs
- Unsigned builds show a SmartScreen warning. Steam, GOG and Epic don't need your own signature; for direct downloads see the code-signing task. Microsoft Store wants an MSIX package, which must be built on a Windows PC.

Live status: the **Launch checklist** in [`../../README.md`](../../README.md) and the Launch Control page.
