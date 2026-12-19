// Writes CHRISTMAS.md (the handoff for the five Christmas albums: reachability, run order, folders, manifest, gates,
// Ed's questions and every prompt in order) from data/christmas-albums.json, so it matches the Prompter's Christmas lane.
//   node scripts/christmas-md.mjs           write CHRISTMAS.md
//   node scripts/christmas-md.mjs --check   exit 1 if CHRISTMAS.md is out of date (checked by tests/christmas.test.mjs)
import { readFileSync, writeFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { dirname, join } from "node:path";
import * as Pm from "../assets/js/prompter.js";
import * as X_ from "../assets/js/christmas.js";
import { songFolder } from "../assets/js/conductor.js";

const ROOT = join(dirname(fileURLToPath(import.meta.url)), "..");
const read = (p) => JSON.parse(readFileSync(join(ROOT, p), "utf8"));
const cell = (s) => String(s || "").replace(/\|/g, "\\|").replace(/\n/g, " ");

export async function christmasMarkdown(xJson, pJson, seedsJson) {
  const X = X_.loadChristmas(xJson), P = Pm.loadPrompter(pJson);
  const tr = await Pm.seedTracker(P, seedsJson);
  await X_.applyChristmas(tr, X, P);
  const out = [];
  const p = (...l) => out.push(...l);
  const pr = X.project;

  p(`# ${pr.title}: handoff`, "");
  p("> Generated from `data/christmas-albums.json` by `node scripts/christmas-md.mjs`; `npm test` fails if it is out of date.", "");
  p("> **UNVERIFIED.** This file is the plan and the prompts. It makes, saves and publishes nothing. Ed's real progress (made, kept, disposed, filed) lives in his FLOWSMITH: Prompter → Christmas and Review & file. A song counts as saved only when FLOWSMITH's Review & file has read it back from the Desktop and played it.", "");
  p(`**Promise:** ${pr.promise}`, "");
  p("## Ed's direction", "");
  for (const d of pr.direction) p(`- ${d.date}, ${d.from}: “${d.text}”`);
  p("");

  p("## What a cloud session can and cannot reach", "");
  p("| Thing | From a cloud Claude session | Who does it |", "|---|---|---|");
  p("| Flow Music (flowmusic.app) | No: it needs Ed's Google login, which Claude never handles | Ed, in his own browser (the Resonara Conductor helps) |");
  p("| Ed's Desktop folder | No (unless Ed shares a folder through Remote Control) | FLOWSMITH in Ed's browser, after he picks the folder |");
  p("| Ed's original thread with the album packs | No: not in this repo or this session | Ed pastes each pack into FLOWSMITH |");
  p("| The prompts, the folder plan, the manifest plan, the tests | Yes | Claude |", "");

  p("## The five album lanes", "");
  p("| # | Album | Style | Songs | Words | Prompts |", "|---|---|---|---|---|---|");
  for (const A of X.albums) p(`| ${A.no} | ${cell(A.title)} | ${cell(A.genre)} | ${A.tracks} | ${A.lyrical ? "yes" : "instrumental"} | ${A.pack === "here" ? "in FLOWSMITH (draft v1)" : "in Ed's original thread: paste them"} |`);
  p("");
  p("Known songs:", "");
  for (const A of X.albums) for (const k of A.known || []) p(`- Album ${A.no}, track ${k.no}, “${k.title}”: ${k.note} Takes: ${k.takes.map((t) => `take ${t.k} ${t.duration}`).join(", ")}.`);
  p("");

  p("## Run order", "");
  p(pr.order, "", "For every song:", "");
  pr.loop.forEach((s, i) => p(`${i + 1}. ${s[0].toUpperCase()}${s.slice(1)}.`));
  p("", "In FLOWSMITH: Prompter → Christmas → the album → **Make this song in Flow Music** (the Conductor shows the prompt and waits for **Generate this one**), or paste the prompt into Flow yourself and press **I made it in Flow myself**. Then Prompter → **Review & file**: pick the album folder in Downloads, listen, Keep or Dispose, and **File them on my Desktop**.", "");
  p("When the last song of an album is kept, FLOWSMITH asks: *Album N is complete. Start its release production now?* Release production is in [RELEASE.md](RELEASE.md).", "");

  p("## Folders", "");
  const A5 = X.byNo.get(5), s1 = A5.songs[0], s2 = A5.songs[1];
  p("```");
  p(`${pr.desktop}/`);
  for (const A of X.albums) p(`  ${A.folder}/`);
  p("", `${pr.desktop}/${A5.folder}/`, "  manifest.json        the album manifest (machine-readable)", "  manifest.txt         the same, readable");
  p(`  ${songFolder(s1.no, s1.title)}/`, "    take 1 - <Flow's title>.mp3   only the kept takes", "    prompt.txt", "    links.txt            the song's Flow Music link");
  p(`  ${songFolder(s2.no, s2.title)}/`, "    ...");
  p("```", "");
  p("The Conductor first saves both takes into `Downloads/Flow Music Albums/<Album>/<NN - Song>/` (with prompt.txt, brief.json, links.txt). Only kept takes are copied to the Desktop; disposed takes are never deleted, they just stay in Downloads.", "");

  p("## The manifest", "");
  p(`Format \`${X_.MANIFEST_FORMAT}\`. Per album: project, album (number, title, folder), where, filedAt, and \`verified\` (true only when every kept take was read back from the Desktop and played). Per song: number, title, folder, status (kept, disposed, deciding, pending). Per take: file, Flow title, review (keep, dispose, pending), bytes, duration, plays, saved, verified, note. Filing again adds to it; a kept song is never downgraded. Before review, Prompter → Christmas → **Copy planned manifest** gives the plan (stage \`planned\`, verified false).`, "");

  p("## Verified or unverified", "");
  p("- **Verified:** FLOWSMITH wrote the file to the Desktop folder Ed picked, read it back (same size) and decoded the audio from that copy (longer than 5 seconds, not silent).");
  p("- **Unverified:** everything else: this file, copied prompts, the planned manifest, a zip download (the Claude artifact can't write to a folder), anything a cloud session says about Ed's computer.", "");

  p("## Permission gates (only Ed passes these)", "");
  for (const g of X.gates) p(`- **${g.id}:** ${g.what}`);
  p("");

  p("## Questions only Ed can answer", "");
  for (const r of X.reconcile) { if (!r.askEd) continue; p(`- **${r.topic}.** ${r.askEd} (Now: ${r.decision}${r.conflict ? ` ${r.conflict}` : ""})`); }
  p("");

  p(`## Album 5, ${A5.title}: how it is built`, "");
  for (const d of A5.design || []) p(`- ${d}`);
  p("", "| # | Song | Creature | Size | Instrument | BPM | Key |", "|---|---|---|---|---|---|---|");
  for (const s of A5.songs) p(`| ${s.no} | ${cell(s.title)} | ${cell(s.creature)} | ${cell(s.size)} | ${cell(s.instrument)} | ${s.bpm} | ${cell(s.key)} |`);
  p("");

  p("## Every prompt, in order", "");
  p("Copy one at a time into Flow Music. Albums 1-4 show which tracks still need Ed's pack.", "");
  for (const A of X.albums) {
    p(`### Album ${A.no}: ${A.title}`, "");
    p("```text", X_.handoffText(tr, X, A.no), "```", "");
  }
  return out.join("\n");
}

const isMain = process.argv[1] && fileURLToPath(import.meta.url) === process.argv[1];
if (isMain) {
  const md = await christmasMarkdown(read("data/christmas-albums.json"), read("data/prompter.json"), read("data/prompter-seeds.json"));
  const file = join(ROOT, "CHRISTMAS.md");
  if (process.argv.includes("--check")) {
    let old = ""; try { old = readFileSync(file, "utf8"); } catch {}
    if (old !== md) { console.error("CHRISTMAS.md is out of date: run node scripts/christmas-md.mjs"); process.exit(1); }
    console.log("CHRISTMAS.md is up to date");
  } else {
    writeFileSync(file, md);
    console.log(`CHRISTMAS.md written (${md.split("\n").length} lines)`);
  }
}
