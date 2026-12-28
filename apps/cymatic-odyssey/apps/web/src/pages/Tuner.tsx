import { useEffect, useMemo, useRef, useState } from "react";
import { A4_CHOICES, centsBetween, clampA4, layer, noteOf, type Layer } from "@clc/core-audio";
import type { EngineState } from "@clc/core-audio/engine";
import { getClaim } from "@clc/content";
import { AUDIO } from "@clc/core-safety";
import { getEngine } from "../audio";
import { chamber, type ChamberState } from "../hardware/client";
import { href } from "../router";
import { FreqSlider, Label, PageHead } from "../ui";
import { canUseMic, useMicPitch } from "../tuner/useMicPitch";
import {
  BUILT_IN, harmonies, listTargets, LOG_MAX, logToText, nearestTarget, newId, parseSaved, parseTargets, STORE, targetsToText, waterOptions,
  type LogEntry, type Target, type TargetList, type TunerSaved,
} from "../tuner/model";

const fmt = (hz: number) => (hz < 100 ? hz.toFixed(2) : hz.toFixed(1));
const signed = (c: number) => `${c >= 0 ? "+" : "−"}${Math.abs(Math.round(c))}`;
const LISTEN = AUDIO.listenHz;

function useChamber(): ChamberState {
  const [s, set] = useState(chamber.state);
  useEffect(() => chamber.subscribe(set), []);
  return s;
}

/** Needle from −50 to +50 cents; green within ±5. */
function Needle({ cents, label }: { cents: number | null; label: string }) {
  const c = cents === null ? 0 : Math.max(-50, Math.min(50, cents));
  const ok = cents !== null && Math.abs(cents) <= 5;
  return (
    <div className="needle" role="meter" aria-label={label} aria-valuemin={-50} aria-valuemax={50} aria-valuenow={cents === null ? undefined : Math.round(cents)}>
      <div className="needle-scale">
        {[-50, -25, 0, 25, 50].map((t) => <span key={t} style={{ left: `${50 + t}%` }}>{t > 0 ? `+${t}` : t}</span>)}
      </div>
      <div className="needle-track">
        <i className="needle-zone" />
        {cents !== null && <b className={`needle-mark ${ok ? "ok" : ""}`} style={{ left: `${50 + c}%` }} />}
      </div>
    </div>
  );
}

