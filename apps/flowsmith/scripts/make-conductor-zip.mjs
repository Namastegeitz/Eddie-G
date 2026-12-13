// Packs the Resonara Conductor browser extension into a zip with one top folder, resonara-conductor/,
// ready for "Extract All" then edge://extensions → Load unpacked.
// Usage: node scripts/make-conductor-zip.mjs [out.zip]   (default: tests/out/conductor.zip)
import { readdirSync, readFileSync, statSync, writeFileSync, mkdirSync } from "node:fs";
import { join, dirname, relative } from "node:path";
import { fileURLToPath } from "node:url";
import { zipStore } from "../assets/js/stems.js";

const root = join(dirname(fileURLToPath(import.meta.url)), "..");
const src = join(root, "conductor");
const out = process.argv[2] || join(root, "tests", "out", "conductor.zip");
const files = [];
(function walk(dir) {
  for (const name of readdirSync(dir).sort()) {
    const p = join(dir, name);
    if (statSync(p).isDirectory()) walk(p);
    else if (!/\.svg$|\.md$/.test(name) || name === "README.txt") files.push({ name: `resonara-conductor/${relative(src, p).replace(/\\/g, "/")}`, data: new Uint8Array(readFileSync(p)) });
  }
})(src);
const blob = zipStore(files);
const buf = Buffer.from(await blob.arrayBuffer());
mkdirSync(dirname(out), { recursive: true });
writeFileSync(out, buf);
console.log(`Conductor zip: ${files.length} files, ${(buf.length / 1024).toFixed(1)} KB → ${out}`);
