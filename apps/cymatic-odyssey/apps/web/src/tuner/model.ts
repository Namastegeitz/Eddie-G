/** Tuner data: target lists (built-in and your own), "send to the water", harmonies and the session log.
 * Everything is kept on this device (localStorage); nothing is uploaded. */
import { A4_DEFAULT, centsBetween, clampA4, JUST_RATIOS, noteOf, TRADITION_BANK } from "@clc/core-audio";
import { wavelengthMm } from "@clc/core-physics";
import { AUDIO } from "@clc/core-safety";
import { styles } from "../data";

export interface Target {
  hz: number;
  name: string;
}
export interface TargetList {
  id: string;
  name: string;
  targets: Target[];
  /** built-in lists can't be edited, only copied */
  builtIn?: boolean;
  /** what kind of numbers these are (Measured / Simulated / Estimated / Tradition) */
  kind?: "Tradition" | "Measured" | "Estimated";
  note?: string;
  claim?: string;
}

export interface LogEntry {
  /** ISO time */
  t: string;
  hz: number;
  note: string;
  /** what was saved: a plain reading or a bowl capture */
  what: "reading" | "bowl";
  target?: string;
  cents?: number;
  partials?: number[];
}

export interface TunerSaved {
  lists: TargetList[];
  activeId: string;
  a4: number;
  log: LogEntry[];
  depthMm: number;
}

export const STORE = "clc-tuner-v1";
export const LOG_MAX = 500;
const round = (v: number, d = 1) => Math.round(v * 10 ** d) / 10 ** d;

export const BUILT_IN: TargetList[] = [
  {
    id: "water",
    name: "Water favourites (the 30 styles)",
    builtIn: true,
    note: "The drive frequency of each style in the Library. Tap one to hear it or send it to the water.",
    targets: [...new Map(styles.map((s) => [round(s.f, 2), { hz: round(s.f, 2), name: s.name }])).values()].sort((a, b) => a.hz - b.hz),
  },
  {
    id: "tradition",
    name: "Tradition frequencies",
    builtIn: true,
    kind: "Tradition",
    claim: "C-SOL-01",
    note: "Popular tradition frequencies. We attach no benefits to these tones.",
    targets: TRADITION_BANK.map((hz) => ({ hz, name: `${hz} Hz` })),
  },
  {
    id: "notes-a",
    name: "Notes A2 to A5 (equal temperament)",
    builtIn: true,
    note: "Follows your reference pitch (440 or 432).",
    targets: [], // filled from the reference pitch by listTargets()
  },
];

/** A list's targets; the notes list is computed from the reference pitch. */
export function listTargets(l: TargetList, a4 = A4_DEFAULT): Target[] {
  if (l.id !== "notes-a") return l.targets;
  const out: Target[] = [];
  for (let midi = 45; midi <= 81; midi++) {
    const hz = clampA4(a4) * Math.pow(2, (midi - 69) / 12);
    out.push({ hz: round(hz, 2), name: noteOf(hz, a4).name });
  }
  return out;
}

export const newId = () => `l${Date.now().toString(36)}${Math.floor(Math.random() * 1e4).toString(36)}`;

export function defaults(): TunerSaved {
  return { lists: [{ id: "mine", name: "My bowls", targets: [] }], activeId: "mine", a4: A4_DEFAULT, log: [], depthMm: 5 };
}

const okTarget = (t: unknown): t is Target =>
  !!t && typeof (t as Target).name === "string" && Number.isFinite((t as Target).hz) && (t as Target).hz > 0 && (t as Target).hz <= 20000;

/** Read saved state, keeping only well-formed parts (a damaged save never breaks the page). */
export function parseSaved(raw: string | null): TunerSaved {
  const d = defaults();
  if (!raw) return d;
  try {
    const o = JSON.parse(raw) as Partial<TunerSaved>;
    const lists = Array.isArray(o.lists)
      ? o.lists
          .filter((l) => l && typeof l.id === "string" && typeof l.name === "string" && Array.isArray(l.targets))
          .map((l) => ({ id: l.id, name: l.name.slice(0, 60), targets: l.targets.filter(okTarget).map((t) => ({ hz: t.hz, name: t.name.slice(0, 60) })) }))
      : d.lists;
    const all = [...BUILT_IN, ...lists];
    return {
      lists,
      activeId: all.some((l) => l.id === o.activeId) ? o.activeId! : lists[0]?.id ?? "water",
      a4: clampA4(Number(o.a4)),
      log: Array.isArray(o.log) ? o.log.filter((e) => e && Number.isFinite(e.hz) && typeof e.t === "string").slice(-LOG_MAX) : [],
      depthMm: Number.isFinite(o.depthMm) ? Math.min(20, Math.max(2, Number(o.depthMm))) : d.depthMm,
    };
  } catch {
    return d;
  }
}

