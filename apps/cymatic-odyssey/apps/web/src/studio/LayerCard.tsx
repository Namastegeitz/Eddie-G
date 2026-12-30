import type { Bus, GlideCurve, Layer, LayerMode, Waveform } from "@clc/core-audio";
import { carrierRange } from "@clc/core-audio";

const MODES: Array<[LayerMode, string]> = [
  ["pure", "Pure tone"],
  ["binaural", "Binaural (headphones)"],
  ["monaural", "Monaural beat"],
  ["isochronic", "Isochronic pulses"],
  ["bilateral", "Bilateral Pulse (headphones)"],
];
const BUSES: Array<[Bus, string]> = [["listen", "Listen"], ["drive", "Drive (water)"], ["both", "Both"]];
const WAVES: Waveform[] = ["sine", "triangle", "soft-square"];

function Num({ label, value, min, max, step = 0.1, unit, onChange }: { label: string; value: number; min: number; max: number; step?: number; unit?: string; onChange: (v: number) => void }) {
  return (
    <label className="num">
      <span>{label}</span>
      <span className="num-row">
        <input type="range" min={min} max={max} step={step} value={value} onChange={(e) => onChange(+e.target.value)} aria-label={label} />
        <input type="number" min={min} max={max} step={step} value={Number(value.toFixed(3))} onChange={(e) => e.target.value !== "" && onChange(+e.target.value)} aria-label={`${label} value`} />
        {unit && <small>{unit}</small>}
      </span>
    </label>
  );
}

