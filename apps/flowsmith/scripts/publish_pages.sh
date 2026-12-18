#!/usr/bin/env bash
# Publishes FLOWSMITH to GitHub Pages: https://namastegeitz.github.io/Eddie-G/flowsmith/
#
# GitHub Pages serves the gh-pages branch. Its root is the Off-Grid Survival Kit; other apps live in
# their own folders there. This script replaces only flowsmith/, commits on top of the current
# gh-pages and pushes (never forced). Commit your FLOWSMITH changes first.
#   bash apps/flowsmith/scripts/publish_pages.sh
set -euo pipefail
here="$(cd "$(dirname "$0")/.." && pwd)"
cd "$(git -C "$here" rev-parse --show-toplevel)"
if ! git diff --quiet HEAD -- apps/flowsmith || [ -n "$(git ls-files --others --exclude-standard apps/flowsmith)" ]; then
  echo "apps/flowsmith has uncommitted changes: commit them first so the live site matches a commit." >&2
  exit 1
fi
rev="$(git rev-parse --short HEAD)"

git fetch -q origin gh-pages
tmp="$(mktemp -d)"
trap 'git worktree remove --force "$tmp" >/dev/null 2>&1 || rm -rf "$tmp"' EXIT
git worktree add -q --detach "$tmp" origin/gh-pages
dest="$tmp/flowsmith"
rm -rf "$dest"; mkdir -p "$dest/data"
# Runtime files only (no tests, node_modules, scripts or build notes).
cp "$here/index.html" "$here/manifest.webmanifest" "$here/sw.js" "$dest/"
cp -R "$here/assets" "$here/vendor" "$dest/"
cp "$here"/data/*.json "$dest/data/"
# The Resonara Conductor browser extension, as a zip people download from Setup.
node "$here/scripts/make-conductor-zip.mjs" "$dest/conductor.zip"
git -C "$tmp" add -A flowsmith
if git -C "$tmp" diff --cached --quiet; then
  echo "The live site already matches this commit: nothing to publish."
  exit 0
fi
# PUBLISH_TRAILER (optional): lines added at the end of the publish commit's message, e.g. attribution.
msg=(-m "FLOWSMITH: publish $rev")
if [ -n "${PUBLISH_TRAILER:-}" ]; then msg+=(-m "$PUBLISH_TRAILER"); fi
git -C "$tmp" commit -q "${msg[@]}"
for i in 1 2 3 4; do
  git -C "$tmp" push -q origin HEAD:gh-pages && break
  [ "$i" = 4 ] && { echo "Push failed. If gh-pages moved on, run this script again." >&2; exit 1; }
  sleep $((2 ** i))
done
echo "Published $rev. GitHub Pages updates in about a minute:"
echo "  https://namastegeitz.github.io/Eddie-G/flowsmith/"
