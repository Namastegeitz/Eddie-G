// The albums dashboard: one screen Ed can read at a glance, with five sections to tap into (Albums, Songs, Activity,
// Credits & Release, How it works). The same code runs in FLOWSMITH (#dashboard) and in the desktop dashboard the
// filer serves on Ed's computer (filer/dashboard.html). Plain words, big type, phone-friendly; everything shown is
// computed from the operations log (ops.js), so it updates the moment an event arrives.
import * as O from "./ops.js";
import * as FL from "./filer.js";

function h(tag, props, ...kids) {
  const el = document.createElement(tag);
  for (const [k, v] of Object.entries(props || {})) {
    if (v === undefined || v === null || v === false) continue;
    if (k === "class") el.className = v;
    else if (k === "text") el.textContent = v;
    else if (k === "style") el.setAttribute("style", v);
    else if (k.startsWith("on") && typeof v === "function") el.addEventListener(k.slice(2), v);
    else if (["value", "checked", "disabled", "hidden", "selected", "open"].includes(k)) el[k] = v;
    else el.setAttribute(k, v === true ? "" : String(v));
  }
  for (const kid of kids.flat(Infinity)) if (kid !== null && kid !== undefined && kid !== false) el.append(kid instanceof Node ? kid : document.createTextNode(String(kid)));
  return el;
}
const CSS = `
.dash{font-size:18px;line-height:1.45;max-width:980px;margin:0 auto;padding:4px 2px 40px;color:var(--d-ink,#1d1b19)}
.dash h2{font-size:28px;line-height:1.2;margin:6px 0 2px}
.dash h3{font-size:21px;margin:18px 0 8px}
.dash .muted{color:var(--d-muted,#6b645c)}
.dash .big{font-size:34px;font-weight:700;line-height:1.15;margin:10px 0 6px}
.dash .bar{height:14px;border-radius:7px;background:var(--d-track,#e9e2d8);overflow:hidden;margin:8px 0}
.dash .bar>i{display:block;height:100%;background:var(--d-accent,#2f6fdf);border-radius:7px}
.dash .pills{display:flex;flex-wrap:wrap;gap:8px;margin:12px 0}
.dash .pill{border-radius:999px;padding:6px 14px;font-size:16px;background:var(--d-card,#f6f1ea);border:1px solid var(--d-line,#e3dbd0)}
.dash .pill.on{background:#e3f4e6;border-color:#a6d8b0}.dash .pill.off{background:#fbeaea;border-color:#efb7b7}.dash .pill.wait{background:#fff5df;border-color:#f0d494}
.dash .next{background:var(--d-card,#f6f1ea);border-left:6px solid var(--d-accent,#2f6fdf);border-radius:12px;padding:14px 16px;margin:14px 0;font-size:19px}
.dash .tiles{display:grid;grid-template-columns:repeat(auto-fill,minmax(170px,1fr));gap:12px;margin-top:14px}
.dash .tile{display:flex;flex-direction:column;justify-content:flex-start;text-align:left;border:1px solid var(--d-line,#e3dbd0);background:var(--d-card,#fff);border-radius:16px;padding:16px;min-height:112px;font:inherit;color:inherit;cursor:pointer}
.dash .tile:hover,.dash .row:hover{border-color:var(--d-accent,#2f6fdf)}
.dash .tile b{display:block;font-size:21px;margin-bottom:6px}
.dash .back{font:inherit;font-size:18px;border:0;background:none;color:var(--d-accent,#2f6fdf);padding:8px 0;cursor:pointer}
.dash .list{display:flex;flex-direction:column;gap:8px;margin:8px 0}
.dash .row{display:grid;grid-template-columns:auto 1fr auto;gap:10px;align-items:center;text-align:left;border:1px solid var(--d-line,#e3dbd0);background:var(--d-card,#fff);border-radius:12px;padding:12px 14px;font:inherit;color:inherit;cursor:pointer;width:100%}
.dash .row .n{font-variant-numeric:tabular-nums;color:var(--d-muted,#6b645c);min-width:2ch}
.dash .row .t{font-weight:600}.dash .row .s{font-size:15px;color:var(--d-muted,#6b645c)}
.dash .row .len{font-variant-numeric:tabular-nums;font-size:17px}
.dash .row.problem{border-color:#e08b8b;background:#fff6f6}
.dash .chip{display:inline-block;border-radius:999px;padding:2px 10px;font-size:14px;background:var(--d-track,#eee6db)}
.dash .chip.kept{background:#dff2e3}.dash .chip.filed{background:#fff1cc}.dash .chip.made{background:#e4ecfb}.dash .chip.bad{background:#fbe0e0}
.dash .seg{display:flex;flex-wrap:wrap;gap:8px;margin:8px 0}
.dash .seg button,.dash .act{font:inherit;font-size:17px;min-height:44px;padding:6px 16px;border-radius:999px;border:1px solid var(--d-line,#d9cfc2);background:var(--d-card,#fff);cursor:pointer;color:inherit}
.dash .seg button[aria-pressed=true]{background:var(--d-accent,#2f6fdf);color:#fff;border-color:transparent}
.dash .act.primary{background:var(--d-accent,#2f6fdf);color:#fff;border-color:transparent}
.dash input[type=search],.dash select{font:inherit;font-size:18px;min-height:44px;padding:6px 12px;border-radius:10px;border:1px solid var(--d-line,#d9cfc2);width:100%;max-width:420px;background:var(--d-card,#fff);color:inherit}
.dash .box{border:1px solid var(--d-line,#e3dbd0);border-radius:14px;padding:14px 16px;margin:10px 0;background:var(--d-card,#fff)}
.dash .box.bad{border-color:#e08b8b;background:#fff6f6}
.dash .total{display:flex;justify-content:space-between;font-weight:700;border-top:2px solid var(--d-line,#e3dbd0);padding:12px 4px;margin-top:6px}
.dash ol.steps{padding-left:24px}.dash ol.steps li{margin:10px 0}
.dash .day{font-size:15px;text-transform:uppercase;letter-spacing:.05em;color:var(--d-muted,#6b645c);margin:16px 0 4px}
@media (max-width:560px){.dash{font-size:17px}.dash .big{font-size:28px}.dash .tiles{grid-template-columns:1fr 1fr}.dash .tile{min-height:100px;padding:12px}}
@media (prefers-color-scheme:dark){.dash.auto{--d-ink:#f1ece4;--d-muted:#b4aa9d;--d-card:#24211e;--d-line:#3a352f;--d-track:#3a352f}.dash.auto .row.problem,.dash.auto .box.bad{background:#3a2323}.dash.auto .pill.on{background:#20382a}.dash.auto .pill.off{background:#3e2424}.dash.auto .pill.wait{background:#3d3420}}
`;