export function LayerCard({ l, warnings, lockedTo, onChange, onRemove }: {
  l: Layer;
  warnings: string[];
  lockedTo?: string;
  onChange: (next: Layer) => void;
  onRemove: () => void;
}) {
  const set = (p: Partial<Layer>) => onChange({ ...l, ...p });
  const [lo, hi] = carrierRange(l);
  const beatLabel = l.mode === "isochronic" ? "Pulse rate" : l.mode === "bilateral" ? "Alternations per second" : "Beat";
  const beatRange: [number, number, number] = l.mode === "bilateral" ? [0.5, 1.5, 0.05] : l.mode === "isochronic" ? [0.5, 30, 0.5] : [0.5, 30, 0.01];
  const earOnly = l.mode === "binaural" || l.mode === "bilateral";
  return (
    <article className={`layer ${l.mute ? "muted" : ""}`} aria-label={`Layer ${l.label}`}>
      <header className="layer-head">
        <input className="layer-name" value={l.label} onChange={(e) => set({ label: e.target.value })} aria-label="Layer name" />
        <div className="layer-tools">
          <button className={`chip ${l.mute ? "on" : ""}`} aria-pressed={!!l.mute} onClick={() => set({ mute: !l.mute })}>Mute</button>
          <button className={`chip ${l.solo ? "on" : ""}`} aria-pressed={!!l.solo} onClick={() => set({ solo: !l.solo })}>Solo</button>
          <button className="chip" onClick={onRemove} aria-label={`Remove ${l.label}`}>Remove</button>
        </div>
      </header>
      <div className="layer-grid">
        <label className="sel"><span>Mode</span>
          <select value={l.mode} onChange={(e) => set({ mode: e.target.value as LayerMode })}>
            {MODES.map(([v, n]) => <option key={v} value={v}>{n}</option>)}
          </select>
        </label>
        <label className="sel"><span>Bus</span>
          <select value={earOnly ? "listen" : l.bus} disabled={earOnly} onChange={(e) => set({ bus: e.target.value as Bus })}>
            {BUSES.map(([v, n]) => <option key={v} value={v}>{n}</option>)}
          </select>
        </label>
        <label className="sel"><span>Waveform</span>
          <select value={l.waveform} onChange={(e) => set({ waveform: e.target.value as Waveform })}>
            {WAVES.map((w) => <option key={w}>{w}</option>)}
          </select>
        </label>
        {lockedTo ? (
          <p className="lock">Frequency locked to {lockedTo} at {l.ratioLock!.p}/{l.ratioLock!.q}. <button className="linklike" onClick={() => { const { ratioLock: _r, ...rest } = l; onChange(rest as Layer); }}>Unlock</button></p>
        ) : (
          <Num label={l.mode === "binaural" ? "Carrier" : "Frequency"} value={l.carrierHz} min={lo} max={hi} step={0.1} unit="Hz" onChange={(v) => set({ carrierHz: v, glide: undefined })} />
        )}
        {l.mode !== "pure" && <Num label={beatLabel} value={l.beatHz} min={beatRange[0]} max={beatRange[1]} step={beatRange[2]} unit={l.mode === "bilateral" ? "/s" : "Hz"} onChange={(v) => set({ beatHz: v })} />}
        {l.mode === "isochronic" && <Num label="Duty" value={l.duty ?? 0.5} min={0.4} max={0.6} step={0.01} onChange={(v) => set({ duty: v })} />}
        <Num label="Level" value={l.gain} min={0} max={1} step={0.01} onChange={(v) => set({ gain: v })} />
        {!earOnly && !l.rotateHz && <Num label="Pan (left to right)" value={l.pan} min={-1} max={1} step={0.05} onChange={(v) => set({ pan: v })} />}
      </div>
      <details className="adv">
        <summary>Glide, swell, movement</summary>
        <div className="layer-grid">
          <Num label="Glide to" value={l.glide?.targetHz ?? l.carrierHz} min={lo} max={hi} step={0.1} unit="Hz" onChange={(v) => set({ glide: { targetHz: v, durationS: l.glide?.durationS ?? 10, curve: l.glide?.curve ?? "exponential" } })} />
          <Num label="Glide time" value={l.glide?.durationS ?? 10} min={0.1} max={1200} step={0.1} unit="s" onChange={(v) => set({ glide: { targetHz: l.glide?.targetHz ?? l.carrierHz, durationS: v, curve: l.glide?.curve ?? "exponential" } })} />
          <label className="sel"><span>Glide curve</span>
            <select value={l.glide?.curve ?? "exponential"} onChange={(e) => set({ glide: { targetHz: l.glide?.targetHz ?? l.carrierHz, durationS: l.glide?.durationS ?? 10, curve: e.target.value as GlideCurve } })}>
              <option value="exponential">exponential (musical)</option><option value="linear">linear</option><option value="ease">ease in and out</option>
            </select>
          </label>
          <Num label="Slow swell rate" value={l.slowLFO?.hz ?? 0} min={0} max={0.5} step={0.01} unit="Hz" onChange={(v) => set({ slowLFO: v > 0 ? { hz: v, depth: l.slowLFO?.depth ?? 0.3 } : undefined })} />
          {l.slowLFO && <Num label="Swell depth" value={l.slowLFO.depth} min={0} max={0.9} step={0.01} onChange={(v) => set({ slowLFO: { hz: l.slowLFO!.hz, depth: v } })} />}
          {l.mode === "binaural" && (
            <label className="tog"><input type="checkbox" checked={!!l.earSwap} onChange={(e) => set({ earSwap: e.target.checked ? { periodS: 30, crossfadeS: 3 } : undefined, group: e.target.checked ? "hemispheric" : l.group })} /> Ear Swap every {l.earSwap?.periodS ?? 30} s</label>
          )}
          {l.earSwap && <Num label="Swap every" value={l.earSwap.periodS} min={4} max={300} step={1} unit="s" onChange={(v) => set({ earSwap: { periodS: v, crossfadeS: Math.min(l.earSwap!.crossfadeS, v / 2) } })} />}
          {!earOnly && (
            <label className="tog"><input type="checkbox" checked={!!l.rotateHz} onChange={(e) => set({ rotateHz: e.target.checked ? 0.1 : undefined, group: e.target.checked ? "hemispheric" : l.group })} /> Rotating Field (circles your head)</label>
          )}
          {l.rotateHz !== undefined && <Num label="Rotation" value={l.rotateHz} min={0.05} max={0.2} step={0.01} unit="Hz" onChange={(v) => set({ rotateHz: v })} />}
          {l.mode === "bilateral" && <label className="tog"><input type="checkbox" checked={!!l.noise} onChange={(e) => set({ noise: e.target.checked })} /> Soft noise instead of a tone</label>}
        </div>
      </details>
      {warnings.length > 0 && <ul className="layer-warn">{warnings.map((w) => <li key={w}>{w}</li>)}</ul>}
    </article>
  );
}
