#!/usr/bin/env node
// Today's three FLOWSMITH sparks (the same ones the app shows today): `npm run sparks [-- 2026-12-18] [--json]`.
// Used by the daily report. Reads only data/sparks.json; Eddie's "Not for me" choices live in the app.
import fs from "node:fs";
import { sparksForDay, sparksText, localDay } from "../assets/js/sparks.js";

const args = process.argv.slice(2);
const day = args.find((a) => /^\d{4}-\d{2}-\d{2}$/.test(a)) || localDay();
const data = JSON.parse(fs.readFileSync(new URL("../data/sparks.json", import.meta.url), "utf8"));
const picks = sparksForDay(data.sparks, day);
if (args.includes("--json")) console.log(JSON.stringify({ day, sparks: picks }, null, 2));
else console.log(sparksText(picks, data.lanes, day));
