// Checks for the Resonara Studio bridge (assets/js/resonara.js) and split list storage (store.js).
import { readFileSync } from "node:fs";
import * as E from "../assets/js/engine.js";
import { toSongBrief, lyricsBySection, libraryZip, flowPromptsZip, readPromptFiles } from "../assets/js/resonara.js";
import { unzip, zipStore } from "../assets/js/stems.js";
import { putList, getList } from "../assets/js/store.js";

let pass = 0, fail = 0;
const ok = (c, n) => { if (c) pass++; else { fail++; console.log("  FAIL", n); } };
const load = (f) => JSON.parse(readFileSync(new URL("../data/" + f, import.meta.url)));
const C = E.makeCatalog(["chips-sound.json", "chips-instruments.json", "chips-voice-mix.json"].map(load));
const B = load("transitions.json");
const dec = (u8) => new TextDecoder().decode(u8);

// Song Brief contract (Resonara build prompt, section 4)
const KEYS = ["title", "genre", "subgenre", "mood", "era", "bpm", "key", "time_signature", "duration_s", "language", "vocals", "instrumentation", "production", "mix_notes", "structure", "avoid", "images", "reference_audio", "parent_song_id", "taste_hints", "engine"];
const st = { ...E.blankState(), chips: ["g-boom-bap", "er-1990s", "mo-nostalgic", "dr-sp1200", "kb-rhodes", "ba-upright", "vo-male-baritone", "pr-vinyl-crackle"], bpm: 88, key: "F minor", length: "2m", language: "Spanish" };
const lyrics = "Lyrics:\n[Verse 1]\nline one\nline two\n\n[Chorus]\nhook line\n[Bridge]\nbridge line";
const b = toSongBrief({ title: "Last Train", prompt: "the prompt", lyrics, state: st, parentId: "s-parent" }, C, B);
ok(KEYS.every((k) => k in b), "brief has every contract field: missing " + KEYS.filter((k) => !(k in b)));
ok(b.genre === "Boom bap" && b.subgenre === "1990s" && b.era === "1990s" && b.mood.includes("Nostalgic"), "genre, era, mood");
ok(b.bpm === 88 && b.key === "F minor" && b.time_signature === "4/4" && b.duration_s === 120 && b.language === "es", "tempo, key, meter, length, language code");
ok(b.vocals.mode === "lead" && /baritone/i.test(b.vocals.description), "vocals: lead + description");
ok(["SP-1200", "Rhodes", "Upright"].every((w) => b.instrumentation.some((x) => x.includes(w))) && /vinyl/i.test(b.production), "instrumentation and production");
ok(b.structure[0].section === "Intro" && b.structure[0].start === "0:00" && /^\d:\d\d$/.test(b.structure[1].end), "structure timed in m:ss");
ok(b.structure.find((s) => s.section === "Verse 1").lyrics === "line one\nline two" && b.structure.find((s) => s.section === "Chorus").lyrics === "hook line", "lyrics land in their sections");
ok(b.structure.some((s) => s.section === "Bridge" && s.lyrics === "bridge line" && s.start === null), "lyrics for a section the form lacks are appended");
ok(b.parent_song_id === "s-parent" && b.engine === "auto" && Array.isArray(b.avoid) && b.reference_audio === null, "parent link and defaults");
ok(b.x_flowsmith.prompt === "the prompt", "FLOWSMITH's own prompt rides along under x_flowsmith");
const inst = toSongBrief({ title: "I", prompt: "p", lyrics, state: { ...st, chips: [...st.chips, "vo-instrumental"], vocals: "instrumental" } }, C, B);
ok(inst.vocals.mode === "instrumental" && inst.structure.every((s) => s.lyrics === null), "instrumental: no lyrics placed");
const j = toSongBrief({ title: "J", prompt: "p", state: { ...E.blankState(), chips: ["g-lofi-hiphop", "g-trap"], mode: "journey", length: "full" } }, C, B);
ok(j.structure.map((s) => s.section).join() === "Lo-fi hip-hop,Transition,Trap" && /double up/.test(j.structure[1].direction), "journey songs export their genre sections and transition");
ok(Object.keys(lyricsBySection("no tags here\nsecond line"))[0] === "Verse 1", "untagged lyrics become Verse 1");

