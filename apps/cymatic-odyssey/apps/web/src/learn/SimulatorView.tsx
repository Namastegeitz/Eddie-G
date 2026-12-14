import { useEffect, useMemo, useRef, useState } from "react";
import { bowlCandidates, nWaveFold, nWaveLook, PREDICTION_NOTE, predictDrivePattern, waveNumber, wavelengthMm, sigmaWater } from "@clc/core-physics";
import { sceneSwatch } from "@clc/core-light";
import { AUDIO } from "@clc/core-safety";
import { styles } from "../data";
import { chamber } from "../hardware/client";
import { guardian } from "../safety";
import { Simulator, type SimSettings, type SimStats } from "../sim/Simulator";
import { modePeak } from "../sim/field";
import { FreqSlider, Label } from "../ui";

const PALETTES: Record<string, [string, string, string]> = {
  "Warm white": ["#ffe9c4", "#fff6e6", "#ffd9a8"],
  Aurora: ["#7fd4ff", "#b48cff", "#7dffb5"],
  Sunset: ["#ffb36b", "#ff7a9c", "#ffd27a"],
  Ocean: ["#4fb7ff", "#7fe0ff", "#2b6cff"],
};
const seeded = (n: number, seed: number) => Array.from({ length: n }, (_, i) => ((Math.sin((i + 1) * 12.9898 + seed * 78.233) * 43758.5453) % 1 + 1) % 1 * 2 * Math.PI);

function studioDrive(): number[] {
  try {
    const s = JSON.parse(localStorage.getItem("clc-studio-v1") || "null") as { layers?: Array<{ bus: string; mute?: boolean; carrierHz: number }> } | null;
    return (s?.layers ?? []).filter((l) => l.bus !== "listen" && !l.mute).map((l) => l.carrierHz).filter((f) => f >= AUDIO.driveHz[0] && f <= AUDIO.driveHz[1]);
  } catch {
    return [];
  }
}

