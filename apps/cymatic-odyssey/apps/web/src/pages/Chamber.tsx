import { useEffect, useMemo, useRef, useState } from "react";
import { LightEngine, OCTAVE_LABEL, octaveColour } from "@clc/core-light";
import type { LightMode, LightScene, Wave } from "@clc/core-protocol";
import { chamber, type ChamberState } from "../hardware/client";
import { canUseBluetooth, canUseNativeBle, canUseSerial, openBluetooth, openNativeBluetooth, openSerial, openSim, type Link } from "../hardware/links";
import type { SimChamber } from "../hardware/simChamber";
import { isNative, styles } from "../data";
import { href } from "../router";
import { FreqSlider, Label, PageHead } from "../ui";

const MODES: Array<[LightMode, string]> = [["palette", "Palette"], ["hue", "Frequency colour"], ["octave", "Octave Colour"], ["pattern", "Pattern-sync"], ["bilateral", "Left / right"], ["off", "Off"]];

function useChamber(): ChamberState {
  const [s, set] = useState(chamber.state);
  useEffect(() => chamber.subscribe(set), []);
  return s;
}

/** Live LED ring: the simulated chamber's own (guarded) output, or a guarded preview of the scene sent to real hardware. */
function RingPreview({ link, scene, pixels }: { link: Link | null; scene: LightScene | null; pixels: number }) {
  const ref = useRef<SVGSVGElement>(null);
  const preview = useMemo(() => new LightEngine(pixels), [pixels]);
  useEffect(() => {
    if (scene) preview.setScene(scene, performance.now());
  }, [scene, preview]);
  useEffect(() => {
    let raf = 0;
    const sim = (link as (Link & { sim?: SimChamber }) | null)?.sim;
    const draw = () => {
      const now = performance.now();
      const px = sim ? sim.lights.frame(now) : preview.frame(now);
      const dots = ref.current?.querySelectorAll("circle.led");
      dots?.forEach((d, i) => {
        const c = px[i] ?? { r: 0, g: 0, b: 0 };
        d.setAttribute("fill", `rgb(${Math.round(c.r * 255)},${Math.round(c.g * 255)},${Math.round(c.b * 255)})`);
      });
      raf = requestAnimationFrame(draw);
    };
    raf = requestAnimationFrame(draw);
    return () => cancelAnimationFrame(raf);
  }, [link, preview]);
  return (
    <svg ref={ref} viewBox="0 0 200 200" className="ring" role="img" aria-label="LED ring preview">
      <circle cx="100" cy="100" r="62" fill="#05060f" stroke="#1c2044" />
      {Array.from({ length: pixels }, (_, i) => {
        const a = (2 * Math.PI * i) / pixels;
        return <circle key={i} className="led" cx={100 + 80 * Math.sin(a)} cy={100 - 80 * Math.cos(a)} r={7} fill="#000" stroke="#262b52" />;
      })}
    </svg>
  );
}