// Resonara library layout
const lib = await unzip(new Uint8Array(await libraryZip([{ folder: "01 Opener", prompt: "p1", lyrics: "", brief: b }, { folder: "01 Opener", prompt: "p2", lyrics: "Lyrics:\nx", brief: b }], "Night Bus").arrayBuffer()));
const names = lib.map((e) => e.name);
ok(names.includes("Night Bus/01 Opener/prompt.txt") && names.includes("Night Bus/01 Opener/brief.json") && names.includes("Night Bus/01 Opener (2)/lyrics.txt"), "library zip: one folder per song, duplicates kept apart: " + names.join(" | "));
ok(JSON.parse(dec(lib.find((e) => e.name.endsWith("01 Opener/brief.json")).data)).title === "Last Train", "brief.json inside the zip parses");

// FLOW MUSIC prompts folder: export then import
const fz = flowPromptsZip([{ group: "Boom bap", title: "Last Train", text: "prompt A" }, { group: "Boom bap", title: "Last Train", text: "prompt B" }, { group: "Afrobeats", title: "Sunset: Lagos?", text: "prompt C" }]);
const fe = await unzip(new Uint8Array(await fz.arrayBuffer()));
ok(fe.map((e) => e.name).join() === "FLOW MUSIC prompts/01 Afrobeats/Sunset Lagos.txt,FLOW MUSIC prompts/02 Boom bap/Last Train.txt,FLOW MUSIC prompts/02 Boom bap/Last Train (2).txt", "export: numbered subfolders, safe file names: " + fe.map((e) => e.name));
const asFile = (name, bytes, rel = "") => ({ name, webkitRelativePath: rel, arrayBuffer: async () => bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength) });
const back = await readPromptFiles([asFile("FLOW MUSIC prompts.zip", new Uint8Array(await fz.arrayBuffer()))]);
ok(back.length === 3 && back[0].group === "01 Afrobeats" && back[1].title === "Last Train" && back[1].text === "prompt A", "import from the zip: groups and titles");
const enc = (s) => new TextEncoder().encode(s);
const picked = await readPromptFiles([
  asFile("2.txt", enc("\uFEFFsecond\r\nline"), "FLOW MUSIC prompts/03 Boom bap/2.txt"),
  asFile("10.txt", enc("tenth"), "FLOW MUSIC prompts/03 Boom bap/10.txt"),
  asFile("cover.png", new Uint8Array([1, 2]), "FLOW MUSIC prompts/03 Boom bap/cover.png"),
  asFile("empty.txt", enc("   "), "FLOW MUSIC prompts/03 Boom bap/empty.txt"),
]);
ok(picked.length === 2 && picked[0].title === "2" && picked[1].title === "10" && picked[0].text === "second\nline" && picked[0].group === "03 Boom bap", "folder pick: natural order, BOM/CRLF cleaned, non-text and empty skipped");
const loose = await readPromptFiles([asFile("idea.txt", enc("loose prompt"))]);
ok(loose[0].group === "Imported" && loose[0].title === "idea", "loose .txt files land in Imported");

// lists split across documents stay under the per-document limit and read back whole
const docs = new Map();
const fake = { putDoc: async (n, o) => { docs.set(n, JSON.parse(JSON.stringify(o))); }, getDoc: async (n, d) => (docs.has(n) ? docs.get(n) : d) };
const many = Array.from({ length: 1200 }, (_, i) => ({ id: "p" + i, title: "t" + i, text: "x".repeat(400) }));
await putList(fake, "snippets", many);
ok([...docs.values()].every((d) => JSON.stringify(d).length < 200000) && docs.size > 1, `1200 prompts split into ${docs.size} documents, each under 200 KB`);
ok((await getList(fake, "snippets")).items.length === 1200, "and read back whole");
docs.clear(); docs.set("snippets", { items: [{ id: "old" }] });
ok((await getList(fake, "snippets")).items[0].id === "old", "older single-document snippets still load");
void zipStore;

console.log(`resonara: ${pass} passed, ${fail} failed`);
process.exit(fail ? 1 : 0);
