import { useEffect, useMemo, useRef, useState } from "react";
import { getClaim } from "@clc/content";
import { A4_CHOICES, AUDIO_LIMITS_NOTE, clampA4, layer, normalizeStack, PRESETS, TRADITION_BANK, traditionLayer, type Layer, type Preset } from "../studio/model";
import { AudioEngine, DEFAULT_MASTER_DB, type EngineState, type Routing } from "@clc/core-audio/engine";
import { getEngine } from "../audio";
import { HeadphoneCheck, type HpState } from "../studio/HeadphoneCheck";
import { LayerCard } from "../studio/LayerCard";
import { RatioComposer } from "../studio/RatioComposer";
import { DriveOutputs } from "../studio/DriveOutputs";
import { Icon, Label, PageHead } from "../ui";

const STORE = "clc-studio-v1";
const HP_KEY = "clc-headphones-ok";
const REMINDERS = [30, 60, 90, 120];

interface Saved {
  layers: Layer[];
  a4: number;
  masterDb: number;
  routing: Routing;
}
function load(): Saved {
  try {
    const s = JSON.parse(localStorage.getItem(STORE) || "null") as Saved | null;
    if (s && Array.isArray(s.layers)) return s;
  } catch {
    /* fresh start */
  }
  return { layers: PRESETS[0]!.layers(), a4: 440, masterDb: DEFAULT_MASTER_DB, routing: "listen" };
}

const GROUPS: Array<[Preset["group"], string, string]> = [
  ["basic", "Basics", ""],
  ["hemispheric", "Hemispheric Alternation", "Experiential audio modes: sound that moves between your ears. Headphones only."],
  ["drive", "Water drive", "Tones for the transducer under the dish (drive bus)."],
  ["tradition", "Resonance", ""],
];

