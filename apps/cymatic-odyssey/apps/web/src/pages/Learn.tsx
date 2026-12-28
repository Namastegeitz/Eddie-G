import { useMemo, useState, type ReactNode } from "react";
import { claimsRegister, isUsable } from "@clc/content";
import {
  besselJ, bowlCandidates, chladniSeries, circularPlate, fitChladniC, nWave, PREDICTION_NOTE, squarePlate, symmetryMap, wavelengthMm,
} from "@clc/core-physics";
import { DispersionChart } from "../learn/DispersionChart";
import { SimulatorView } from "../learn/SimulatorView";
import { FieldThumb } from "../learn/Thumb";
import { RoseSvg, StarSvg } from "../learn/shapes";
import { href, parseHash } from "../router";
import { AUDIO } from "@clc/core-safety";
import { FreqSlider, Label, PageHead } from "../ui";

const TOPICS = [
  { id: "simulator", title: "Water simulator", text: "Bowl modes and N-wave patterns on a simulated dish: on the wall or under an LED ring." },
  { id: "dispersion", title: "How big are the ripples?", text: "The dispersion relation: frequency, depth and surface tension set the wavelength." },
  { id: "bowl", title: "Bowl modes", text: "Why a round dish makes stars: Bessel functions, petals and rings." },
  { id: "chladni", title: "Chladni's law", text: "Sand on a vibrating plate, and the rule that predicts its pictures." },
  { id: "symmetry", title: "Symmetry Map", text: "The same n-fold symmetry in star polygons, roses, bowls, waves and plates." },
  { id: "beats", title: "Binaural vs monaural", text: "Two ways to make a beat, and why one needs headphones." },
  { id: "science", title: "What the science says", text: "Every claim we make or refuse to make, with its evidence grade." },
] as const;

export function LearnPage({ topic }: { topic?: string }) {
  if (topic === "simulator") {
    // deep link from the Tuner: #/learn/simulator?f=53.35
    const f = Number(parseHash(location.hash).query.get("f"));
    const ok = Number.isFinite(f) && f >= AUDIO.driveHz[0] && f <= AUDIO.driveHz[1];
    return <Sub title="Water simulator" kicker="Learn · Simulator"><SimulatorView key={ok ? f : 0} initialHz={ok ? f : undefined} /></Sub>;
  }
  if (topic === "dispersion") return <Dispersion />;
  if (topic === "bowl") return <BowlModes />;
  if (topic === "chladni") return <Chladni />;
  if (topic === "symmetry") return <SymmetryMapPage />;
  if (topic === "beats") return <Beats />;
  if (topic === "science") return <Science />;
  return (
    <div className="page">
      <PageHead kicker="Learn" title="The physics you can watch" sub="Interactive pages on how sound shapes water and light. Every picture here is a simulation from standard physics; your own bowl is the final word." />
      <div className="learn-grid">
        {TOPICS.map((t) => (
          <a key={t.id} className="tile" href={href(`learn/${t.id}`)}>
            <b>{t.title}</b>
            <span>{t.text}</span>
          </a>
        ))}
      </div>
    </div>
  );
}

function Sub({ title, kicker, sub, children }: { title: string; kicker: string; sub?: string; children: ReactNode }) {
  return (
    <div className="page">
      <PageHead back={{ href: href("learn"), label: "Learn" }} kicker={kicker} title={title} sub={sub} />
      {children}
    </div>
  );
}

