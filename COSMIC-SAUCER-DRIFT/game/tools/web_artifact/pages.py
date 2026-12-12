#!/usr/bin/env python3
"""Turns the packaged web game (package.py's output) into the public copy on
GitHub Pages, which anyone can play without signing in to anything:

    python3 tools/web_artifact/package.py ../builds/web <pkg>
    python3 tools/web_artifact/pages.py <pkg> <gh-pages checkout>/cosmic-saucer-drift

Played at https://namastegeitz.github.io/Eddie-G/cosmic-saucer-drift/

The page is the same phone page as the claude.ai one, made a full document
(doctype, charset, share-preview tags). The site's root has another app's
offline service worker (the Off-Grid Survival Kit) that serves cached copies
first for every folder under it; this folder gets its own pass-through worker,
whose narrower scope wins, so players always get the current game.
"""
import os, shutil, sys

URL = "https://namastegeitz.github.io/Eddie-G/cosmic-saucer-drift/"
DESC = ("Arcade UFO kart racing. Hold drift to charge Plasma Boost, grab Energy Pods "
        "to keep your core alive, and fire power-ups at your rivals.")

src, dst = sys.argv[1], sys.argv[2]
here = os.path.dirname(os.path.abspath(__file__))
game = os.path.dirname(os.path.dirname(here))
os.makedirs(dst, exist_ok=True)

for f in sorted(os.listdir(src)):
    if f != "cosmic-saucer-drift.html":
        shutil.copy(os.path.join(src, f), dst)

page = open(os.path.join(src, "cosmic-saucer-drift.html")).read()
page = page.replace('<meta name="claude:viewport-fit-sides" content="cover">\n', "")
head = """<!DOCTYPE html>
<html lang="en">
<meta charset="utf-8">
<meta name="description" content="%(d)s">
<meta property="og:type" content="website">
<meta property="og:title" content="Cosmic Saucer Drift">
<meta property="og:description" content="%(d)s">
<meta property="og:url" content="%(u)s">
<meta property="og:image" content="%(u)sindex.png">
<meta name="twitter:card" content="summary">
<link rel="icon" href="index.png">
<link rel="apple-touch-icon" href="index.png">
<meta name="theme-color" content="#07041a">
""" % {"d": DESC, "u": URL}
tail = """
<script>
// A pass-through worker of our own: keeps the site's other offline cache from
// serving an old copy of the game after an update.
if ("serviceWorker" in navigator) {
  navigator.serviceWorker.register("sw.js", { scope: "./" }).catch(function () {});
}
</script>
"""
open(os.path.join(dst, "index.html"), "w").write(head + page.rstrip() + "\n" + tail)

open(os.path.join(dst, "sw.js"), "w").write(
    "// Pass-through service worker for the game folder. It has no fetch handler,\n"
    "// so every request goes to the network as usual; it exists so the broader\n"
    "// offline worker at the site root doesn't serve stale copies of the game.\n"
    'self.addEventListener("install", () => self.skipWaiting());\n'
    'self.addEventListener("activate", (e) => e.waitUntil(self.clients.claim()));\n')

shutil.copy(os.path.join(game, "docs", "privacy-policy.html"), os.path.join(dst, "privacy.html"))
print("public copy written to", dst)
