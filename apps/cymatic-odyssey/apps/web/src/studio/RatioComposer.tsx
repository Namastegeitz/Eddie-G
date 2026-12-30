import { useMemo, useState } from "react";
import { beatRates, chordLayers, chordName, etFrequency, JUST_RATIOS, noteOf, type Layer } from "@clc/core-audio";
import { PREDICTION_NOTE, predictDrivePattern } from "@clc/core-physics";
import { AUDIO } from "@clc/core-safety";
import { Label } from "../ui";
import { Lissajous } from "./Lissajous";

type System = "just" | "equal" | "harmonic";

/** Ratio Composer (spec 4.7): chords by just ratio, equal temperament or the harmonic series. */
export function RatioComposer({ a4, onUse }: { a4: number; onUse: (layers: Layer[]) => void }) {
  const [system, setSystem] = useState<System>("just");
  const [root, setRoot] = useState(200);
  const [picked, setPicked] = useState<number[]>([2, 4]); // indexes into JUST_RATIOS (5/4, 3/2)
  const [semis, setSemis] = useState<number[]>([4, 7]);
  const [harm, setHarm] = useState<number[]>([2, 3]);
  const [pair, setPair] = useState<[number, number]>([0, 1]);
  const [depth, setDepth] = useState(5);

  const ratios = useMemo(() => {
    if (system === "just") return picked.map((i) => ({ p: JUST_RATIOS[i]!.p, q: JUST_RATIOS[i]!.q }));
    if (system === "harmonic") return harm.map((n) => ({ p: n, q: 1 }));
    return [];
  }, [system, picked, harm]);
  const freqs = useMemo(() => {
    if (system === "equal") {
      const rootMidi = noteOf(root, a4).midi;
      return [etFrequency(rootMidi, a4), ...semis.map((s) => etFrequency(rootMidi + s, a4))];
    }
    return [root, ...ratios.filter((r) => !(r.p === 1 && r.q === 1)).map((r) => (root * r.p) / r.q)];
  }, [system, root, ratios, semis, a4]);
  const name = chordName(freqs, a4);
  const beats = beatRates(freqs).slice(0, 6);
  const [i, j] = [Math.min(pair[0], freqs.length - 1), Math.min(pair[1], freqs.length - 1)];
  // the water takes the drive range (5-1440 Hz): move the chord down whole octaves until it fits (ratios, and so the pattern, stay the same)
  const top = Math.max(...freqs, 0);
  const octaves = top > AUDIO.driveHz[1] ? Math.ceil(Math.log2(top / AUDIO.driveHz[1])) : 0;
  const driveFreqs = freqs.map((f) => f / 2 ** octaves);
  const driveOk = driveFreqs.length > 0 && Math.min(...driveFreqs) >= 5;
  const pred = driveOk ? predictDrivePattern(driveFreqs.slice(0, 2), { depthMm: depth, diameterMm: 150 }) : null;

  const toggle = (arr: number[], v: number, set: (a: number[]) => void) => set(arr.includes(v) ? arr.filter((x) => x !== v) : [...arr, v].sort((a, b) => a - b));
  const use = (bus: Layer["bus"]) => {
    const shift = bus === "drive" ? 2 ** octaves : 1;
    if (system === "equal") {
      const rootMidi = noteOf(root, a4).midi;
      const base = etFrequency(rootMidi, a4) / shift;
      onUse(chordLayers(base, semis.map((s) => ({ p: Math.pow(2, s / 12), q: 1 })), bus).map((l, k) => (k === 0 ? l : { ...l, label: `${noteOf(l.carrierHz, a4).name} (ET)` })));
    } else onUse(chordLayers(root / shift, ratios, bus));
  };

  return (
    <section className="card composer" aria-labelledby="rc-h">
      <h2 id="rc-h">Ratio Composer</h2>
      <div className="chips" role="group" aria-label="Tuning system">
        {(["just", "equal", "harmonic"] as System[]).map((s) => (
          <button key={s} className={`chip ${system === s ? "on" : ""}`} aria-pressed={system === s} onClick={() => setSystem(s)}>
            {s === "just" ? "Just ratios" : s === "equal" ? `Equal temperament (A4 = ${a4} Hz)` : "Harmonic series"}
          </button>
        ))}
      </div>
      <label className="num">
        <span>Root</span>
        <span className="num-row">
          <input type="range" min={20} max={1000} step={0.5} value={root} onChange={(e) => setRoot(+e.target.value)} aria-label="Root frequency" />
          <input type="number" min={5} max={2000} step={0.1} value={root} onChange={(e) => e.target.value !== "" && setRoot(+e.target.value)} aria-label="Root frequency value" />
          <small>Hz · {noteOf(root, a4).name} {noteOf(root, a4).cents >= 0 ? "+" : ""}{noteOf(root, a4).cents}¢</small>
        </span>
      </label>
      <div className="chips" role="group" aria-label="Intervals">
        {system === "just" && JUST_RATIOS.map((r, k) => k > 0 && (
          <button key={k} className={`chip ${picked.includes(k) ? "on" : ""}`} aria-pressed={picked.includes(k)} onClick={() => toggle(picked, k, setPicked)}>{r.p}/{r.q} {r.name}</button>
        ))}
        {system === "equal" && Array.from({ length: 12 }, (_, s) => s + 1).map((s) => (
          <button key={s} className={`chip ${semis.includes(s) ? "on" : ""}`} aria-pressed={semis.includes(s)} onClick={() => toggle(semis, s, setSemis)}>+{s} st</button>
        ))}
        {system === "harmonic" && [2, 3, 4, 5, 6, 7, 8].map((n) => (
          <button key={n} className={`chip ${harm.includes(n) ? "on" : ""}`} aria-pressed={harm.includes(n)} onClick={() => toggle(harm, n, setHarm)}>{n} × f₀</button>
        ))}
      </div>
      <div className="composer-out">
        <div>
          <p className="chord">{name || "Pick some intervals"}</p>
          <ol className="tones">
            {freqs.map((f, k) => (
              <li key={k}><b>{f.toFixed(2)} Hz</b> <span className="fine">{noteOf(f, a4).name} {noteOf(f, a4).cents >= 0 ? "+" : ""}{noteOf(f, a4).cents}¢</span></li>
            ))}
          </ol>
          {beats.length > 0 && (
            <>
              <h3>Beats between near-unison partials</h3>
              <ul className="beats">
                {beats.map((b, k) => (
                  <li key={k}>{b.n}×{freqs[b.i]!.toFixed(1)} vs {b.m}×{freqs[b.j]!.toFixed(1)}: <b>{b.hz.toFixed(2)} Hz</b></li>
                ))}
              </ul>
            </>
          )}
          <div className="cta">
            <button className="btn primary" onClick={() => use("listen")} disabled={freqs.length === 0}>Play as listen layers</button>
            <button className="btn" onClick={() => use("drive")} disabled={!driveOk}>Send to the drive bus{octaves ? ` (${octaves} octave${octaves > 1 ? "s" : ""} down)` : ""}</button>
          </div>
          {octaves > 0 && driveOk && <p className="fine">The drive range is {AUDIO.driveHz[0]}-{AUDIO.driveHz[1]} Hz, so the drive bus gets this chord {octaves} octave{octaves > 1 ? "s" : ""} lower: {driveFreqs.map((f) => f.toFixed(1)).join(", ")} Hz.</p>}
        </div>
        {freqs.length >= 2 && (
          <div className="liss-box">
            <Lissajous fa={freqs[i]!} fb={freqs[j]!} />
            <label className="sel"><span>Figure of</span>
              <select value={`${i},${j}`} onChange={(e) => setPair(e.target.value.split(",").map(Number) as [number, number])}>
                {freqs.flatMap((_, a) => freqs.map((__, b) => (b > a ? <option key={`${a},${b}`} value={`${a},${b}`}>{freqs[a]!.toFixed(1)} Hz × {freqs[b]!.toFixed(1)} Hz</option> : null)))}
              </select>
            </label>
          </div>
        )}
      </div>
      {pred && (
        <div className="predict">
          <h3>Predicted water pattern (drive {driveFreqs.slice(0, 2).map((f) => f.toFixed(1)).join(" + ")} Hz) <Label kind="Estimated" /></h3>
          <p>
            <b>{pred.look}</b>{pred.fold ? ` · ${pred.fold}-fold` : ""}{pred.experimental ? " · experimental" : ""}. Water answers at {pred.waterHz.toFixed(1)} Hz, wavelength {pred.wavelengthMm.toFixed(1)} mm at{" "}
            <select value={depth} onChange={(e) => setDepth(+e.target.value)} aria-label="Water depth">
              {[3, 5, 8, 10, 20].map((d) => <option key={d} value={d}>{d} mm</option>)}
            </select>{" "}
            depth, about {Math.round(pred.ringsAcross)} rings across a 150 mm dish.
          </p>
          <p className="fine">{pred.basis}. {PREDICTION_NOTE}</p>
        </div>
      )}
    </section>
  );
}
