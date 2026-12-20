// Packs the FLOWSMITH Filer for Ed's computer: one top folder, "FLOWSMITH Filer/", holding the installer to
// double-click and app/ (the filer, its dashboard and the data it needs, laid out as in the repo).
// Usage: node scripts/make-filer-zip.mjs [out.zip]   (default: tests/out/FLOWSMITH-Filer.zip)
import { readFileSync, writeFileSync, mkdirSync } from "node:fs";
import { join, dirname } from "node:path";
import { fileURLToPath } from "node:url";
import { zipStore } from "../assets/js/stems.js";

const root = join(dirname(fileURLToPath(import.meta.url)), "..");
const out = process.argv[2] || join(root, "tests", "out", "FLOWSMITH-Filer.zip");
const TOP = "FLOWSMITH Filer";
export const APP_FILES = [
  "filer/agent.mjs", "filer/seal.mjs", "filer/dashboard.html", "filer/README.txt",
  "filer/windows/install.ps1", "filer/windows/start.ps1", "filer/windows/stop.ps1", "filer/windows/flowsmith.ico",
  "assets/js/filer.js", "assets/js/ops.js", "assets/js/ops-ui.js", "assets/icons/icon.svg",
  "data/christmas-albums.json", "data/ops-seed.json",
];
const crlf = (b, name) => (/\.(cmd|ps1|txt)$/.test(name) ? Buffer.from(b.toString("utf8").replace(/\r?\n/g, "\r\n")) : b);
const files = [
  { name: `${TOP}/Install FLOWSMITH Filer.cmd`, data: crlf(readFileSync(join(root, "filer/windows/Install FLOWSMITH Filer.cmd")), ".cmd") },
  { name: `${TOP}/Pair FLOWSMITH Filer.cmd`, data: crlf(readFileSync(join(root, "filer/windows/Pair FLOWSMITH Filer.cmd")), ".cmd") },
  { name: `${TOP}/Install FLOWSMITH Filer (Mac).command`, data: readFileSync(join(root, "filer/mac/Install FLOWSMITH Filer.command")) },
  { name: `${TOP}/README.txt`, data: crlf(readFileSync(join(root, "filer/README.txt")), ".txt") },
  ...APP_FILES.map((f) => ({ name: `${TOP}/app/${f}`, data: crlf(readFileSync(join(root, f)), f) })),
].map((f) => ({ name: f.name, data: new Uint8Array(f.data) }));
const buf = Buffer.from(await zipStore(files).arrayBuffer());
mkdirSync(dirname(out), { recursive: true });
writeFileSync(out, buf);
console.log(`FLOWSMITH Filer zip: ${files.length} files, ${(buf.length / 1024).toFixed(1)} KB → ${out}`);