export function Studio() {
  const engine = useMemo(() => getEngine(), []);
  const saved = useMemo(load, []);
  const [layers, setLayers] = useState<Layer[]>(saved.layers);
  const [a4, setA4] = useState(saved.a4);
  const [masterDb, setMasterDb] = useState(saved.masterDb);
  const [routing, setRouting] = useState<Routing>(saved.routing);
  const [hp, setHp] = useState<HpState>(() => (sessionStorage.getItem(HP_KEY) === "1" ? "pass" : "unchecked"));
  const [eng, setEng] = useState<EngineState | null>(null);
  const [playing, setPlaying] = useState(false);
  const [startedAt, setStartedAt] = useState<number | null>(null);
  const [now, setNow] = useState(Date.now());
  const [lab, setLab] = useState(false);
  const [presetNote, setPresetNote] = useState<Preset | null>(null);
  const reminded = useRef(new Set<number>());
  const [reminder, setReminder] = useState("");

  const headphonesOk = hp === "pass";
  const res = useMemo(() => normalizeStack(layers, { headphonesOk }), [layers, headphonesOk]);

  useEffect(() => engine?.subscribe(setEng), [engine]);
  useEffect(() => {
    engine?.setLayers(layers);
    try {
      localStorage.setItem(STORE, JSON.stringify({ layers, a4, masterDb, routing } satisfies Saved));
    } catch {
      /* storage full or private mode */
    }
  }, [engine, layers, a4, masterDb, routing]);
  useEffect(() => engine?.setHeadphonesOk(headphonesOk), [engine, headphonesOk]);
  useEffect(() => engine?.setMasterDb(masterDb), [engine, masterDb]);
  useEffect(() => engine?.setRouting(routing), [engine, routing]);
  // "playing" ends when the engine reports it stopped (Stop, or FADE ALL from anywhere) after it had started
  const sawRunning = useRef(false);
  useEffect(() => {
    const s = eng?.status;
    if (!s || !playing) return;
    if (s.running) sawRunning.current = true;
    else if (sawRunning.current) {
      setPlaying(false);
      setStartedAt(null);
    }
  }, [eng, playing]);
  // session-length reminders (spec 9.2)
  useEffect(() => {
    if (!startedAt) return;
    const id = setInterval(() => {
      const t = Date.now();
      setNow(t);
      const min = (t - startedAt) / 60000;
      for (const r of REMINDERS)
        if (min >= r && !reminded.current.has(r)) {
          reminded.current.add(r);
          setReminder(`You've been listening for ${r} minutes. Take a break if you need one, and keep the volume low.`);
        }
    }, 1000);
    return () => clearInterval(id);
  }, [startedAt]);

  const start = async () => {
    if (!engine) return;
    await engine.init();
    engine.setHeadphonesOk(headphonesOk);
    engine.setMasterDb(masterDb);
    engine.setRouting(routing);
    engine.setLab(lab);
    engine.setLayers(layers);
    engine.start();
    sawRunning.current = false;
    setPlaying(true);
    if (!startedAt) {
      setStartedAt(Date.now());
      reminded.current.clear();
      setReminder("");
    }
  };
  const stop = () => {
    engine?.stop();
  };
  const toggleLab = (on: boolean) => {
    if (on && !confirm("Lab mode lets two drive tones beat at 3-60 Hz. The light on the wall can then flicker in the range that can trigger seizures in people with photosensitive epilepsy.\n\nUse it only alone, for testing, never in a public space. Turn Lab mode on?")) return;
    setLab(on);
    engine?.setLab(on);
  };
  const applyPreset = (p: Preset) => {
    setLayers(p.layers());
    setPresetNote(p);
  };
  const add = (l: Layer) => setLayers((ls) => (ls.length >= 8 ? ls : [...ls, l]));
  const usesBinaural = res.layers.some((l) => (l.mode === "binaural" || l.mode === "bilateral" || l.group === "hemispheric") && !l.mute);
  const drives = res.layers.some((l) => l.bus !== "listen" && !l.mute && !l.gated);
  const st = eng?.status;
  const elapsed = startedAt ? Math.floor((now - startedAt) / 1000) : 0;
  const claim = (id: string) => getClaim(id);

  return (
    <div className="page studio">
      <PageHead kicker="Tone Studio" title="Layer tones, beats and chords" sub="Up to 8 layers: pure tones, binaural, monaural and isochronic beats, the Hemispheric Alternation suite, and chords from the Ratio Composer. Listen on headphones or speakers, or drive the water." />
      {!engine && <p className="guard-note lim">This browser can't run the audio engine (it needs Web Audio with AudioWorklet).</p>}

      <section className="card transport" aria-label="Playback">
        <div className="transport-row">
          {!playing ? (
            <button className="btn primary" onClick={start} disabled={!engine}><Icon name="play" size={18} /> Start</button>
          ) : (
            <button className="btn" onClick={stop}>Stop (3 s fade)</button>
          )}
          <span className="status" role="status">
            {playing ? (st?.fading === "in" ? "Fading in" : st?.fading === "out" ? "Fading out" : "Playing") : "Stopped"}
            {startedAt ? ` · ${Math.floor(elapsed / 60)}:${String(elapsed % 60).padStart(2, "0")}` : ""}
          </span>
        </div>
        <div className="layer-grid">
          <label className="num">
            <span>Master level</span>
            <span className="num-row">
              <input type="range" min={-48} max={-6} step={1} value={masterDb} onChange={(e) => setMasterDb(+e.target.value)} aria-label="Master level in dBFS" />
              <small>{masterDb} dBFS</small>
            </span>
          </label>
          <label className="sel"><span>Output</span>
            <select value={routing} onChange={(e) => setRouting(e.target.value as Routing)}>
              <option value="listen">Listen bus only (headphones or speakers)</option>
              <option value="drive">Drive bus only (amplifier to the transducer)</option>
              <option value="mix">Both on this output</option>
              <option value="split">Split: left = drive, right = listen (mono)</option>
            </select>
          </label>
          {AudioEngine.canChooseOutput() && "selectAudioOutput" in (navigator.mediaDevices ?? {}) && (
            <button className="btn" onClick={async () => {
              try {
                const d = await (navigator.mediaDevices as MediaDevices & { selectAudioOutput: () => Promise<MediaDeviceInfo> }).selectAudioOutput();
                await engine?.setOutputDevice(d.deviceId);
              } catch { /* cancelled */ }
            }}>Choose output device</button>
          )}
        </div>
        <DriveOutputs engine={engine} layers={res.layers} playing={playing} lab={lab} />
        {drives && (
          <p className={`guard-note ${st?.driveLimited ? "lim" : "ok"}`}>
            {lab
              ? "LAB MODE: drive beats in the 3-60 Hz band are not turned down. Private testing only."
              : st?.driveLimited
                ? `Flicker guard: a drive tone is turned down to 10 % because the drive tones beat at ${st.driveBeats.map((b) => b.deltaHz.toFixed(1)).join(", ")} Hz, inside the 3-60 Hz flicker band.`
                : "Flicker guard: no drive beats in the 3-60 Hz band."}
          </p>
        )}
        <label className="lab"><input type="checkbox" checked={lab} onChange={(e) => toggleLab(e.target.checked)} /> <span>Lab mode: let drive tones beat at 3-60 Hz (the light can flicker in the seizure-risk range). Private testing only.</span></label>
        {usesBinaural && <p className="fine">Binaural and hemispheric modes: headphones at a low volume, and not while driving or operating machinery.</p>}
        {reminder && <p className="guard-note lim" role="status">{reminder} <button className="linklike" onClick={() => setReminder("")}>OK</button></p>}
        <p className="fine">{AUDIO_LIMITS_NOTE}</p>
      </section>

      <HeadphoneCheck engine={engine} state={hp} onResult={(ok) => {
        setHp(ok ? "pass" : "fail");
        try { sessionStorage.setItem(HP_KEY, ok ? "1" : "0"); } catch { /* ignore */ }
      }} />

      <section className="card" aria-labelledby="pre-h">
        <h2 id="pre-h">Presets</h2>
        {GROUPS.map(([g, title, note]) => (
          <div key={g} className="preset-group">
            <h3>{title}</h3>
            {note && <p className="fine">{note}</p>}
            <div className="chips">
              {PRESETS.filter((p) => p.group === g).map((p) => (
                <button key={p.id} className="chip" onClick={() => applyPreset(p)}>{p.name}</button>
              ))}
            </div>
          </div>
        ))}
        <div className="preset-group">
          <h3>Tradition frequencies <Label kind="Tradition (not science)" /></h3>
          <p className="fine">{claim("C-SOL-01")?.whatWeSay} A modern invention (1970s, popularised later) with no scientific evidence for specific effects. Tap to add one as a layer.</p>
          <div className="chips">
            {TRADITION_BANK.map((hz) => <button key={hz} className="chip" onClick={() => add(traditionLayer(hz))}>{hz} Hz</button>)}
          </div>
        </div>
        {presetNote && <p className="preset-note" role="status"><b>{presetNote.name}:</b> {presetNote.note}{presetNote.claimId ? ` (${presetNote.claimId}, grade ${claim(presetNote.claimId)?.grade})` : ""}</p>}
      </section>

      <section aria-labelledby="layers-h">
        <div className="row-head">
          <h2 id="layers-h">Layers ({layers.length} of 8)</h2>
          <button className="btn" onClick={() => add(layer(`Layer ${layers.length + 1}`, { carrierHz: 220 }))} disabled={layers.length >= 8}>Add layer</button>
        </div>
        {res.warnings.filter((w) => !layers.some((l) => w.startsWith(`${l.label}:`))).map((w) => <p key={w} className="guard-note lim">{w}</p>)}
        <div className="layers">
          {layers.map((l, k) => (
            <LayerCard
              key={l.id}
              l={l}
              lockedTo={l.ratioLock ? layers.find((x) => x.id === l.ratioLock!.toLayer)?.label : undefined}
              warnings={res.warnings.filter((w) => w.startsWith(`${l.label}:`)).map((w) => w.slice(l.label.length + 2))}
              onChange={(n) => setLayers((ls) => ls.map((x, i) => (i === k ? n : x)))}
              onRemove={() => setLayers((ls) => ls.filter((_, i) => i !== k))}
            />
          ))}
        </div>
      </section>

      <section className="card" aria-labelledby="pitch-h">
        <h2 id="pitch-h">Reference pitch</h2>
        <div className="chips">
          {A4_CHOICES.map((f) => <button key={f} className={`chip ${a4 === f ? "on" : ""}`} aria-pressed={a4 === f} onClick={() => setA4(f)}>A4 = {f} Hz</button>)}
          <label className="num inline"><span>Custom</span><input type="number" min={400} max={480} step={0.1} value={a4} onChange={(e) => e.target.value !== "" && setA4(clampA4(+e.target.value))} aria-label="Custom A4" /></label>
        </div>
        <p className="fine">{claim("C-432-01")?.whatWeSay} There's no established evidence that 432 Hz has special effects. Used by the Ratio Composer's equal temperament.</p>
      </section>

      <RatioComposer a4={a4} onUse={(ls) => setLayers(ls)} />

      <section className="card prose" aria-labelledby="learn-h">
        <h2 id="learn-h">What these modes are, and aren't</h2>
        <ul>
          <li><b>Binaural beats</b> <span className="claim">({claim("C-BIN-01")?.id}, grade {claim("C-BIN-01")?.grade})</span>: {claim("C-BIN-01")?.whatWeSay} Each ear gets a slightly different tone; the beat exists only in your head, so it needs headphones. Carriers below about 1000 Hz, beats of about 1-30 Hz.</li>
          <li><b>Monaural beats</b> <span className="claim">({claim("C-MON-01")?.id})</span>: {claim("C-MON-01")?.whatWeSay}</li>
          <li><b>Isochronic pulses</b>: a tone switched on and off with soft edges. Works on speakers.</li>
          <li><b>Hemispheric Alternation</b> <span className="claim">({claim("C-HEMI-01")?.id}, grade {claim("C-HEMI-01")?.grade})</span>: {claim("C-HEMI-01")?.whatWeSay} We make no claim that they synchronise the brain's hemispheres.</li>
          <li><b>7.83 Hz</b> <span className="claim">({claim("C-SCH-01")?.id})</span>: {claim("C-SCH-01")?.whatWeSay}</li>
        </ul>
        <p className="fine">An art and relaxation experience, not a medical device. Every frequency here is a setting you choose; none comes with a promised effect.</p>
      </section>
    </div>
  );
}