export function SimulatorView({ initialHz = 36 }: { initialHz?: number }) {
  const canvas = useRef<HTMLCanvasElement>(null);
  const stage = useRef<HTMLDivElement>(null);
  const sim = useRef<Simulator | null>(null);
  const [driveHz, setDriveHz] = useState(initialHz);
  const [depthMm, setDepthMm] = useState(5);
  const [diaMm, setDiaMm] = useState(150);
  const [tempC, setTempC] = useState(20);
  const [source, setSource] = useState<"bowl" | "nwave">("bowl");
  const [N, setN] = useState(6);
  const [view, setView] = useState<"reflect" | "project">("project");
  const [steep, setSteep] = useState(0.18);
  const [ringDeg, setRingDeg] = useState(12);
  const [focus, setFocus] = useState(1.4);
  const [pal, setPal] = useState("Aurora");
  const [motionHz, setMotionHz] = useState(0.2);
  const [zoom, setZoom] = useState(1);
  const [picked, setPicked] = useState<number[]>([0]);
  const [seed, setSeed] = useState(1);
  const [stats, setStats] = useState<SimStats | null>(null);
  const [projection, setProjection] = useState(false);
  const [note, setNote] = useState("");

  const R = diaMm / 2;
  const bowl = useMemo(() => bowlCandidates(driveHz, { radiusMm: R, depthMm, tempC, tolerance: 0.03 }), [driveHz, R, depthMm, tempC]);
  const cands = bowl.candidates.slice(0, 12);
  const kR = waveNumber(driveHz / 2, depthMm / 1000, sigmaWater(tempC)) * (R / 1000);
  const lam = wavelengthMm(driveHz, depthMm, { tempC });
  const [ringScene, setRingScene] = useState(chamber.state.scene);
  useEffect(() => chamber.subscribe((st) => setRingScene(st.scene)), []);
  const palette = (pal === "chamber" && ringScene ? sceneSwatch(ringScene) : null) ?? PALETTES[pal] ?? (styles.find((s) => s.id === pal)?.pal as [string, string, string]) ?? PALETTES.Aurora!;
  // each mode scaled to the same peak height (higher orders peak well below 1)
  const modes = picked.filter((i) => i < cands.length).slice(0, 4).map((i, k) => ({ n: cands[i]!.n, jp: cands[i]!.jp, amp: (k === 0 ? 1 : 0.7) / modePeak(cands[i]!.n, cands[i]!.jp), phase: seeded(4, seed)[k]! }));
  const settings: SimSettings = {
    source, view, N, k: kR, phases: seeded(12, seed), modes: modes.length ? modes : [{ n: 0, jp: 3.8317, amp: 1, phase: 0 }],
    steep, ringAngleDeg: ringDeg, focus, palette, motionHz, zoom, projection,
  };
  const pxPerWave = ((canvas.current?.clientWidth ?? 400) * zoom) / Math.max(1, bowl.ringsAcross);

  useEffect(() => {
    const cv = canvas.current;
    if (!cv) return;
    const s = new Simulator(cv, settings, guardian);
    s.onStats = setStats;
    s.start();
    sim.current = s;
    const vis = () => (document.hidden ? s.stop() : s.start());
    document.addEventListener("visibilitychange", vis);
    return () => {
      document.removeEventListener("visibilitychange", vis);
      s.dispose();
      sim.current = null;
    };
    // the simulator is created once; later changes go through update()
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);
  useEffect(() => {
    sim.current?.update(settings);
  });
  useEffect(() => {
    const on = () => setProjection(document.fullscreenElement === stage.current);
    document.addEventListener("fullscreenchange", on);
    return () => document.removeEventListener("fullscreenchange", on);
  }, []);
  useEffect(() => setPicked([0]), [driveHz, diaMm, depthMm, tempC]);

  const useStudio = () => {
    const d = studioDrive();
    if (!d.length) {
      setNote("No drive layers in the Tone Studio yet. Add a tone on the drive bus there first.");
      return;
    }
    setDriveHz(Math.round(d[0]! * 10) / 10);
    if (d.length >= 2) {
      const p = predictDrivePattern(d.slice(0, 2), { depthMm, diameterMm: diaMm });
      const fold = p?.fold ?? 14;
      setSource("nwave");
      setN(fold % 2 === 0 ? Math.min(12, fold) : 7);
      setNote(`From your Studio: ${d.slice(0, 2).map((f) => f.toFixed(1)).join(" + ")} Hz → ${p?.look ?? "quasi-periodic"} (Estimated). Shown as an N-wave pattern.`);
    } else {
      setSource("bowl");
      setNote(`From your Studio: drive ${d[0]!.toFixed(1)} Hz.`);
    }
  };
  const fullscreen = async () => {
    try {
      if (document.fullscreenElement) await document.exitFullscreen();
      else await stage.current?.requestFullscreen();
    } catch {
      /* not allowed here */
    }
  };

  return (
    <div className="simview">
      <div className="sim-stage" ref={stage}>
        <canvas ref={canvas} className="sim-canvas" aria-label="Simulated water surface" />
        <span className="simmark">SIMULATION</span>
        {projection && <p className="proj-warn">Projection mode: contrast is capped. High-contrast rings and stripes can be uncomfortable for some people; stop if it bothers anyone.</p>}
        <button className="btn sim-fs" onClick={fullscreen}>{projection ? "Exit full screen" : "Full screen"}</button>
      </div>
      <div className="sim-side">
        <p className="fine sim-stats" role="status">
          {stats ? `${stats.backend === "webgl2" ? "WebGL2" : "CPU"} · quality ${stats.tierLabel} · ${stats.fps.toFixed(0)} fps` : "Starting…"} · {stats && stats.shownHz === 0 ? "motion paused (your reduced-motion setting)" : `time slowed down: the real water moves at ${(driveHz / 2).toFixed(1)} Hz; here it breathes ${stats ? (stats.shownHz / 2).toFixed(2) : motionHz.toFixed(2)} times a second`}
        </p>
        <div className="chips" role="group" aria-label="What to show">
          <button className={`chip ${source === "bowl" ? "on" : ""}`} aria-pressed={source === "bowl"} onClick={() => setSource("bowl")}>Bowl modes</button>
          <button className={`chip ${source === "nwave" ? "on" : ""}`} aria-pressed={source === "nwave"} onClick={() => setSource("nwave")}>N-wave pattern</button>
          <button className={`chip ${view === "project" ? "on" : ""}`} aria-pressed={view === "project"} onClick={() => setView("project")}>On the wall</button>
          <button className={`chip ${view === "reflect" ? "on" : ""}`} aria-pressed={view === "reflect"} onClick={() => setView("reflect")}>Camera above, LED ring</button>
        </div>
        <div className="layer-grid">
          <FreqSlider label="Drive" value={driveHz} onChange={setDriveHz} />
          <Slider label="Water depth" unit="mm" min={2} max={30} step={0.5} value={depthMm} set={setDepthMm} />
          <Slider label="Bowl diameter" unit="mm" min={60} max={300} step={1} value={diaMm} set={setDiaMm} />
          <Slider label="Water temperature" unit="°C" min={0} max={40} step={1} value={tempC} set={setTempC} />
          {source === "nwave" && <Slider label="N (number of waves)" min={2} max={12} step={1} value={N} set={setN} />}
          <Slider label="Wave steepness" min={0.04} max={0.4} step={0.01} value={steep} set={setSteep} />
          {view === "project" ? <Slider label="Wall distance (focus)" min={0.3} max={3} step={0.05} value={focus} set={setFocus} /> : <Slider label="LED ring angle" unit="°" min={4} max={30} step={1} value={ringDeg} set={setRingDeg} />}
          <Slider label="Zoom" unit="×" min={1} max={6} step={0.25} value={zoom} set={setZoom} />
          <Slider label="Breathing" unit="Hz" min={0.05} max={0.5} step={0.05} value={motionHz} set={setMotionHz} />
          <label className="sel"><span>Light colours</span>
            <select value={pal} onChange={(e) => setPal(e.target.value)}>
              {Object.keys(PALETTES).map((p) => <option key={p}>{p}</option>)}
              {ringScene && <option value="chamber">My chamber's LED ring (last scene sent)</option>}
              <optgroup label="Style palettes">{styles.map((s) => <option key={s.id} value={s.id}>{s.id} {s.name}</option>)}</optgroup>
            </select>
          </label>
        </div>
        <div className="cta">
          <button className="btn" onClick={useStudio}>Use my Studio drive</button>
          <button className="btn" onClick={() => setSeed((s) => s + 1)}>New phases</button>
        </div>
        {note && <p className="fine" role="status">{note}</p>}
        <table className="kv">
          <tbody>
            <tr><th>Water answers at</th><td>{(driveHz / 2).toFixed(1)} Hz <Label kind="Estimated" /></td></tr>
            <tr><th>Wavelength</th><td>{lam.toFixed(1)} mm <Label kind="Estimated" /></td></tr>
            <tr><th>Rings across the bowl</th><td>about {Math.round(bowl.ringsAcross)} <Label kind="Estimated" /></td></tr>
            {source === "nwave" && <tr><th>N-wave look</th><td>{nWaveLook(N)} ({nWaveFold(N)}-fold)</td></tr>}
          </tbody>
        </table>
        {pxPerWave < 7 && <p className="guard-note lim">At this frequency the ripples are finer than the screen can draw. Zoom in to see them.</p>}
        {source === "bowl" && (
          <>
            <h3>Candidate bowl patterns <Label kind="Estimated" /></h3>
            {cands.length === 0 ? (
              <p className="fine">No bowl mode within 3 % of this frequency; try a nearby drive.</p>
            ) : (
              <div className="chips">
                {cands.map((c, i) => (
                  <button key={`${c.n}-${c.m}`} className={`chip ${picked.includes(i) ? "on" : ""}`} aria-pressed={picked.includes(i)}
                    onClick={() => setPicked((p) => (p.includes(i) ? (p.length > 1 ? p.filter((x) => x !== i) : p) : [...p, i].slice(-4)))}>
                    {c.n === 0 ? "rings" : `${c.n} petal${c.n === 1 ? "" : "s"}`} · {c.m} {c.m === 1 ? "ring" : "rings"} · {c.driveHz.toFixed(1)} Hz
                  </button>
                ))}
              </div>
            )}
            <p className="fine">{PREDICTION_NOTE} Tap up to four to see them together.</p>
          </>
        )}
      </div>
    </div>
  );
}

function Slider({ label, unit, min, max, step, value, set }: { label: string; unit?: string; min: number; max: number; step: number; value: number; set: (v: number) => void }) {
  return (
    <label className="num">
      <span>{label}</span>
      <span className="num-row">
        <input type="range" min={min} max={max} step={step} value={value} onChange={(e) => set(+e.target.value)} aria-label={label} />
        <small>{value}{unit ? ` ${unit}` : ""}</small>
      </span>
    </label>
  );
}