export function ChamberPage() {
  const s = useChamber();
  const [busy, setBusy] = useState("");
  const [f, setF] = useState(40);
  const [a, setA] = useState(0.2);
  const [wave, setWave] = useState<Wave>("sine");
  const [second, setSecond] = useState(false);
  const [f2, setF2] = useState(50);
  const [mode, setMode] = useState<LightMode>("palette");
  const [pal, setPal] = useState("S05");
  const [n, setN] = useState(6);
  const [bri, setBri] = useState(0.8);
  const native = isNative();
  const nativeBle = canUseNativeBle();
  const bleOk = nativeBle || canUseBluetooth();
  const connected = !!s.link;

  const connect = async (how: "serial" | "ble" | "sim") => {
    setBusy(how);
    try {
      const link = how === "serial" ? await openSerial() : how === "ble" ? await (nativeBle ? openNativeBluetooth() : openBluetooth()) : openSim();
      await chamber.connect(link);
    } catch (e) {
      const msg = (e as Error).message || String(e);
      if (/permission/i.test(msg)) alert("Couldn't connect: Bluetooth permission is off. Allow \"Nearby devices\" for Light Chamber in your phone's Settings, Apps, then try again.");
      else if (!/cancel|No port selected|User cancelled/i.test(msg)) alert(`Couldn't connect: ${msg}`);
    } finally {
      setBusy("");
    }
  };
  const palette = styles.find((x) => x.id === pal)?.pal ?? ["#ffd9a8", "#7fd4ff", "#b48cff"];
  const scene: LightScene = { mode, colors: mode === "bilateral" ? [palette[0]!, palette[1] ?? palette[0]!] : palette.slice(0, 3), fade_ms: 1500, brightness: bri, n, hz: f };
  const playTone = () => chamber.drive([{ f, a, wave }, ...(second ? [{ f: f2, a: a * 0.8, wave }] : [])], 800);
  const st = s.status;
  const oc = octaveColour(f);

  return (
    <div className="page chamber">
      <PageHead kicker="Hardware" title="Your chamber" sub="Connect the chamber's controller (an ESP32 board) by USB or Bluetooth, test the drive and the LED ring, and check that its own safety rules work. No hardware yet? Try the simulated chamber." />
      {!connected ? (
        <section className="card" aria-label="Connect">
          <div className="cta">
            {canUseSerial() && <button className="btn primary" disabled={!!busy} onClick={() => connect("serial")}>{busy === "serial" ? "Connecting…" : "Connect by USB"}</button>}
            {bleOk && <button className="btn primary" disabled={!!busy} onClick={() => connect("ble")}>{busy === "ble" ? "Connecting…" : "Connect by Bluetooth"}</button>}
            <button className="btn" disabled={!!busy} onClick={() => connect("sim")}>Simulated chamber</button>
          </div>
          {nativeBle && (
            <p className="fine">Tap <strong>Connect by Bluetooth</strong>, allow &ldquo;Nearby devices&rdquo; the first time, then pick the LightChamber in the list. The app never uses Bluetooth to find your location. USB needs Chrome or Edge on a computer.</p>
          )}
          {!canUseSerial() && !bleOk && (
            <p className="guard-note lim">
              {native
                ? "This copy of the app has no Bluetooth yet. Update the app, or open the website in Chrome on this phone: Chrome on Android connects over Bluetooth."
                : "This browser can't reach Bluetooth or USB devices. Use Chrome or Edge on a computer, Chrome on Android, or the Android or iPhone app. iPhone and iPad browsers can't connect to hardware."}
            </p>
          )}
          <p className="fine">The chamber's firmware, wiring and parts are in the <a href="./hardware/build-guide.html">build guide</a>. It answers the app's heartbeat every second; if the app goes quiet for 3 seconds, the chamber fades its sound and lights to safe idle over 2 seconds on its own.</p>
          {s.error && <p className="guard-note lim">{s.error}</p>}
        </section>
      ) : (
        <>
          <section className="card" aria-label="Connection">
            <div className="row-head">
              <h2>{s.link!.label}</h2>
              <button className="btn" onClick={() => chamber.disconnect()}>Disconnect</button>
            </div>
            {s.info && (
              <table className="kv">
                <tbody>
                  <tr><th>Board</th><td>{s.info.board} · firmware {s.info.fw} · {s.info.leds} LEDs</td></tr>
                  <tr><th>Its own limits</th><td>{s.info.limits.driveHz[0]}-{s.info.limits.driveHz[1]} Hz, up to {s.info.limits.maxTones} tones, output ceiling {Math.round(s.info.limits.ampCeiling * 100)} %, watchdog {s.info.limits.watchdogMs / 1000} s then a {s.info.limits.watchdogFadeMs / 1000} s fade, LEDs at {s.info.limits.ledFps} fps with the flicker guard</td></tr>
                </tbody>
              </table>
            )}
            {st && (
              <p className="status-line">
                <span className={`gbadge ${st.watchdog === "ok" ? "ok" : "lim"}`}>watchdog: {st.watchdog}</span>{" "}
                drive {st.drive.length ? st.drive.map((d) => `${d.f.toFixed(1)} Hz at ${Math.round(d.a * 100)} %`).join(" + ") : "off"} · light {st.light.mode} · guard events {st.guardEvents}
                {st.temps.amp !== null ? ` · amp ${st.temps.amp.toFixed(0)} °C` : ""}{st.temps.transducer !== null ? ` · transducer ${st.temps.transducer.toFixed(0)} °C` : ""}{st.thermalCut ? " · THERMAL CUT" : ""}
              </p>
            )}
            <label className="lab">
              <input type="checkbox" checked={!s.heartbeat} onChange={(e) => chamber.setHeartbeat(!e.target.checked)} />
              <span>Watchdog test: pause the heartbeat. Within about 3 seconds the chamber should fade sound and lights to safe idle over 2 seconds, by itself. Untick to resume (sound stays off until you play again).</span>
            </label>
            {s.error && <p className="guard-note lim">{s.error}</p>}
          </section>

          <section className="card" aria-label="Drive test">
            <h2>Drive test</h2>
            <div className="layer-grid">
              <FreqSlider label="Frequency" value={f} onChange={setF} />
              <label className="num"><span>Level</span><span className="num-row"><input type="range" min={0} max={0.6} step={0.01} value={a} onChange={(e) => setA(+e.target.value)} aria-label="Level" /><small>{Math.round(a * 100)} %</small></span></label>
              <label className="sel"><span>Waveform</span><select value={wave} onChange={(e) => setWave(e.target.value as Wave)}><option>sine</option><option>triangle</option><option>soft-square</option></select></label>
              <label className="tog"><input type="checkbox" checked={second} onChange={(e) => setSecond(e.target.checked)} /> Second tone</label>
              {second && <FreqSlider label="Second tone" value={f2} onChange={setF2} />}
            </div>
            <div className="cta">
              <button className="btn primary" onClick={playTone}>Play (0.8 s ramp)</button>
              <button className="btn" onClick={() => chamber.stop(2000)}>Stop (2 s fade)</button>
            </div>
            {(f > 200 || (second && f2 > 200)) && <p className="guard-note">Above 200 Hz the ripples are under 4 mm (about 1 mm at 1440 Hz), need more shake to appear, and the tone is clearly audible. Start quietly. A bass shaker fades out up here; an exciter or small woofer reaches higher. <Label kind="Estimated" /></p>}
            {s.lastNotes.length > 0 && <p className="guard-note lim">{s.lastNotes.join(" ")}</p>}
            <p className="fine">The app guards every tone before sending it, and the chamber guards it again: two tones that beat at 3-60 Hz get the weaker one turned down to 10 %. Low frequencies are turned down below 20 Hz to protect the transducer.</p>
          </section>

          <section className="card" aria-label="Lights">
            <h2>LED ring</h2>
            <div className="ring-wrap">
              <RingPreview link={s.link} scene={s.scene} pixels={s.info?.leds ?? 24} />
              <div>
                <div className="chips">
                  {MODES.map(([m, l]) => <button key={m} className={`chip ${mode === m ? "on" : ""}`} aria-pressed={mode === m} onClick={() => setMode(m)}>{l}</button>)}
                </div>
                <div className="layer-grid">
                  <label className="sel"><span>Colours</span><select value={pal} onChange={(e) => setPal(e.target.value)}>{styles.map((x) => <option key={x.id} value={x.id}>{x.id} {x.name}</option>)}</select></label>
                  {mode === "pattern" && <label className="num"><span>Symmetry</span><span className="num-row"><input type="range" min={2} max={12} step={1} value={n} onChange={(e) => setN(+e.target.value)} aria-label="Symmetry" /><small>{n}-fold</small></span></label>}
                  <label className="num"><span>Brightness</span><span className="num-row"><input type="range" min={0} max={1} step={0.05} value={bri} onChange={(e) => setBri(+e.target.value)} aria-label="Brightness" /><small>{Math.round(bri * 100)} %</small></span></label>
                </div>
                {mode === "octave" && <p className="fine">Octave Colour: {f} Hz moved up {oc.octaves} octaves is {oc.thz.toFixed(0)} THz, {oc.nm.toFixed(0)} nm. An {OCTAVE_LABEL}.</p>}
                {mode === "hue" && <p className="fine">Frequency colour follows the drive frequency ({f} Hz) from red at 5 Hz to violet at 1440 Hz.</p>}
                <button className="btn primary" onClick={() => chamber.light(scene)}>Show on the ring</button>
                <p className="fine">Every pixel goes through the flicker guard in the app and again in the chamber: changes fade over at least a third of a second, never more than 3 per second. <Label kind="Simulated" /> preview for real hardware shows the scene sent.</p>
              </div>
            </div>
          </section>

          <details className="more-dl">
            <summary>Messages ({s.log.length})</summary>
            <pre className="log">{s.log.slice(-20).map((l) => `${l.dir === "out" ? "→" : "←"} ${l.text}`).join("\n")}</pre>
          </details>
        </>
      )}
      <section className="card" aria-label="Build and safety">
        <h2>Build it safely</h2>
        <p className="fine">24 V DC or less inside the chamber, from a listed adapter on a GFCI / RCD outlet. Electronics above the water line, a fuse on the DC line, a drip loop on every cable. Water only (never mercury). PETG or ASA near warm parts.</p>
        <p className="links">
          <a className="chip" href="./hardware/hardware-safety.html">Hardware safety and checklist</a>
          <a className="chip" href="./hardware/build-guide.html">Build guide and wiring</a>
          <a className="chip" href="./hardware/bom.html">Parts list</a>
          <a className="chip" href={href("build")}>Firmware downloads</a>
          <a className="chip" href={href("studio")}>Tone Studio (send drive layers here)</a>
        </p>
      </section>
    </div>
  );
}