const SECTIONS = [["albums", "Albums"], ["songs", "Songs"], ["activity", "Activity"], ["credits", "Credits & Release"], ["how", "How it works"]];
const pad2 = (n) => String(n).padStart(2, "0");
const chipClass = (s) => (s.problem ? "bad" : s.status === "kept" ? "kept" : s.status === "filed" ? "filed" : ["generated", "downloaded"].includes(s.status) ? "made" : "");
const ago = (iso) => { if (!iso) return ""; const s = (Date.now() - new Date(iso)) / 1000; return s < 60 ? "just now" : s < 3600 ? `${Math.round(s / 60)} min ago` : s < 86400 ? `${Math.round(s / 3600)} h ago` : `${Math.round(s / 86400)} days ago`; };
const dayOf = (iso) => { try { return new Date(iso).toLocaleDateString(undefined, { weekday: "long", month: "short", day: "numeric" }); } catch { return ""; } };
const timeOf = (iso) => { try { return new Date(iso).toLocaleTimeString(undefined, { hour: "numeric", minute: "2-digit" }); } catch { return ""; } };

/**
 * mount: the element to draw into. source: { load(): {catalog, events, filer, remote}, subscribe(fn)?, act(kind, body)?,
 * mediaUrl(path)?, openRelease()? }. mode: "desktop" | "flowsmith".
 */