export function nearestTarget(hz: number, targets: Target[]): { target: Target; cents: number } | null {
  let best: { target: Target; cents: number } | null = null;
  for (const t of targets) {
    const c = centsBetween(hz, t.hz);
    if (!best || Math.abs(c) < Math.abs(best.cents)) best = { target: t, cents: c };
  }
  return best;
}

/** One line per target: "213.4 Hz  My bowl". Reads back with parseTargets. */
export const targetsToText = (ts: Target[]) => ts.map((t) => `${round(t.hz, 2)} Hz  ${t.name}`).join("\n");

/** Accepts lines like "213.4 Hz My bowl", "213.4, My bowl" or just "213.4". */
export function parseTargets(text: string): Target[] {
  const out: Target[] = [];
  for (const line of text.split(/\r?\n/)) {
    const m = line.trim().match(/^(\d+(?:[.,]\d+)?)\s*(?:hz)?\s*[,;:\-\t ]*\s*(.*)$/i);
    if (!m) continue;
    const hz = Number(m[1]!.replace(",", "."));
    if (!(hz > 0 && hz <= 20000)) continue;
    out.push({ hz, name: (m[2] || `${round(hz, 2)} Hz`).slice(0, 60) });
  }
  return out;
}

export interface WaterOption {
  hz: number;
  /** octaves moved: -2 = two octaves down */
  octaves: number;
  wavelengthMm: number;
}

/**
 * "Send to the water": the same note moved by whole octaves into the chamber's drive range (5-1440 Hz), with
 * the ripple size each would make (Simulated, from the dispersion relation). The suggestion is the octave
 * whose ripples are nearest 8 mm, a size that is easy to see in a dish.
 */
export function waterOptions(hz: number, depthMm = 5): { options: WaterOption[]; best: WaterOption | null } {
  const [lo, hi] = AUDIO.driveHz;
  const options: WaterOption[] = [];
  if (!(hz > 0)) return { options, best: null };
  let k = Math.ceil(Math.log2(lo / hz) - 1e-9);
  for (; hz * 2 ** k <= hi + 1e-9; k++) {
    const f = hz * 2 ** k;
    if (f >= lo - 1e-9) options.push({ hz: f, octaves: k, wavelengthMm: wavelengthMm(f, depthMm) });
  }
  const best = options.reduce<WaterOption | null>((b, o) => (!b || Math.abs(Math.log(o.wavelengthMm / 8)) < Math.abs(Math.log(b.wavelengthMm / 8)) ? o : b), null);
  return { options, best };
}

/** Pure-interval partners for the Harmony helper, kept inside the listening range. */
export function harmonies(root: number): Array<{ name: string; ratio: string; hz: number }> {
  return JUST_RATIOS.filter((r) => r.p !== r.q)
    .map((r) => ({ name: r.name, ratio: `${r.p}:${r.q}`, hz: (root * r.p) / r.q }))
    .filter((h) => h.hz >= AUDIO.listenHz[0] && h.hz <= AUDIO.listenHz[1]);
}

export function logToText(log: LogEntry[]): string {
  const rows = log.map((e) =>
    [new Date(e.t).toLocaleString(), `${round(e.hz, 2)} Hz`, e.note, e.what === "bowl" ? "bowl" : "reading", e.target ? `${e.target} ${e.cents! >= 0 ? "+" : ""}${round(e.cents!, 0)} cents` : "", e.partials?.length ? `partials ${e.partials.map((p) => round(p, 1)).join(" / ")} Hz` : ""]
      .filter(Boolean)
      .join("  ·  "),
  );
  return ["Light Chamber tuner log", ...rows].join("\n");
}
