import { useEffect, useState } from "react";
import type { Tone } from "@clc/core-protocol";
import { AudioEngine } from "@clc/core-audio/engine";
import type { ResolvedLayer } from "@clc/core-audio";
import { chamber, type ChamberState } from "../hardware/client";
import { href } from "../router";

/** Drive layers as tones for the chamber's own synth (pure and monaural; it has no gating yet). */
export function chamberTones(layers: ResolvedLayer[]): { tones: Tone[]; skipped: number } {
  const tones: Tone[] = [];
  let skipped = 0;
  const wave = (w: ResolvedLayer["waveform"]) => w;
  for (const l of layers) {
    if (l.bus === "listen" || l.mute || l.gated) continue;
    const a = Math.min(0.6, l.gain * 0.6);
    if (l.mode === "pure") tones.push({ f: l.carrierHz, a, wave: wave(l.waveform) });
    else if (l.mode === "monaural") tones.push({ f: l.carrierHz - l.beatHz / 2, a: a / 2, wave: wave(l.waveform) }, { f: l.carrierHz + l.beatHz / 2, a: a / 2, wave: wave(l.waveform) });
    else skipped++;
  }
  return { tones: tones.slice(0, 4), skipped };
}

/**
 * Where the DRIVE bus goes: a separate USB audio device (desktop browsers that can pick outputs), and/or
 * the chamber's own synth over Bluetooth/USB (the app sends tone settings, not audio).
 */
export function DriveOutputs({ engine, layers, playing, lab }: { engine: AudioEngine | null; layers: ResolvedLayer[]; playing: boolean; lab: boolean }) {
  const [devices, setDevices] = useState<MediaDeviceInfo[]>([]);
  const [deviceId, setDeviceId] = useState("");
  const [cs, setCs] = useState<ChamberState>(chamber.state);
  const [toChamber, setToChamber] = useState(false);
  useEffect(() => chamber.subscribe(setCs), []);
  const canPick = AudioEngine.canChooseOutput() && !!navigator.mediaDevices?.enumerateDevices;
  const list = async () => setDevices((await navigator.mediaDevices.enumerateDevices()).filter((d) => d.kind === "audiooutput" && d.deviceId !== "default"));
  useEffect(() => { if (canPick) void list(); }, [canPick]);
  const showNames = async () => {
    try {
      const s = await navigator.mediaDevices.getUserMedia({ audio: true }); // device names are hidden until a mic permission is granted
      s.getTracks().forEach((t) => t.stop());
    } catch { /* declined: numbered names it is */ }
    await list();
  };
  const { tones, skipped } = chamberTones(layers);
  // keep the chamber in step while sending is on
  const key = JSON.stringify(tones) + playing + lab;
  useEffect(() => {
    if (!toChamber || !cs.link) return;
    if (playing) void chamber.drive(tones, 800, lab);
    else void chamber.stop(3000);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [toChamber, key, !!cs.link]);

  return (
    <div className="drive-outs">
      {canPick && (
        <div className="layer-grid">
          <label className="sel"><span>Drive bus device</span>
            <select value={deviceId} onChange={async (e) => {
              const id = e.target.value;
              setDeviceId(id);
              await engine?.setDriveDevice(id || null);
            }}>
              <option value="">Same output as listening</option>
              {devices.map((d, i) => <option key={d.deviceId} value={d.deviceId}>{d.label || `Audio output ${i + 1}`}</option>)}
            </select>
          </label>
          {devices.some((d) => !d.label) && <button className="btn" onClick={showNames}>Show device names</button>}
        </div>
      )}
      {cs.link ? (
        <label className="tog">
          <input type="checkbox" checked={toChamber} onChange={(e) => setToChamber(e.target.checked)} />
          Send drive layers to the chamber ({cs.link.label}){skipped ? ` · ${skipped} layer(s) it can't play yet (isochronic)` : ""}
        </label>
      ) : (
        <p className="fine">Have a chamber? <a href={href("chamber")}>Connect it</a> and the Studio's drive layers can play on its own synth.</p>
      )}
    </div>
  );
}
