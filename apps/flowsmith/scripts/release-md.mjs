// Writes RELEASE.md (the release itinerary and checklist for Ed and the agents) from data/release-plan.json and
// data/christmas-albums.json, so the document, the Prompter's Release tab and the agents read the same plan.
//   node scripts/release-md.mjs           write RELEASE.md
//   node scripts/release-md.mjs --check   exit 1 if RELEASE.md is out of date (part of npm test via release.test.mjs)
import { readFileSync, writeFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { dirname, join } from "node:path";
import { ROUTES, RELEASE_PLAYBOOK, releaseDates } from "../assets/js/release.js";

const ROOT = join(dirname(fileURLToPath(import.meta.url)), "..");
const read = (p) => JSON.parse(readFileSync(join(ROOT, p), "utf8"));

const WHO = { ed: "You", agent: "The agents", both: "You and the agents" };
const HOW = { direct: "You upload it yourself", distributor: "Through the distributor", closed: "Closed to these albums" };
// A suggested calendar (Ed decides): one album a week on Fridays, Album 1 first, all on the stores by late November 2027.
const SUGGESTED = ["2027-10-22", "2027-10-29", "2027-11-05", "2027-11-12", "2027-11-19"];

const link = (l) => `[${l.label}](${l.url})`;
const longDate = (iso) => new Date(`${iso}T12:00:00Z`).toLocaleDateString("en-US", { weekday: "short", month: "short", day: "numeric", year: "numeric", timeZone: "UTC" });
const cell = (s) => String(s || "").replace(/\|/g, "\\|").replace(/\n/g, " ");

export function releaseMarkdown(R, X) {
  const out = [];
  const p = (...l) => out.push(...l);
  const phaseSteps = (id) => R.steps.filter((s) => s.phase === id);

  p("# Releasing the albums: itinerary and checklist", "");
  p(`> Written for Ed and for the agents. Researched and checked on ${R.checkedOn}. The rules for AI-made music change often, so every step links the page to re-check. Not legal advice.`, "");
  p("> This file is generated from `data/release-plan.json` by `node scripts/release-md.mjs`. Change the data, then run the script; `npm test` fails if this file is out of date.", "");
  p(R.summary, "");

  p("## In one minute", "");
  p("1. **Make the songs.** One song at a time, in order, album by album. You keep or dispose each take; kept songs are filed in `Desktop/Flow Music Albums/<Album>/<NN - Song>/`.");
  p("2. **The album is complete** when every song is kept and filed. FLOWSMITH asks you at that moment: *Album N is complete. Start its release production now?* You press **Start release production**, and song making carries on with the next album.");
  p("3. **Release production** is the checklist below, for that album: track order, WAV files, a listen-through, cover art, the release kit FLOWSMITH writes, and the release date.");
  p("4. **Free channels** (YouTube, SoundCloud, Internet Archive): you upload, the same week if you like.");
  p("5. **Stores** (Spotify, Apple Music and iTunes, Amazon Music, YouTube Music, Deezer, TikTok and Instagram sounds): one upload to a distributor (RouteNote Free or DistroKid), who delivers to all of them. Upload 3 weeks or more before the release date.");
  p("6. **Closed doors:** Bandcamp, TIDAL, CD Baby and TuneCore don't take fully AI-made music. Don't upload there.", "");

  p("## Timing", "");
  p(R.timing.note, "", `**Recommendation (you decide):** ${R.timing.plan.replace(/^Recommended \(Ed decides\):\s*/, "")}`, "");
  p("A suggested calendar for the stores (one album a week, on Fridays; you decide, and you can change any date in the Prompter):", "");
  p("| Album | Store release date | Upload to the distributor by | Apple pitch by | Spotify pitch by |", "|---|---|---|---|---|");
  X.albums.forEach((a, i) => {
    const d = releaseDates(SUGGESTED[i] || SUGGESTED[SUGGESTED.length - 1]);
    p(`| ${a.no}. ${cell(a.title)} | ${longDate(d.release)} | ${longDate(d.uploadBy)} | ${longDate(d.applePitchBy)} | ${longDate(d.spotifyPitchBy)} |`);
  });
  p("", "The free channels can go up as soon as an album is complete; nothing above stops that.", "");

  p("## Who does what", "");
  p("- **You (Ed):** every click that signs up, logs in, accepts terms, uploads, publishes, pays, or enters payout or tax details. Steps marked **your permission** are gates: nothing moves past them without you.");
  p("- **The agents (FLOWSMITH and Claude):** write the release kit, the descriptions, the cover brief and the lyrics sheet; work out the deadlines; check which songs are kept and filed; remind you of open steps in the daily report. They never sign up, log in, upload, publish or pay.");
  p("- **Both:** the agents propose (track order, cover idea), you confirm.", "");
  p("In the app: **Prompter → Release → the album**. Each step there has a tick box; your ticks are saved with the album.", "");

  p("## The three routes (you choose once)", "");
  p("| Route | What it means |", "|---|---|");
  for (const r of ROUTES) p(`| ${r.id} | ${cell(r.label.replace(/^[A-C]: /, ""))} |`);
  p("", "Routes B and C both need the first step (Flow Music's terms) ticked before any store upload.", "");

  p("## Where the music can go", "");
  p("| Platform | How it gets there | Who can listen | AI rule (checked " + R.checkedOn + ") | Your page there |", "|---|---|---|---|---|");
  for (const x of R.platforms) {
    p(`| **${cell(x.name)}** | ${HOW[x.how]} | ${cell(x.listeners) || "–"} | ${cell(x.ai)}${x.cost ? ` Cost: ${cell(x.cost)}` : ""} | ${x.artists ? link(x.artists) : "–"} |`);
  }
  p("", "Smaller stores appear in the distributor's store list too (the list varies by distributor). Leave them ticked unless one of them is a closed door above.", "");

  p("## Distributors (one upload reaches every store)", "");
  p("| Distributor | Fits these albums? | Cost | AI rule | Links |", "|---|---|---|---|---|");
  for (const d of R.distributors) {
    p(`| **${cell(d.name)}** | ${cell(d.fit)} | ${cell(d.cost) || "–"} | ${cell(d.ai)} | ${[{ label: "site", url: d.url }, ...d.links].map(link).join(" · ")} |`);
  }
  p("");

  p("## Be honest about AI (every form, every post)", "");
  for (const h of R.honesty) p(`- ${h}`);
  p("");

  p("## The checklist, step by step", "");
  p("Once-only steps happen before the first album. The rest repeat for every album. Store-only steps (routes B and C) are marked; lyrics steps apply to Albums 1-4 (Album 5 has no words).", "");
  for (const ph of R.phases) {
    p(`### ${ph.title}`, "");
    for (const s of phaseSteps(ph.id)) {
      const tags = [WHO[s.who]];
      if (s.gate) tags.push("**your permission**");
      if (s.route) tags.push(`routes ${s.route.join(" and ")} only`);
      if (s.lyrical) tags.push("albums with words only");
      if (Number.isInteger(s.offset)) tags.push(s.offset === 0 ? "on release day" : `by ${Math.abs(s.offset)} days before release`);
      p(`- [ ] **${s.title}** (${tags.join(" · ")})`, "");
      p(`  ${s.simple}`, "");
      s.how.forEach((h, i) => p(`  ${i + 1}. ${h}`));
      if (s.links.length) p("", `  Links: ${s.links.map(link).join(" · ")}`);
      p("");
    }
  }

  p("## Growing the audience after release", "");
  p("This checklist gets the albums onto the platforms. How to release each song so people find it (a teaser, the full song in a weekly slot, a hook Short that sends people to it, a version ladder of lyric video, instrumental and genre flips, one title formula) is the Crew's last stage, **release with intent**: Prompter → Crew, and `CREW.md` (from a study of YouTube's 10 biggest music channels). The same rule holds there: you publish, never the app.", "");

  p("## For the agents", "");
  p("Every agent doing release work (the Release clerk in the Prompter, the daily report, the `album-release` Claude Code skill) follows these rules:", "");
  p("```", RELEASE_PLAYBOOK, "```", "");
  p("- Read the album's state from FLOWSMITH (Prompter → Release, or the tracker), never from memory. An album is complete only when every song is kept; the kit marks missing songs `[not made yet]` or `[not kept yet]`.");
  p("- Prepare, check and remind. When a step needs Ed's click, say which step, what to click and which link, and stop.");
  p("- Re-check a platform's rule before relying on it when this file is more than 3 months old (checked " + R.checkedOn + ").", "");

  p("## Sources (checked " + R.checkedOn + ")", "");
  const seen = new Set();
  const all = [...R.platforms.flatMap((x) => [x.artists, ...x.links]), ...R.distributors.flatMap((d) => d.links), ...R.steps.flatMap((s) => s.links)].filter(Boolean);
  for (const l of all) { if (seen.has(l.url)) continue; seen.add(l.url); p(`- ${link(l)}`); }
  p("");
  return out.join("\n");
}

const isMain = process.argv[1] && fileURLToPath(import.meta.url) === process.argv[1];
if (isMain) {
  const md = releaseMarkdown(read("data/release-plan.json"), read("data/christmas-albums.json"));
  const file = join(ROOT, "RELEASE.md");
  if (process.argv.includes("--check")) {
    let old = ""; try { old = readFileSync(file, "utf8"); } catch {}
    if (old !== md) { console.error("RELEASE.md is out of date: run node scripts/release-md.mjs"); process.exit(1); }
    console.log("RELEASE.md is up to date");
  } else {
    writeFileSync(file, md);
    console.log(`RELEASE.md written (${md.split("\n").length} lines)`);
  }
}
