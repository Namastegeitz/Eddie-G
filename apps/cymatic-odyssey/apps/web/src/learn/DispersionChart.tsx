import { useMemo, useState } from "react";
import { wavelengthMm } from "@clc/core-physics";
import { AUDIO } from "@clc/core-safety";

/**
 * λ against drive frequency for three depths (log y). Series colours: the validated categorical slots 1-3
 * (dark mode) checked against this app's panel colour; text stays in text inks; legend plus direct labels at
 * the left end where the lines are apart; crosshair tooltip on hover; the spec's table sits below the chart.
 */
const SERIES = [
  { depth: 3, color: "#338ced" },
  { depth: 10, color: "#e76624" },
  { depth: 30, color: "#00a888" },
];
const W = 640, H = 300, L = 52, R = 18, T = 14, B = 40;
const [F0, F1] = AUDIO.driveHz;
const Y0 = 0.5, Y1 = 300;
/** log frequency axis over the whole drive range (5-1440 Hz) */
const sx = (f: number) => L + (Math.log(f / F0) / Math.log(F1 / F0)) * (W - L - R);
const sy = (lam: number) => T + (1 - (Math.log10(lam) - Math.log10(Y0)) / (Math.log10(Y1) - Math.log10(Y0))) * (H - T - B);

export function DispersionChart({ driveHz, depthMm }: { driveHz: number; depthMm: number }) {
  const lines = useMemo(() => SERIES.map((s) => {
    const pts: Array<[number, number]> = [];
    for (let i = 0; i <= 300; i++) { const f = F0 * Math.pow(F1 / F0, i / 300); pts.push([f, wavelengthMm(f, s.depth)]); }
    return { ...s, pts };
  }), []);
  const [hover, setHover] = useState<number | null>(null);
  const cur = wavelengthMm(driveHz, depthMm);
  const onMove = (e: React.PointerEvent<SVGSVGElement>) => {
    const box = e.currentTarget.getBoundingClientRect();
    const x = ((e.clientX - box.left) / box.width) * W;
    const raw = F0 * Math.pow(F1 / F0, (x - L) / (W - L - R));
    const f = raw < 100 ? Math.round(raw) : Math.round(raw / 5) * 5;
    setHover(f >= F0 && f <= F1 ? f : null);
  };
  return (
    <figure className="chart-fig">
      <div className="legend" aria-hidden="true">
        {SERIES.map((s) => <span key={s.depth}><i style={{ background: s.color }} />{s.depth} mm deep</span>)}
      </div>
      <svg viewBox={`0 0 ${W} ${H}`} className="chart" role="img" aria-label="Wavelength on the water against drive frequency for 3, 10 and 30 mm of water"
        onPointerMove={onMove} onPointerLeave={() => setHover(null)}>
        <defs><clipPath id="plot-area"><rect x={L} y={T} width={W - L - R} height={H - T - B} /></clipPath></defs>
        {[0.5, 1, 2, 5, 10, 20, 50, 100, 200].map((v) => (
          <g key={v}>
            <line x1={L} x2={W - R} y1={sy(v)} y2={sy(v)} stroke="#1c2044" strokeWidth="1" />
            <text x={L - 8} y={sy(v) + 4} textAnchor="end" className="tick">{v}</text>
          </g>
        ))}
        {[5, 10, 20, 50, 100, 200, 500, 1440].map((v) => <text key={v} x={sx(v)} y={H - B + 18} textAnchor="middle" className="tick">{v}</text>)}
        <text x={(L + W - R) / 2} y={H - 6} textAnchor="middle" className="axis-label">drive frequency (Hz, log scale)</text>
        <text x={14} y={T + (H - T - B) / 2} textAnchor="middle" className="axis-label" transform={`rotate(-90 14 ${T + (H - T - B) / 2})`}>wavelength (mm, log scale)</text>
        {lines.map((s) => (
          <g key={s.depth}>
            <path clipPath="url(#plot-area)" d={`M${s.pts.map(([f, l]) => `${sx(f).toFixed(1)},${sy(l).toFixed(1)}`).join("L")}`} fill="none" stroke={s.color} strokeWidth="2" strokeLinejoin="round" strokeLinecap="round" />
            <text x={sx(s.pts[0]![0]) + 8} y={sy(s.pts[0]![1]) + 4} className="direct">{s.depth} mm</text>
          </g>
        ))}
        <circle cx={sx(driveHz)} cy={sy(cur)} r="6" fill="#ffd27a" stroke="#10132c" strokeWidth="2" />
        {hover !== null && (
          <g pointerEvents="none">
            <line x1={sx(hover)} x2={sx(hover)} y1={T} y2={H - B} stroke="#a9aed4" strokeWidth="1" strokeDasharray="3 3" />
            {lines.map((s) => <circle key={s.depth} cx={sx(hover)} cy={sy(wavelengthMm(hover, s.depth))} r="4" fill={s.color} stroke="#10132c" strokeWidth="2" />)}
          </g>
        )}
      </svg>
      {hover !== null && (
        <div className="tip" role="status">
          <b>{hover} Hz drive</b> (water {hover / 2} Hz)
          {SERIES.map((s) => <span key={s.depth}><i style={{ background: s.color }} />{s.depth} mm: {wavelengthMm(hover, s.depth).toFixed(1)} mm</span>)}
        </div>
      )}
      <figcaption className="fine">Gold dot: your settings, {driveHz} Hz at {depthMm} mm → λ {cur.toFixed(1)} mm. Simulated (clean water at 20 °C); above about 30 Hz, surface tension takes over and depth barely matters.</figcaption>
    </figure>
  );
}
