// Turns the hardware docs (docs/BUILD_GUIDE.md, docs/HARDWARE_SAFETY.md, docs/BOM.csv) into small static pages that
// ship inside the app (public/hardware/), so they open offline on a phone. No dependencies: a tiny Markdown subset
// (headings, paragraphs, lists, task lists, tables, quotes, code blocks, bold, italic, code, links).
//   node apps/web/scripts/hardware-pages.mjs          write the pages
//   node apps/web/scripts/hardware-pages.mjs --check  fail if they are out of date (CI)
import { mkdirSync, readFileSync, writeFileSync, existsSync } from "node:fs";
import { dirname, join, posix, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), "../../..");
const OUT = join(ROOT, "apps/web/public/hardware");
const REPO = "https://github.com/Namastegeitz/Eddie-G/blob/claude/peaceful-babbage-k8oen2/apps/cymatic-odyssey/";
const PAGES = { "BUILD_GUIDE.md": "build-guide.html", "HARDWARE_SAFETY.md": "hardware-safety.html", "BOM.csv": "bom.html" };

const esc = (s) => s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;");
export const slug = (t) => t.toLowerCase().replace(/<[^>]+>/g, "").replace(/[^\p{L}\p{N} _-]/gu, "").trim().replace(/ /g, "-");

function link(target) {
  if (/^(https?:|mailto:|#)/.test(target)) return target;
  const [path, hash] = target.split("#");
  const name = posix.basename(path);
  if (PAGES[name] && !path.includes("/")) return PAGES[name] + (hash ? `#${hash}` : "");
  if (name === "SAFETY.md") return "../#/safety";
  return REPO + posix.normalize(posix.join("docs", path)) + (hash ? `#${hash}` : "");
}

function inline(s) {
  const codes = [];
  let t = esc(s).replace(/`([^`]+)`/g, (_, c) => `\u0000${codes.push(c) - 1}\u0000`);
  t = t.replace(/\[([^\]]+)\]\(([^)\s]+)\)/g, (_, txt, url) => {
    const u = link(url.replace(/&amp;/g, "&"));
    const ext = /^https?:/.test(u) ? ' target="_blank" rel="noopener"' : "";
    return `<a href="${esc(u)}"${ext}>${txt}</a>`;
  });
  t = t.replace(/\*\*([^*]+)\*\*/g, "<b>$1</b>").replace(/(^|[\s(])\*([^*\s][^*]*)\*/g, "$1<i>$2</i>");
  return t.replace(/\u0000(\d+)\u0000/g, (_, i) => `<code>${codes[+i]}</code>`);
}

const cells = (row) => row.trim().replace(/^\|/, "").replace(/\|$/, "").split("|").map((c) => c.trim());

export function markdown(md) {
  const lines = md.replace(/\r/g, "").split("\n");
  const out = [];
  let i = 0;
  while (i < lines.length) {
    const l = lines[i];
    if (!l.trim()) { i++; continue; }
    if (l.startsWith("```")) {
      const body = [];
      for (i++; i < lines.length && !lines[i].startsWith("```"); i++) body.push(lines[i]);
      i++;
      out.push(`<pre><code>${esc(body.join("\n"))}</code></pre>`);
      continue;
    }
    const h = /^(#{1,4}) (.*)$/.exec(l);
    if (h) {
      const html = inline(h[2]);
      out.push(`<h${h[1].length} id="${slug(h[2])}">${html}</h${h[1].length}>`);
      i++;
      continue;
    }
    if (l.startsWith("|")) {
      const rows = [];
      for (; i < lines.length && lines[i].startsWith("|"); i++) rows.push(lines[i]);
      const head = cells(rows[0]);
      const body = rows.slice(2).map(cells);
      const th = head.some((c) => c) ? `<thead><tr>${head.map((c) => `<th>${inline(c)}</th>`).join("")}</tr></thead>` : "";
      out.push(`<div class="tw"><table>${th}<tbody>${body.map((r) => `<tr>${r.map((c) => `<td>${inline(c)}</td>`).join("")}</tr>`).join("")}</tbody></table></div>`);
      continue;
    }
    if (l.startsWith(">")) {
      const q = [];
      for (; i < lines.length && lines[i].startsWith(">"); i++) q.push(lines[i].replace(/^> ?/, ""));
      out.push(`<blockquote>${inline(q.join(" "))}</blockquote>`);
      continue;
    }
    const li = /^(\s*)(- |\d+\. )(.*)$/;
    if (li.test(l)) {
      const ordered = /^\s*\d+\. /.test(l);
      const items = [];
      for (; i < lines.length && (li.test(lines[i]) || (/^\s{2,}\S/.test(lines[i]) && items.length)); i++) {
        const m = li.exec(lines[i]);
        if (m) items.push(m[3]);
        else items[items.length - 1] += " " + lines[i].trim();
      }
      const tag = ordered ? "ol" : "ul";
      const task = items.every((t) => /^\[[ x]\] /.test(t));
      out.push(`<${tag}${task ? ' class="check"' : ""}>${items.map((t) => (task ? `<li><label><input type="checkbox"${t[1] === "x" ? " checked" : ""}> ${inline(t.slice(4))}</label></li>` : `<li>${inline(t)}</li>`)).join("")}</${tag}>`);
      continue;
    }
    const p = [];
    for (; i < lines.length && lines[i].trim() && !/^(#|\||>|```|\s*- |\s*\d+\. )/.test(lines[i]); i++) p.push(lines[i].trim());
    out.push(`<p>${inline(p.join(" "))}</p>`);
  }
  return out.join("\n");
}

/** RFC 4180-ish CSV (quoted fields with commas). */
export function csv(text) {
  const rows = [];
  let row = [], cell = "", q = false;
  for (let k = 0; k < text.length; k++) {
    const c = text[k];
    if (q) {
      if (c === '"' && text[k + 1] === '"') { cell += '"'; k++; }
      else if (c === '"') q = false;
      else cell += c;
    } else if (c === '"') q = true;
    else if (c === ",") { row.push(cell); cell = ""; }
    else if (c === "\n") { row.push(cell); rows.push(row); row = []; cell = ""; }
    else if (c !== "\r") cell += c;
  }
  if (cell || row.length) { row.push(cell); rows.push(row); }
  return rows;
}

function bomPage(text) {
  const [head, ...rows] = csv(text);
  const col = (r, name) => r[head.indexOf(name)] ?? "";
  const md = [
    "# Parts list (BOM): the smart chamber",
    "",
    "Every part by class, with an example spec and an **estimated** price range (late 2026, US retail). No single vendor: buy any part that matches the spec, and **verify the current quote** before you order. Quantity 0 means optional. Wiring and assembly: [BUILD_GUIDE.md](BUILD_GUIDE.md). Safety: [HARDWARE_SAFETY.md](HARDWARE_SAFETY.md).",
    "",
    "| # | Part | Example spec | Qty | Est. US$ | Notes |",
    "|---|---|---|---|---|---|",
    ...rows.filter((r) => r.length > 1).map((r) => {
      const price = col(r, "est_price_usd_low") ? `${col(r, "est_price_usd_low")}-${col(r, "est_price_usd_high")}` : "";
      const clean = (s) => s.replace(/\|/g, "/");
      return `| ${col(r, "line")} | **${clean(col(r, "part_class"))}** | ${clean(col(r, "example_spec"))} | ${col(r, "qty")} | ${price} | ${clean(col(r, "notes"))} |`;
    }),
  ].join("\n");
  return markdown(md) + '\n<p>Spreadsheet version: <a href="BOM.csv" download>BOM.csv</a>.</p>';
}

const STYLE = `:root{color-scheme:dark}body{margin:0;background:#06071a;color:#eef0ff;font:16px/1.6 Inter,system-ui,-apple-system,"Segoe UI",Roboto,sans-serif}
main{max-width:820px;margin:0 auto;padding:24px 16px 64px}a{color:#7fd4ff}h1{font-size:30px;line-height:1.15;margin:8px 0 10px}h2{font-size:21px;margin:30px 0 8px}h3{font-size:17px;margin:22px 0 6px}
.k{color:#ffd27a;font-size:12.5px;font-weight:700;letter-spacing:.14em;text-transform:uppercase;margin:0}.back{display:inline-block;margin-bottom:10px;font-weight:600;text-decoration:none}
li{margin:5px 0}code{background:#151936;border-radius:5px;padding:1px 5px;font-size:.9em;overflow-wrap:anywhere}pre{background:#0d1029;border:1px solid #262b52;border-radius:12px;padding:12px;overflow-x:auto;font-size:12px;line-height:1.35}pre code{background:none;padding:0;overflow-wrap:normal}
.tw{overflow-x:auto;margin:10px 0}table{border-collapse:collapse;min-width:100%;font-size:14px}th,td{border-bottom:1px solid #262b52;padding:7px 8px;text-align:left;vertical-align:top}th{color:#a9aed4;font-weight:600}
blockquote{margin:12px 0;background:#10132c;border:1px solid #262b52;border-left:4px solid #ffd27a;border-radius:10px;padding:10px 14px}ul.check{list-style:none;padding-left:4px}ul.check input{transform:scale(1.25);margin-right:8px}
.foot{color:#a9aed4;font-size:13px;margin-top:36px}`;

function page(title, body) {
  return `<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<meta name="theme-color" content="#06071a"><link rel="icon" href="../favicon-32.png"><title>${esc(title)} · Cymatic Light Chamber</title>
<style>${STYLE}</style></head><body><main>
<a class="back" href="../#/chamber">&larr; Back to the app</a><p class="k">Cymatic Light Chamber · Hardware</p>
${body}
<p class="foot">Generated from the project's docs folder. Prices are estimates; the build is a do-it-yourself project, not a certified product.</p>
</main></body></html>
`;
}

const files = {
  "build-guide.html": page("Build guide", markdown(readFileSync(join(ROOT, "docs/BUILD_GUIDE.md"), "utf8"))),
  "hardware-safety.html": page("Hardware safety", markdown(readFileSync(join(ROOT, "docs/HARDWARE_SAFETY.md"), "utf8"))),
  "bom.html": page("Parts list", bomPage(readFileSync(join(ROOT, "docs/BOM.csv"), "utf8"))),
  "BOM.csv": readFileSync(join(ROOT, "docs/BOM.csv"), "utf8"),
};

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const check = process.argv.includes("--check");
  const stale = Object.entries(files).filter(([n, c]) => !existsSync(join(OUT, n)) || readFileSync(join(OUT, n), "utf8") !== c).map(([n]) => n);
  if (check) {
    if (stale.length) {
      console.error(`hardware pages out of date: ${stale.join(", ")}. Run: node apps/web/scripts/hardware-pages.mjs`);
      process.exit(1);
    }
    console.log("hardware pages up to date");
  } else {
    mkdirSync(OUT, { recursive: true });
    for (const [n, c] of Object.entries(files)) writeFileSync(join(OUT, n), c);
    console.log(`wrote ${Object.keys(files).length} files to ${OUT}${stale.length ? ` (changed: ${stale.join(", ")})` : " (no changes)"}`);
  }
}
