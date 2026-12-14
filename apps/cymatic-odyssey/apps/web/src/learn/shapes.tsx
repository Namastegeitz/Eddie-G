import { roseRadius, type StarPolygon } from "@clc/core-physics";

const pt = (r: number, a: number, c = 50) => `${(c + r * Math.sin(a)).toFixed(2)},${(c - r * Math.cos(a)).toFixed(2)}`;

/** Star polygon {n/k} (or its compound) inscribed in a circle; the plain n-gon when there is none. */
export function StarSvg({ n, star, size = 120 }: { n: number; star?: StarPolygon; size?: number }) {
  const k = star?.k ?? 1;
  const g = star?.compound ?? 1;
  const paths: string[] = [];
  const pts = n / g;
  for (let c = 0; c < g; c++) {
    const seq: string[] = [];
    for (let i = 0; i <= pts; i++) seq.push(pt(42, (2 * Math.PI * (c + ((i * k) % n))) / n));
    paths.push(`M${seq.join("L")}`);
  }
  return (
    <svg viewBox="0 0 100 100" width={size} height={size} role="img" aria-label={star ? `star polygon ${star.label}` : `regular ${n}-gon`}>
      <circle cx="50" cy="50" r="42" fill="none" stroke="#262b52" strokeWidth="0.8" />
      {paths.map((d, i) => <path key={i} d={d} fill="none" stroke="#ffd27a" strokeWidth="1.6" strokeLinejoin="round" />)}
    </svg>
  );
}

/** Rose curve with n petals, drawn as its visible outline. */
export function RoseSvg({ rose, size = 120, label }: { rose: { k: number; abs: boolean }; size?: number; label: string }) {
  const seq: string[] = [];
  for (let i = 0; i <= 720; i++) {
    const a = (2 * Math.PI * i) / 720;
    seq.push(pt(42 * roseRadius(a, rose), a));
  }
  return (
    <svg viewBox="0 0 100 100" width={size} height={size} role="img" aria-label={label}>
      <path d={`M${seq.join("L")}Z`} fill="rgba(127,212,255,0.18)" stroke="#7fd4ff" strokeWidth="1.4" strokeLinejoin="round" />
    </svg>
  );
}