export function createDashboard({ mount, source, mode = "flowsmith", autoDark = false }) {
  if (!document.getElementById("dash-css")) document.head.append(h("style", { id: "dash-css" }, CSS));
  const V = { section: "home", album: null, song: null, filter: "needs", q: "", limit: 40, busy: false, data: null, P: null, msg: "" };
  let unsub = null;

  async function refresh() {
    try {
      V.data = await source.load();
      V.P = O.project(V.data.catalog || [], V.data.events || []);
    } catch (e) { V.msg = `Couldn't load: ${e.message}`; }
    render();
  }
  const go = (section, extra = {}) => { Object.assign(V, { section, limit: 40, ...extra }); render(); try { mount.scrollIntoView({ block: "start" }); } catch { /* old browser */ } };
  const back = (to = "home", label = "Home") => h("button", { class: "back", onclick: () => go(to) }, `‹ ${label}`);
  const songsOf = () => V.P.albums.flatMap((A) => A.songs.map((s) => ({ A, s })));
  const needsYou = (s) => s.problem || s.status === "filed";
  const album = () => V.P.albums.find((a) => a.no === V.album) || V.P.albums[0];

  function filerPill() {
    const f = V.data?.filer;
    if (!f) return h("span", { class: "pill wait" }, mode === "desktop" ? "Filer: starting…" : "Filer: shows here once your computer is linked");
    const age = (Date.now() - new Date(f.heartbeatAt || 0)) / 1000;
    const on = f.on !== false && age < 90;
    return h("span", { class: `pill ${on ? "on" : "off"}` }, on ? `Filer: on${f.lastFiled ? ` · last filed ${ago(f.lastFiled.at)}` : ""}` : `Filer: off (last seen ${ago(f.heartbeatAt)})`);
  }
  function remotePill() {
    const r = V.data?.remote;
    if (!r || r.state === "off") return h("span", { class: "pill" }, "Remote link: not set up");
    const words = { connected: "Remote link: connected", offline: "Remote link: computer offline (songs wait in the queue)", revoked: "Remote link: switched off", pending: "Remote link: waiting for your approval", starting: "Remote link: connecting…" };
    return h("span", { class: `pill ${r.state === "connected" ? "on" : r.state === "offline" || r.state === "revoked" ? "off" : "wait"}` }, `${words[r.state] || `Remote link: ${r.state}`}${r.lastSync ? ` · ${ago(r.lastSync)}` : ""}`);
  }

  function Home() {
    const T = V.P.totals, nx = O.nextStep(V.P);
    const needs = songsOf().filter(({ s }) => needsYou(s)).length;
    const unsorted = (V.data?.filer?.unsorted?.length || 0) + (V.data?.filer?.maybe?.length || 0) || V.data?.filer?.unsortedCount || 0;
    const last = [...(V.data.events || [])].sort((a, b) => String(b.at).localeCompare(String(a.at)))[0];
    const tiles = {
      albums: `${T.albums} albums · ${T.complete} complete`,
      songs: `${T.of} songs${needs ? ` · ${needs} need${needs === 1 ? "s" : ""} you` : ""}${unsorted ? ` · ${unsorted} unsorted` : ""}`,
      activity: last ? `Last: ${O.activityLine(last).slice(0, 70)}` : "Nothing yet",
      credits: `${T.credits ? `${T.credits} credits used` : "Credits: not recorded yet"} · ${V.P.albums.filter((a) => a.kept >= a.size).length} album${V.P.albums.filter((a) => a.kept >= a.size).length === 1 ? "" : "s"} ready to release`,
      how: "How songs reach your Desktop",
    };
    return [
      h("h2", {}, "Your albums"),
      h("div", { class: "big" }, `${T.made} of ${T.of} songs made`),
      h("div", { class: "bar", role: "progressbar", "aria-valuemin": 0, "aria-valuemax": T.of, "aria-valuenow": T.made }, h("i", { style: `width:${T.of ? Math.round((T.made / T.of) * 100) : 0}%` })),
      h("div", { class: "muted" }, `${T.complete} album${T.complete === 1 ? "" : "s"} complete · ${T.kept} kept · ${T.filed} on your Desktop${T.runtimeKnown ? ` · ${O.hms(T.runtime)} of music measured` : ""}`),
      h("div", { class: "pills" }, filerPill(), remotePill()),
      h("div", { class: "next" }, h("b", {}, "Next: "), nx.text, nx.album ? h("div", {}, h("button", { class: "act", style: "margin-top:8px", onclick: () => (nx.song ? go("song", { album: nx.album, song: nx.song, from: "home" }) : go("album", { album: nx.album })) }, "Show me")) : null),
      unsorted ? h("div", { class: "box bad" }, `${unsorted} download${unsorted === 1 ? "" : "s"} need${unsorted === 1 ? "s" : ""} you to say which song ${unsorted === 1 ? "it is" : "they are"}. `, h("button", { class: "act", onclick: () => go("songs", { filter: "unsorted" }) }, "Show me")) : null,
      V.msg ? h("div", { class: "box bad" }, V.msg) : null,
      h("div", { class: "tiles" }, SECTIONS.map(([id, label]) => h("button", { class: "tile", onclick: () => go(id) }, h("b", {}, label), h("span", { class: "muted" }, tiles[id])))),
    ];
  }

  function Albums() {
    return [back(), h("h2", {}, "Albums"), h("div", { class: "list" }, V.P.albums.map((A) =>
      h("button", { class: "row", onclick: () => go("album", { album: A.no }) },
        h("span", { class: "n" }, A.no ?? "•"),
        h("span", {}, h("div", { class: "t" }, A.title), h("div", { class: "s" }, `${A.made} of ${A.size} made · ${A.kept} kept${A.problems ? ` · ${A.problems} problem` : ""}`),
          h("div", { class: "bar", style: "margin:6px 0 0;height:8px" }, h("i", { style: `width:${Math.round((A.made / A.size) * 100)}%` }))),
        h("span", { class: "len" }, A.runtimeKnown ? O.hms(A.runtime) : "–"))))];
  }

  function Album() {
    const A = album();
    const rows = A.songs.map((s) => h("button", { class: `row${s.problem ? " problem" : ""}`, onclick: () => go("song", { album: A.no, song: s.no, from: "album" }) },
      h("span", { class: "n" }, pad2(s.no)),
      h("span", {}, h("div", { class: "t" }, O.songName(s)), h("div", { class: "s" }, h("span", { class: `chip ${chipClass(s)}` }, s.problem ? "Problem" : O.statusWord(s)), s.problem ? ` ${s.problem}` : "")),
      h("span", { class: "len" }, s.seconds ? O.mmss(s.seconds) : "–")));
    return [back("albums", "Albums"), h("h2", {}, A.title), h("div", { class: "muted" }, `Album ${A.no ?? ""} · ${A.genre || ""}${A.genre ? " · " : ""}${A.made} of ${A.size} made · ${A.kept} kept`),
      h("h3", {}, "Playlist"), h("div", { class: "list" }, rows),
      h("div", { class: "total" }, h("span", {}, `Total (${A.runtimeKnown} of ${A.size} lengths known)`), h("span", {}, A.runtimeKnown ? O.hms(A.runtime) : "–")),
      A.runtimeKnown < A.size ? h("p", { class: "muted" }, "Lengths fill in as each song is filed: the filer measures every take it files.") : null];
  }

  function Songs() {
    const unsorted = V.data?.filer?.unsorted || [], maybe = V.data?.filer?.maybe || [];
    const all = songsOf();
    const groups = { needs: ["Needs you", ({ s }) => needsYou(s)], all: ["All", () => true], made: ["Made", ({ s }) => ["generated", "downloaded", "filed", "kept"].includes(s.status)], todo: ["Not made yet", ({ s }) => !["generated", "downloaded", "filed", "kept"].includes(s.status)] };
    const count = unsorted.length + maybe.length || V.data?.filer?.unsortedCount || 0;
    if (count) groups.unsorted = [`Unsorted (${count})`, () => false];
    const [, test] = groups[V.filter] || groups.all;
    const q = V.q.trim().toLowerCase();
    const list = all.filter(test).filter(({ A, s }) => !q || `${A.title} ${s.title} ${s.no}`.toLowerCase().includes(q));
    return [back(), h("h2", {}, "Songs"),
      h("div", { class: "seg", role: "group", "aria-label": "Show" }, Object.entries(groups).map(([id, [label, fn]]) => h("button", { "aria-pressed": String(V.filter === id), onclick: () => go("songs", { filter: id }) }, id === "unsorted" ? label : `${label} (${all.filter(fn).length})`))),
      V.filter === "unsorted" ? (unsorted.length + maybe.length ? [Maybe(maybe), Unsorted(unsorted)] : h("p", {}, `${count} download${count === 1 ? "" : "s"} wait in Flow Music Albums › Unsorted. Name them on the FLOWSMITH Dashboard on your computer (the phone view is read-only).`)) : [
        h("input", { type: "search", placeholder: "Find a song", value: V.q, "aria-label": "Find a song", oninput: (e) => { V.q = e.target.value; const pos = e.target.selectionStart; render(); const i = mount.querySelector("input[type=search]"); if (i) { i.focus(); i.setSelectionRange(pos, pos); } } }),
        list.length ? h("div", { class: "list" }, list.slice(0, V.limit).map(({ A, s }) => h("button", { class: `row${s.problem ? " problem" : ""}`, onclick: () => go("song", { album: A.no, song: s.no, from: "songs" }) },
          h("span", { class: "n" }, `${A.no ?? ""}·${pad2(s.no)}`),
          h("span", {}, h("div", { class: "t" }, O.songName(s)), h("div", { class: "s" }, `${A.title} · `, h("span", { class: `chip ${chipClass(s)}` }, s.problem ? "Problem" : O.statusWord(s)))),
          h("span", { class: "len" }, s.seconds ? O.mmss(s.seconds) : "–")))) : h("p", { class: "muted" }, V.filter === "needs" ? "Nothing needs you right now." : "No songs here."),
        list.length > V.limit ? h("button", { class: "act", onclick: () => { V.limit += 40; render(); } }, `Show more (${list.length - V.limit})`) : null]];
  }

  function Maybe(list) {
    if (!list.length) return null;
    return [h("h3", {}, "Is this from Flow Music?"),
      h("p", {}, "These song files arrived in Downloads, but your computer kept no record of which site they came from, so FLOWSMITH asks instead of guessing."),
      h("div", { class: "list" }, list.map((m) => h("div", { class: "box" }, h("div", { class: "t" }, m.file), h("div", { class: "muted" }, `Downloaded ${ago(m.at)}`),
        source.mediaUrl ? h("audio", { controls: true, preload: "none", src: source.mediaUrl(null, m.id), style: "width:100%;margin:8px 0" }) : null,
        source.act ? h("div", { class: "seg" },
          h("button", { class: "act primary", onclick: () => act("adopt", { files: [{ id: m.id, as: "flow" }] }, `Filing ${m.file}`) }, "Yes, it's a Flow song"),
          h("button", { class: "act", onclick: () => act("adopt", { files: [{ id: m.id, as: "ignore" }] }, `Left ${m.file} alone`) }, "No, leave it")) : h("p", { class: "muted" }, "Answer from the dashboard on your computer."))))];
  }
  function Unsorted(list) {
    if (!list.length) return null;
    return [h("h3", {}, "Which song is it?"), h("p", {}, "These came from Flow Music, but FLOWSMITH couldn't tell which song they are. Pick the album and track: the file moves into that song's Review folder, and next time a file with this Flow title arrives it goes there by itself."),
      h("div", { class: "list" }, list.map((u) => {
        let alb = String(V.P.albums[0]?.no ?? ""), no = 1;
        return h("div", { class: "box" }, h("div", { class: "t" }, u.file), h("div", { class: "muted" }, `${u.why}${u.seconds ? ` · ${O.mmss(u.seconds)}` : ""}`),
          source.mediaUrl ? h("audio", { controls: true, preload: "none", src: source.mediaUrl(`Unsorted/${u.file}`), style: "width:100%;margin:8px 0" }) : null,
          source.act ? h("div", { class: "seg" },
            h("select", { "aria-label": "Album", onchange: (e) => { alb = e.target.value; } }, V.P.albums.map((A) => h("option", { value: A.no ?? A.title }, `Album ${A.no ?? ""}: ${A.title}`))),
            h("select", { "aria-label": "Track", onchange: (e) => { no = Number(e.target.value); } }, Array.from({ length: 20 }, (_, i) => h("option", { value: i + 1 }, `Track ${i + 1}`))),
            h("button", { class: "act primary", onclick: () => act("assign", { assign: [{ file: u.file, album: alb, no }] }, `Moved ${u.file}`) }, "Move it there")) : h("p", { class: "muted" }, "Name it from the dashboard on your computer."));
      }))];
  }

  function Song() {
    const A = album(), s = A.songs.find((x) => x.no === V.song) || A.songs[0];
    const evs = (V.data.events || []).filter((e) => (e.album?.no === A.no || e.album?.title === A.title) && (e.track?.no === s.no || (e.type === "reported" && ((e.made || []).includes(s.no) || (e.failed || []).includes(s.no))))).sort((a, b) => String(b.at).localeCompare(String(a.at)));
    return [V.from === "songs" ? back("songs", "Songs") : V.from === "home" ? back() : back("album", A.title.length > 28 ? `Album ${A.no}` : A.title), h("h2", {}, O.songName(s)), h("div", { class: "muted" }, `Album ${A.no ?? ""} · ${A.title} · track ${s.no}`),
      h("div", { class: "big", style: "font-size:24px" }, h("span", { class: `chip ${chipClass(s)}`, style: "font-size:20px;padding:4px 14px" }, O.statusWord(s)), s.seconds ? `  ${O.mmss(s.seconds)}` : ""),
      s.problem ? h("div", { class: "box bad" }, h("b", {}, "Problem: "), s.problem) : null,
      s.reported && !s.takes.length ? h("p", { class: "muted" }, "You reported this song as made. Its takes, title and length appear here once the filer files it.") : null,
      s.takes.length ? h("h3", {}, "Takes") : null,
      s.takes.map((t) => h("div", { class: "box" },
        h("div", { class: "t" }, `Take ${t.k}${t.seconds ? ` · ${O.mmss(t.seconds)}` : ""}`, t.flowTitle ? h("span", { class: "muted" }, `  (Flow called it “${t.flowTitle}”)`) : null),
        h("div", {}, t.review === "keep" ? "Kept" : t.review === "dispose" ? "Disposed" : "Waiting for your keep or dispose"),
        h("div", { class: "muted", style: "font-size:15px;word-break:break-word" }, t.path ? `${t.verified ? "✓ On your Desktop: " : "On your Desktop (not checked): "}${t.path}` : "Not on your Desktop yet"),
        source.mediaUrl && t.path && /^Flow Music Albums\//.test(t.path) ? h("audio", { controls: true, preload: "none", src: source.mediaUrl(t.path.replace(/^Flow Music Albums\//, "")), style: "width:100%;margin:8px 0" }) : null,
        source.act && t.review === "pending" && t.path ? h("div", { class: "seg" },
          h("button", { class: "act primary", onclick: () => act("rule", { rulings: [{ album: A.no ?? A.title, no: s.no, k: t.k, ruling: "keep" }] }, `Kept take ${t.k}`) }, "Keep"),
          h("button", { class: "act", onclick: () => act("rule", { rulings: [{ album: A.no ?? A.title, no: s.no, k: t.k, ruling: "dispose" }] }, `Disposed take ${t.k}`) }, "Dispose")) : null)),
      NowMaking(A, s),
      h("h3", {}, "History"),
      evs.length ? h("div", { class: "list" }, evs.map((e) => h("div", {}, h("span", { class: "muted" }, `${dayOf(e.at)} ${timeOf(e.at)} · `), O.activityLine(e)))) : h("p", { class: "muted" }, "Nothing recorded yet.")];
  }

  /** "I'm making this one now": the next Flow download with a name FLOWSMITH doesn't know is filed here (3 hours). */
  function NowMaking(A, s) {
    if (["kept"].includes(s.status) || (!source.act && !source.message)) return null;
    const nm = { album: A.folder || FL.safeSegment(A.title, 50), albumNo: A.no ?? null, no: s.no, title: s.title || "" };
    const now = V.data?.filer?.nowMaking;
    const isNow = now && now.no === s.no && (now.albumNo === A.no || now.album === nm.album);
    return h("div", { class: "box" },
      isNow ? h("p", {}, h("b", {}, "The filer is waiting for this song: "), "your next Flow download it can't name goes here.") : h("p", {}, "Making this song in Flow now? Tell the filer, and the next Flow download it can't name by title goes into this song's Review folder (for the next 3 hours)."),
      h("button", { class: "act primary", onclick: () => send("now-making", { nowMaking: nm }, `The filer will put your next Flow download in ${O.songName(s)}`) }, isNow ? "Tell it again" : "I'm making this one now"),
      source.act ? null : h("p", { class: "muted", style: "font-size:15px" }, "This downloads a small note (flowsmith-filer-now-making….json) that the filer on your computer reads from Downloads."));
  }
  async function send(kind, body, done) {
    if (source.act) return act(kind, body, done);
    try { if (await source.message(kind, body)) { V.flash = done; render(); } } catch (e) { V.msg = e.message; render(); }
  }
  function songList() {
    return FL.makeRoutes((V.data.catalog || []).map((a) => ({ no: a.no, title: a.title, folder: a.folder, size: a.size, tracks: (a.songs || []).filter((s) => s.title).map((s) => ({ no: s.no, title: s.title })) })), { from: "flowsmith dashboard" });
  }

  function Activity() {
    const evs = [...(V.data.events || [])].sort((a, b) => String(b.at).localeCompare(String(a.at)));
    let lastDay = "";
    const out = [];
    for (const e of evs.slice(0, V.limit)) {
      const d = dayOf(e.at);
      if (d !== lastDay) { out.push(h("div", { class: "day" }, d)); lastDay = d; }
      out.push(h("div", { class: "box", style: "margin:6px 0;padding:10px 14px" }, h("span", { class: "muted" }, `${timeOf(e.at)}  `), O.activityLine(e)));
    }
    return [back(), h("h2", {}, "Activity"), h("p", { class: "muted" }, "Everything that happened to your songs, newest first."), out.length ? out : h("p", {}, "Nothing yet."),
      evs.length > V.limit ? h("button", { class: "act", onclick: () => { V.limit += 40; render(); } }, `Show more (${evs.length - V.limit})`) : null];
  }

  function Credits() {
    const T = V.P.totals;
    return [back(), h("h2", {}, "Credits & Release"),
      h("h3", {}, "Flow credits"),
      T.credits ? h("p", {}, `${T.credits} credits recorded.`) : h("p", {}, "No credits recorded yet. FLOWSMITH records them when the Conductor makes a song and Flow shows the cost; songs you make by hand in Flow aren't counted."),
      h("div", { class: "list" }, V.P.albums.filter((A) => A.credits).map((A) => h("div", { class: "box" }, `Album ${A.no}: ${A.credits} credits`))),
      h("h3", {}, "Release"),
      h("div", { class: "list" }, V.P.albums.map((A) => h("div", { class: "box" }, h("div", { class: "t" }, `Album ${A.no ?? ""}: ${A.title}`),
        h("div", {}, A.kept >= A.size ? "Every song kept: ready for release production." : A.made >= A.size ? `All ${A.size} made. Keep or dispose each one; then it's ready for release.` : `${A.size - A.made} still to make.`)))),
      h("p", { class: "muted" }, "Release steps (stores, dates, artwork) live in FLOWSMITH → Prompter → Release. Nothing is ever uploaded or published for you."),
      source.openRelease ? h("button", { class: "act", onclick: () => source.openRelease() }, "Open the release steps") : null];
  }

  function How() {
    const f = V.data?.filer, r = V.data?.remote;
    return [back(), h("h2", {}, "How it works"),
      h("ol", { class: "steps" },
        h("li", {}, h("b", {}, "You make a song in Flow Music"), " (by hand, by talking, or with FLOWSMITH's Conductor)."),
        h("li", {}, h("b", {}, "You download it"), " (MP3 or video). The Conductor downloads by itself."),
        h("li", {}, h("b", {}, "The filer on your computer files it"), " into Desktop › Flow Music Albums › the album › the song › Review. It copies (your download stays put), checks the copy, never overwrites, and writes it in the log."),
        h("li", {}, h("b", {}, "You keep or dispose each take."), " Kept takes move into the song folder with the song's name; disposed ones go to Review › Disposed. Nothing is deleted."),
        h("li", {}, h("b", {}, "This dashboard updates"), " the moment the filer writes anything.")),
      h("h3", {}, "If FLOWSMITH can't tell which song a file is"),
      h("p", {}, "It goes to Flow Music Albums › Unsorted with the reason, and you pick the album and track once. It never guesses."),
      h("h3", {}, "Songs sent from the cloud"),
      h("p", {}, "Once you pair your computer, Claude sessions can send songs to it from anywhere. Your computer calls out to a private relay (no door is opened on it), files them the same way, and each file is sealed so only your computer can open it. If the computer is off, songs wait and arrive when it's back on."),
      h("h3", {}, "Teach the filer your song titles"),
      h("p", {}, "The filer names a download by its title. When you paste or rename songs in FLOWSMITH, send it the list once so it knows them."),
      (source.act || source.message) ? h("button", { class: "act", onclick: () => send("routes", { routes: songList() }, "Song list sent to the filer") }, "Send the song list to the filer") : null,
      h("div", { class: "box" }, h("div", {}, h("b", {}, "Filer: "), f ? (f.on !== false && (Date.now() - new Date(f.heartbeatAt)) / 1000 < 90 ? `on, watching ${(f.watching || []).join(", ") || "Downloads"}` : `off (last seen ${ago(f.heartbeatAt)})`) : "not reporting here"),
        h("div", {}, h("b", {}, "Remote link: "), r?.state || "not set up"))];
  }

  async function act(kind, body, done) {
    if (!source.act || V.busy) return;
    V.busy = true; V.msg = "";
    try { const ok = await source.act(kind, body); V.msg = ok ? "" : "The filer didn't accept that."; if (ok && done) V.flash = done; }
    catch (e) { V.msg = e.message; }
    V.busy = false;
    await refresh();
  }

  function render() {
    if (!V.P) { mount.replaceChildren(h("div", { class: "dash" }, h("p", {}, "Loading your albums…"))); return; }
    const view = { home: Home, albums: Albums, album: Album, songs: Songs, song: Song, activity: Activity, credits: Credits, how: How }[V.section] || Home;
    const flash = V.flash; V.flash = "";
    mount.replaceChildren(h("div", { class: `dash${autoDark ? " auto" : ""}` }, flash ? h("div", { class: "box", role: "status" }, flash) : null, view()));
  }

  return {
    async start() { render(); await refresh(); unsub = source.subscribe ? source.subscribe(() => refresh()) : null; return this; },
    stop() { if (unsub) unsub(); unsub = null; },
    refresh, render, state: V,
  };
}