export function TunerPage() {
  const saved = useMemo<TunerSaved>(() => {
    try {
      return parseSaved(localStorage.getItem(STORE));
    } catch {
      return parseSaved(null);
    }
  }, []);
  const [lists, setLists] = useState<TargetList[]>(saved.lists);
  const [activeId, setActiveId] = useState(saved.activeId);
  const [a4, setA4] = useState(saved.a4);
  const [log, setLog] = useState<LogEntry[]>(saved.log);
  const [depthMm, setDepthMm] = useState(saved.depthMm);
  const mic = useMicPitch();
  const [held, setHeld] = useState<{ hz: number } | null>(null);
  const [msg, setMsg] = useState("");

  // drone
  const engine = useMemo(() => getEngine(), []);
  const [eng, setEng] = useState<EngineState | null>(null);
  const [freq, setFreq] = useState(136.1);
  const [level, setLevel] = useState(0.3);
  const [harm, setHarm] = useState("");
  const [playing, setPlaying] = useState(false);
  const [screenOff, setScreenOff] = useState(false);
  const [screenOffNote, setScreenOffNote] = useState("");
  const [wake, setWake] = useState(false);
  const wakeRef = useRef<{ release(): Promise<void> } | null>(null);
  const sawRunning = useRef(false);
  const ch = useChamber();

  // new list / edit fields
  const [newName, setNewName] = useState("");
  const [newHz, setNewHz] = useState("");
  const [shareText, setShareText] = useState("");

  const all = [...BUILT_IN, ...lists];
  const active = all.find((l) => l.id === activeId) ?? all[0]!;
  const targets = listTargets(active, a4);
  const own = !active.builtIn;

  useEffect(() => {
    try {
      localStorage.setItem(STORE, JSON.stringify({ lists, activeId, a4, log: log.slice(-LOG_MAX), depthMm } satisfies TunerSaved));
    } catch {
      /* storage full or private mode */
    }
  }, [lists, activeId, a4, log, depthMm]);

  // ---------- listening
  const shown = held ?? (mic.reading ? { hz: mic.reading.hz } : null);
  const note = shown ? noteOf(shown.hz, a4) : null;
  const near = shown ? nearestTarget(shown.hz, targets) : null;
  const closeTarget = near && Math.abs(near.cents) <= 100 ? near : null;
  const flash = (t: string) => {
    setMsg(t);
    window.setTimeout(() => setMsg(""), 4000);
  };
  const addLog = (e: Omit<LogEntry, "t" | "note">) => {
    const n = noteOf(e.hz, a4);
    const nt = nearestTarget(e.hz, targets);
    const tgt = nt && Math.abs(nt.cents) <= 100 ? { target: nt.target.name, cents: nt.cents } : {};
    setLog((l) => [...l, { t: new Date().toISOString(), note: `${n.name} ${signed(n.cents)} ¢`, ...tgt, ...e }].slice(-LOG_MAX));
  };
  const toggleHold = () => {
    if (held) {
      setHeld(null);
      mic.setHold(false);
    } else if (mic.reading) {
      setHeld({ hz: mic.reading.hz });
      mic.setHold(true);
    }
  };
  const saveReading = () => {
    if (!shown) return;
    addLog({ hz: shown.hz, what: "reading" });
    flash(`Saved ${fmt(shown.hz)} Hz to the session log.`);
  };
  const pickUpBowl = () => {
    const c = mic.captureBowl();
    if (!c) {
      flash("Not enough clear sound yet. Strike or rim the bowl, let it ring for 2 seconds, then tap again.");
      return;
    }
    const mine = lists.find((l) => l.id === activeId) ?? lists[0];
    const n = (mine?.targets.filter((t) => /^My bowl \d+$/.test(t.name)).length ?? 0) + 1;
    const t: Target = { hz: Math.round(c.hz * 100) / 100, name: `My bowl ${n}` };
    if (mine) setLists((ls) => ls.map((l) => (l.id === mine.id ? { ...l, targets: [...l.targets, t].sort((a, b) => a.hz - b.hz) } : l)));
    else {
      const l: TargetList = { id: newId(), name: "My bowls", targets: [t] };
      setLists([l]);
    }
    if (mine) setActiveId(mine.id);
    addLog({ hz: c.hz, what: "bowl", partials: c.partials.map((p) => p.hz) });
    flash(`Saved ${t.name}: ${fmt(c.hz)} Hz (${c.frames} readings agreed within ${c.spreadCents.toFixed(1)} cents).`);
  };

  // ---------- lists
  const updateActive = (fn: (l: TargetList) => TargetList) => setLists((ls) => ls.map((l) => (l.id === active.id ? fn(l) : l)));
  const newList = () => {
    const name = prompt("Name for the new list:", "My frequencies")?.trim();
    if (!name) return;
    const l: TargetList = { id: newId(), name: name.slice(0, 60), targets: [] };
    setLists((ls) => [...ls, l]);
    setActiveId(l.id);
  };
  const copyList = () => {
    const l: TargetList = { id: newId(), name: `${active.name} (my copy)`.slice(0, 60), targets: targets.map((t) => ({ ...t })) };
    setLists((ls) => [...ls, l]);
    setActiveId(l.id);
  };
  const renameList = () => {
    const name = prompt("New name for this list:", active.name)?.trim();
    if (name) updateActive((l) => ({ ...l, name: name.slice(0, 60) }));
  };
  const deleteList = () => {
    if (!confirm(`Delete the list "${active.name}"? Its ${active.targets.length} frequencies will be gone from this phone.`)) return;
    setLists((ls) => ls.filter((l) => l.id !== active.id));
    setActiveId("water");
  };
  const addTarget = (t: Target) => updateActive((l) => ({ ...l, targets: [...l.targets, t].sort((a, b) => a.hz - b.hz) }));
  const addTyped = () => {
    const hz = parseFloat(newHz.replace(",", "."));
    if (!(hz > 0 && hz <= 20000)) {
      flash("Type a frequency in hertz, for example 136.1.");
      return;
    }
    addTarget({ hz, name: newName.trim().slice(0, 60) || `${fmt(hz)} Hz` });
    setNewHz("");
    setNewName("");
  };
  const importText = () => {
    const ts = parseTargets(shareText);
    if (!ts.length) {
      flash("No frequencies found. Put one per line, like: 213.4 Hz My bowl");
      return;
    }
    if (own) updateActive((l) => ({ ...l, targets: [...l.targets, ...ts].sort((a, b) => a.hz - b.hz) }));
    else {
      const l: TargetList = { id: newId(), name: "Pasted list", targets: ts.sort((a, b) => a.hz - b.hz) };
      setLists((ls) => [...ls, l]);
      setActiveId(l.id);
    }
    setShareText("");
    flash(`Added ${ts.length} frequenc${ts.length === 1 ? "y" : "ies"}.`);
  };
  const copyText = async (text: string, what: string) => {
    try {
      await navigator.clipboard.writeText(text);
      flash(`${what} copied. Paste it into a message or a note.`);
    } catch {
      setShareText(text);
      flash(`${what} is in the box below: select it and copy.`);
    }
  };

  // ---------- drone (through the one audio engine: master level, limiter and FADE ALL apply)
  const harmony = harmonies(freq).find((h) => h.ratio === harm) ?? null;
  const droneLayers = (): Layer[] => {
    const f = Math.min(LISTEN[1], Math.max(LISTEN[0], freq));
    const ls = [layer("Tuner drone", { bus: "listen", mode: "pure", carrierHz: f, gain: level, waveform: "sine" })];
    if (harmony) ls.push(layer(`Harmony ${harmony.ratio}`, { bus: "listen", mode: "pure", carrierHz: harmony.hz, gain: level * 0.8, waveform: "sine" }));
    return ls;
  };
  useEffect(() => engine?.subscribe(setEng), [engine]);
  useEffect(() => {
    if (playing) engine?.setLayers(droneLayers());
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [freq, level, harm, playing]);
  useEffect(() => {
    const s = eng?.status;
    if (!s || !playing) return;
    if (s.running) sawRunning.current = true;
    else if (sawRunning.current) setPlaying(false); // Stop, or FADE ALL from anywhere
  }, [eng, playing]);
  const startDrone = async () => {
    if (!engine) return;
    await engine.init();
    engine.setRouting("listen");
    engine.setLayers(droneLayers());
    engine.start();
    sawRunning.current = false;
    setPlaying(true);
    if (screenOff) await engine.setScreenOffPlayback(true);
  };
  const stopDrone = () => engine?.stop();
  // leaving the page ends the drone (the other pages set their own sound)
  useEffect(() => () => {
    if (engine?.state.status?.running) engine.stop();
    void engine?.setScreenOffPlayback(false);
  }, [engine]);

  // lock-screen controls where the browser has them (Media Session)
  useEffect(() => {
    const ms = typeof navigator !== "undefined" ? navigator.mediaSession : undefined;
    if (!ms || typeof MediaMetadata === "undefined") return;
    if (playing) {
      ms.metadata = new MediaMetadata({ title: `Drone ${fmt(freq)} Hz${harmony ? ` + ${harmony.name}` : ""}`, artist: "Light Chamber Tuner", artwork: [{ src: "./icon-512.png", sizes: "512x512", type: "image/png" }] });
      ms.playbackState = "playing";
      ms.setActionHandler("pause", () => engine?.stop());
      ms.setActionHandler("stop", () => engine?.stop());
    } else {
      ms.playbackState = "none";
      ms.setActionHandler("pause", null);
      ms.setActionHandler("stop", null);
    }
  }, [playing, freq, harmony, engine]);

  const toggleScreenOff = async (on: boolean) => {
    setScreenOff(on);
    setScreenOffNote("");
    if (!engine) return;
    if (!on) {
      await engine.setScreenOffPlayback(false);
      return;
    }
    if (engine.state.ready) {
      const ok = await engine.setScreenOffPlayback(true);
      if (!ok) setScreenOffNote("This browser can't route the drone this way; it may pause when the screen turns off.");
    }
  };

  // keep the screen awake (Screen Wake Lock), re-taken when you come back to the page
  useEffect(() => {
    if (!wake) return;
    const nav = navigator as Navigator & { wakeLock?: { request(t: "screen"): Promise<{ release(): Promise<void> }> } };
    if (!nav.wakeLock) return;
    const take = () => void nav.wakeLock!.request("screen").then((l) => (wakeRef.current = l)).catch(() => {});
    take();
    const onVis = () => document.visibilityState === "visible" && take();
    document.addEventListener("visibilitychange", onVis);
    return () => {
      document.removeEventListener("visibilitychange", onVis);
      void wakeRef.current?.release().catch(() => {});
      wakeRef.current = null;
    };
  }, [wake]);
  const canWake = typeof navigator !== "undefined" && "wakeLock" in navigator;

  // ---------- water
  const water = waterOptions(freq, depthMm);
  const [waterHz, setWaterHz] = useState<number | null>(null);
  useEffect(() => setWaterHz(null), [freq, depthMm]);
  const chosen = water.options.find((o) => o.hz === waterHz) ?? water.best;
  const sendToChamber = async () => {
    if (!chosen) return;
    await chamber.drive([{ f: Math.round(chosen.hz * 100) / 100, a: 0.2, wave: "sine" }], 1500);
    flash(`Sent ${fmt(chosen.hz)} Hz to your chamber at 20 %, fading in over 1.5 s.`);
  };

  const sol = getClaim(active.claim ?? "");
  const a432 = getClaim("C-432-01");

  return (
    <div className="page tuner">
      <PageHead
        kicker="Tuner"
        title="Tuner"
        sub="Hear a bowl, voice or instrument and see its exact pitch. Tune to your own lists of frequencies, play a steady drone, and send any note to the water."
      />

      <section className="card tuner-listen" aria-label="Listen">
        <div className="row-head">
          <h2>Listen</h2>
          {mic.on ? (
            <button className="btn" onClick={() => { mic.stop(); setHeld(null); }}>Stop listening</button>
          ) : (
            <button className="btn primary" onClick={() => void mic.start()} disabled={!canUseMic()}>Start listening</button>
          )}
        </div>
        <div className="readout" aria-live="polite">
          <div className="hz">{shown ? fmt(shown.hz) : <span className="dim">---.-</span>}<small> Hz</small></div>
          <div className="note">
            {note ? <>{note.name} <span className="cents">{signed(note.cents)} ¢</span></> : mic.on ? "Play or sing a steady note" : "Tap Start listening"}
            {held && <span className="gbadge">held</span>}
            {!held && mic.reading?.steady && <span className="gbadge ok">steady</span>}
            {!held && mic.pitch?.method === "partials" && <span className="gbadge">bowl mode</span>}
          </div>
          <Needle cents={closeTarget ? closeTarget.cents : note ? note.cents : null} label={closeTarget ? `Cents from ${closeTarget.target.name}` : "Cents from the nearest note"} />
          <p className="fine center">
            {closeTarget ? <>From <b>{closeTarget.target.name}</b> ({fmt(closeTarget.target.hz)} Hz): {signed(closeTarget.cents)} cents{Math.abs(closeTarget.cents) <= 5 ? ", in tune" : closeTarget.cents > 0 ? ", sharp" : ", flat"}</> : note ? <>From the nearest note ({note.name} at A = {a4} Hz)</> : <>100 cents = one semitone</>}
          </p>
          {mic.on && <div className="level" aria-hidden="true"><i style={{ width: `${Math.round(mic.level * 100)}%` }} /></div>}
        </div>
        <div className="cta">
          <button className="btn" onClick={toggleHold} disabled={!mic.on || (!held && !mic.reading)}>{held ? "Release" : "Hold"}</button>
          <button className="btn" onClick={saveReading} disabled={!shown}>Save reading</button>
          <button className="btn primary" onClick={pickUpBowl} disabled={!mic.on}>Pick up my bowl</button>
          <button className="btn" onClick={() => shown && setFreq(Math.round(shown.hz * 100) / 100)} disabled={!shown}>Use for drone + water</button>
        </div>
        {msg && <p className="guard-note" role="status">{msg}</p>}
        {mic.error && <p className="guard-note lim">{mic.error}</p>}
        {!canUseMic() && <p className="guard-note lim">This browser can't use a microphone. The lists, drone and water tools below still work.</p>}
        <p className="fine">
          The microphone sound is analysed on this device and never recorded, stored or sent. Phone microphones hear little below about 80 Hz, so very low notes may read an octave high. For a bowl: strike or rim it, let it ring, then tap <b>Pick up my bowl</b> to save its pitch (and its strongest overtones, in the log). Readings are <Label kind="Measured" /> by your microphone.
        </p>
      </section>

      <section className="card" aria-label="Target lists">
        <div className="row-head">
          <h2>Target frequencies</h2>
          <label className="sel compact">
            <span className="sr-only">List</span>
            <select value={active.id} onChange={(e) => setActiveId(e.target.value)} aria-label="Target list">
              <optgroup label="Your lists">{lists.map((l) => <option key={l.id} value={l.id}>{l.name} ({l.targets.length})</option>)}</optgroup>
              <optgroup label="Built in">{BUILT_IN.map((l) => <option key={l.id} value={l.id}>{l.name}</option>)}</optgroup>
            </select>
          </label>
        </div>
        {active.note && <p className="fine">{active.note} {active.kind === "Tradition" && <Label kind="Tradition (not science)" />} {sol && <span className="claim">({sol.id})</span>}</p>}
        <div className="cta small">
          <button className="btn" onClick={newList}>New list</button>
          <button className="btn" onClick={copyList}>{own ? "Duplicate" : "Copy to edit"}</button>
          {own && <button className="btn" onClick={renameList}>Rename</button>}
          {own && <button className="btn" onClick={deleteList}>Delete list</button>}
          <button className="btn" onClick={() => void copyText(targetsToText(targets), "The list")} disabled={!targets.length}>Share as text</button>
        </div>
        {targets.length ? (
          <ul className="targets">
            {targets.map((t, i) => {
              const c = shown ? centsBetween(shown.hz, t.hz) : null;
              const on = closeTarget?.target === t;
              return (
                <li key={`${t.hz}-${i}`} className={on ? "on" : ""}>
                  <button className="tgt" onClick={() => setFreq(t.hz)} aria-label={`Use ${t.name}, ${fmt(t.hz)} hertz`}>
                    <b>{t.name}</b> {!t.name.startsWith(String(Math.round(t.hz))) && <span>{fmt(t.hz)} Hz</span>}
                  </button>
                  {c !== null && Math.abs(c) <= 100 && <span className={`gbadge ${Math.abs(c) <= 5 ? "ok" : ""}`}>{signed(c)} ¢</span>}
                  {own && <button className="x" aria-label={`Remove ${t.name}`} onClick={() => updateActive((l) => ({ ...l, targets: l.targets.filter((x) => x !== t) }))}>×</button>}
                </li>
              );
            })}
          </ul>
        ) : (
          <p className="fine">No frequencies in this list yet. Add one below, tap <b>Pick up my bowl</b> while a bowl rings, or paste a list.</p>
        )}
        {own && (
          <div className="add-row">
            <input value={newName} onChange={(e) => setNewName(e.target.value)} placeholder="Name (optional)" aria-label="Name for the new frequency" maxLength={60} />
            <input value={newHz} onChange={(e) => setNewHz(e.target.value)} placeholder="Hz" inputMode="decimal" aria-label="New frequency in hertz" onKeyDown={(e) => e.key === "Enter" && addTyped()} />
            <button className="btn" onClick={addTyped}>Add</button>
            <button className="btn" onClick={() => shown && addTarget({ hz: Math.round(shown.hz * 100) / 100, name: note ? `${note.name} (heard)` : "Heard" })} disabled={!shown}>Add what I hear</button>
          </div>
        )}
        <details className="fine">
          <summary>Paste a list</summary>
          <p>One frequency per line, like <code>213.4 Hz My bowl</code>. Pasting into a built-in list makes a new list of yours.</p>
          <textarea value={shareText} onChange={(e) => setShareText(e.target.value)} rows={4} aria-label="Frequencies to paste, one per line" />
          <button className="btn" onClick={importText}>Add these</button>
        </details>
        <div className="row-gap">
          <span className="fine">Reference pitch (A =)</span>
          {A4_CHOICES.map((v) => <button key={v} className={`btn chip ${a4 === v ? "on" : ""}`} aria-pressed={a4 === v} onClick={() => setA4(v)}>{v} Hz</button>)}
          <input className="a4" type="number" min={400} max={480} step={0.5} value={a4} onChange={(e) => setA4(clampA4(+e.target.value))} aria-label="Custom reference pitch in hertz" />
          {a432 && <span className="claim">({a432.id})</span>}
        </div>
      </section>

      <section className="card" aria-label="Drone">
        <div className="row-head">
          <h2>Drone</h2>
          {playing ? <button className="btn" onClick={stopDrone}>Stop</button> : <button className="btn primary" onClick={() => void startDrone()} disabled={!engine}>Play drone</button>}
        </div>
        <p className="fine">A steady reference tone to tune or sing against. It plays quietly and fades in and out; FADE ALL stops it.</p>
        <div className="layer-grid">
          <FreqSlider label="Drone frequency" value={freq} onChange={setFreq} min={LISTEN[0]} max={LISTEN[1]} />
          <label className="num"><span>Level</span><span className="num-row"><input type="range" min={0.05} max={0.6} step={0.01} value={level} onChange={(e) => setLevel(+e.target.value)} aria-label="Drone level" /><small>{Math.round(level * 100)} %</small></span></label>
          <label className="sel">
            <span>Harmony helper</span>
            <select value={harm} onChange={(e) => setHarm(e.target.value)} aria-label="Harmony helper">
              <option value="">Off (one tone)</option>
              {harmonies(freq).map((h) => <option key={h.ratio} value={h.ratio}>{h.name} ({h.ratio}): {fmt(h.hz)} Hz</option>)}
            </select>
          </label>
        </div>
        {!engine && <p className="guard-note lim">This browser can't play tones (no AudioWorklet).</p>}
        <label className="lab">
          <input type="checkbox" checked={screenOff} onChange={(e) => void toggleScreenOff(e.target.checked)} />
          <span>Keep playing with the screen off. Uses the phone&rsquo;s media player route, with lock-screen controls where the phone shows them. Works in Chrome on Android; iPhone browsers may still pause.</span>
        </label>
        {screenOffNote && <p className="guard-note lim">{screenOffNote}</p>}
        {canWake && (
          <label className="lab">
            <input type="checkbox" checked={wake} onChange={(e) => setWake(e.target.checked)} />
            <span>Keep the screen on while this page is open (handy while tuning).</span>
          </label>
        )}
      </section>

      <section className="card" aria-label="Send to the water">
        <h2>Send to the water</h2>
        <p className="fine">
          The same note, moved by whole octaves into the chamber&rsquo;s drive range ({AUDIO.driveHz[0]}-{AUDIO.driveHz[1]} Hz). Lower octaves make bigger ripples. Ripple sizes are <Label kind="Simulated" /> for water {depthMm} mm deep.
        </p>
        <div className="layer-grid">
          <label className="num"><span>Water depth</span><span className="num-row"><input type="range" min={2} max={20} step={0.5} value={depthMm} onChange={(e) => setDepthMm(+e.target.value)} aria-label="Water depth in millimetres" /><small>{depthMm} mm</small></span></label>
        </div>
        <div className="octaves" role="radiogroup" aria-label={`Octaves of ${fmt(freq)} hertz`}>
          {water.options.map((o) => (
            <button key={o.octaves} role="radio" aria-checked={chosen === o} className={`oct ${chosen === o ? "on" : ""}`} onClick={() => setWaterHz(o.hz)}>
              <b>{fmt(o.hz)} Hz</b>
              <span>{o.octaves === 0 ? "as heard" : `${Math.abs(o.octaves)} octave${Math.abs(o.octaves) > 1 ? "s" : ""} ${o.octaves < 0 ? "down" : "up"}`}</span>
              <span>ripples {o.wavelengthMm.toFixed(1)} mm</span>
              {o === water.best && <em>suggested</em>}
            </button>
          ))}
        </div>
        {chosen && (
          <div className="cta">
            {ch.link ? (
              <>
                <button className="btn primary" onClick={() => void sendToChamber()}>Play {fmt(chosen.hz)} Hz on my chamber</button>
                <button className="btn" onClick={() => void chamber.stop()}>Stop chamber</button>
              </>
            ) : (
              <a className="btn" href={href("chamber")}>Connect my chamber</a>
            )}
            <a className="btn" href={href(`learn/simulator?f=${Math.round(chosen.hz * 100) / 100}`)}>See it in the simulator</a>
            <a className="btn" href={href(`play?f=${Math.round(chosen.hz * 10) / 10}`)}>Open in the Console</a>
          </div>
        )}
        <p className="fine">Sending to the chamber goes through the same safety rules as every other page: a gentle 20 % level, slow fades, and the chamber&rsquo;s own watchdog.</p>
      </section>

      <section className="card" aria-label="Session log">
        <div className="row-head">
          <h2>Session log</h2>
          <span className="cta small">
            <button className="btn" onClick={() => void copyText(logToText(log), "The log")} disabled={!log.length}>Copy</button>
            <button className="btn" onClick={() => confirm("Clear the whole session log on this phone?") && setLog([])} disabled={!log.length}>Clear</button>
          </span>
        </div>
        {log.length ? (
          <ol className="tlog" reversed>
            {[...log].reverse().slice(0, 50).map((e, i) => (
              <li key={`${e.t}-${i}`}>
                <time dateTime={e.t}>{new Date(e.t).toLocaleString([], { dateStyle: "short", timeStyle: "short" })}</time>{" "}
                <b>{fmt(e.hz)} Hz</b> {e.note}
                {e.what === "bowl" && <span className="gbadge">bowl</span>}
                {e.target && <> · {e.target} {signed(e.cents ?? 0)} ¢</>}
                {e.partials?.length ? <> · overtones {e.partials.map((p) => fmt(p)).join(" / ")} Hz</> : null}
              </li>
            ))}
          </ol>
        ) : (
          <p className="fine">Saved readings and bowls appear here, newest first.</p>
        )}
        <p className="fine">The log and your lists are kept only on this device (up to {LOG_MAX} entries). Nothing is uploaded.</p>
      </section>
    </div>
  );
}