function Num({ label, unit, min, max, step, value, set }: { label: string; unit?: string; min: number; max: number; step: number; value: number; set: (v: number) => void }) {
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

const FIXTURES: Array<[number, number, number]> = [[10, 55.5, 66.2], [20, 23.6, 23.7], [30, 15.5, 15.5], [40, 11.9, 11.9], [60, 8.6, 8.6], [80, 6.9, 6.9], [100, 5.9, 5.9], [150, 4.4, 4.4], [200, 3.6, 3.6]];

function Dispersion() {
  const [f, setF] = useState(40);
  const [d, setD] = useState(5);
  return (
    <Sub kicker="Learn · Dispersion" title="How big are the ripples?" sub="Shake the dish at f and the water answers at f/2 (Faraday waves). Gravity, surface tension and depth decide how long each ripple is.">
      <div className="card">
        <p className="formula">ω² = (g·k + (σ/ρ)·k³) · tanh(k·h), &nbsp; λ = 2π/k</p>
        <div className="layer-grid">
          <FreqSlider label="Drive" value={f} onChange={setF} />
          <Num label="Depth" unit="mm" min={2} max={30} step={0.5} value={d} set={setD} />
        </div>
        <p className="big-readout">λ = {wavelengthMm(f, d).toFixed(1)} mm <Label kind="Estimated" /> · water at {f / 2} Hz · about {Math.round(150 / wavelengthMm(f, d))} rings across a 150 mm dish</p>
        <DispersionChart driveHz={f} depthMm={d} />
      </div>
      <details className="more-dl">
        <summary>The reference table (spec 5.2, Simulated, 20 °C)</summary>
        <table className="caps">
          <thead><tr><th>Drive Hz</th><th>Water Hz</th><th>λ at 10 mm</th><th>λ at 30 mm</th><th>this app (10 / 30 mm)</th></tr></thead>
          <tbody>
            {FIXTURES.map(([dh, l10, l30]) => (
              <tr key={dh}><td>{dh}</td><td>{dh / 2}</td><td>{l10} mm</td><td>{l30} mm</td><td>{wavelengthMm(dh, 10).toFixed(1)} / {wavelengthMm(dh, 30).toFixed(1)} mm</td></tr>
            ))}
          </tbody>
        </table>
      </details>
    </Sub>
  );
}

function BowlModes() {
  const [f, setF] = useState(40);
  const [dia, setDia] = useState(150);
  const [d, setD] = useState(5);
  const { candidates, ringsAcross } = useMemo(() => bowlCandidates(f, { radiusMm: dia / 2, depthMm: d }), [f, dia, d]);
  return (
    <Sub kicker="Learn · Bowl modes" title="Why a round dish makes stars" sub="In a round dish the waves settle into shapes J_n(k·r)·cos(nθ): n petals around, rings outward. The dish's wall picks which shapes fit.">
      <div className="card">
        <p className="formula">η(r, θ) = J_n(k_nm·r) · cos(nθ), &nbsp; k_nm = j′_n,m / R</p>
        <div className="layer-grid">
          <Num label="Drive" unit="Hz" min={5} max={120} step={0.5} value={f} set={setF} />
          <Num label="Dish diameter" unit="mm" min={60} max={300} step={1} value={dia} set={setDia} />
          <Num label="Depth" unit="mm" min={2} max={30} step={0.5} value={d} set={setD} />
        </div>
        <p className="big-readout">About {Math.round(ringsAcross)} rings across <Label kind="Estimated" /> · {candidates.length} candidate pattern{candidates.length === 1 ? "" : "s"} within 3 %</p>
        <div className="thumbs">
          {candidates.slice(0, 8).map((c) => (
            <figure key={`${c.n}-${c.m}`} className="thumb-fig">
              <FieldThumb fn={(x, y) => besselJ(c.n, c.jp * Math.hypot(x, y)) * Math.cos(c.n * Math.atan2(y, x))} label={`bowl mode with ${c.n} petals and ${c.m} rings (simulation)`} />
              <figcaption><b>{c.n === 0 ? "rings only" : `${c.n} petal${c.n === 1 ? "" : "s"}`}</b>, {c.m} ring{c.m === 1 ? "" : "s"}<br /><small>exact at {c.driveHz.toFixed(1)} Hz</small></figcaption>
            </figure>
          ))}
        </div>
        <p className="fine">Pictures are SIMULATIONS. {PREDICTION_NOTE}</p>
        <a className="btn" href={href("learn/simulator")}>Open the simulator</a>
      </div>
    </Sub>
  );
}

function Chladni() {
  const [fm, setFm] = useState(400);
  const [m0, setM0] = useState(2);
  const [n0, setN0] = useState(1);
  const [p, setP] = useState(2);
  const C = fitChladniC(fm, m0, n0, p);
  const series = chladniSeries(C, p, 6, 3).slice(0, 12);
  const pairs: Array<[number, number, 1 | -1]> = [[1, 2, 1], [1, 3, -1], [2, 3, 1], [1, 4, 1], [3, 5, -1], [2, 5, 1]];
  return (
    <Sub kicker="Learn · Chladni" title="Chladni's law" sub="A plate (or the dish itself) rings in patterns of nodal diameters and circles. Chladni found a simple rule for their pitch.">
      <div className="card">
        <p className="formula">f = C · (m + 2n)^p &nbsp; (m nodal diameters, n nodal circles; p ≈ 2 for flat round plates, 1.4-2.4 for bells and cymbals)</p>
        <p className="fine">Measure one pattern, and the rule predicts the rest:</p>
        <div className="layer-grid">
          <Num label="Measured frequency" unit="Hz" min={50} max={2000} step={1} value={fm} set={setFm} />
          <Num label="Its nodal diameters m" min={0} max={8} step={1} value={m0} set={setM0} />
          <Num label="Its nodal circles n" min={0} max={4} step={1} value={n0} set={setN0} />
          <Num label="Exponent p" min={1.4} max={2.4} step={0.05} value={p} set={setP} />
        </div>
        <table className="caps">
          <thead><tr><th>Diameters m</th><th>Circles n</th><th>Predicted <Label kind="Estimated" /></th><th>Picture</th></tr></thead>
          <tbody>
            {series.slice(0, 6).map((s) => (
              <tr key={`${s.m}-${s.n}`}>
                <td>{s.m}</td><td>{s.n}</td><td>{s.hz.toFixed(0)} Hz</td>
                <td><FieldThumb size={64} fn={(x, y) => circularPlate(Math.hypot(x, y), Math.atan2(y, x), s.m, s.n)} label={`plate with ${s.m} diameters and ${s.n} circles (simulation)`} /></td>
              </tr>
            ))}
          </tbody>
        </table>
        <h3>Square plates</h3>
        <p className="formula">cos(nπx/L)·cos(mπy/L) ± cos(mπx/L)·cos(nπy/L) = 0</p>
        <div className="thumbs">
          {pairs.map(([n, m, sg]) => (
            <figure key={`${n}${m}${sg}`} className="thumb-fig">
              <FieldThumb shape="square" fn={(x, y) => squarePlate((x + 1) / 2, (y + 1) / 2, n, m, sg)} label={`square plate ${n},${m} (simulation)`} />
              <figcaption>({n}, {m}) {sg > 0 ? "+" : "−"}</figcaption>
            </figure>
          ))}
        </div>
        <p className="fine">Dark lines are where sand would gather (no motion). Round-plate pictures use the simpler membrane shapes for illustration; real free plates differ in detail. All pictures are SIMULATIONS.</p>
      </div>
    </Sub>
  );
}

function readAtlas(labels: string[]): Array<{ f: string; mode?: string; depth?: number; look: string }> {
  try {
    const a = JSON.parse(localStorage.getItem("cymatic-odyssey-atlas") || "[]") as Array<{ f: string; mode?: string; depth?: number; look: string }>;
    return a.filter((r) => labels.includes(r.look));
  } catch {
    return [];
  }
}

function SymmetryMapPage() {
  const [n, setN] = useState(6);
  const s = symmetryMap(n);
  const atlas = readAtlas(s.atlasLabels);
  const nw = s.nWave[0];
  return (
    <Sub kicker="Learn · Symmetry Map" title="How star patterns co-exist" sub="Pick a symmetry. The same n-fold order (the dihedral group Dₙ) shows up in shapes, in water and on plates.">
      <div className="chips" role="group" aria-label="Symmetry order">
        {[2, 3, 4, 5, 6, 7, 8, 9, 10, 12].map((k) => (
          <button key={k} className={`chip ${n === k ? "on" : ""}`} aria-pressed={n === k} onClick={() => setN(k)}>{k}-fold</button>
        ))}
      </div>
      <p className={`guard-note ${s.periodic ? "ok" : "lim"}`}>
        {s.periodic
          ? `${n}-fold symmetry can tile a flat surface forever (a periodic lattice).`
          : `${n}-fold symmetry can't tile periodically: a lattice only allows 1-, 2-, 3-, 4- or 6-fold rotation (the crystallographic restriction). In water it appears as a quasipattern: ordered, but never repeating.`}
      </p>
      <div className="symgrid">
        <figure className="sym-cell">
          <div className="sym-art">{s.starPolygons.length ? [...s.starPolygons].sort((a, b) => a.compound - b.compound || b.k - a.k).slice(0, 2).map((st) => <StarSvg key={st.k} n={n} star={st} size={104} />) : <StarSvg n={n} size={104} />}</div>
          <figcaption><b>Star polygons</b> {s.starPolygons.length ? s.starPolygons.map((x) => x.label).join(", ") : `none for ${n}; the regular ${n}-gon`}</figcaption>
        </figure>
        <figure className="sym-cell">
          <div className="sym-art"><RoseSvg rose={s.rose} size={120} label={`rose with ${n} petals`} /></div>
          <figcaption><b>Rose curve</b> r = {s.rose.abs ? "|cos" : "cos"}({s.rose.k}θ){s.rose.abs ? "|" : ""}: {n} petals</figcaption>
        </figure>
        <figure className="sym-cell">
          <div className="sym-art"><FieldThumb size={120} fn={(x, y) => besselJ(n, s.bowlMode.jp * Math.hypot(x, y)) * Math.cos(n * Math.atan2(y, x))} label={`bowl mode with ${n} petals (simulation)`} /></div>
          <figcaption><b>Bowl mode</b> n = {n}: J<sub>{n}</sub>(j′·r)·cos({n}θ), j′ = {s.bowlMode.jp.toFixed(3)} · SIMULATION</figcaption>
        </figure>
        <figure className="sym-cell">
          <div className="sym-art">{nw ? <FieldThumb size={120} fn={(x, y) => nWave(x, y, 14, nw.N)} label={`${nw.N}-wave pattern (simulation)`} /> : <p className="fine">No N-wave sum gives exactly {n}-fold: standing waves always contain ±k, so an odd {n} appears as {2 * n}-fold.</p>}</div>
          <figcaption><b>Faraday N-wave</b> {nw ? `N = ${nw.N}: ${nw.look} · SIMULATION` : `(odd orders double)`}</figcaption>
        </figure>
        <figure className="sym-cell">
          <div className="sym-art">{s.chladniDiameters ? <FieldThumb size={120} fn={(x, y) => circularPlate(Math.hypot(x, y), Math.atan2(y, x), s.chladniDiameters!, 1)} label={`plate with ${s.chladniDiameters} nodal diameters (simulation)`} /> : <p className="fine">A round plate's nodal diameters always cut it into an even number of sectors, so odd orders don't appear here.</p>}</div>
          <figcaption><b>Chladni plate</b> {s.chladniDiameters ? `${s.chladniDiameters} nodal diameters → ${n} sectors · SIMULATION` : "(even orders only)"}</figcaption>
        </figure>
        <figure className="sym-cell text">
          <figcaption>
            <b>Frequency ratios</b>
            {s.ratios.length ? <ul>{s.ratios.map((r) => <li key={r}>{r}</li>)}</ul> : <p className="fine">No known drive ratio locks to this order.</p>}
          </figcaption>
        </figure>
        <figure className="sym-cell text">
          <figcaption>
            <b>Your Atlas</b>
            {atlas.length ? (
              <ul>{atlas.slice(0, 8).map((r, i) => <li key={i}>{r.f} Hz{r.mode ? `, ${r.mode}` : ""}{r.depth ? `, ${r.depth} mm` : ""}: {r.look} <Label kind="Measured" /></li>)}</ul>
            ) : (
              <p className="fine">Log what you see in the console's Pattern Atlas; patterns with this symmetry will show up here.</p>
            )}
          </figcaption>
        </figure>
      </div>
    </Sub>
  );
}

function Beats() {
  return (
    <Sub kicker="Learn · Beats" title="Binaural vs monaural" sub="Two tones a few hertz apart make a beat. Where the beat happens is the whole difference.">
      <div className="card prose">
        <h3>Monaural beats: in the air</h3>
        <p>Play 197 Hz and 203 Hz from the same speaker. The two waves add up in the air and the loudness swells 6 times a second. Anyone in the room hears it; it's physics you could measure with a microphone. <Label kind="Setting" /></p>
        <h3>Binaural beats: in your head</h3>
        <p>Play 197 Hz only in the left ear and 203 Hz only in the right. No 6 Hz exists in the air; your brain combines the two ears and you hear a slow wobble. That's why it needs headphones, and why the Tone Studio checks left and right first.</p>
        <h3>What the research says</h3>
        <p>The beat itself is real and easy to hear. Claims about what binaural beats do to the brain are mixed: reviews of small studies disagree. We describe it as an immersive listening experience and nothing more (claims C-MON-01, grade A, and C-BIN-01, grade C).</p>
        <a className="btn" href={href("studio")}>Try both in the Tone Studio</a>
      </div>
    </Sub>
  );
}

const KIND_ORDER = ["physics", "safety", "experience", "wellness", "tradition"];
const GRADE_NOTE: Record<string, string> = { A: "physics, or consistent strong evidence", B: "some trials, promising", C: "mixed, small or observational", D: "no good evidence", T: "a cultural tradition, not a scientific claim" };

function Science() {
  const shown = claimsRegister.claims.filter(isUsable).sort((a, b) => KIND_ORDER.indexOf(a.kind) - KIND_ORDER.indexOf(b.kind));
  return (
    <Sub kicker="Learn · Evidence" title="What the science says" sub="Every wellness or science sentence in this app points to one of these claims. Each has an evidence grade and its sources, and we say only the wording in “How we describe it”.">
      <p className="fine">Grades: {Object.entries(GRADE_NOTE).map(([g, t]) => `${g} = ${t}`).join(" · ")}.</p>
      <div className="claims">
        {shown.map((c) => (
          <article key={c.id} className="claim-card">
            <header><span className={`grade g-${c.grade}`}>{c.grade}</span> <b>{c.id}</b> <span className="fine">{c.kind}</span></header>
            <p>{c.plainSummary}</p>
            {c.whatWeSay && !c.whatWeSay.startsWith("(") && <p className="fine"><b>How we describe it:</b> {c.whatWeSay}</p>}
            {c.sources.length > 0 && <p className="links">{c.sources.slice(0, 3).map((u, i) => <a key={u} className="chip" href={u} target="_blank" rel="noopener">source {i + 1}</a>)}</p>}
          </article>
        ))}
      </div>
      <p className="fine">Claims still waiting for a grade aren't shown. An art and relaxation experience, not a medical device.</p>
    </Sub>
  );
}

// exported for tests
export const LEARN_TOPICS = TOPICS;
