import { useEffect, useRef } from "react";

/** Smallest denominator q ≤ 16 that represents the ratio well: the figure closes after q cycles of tone A. */
function cyclesToClose(r: number): number {
  let best = 1, err = Infinity;
  for (let q = 1; q <= 16; q++) {
    const e = Math.abs(r - Math.round(r * q) / q);
    if (e < err - 1e-9) { err = e; best = q; }
    if (e < 1e-6) break;
  }
  return best;
}

/** Lissajous figure of two tones (x = tone A, y = tone B). The figure drifts slowly; nothing flashes. */
export function Lissajous({ fa, fb, size = 220 }: { fa: number; fb: number; size?: number }) {
  const ref = useRef<HTMLCanvasElement>(null);
  useEffect(() => {
    const cv = ref.current;
    if (!cv) return;
    const dpr = Math.min(2, window.devicePixelRatio || 1);
    cv.width = size * dpr;
    cv.height = size * dpr;
    const g = cv.getContext("2d");
    if (!g) return;
    const reduce = matchMedia("(prefers-reduced-motion: reduce)").matches;
    let raf = 0, phase = 0, last = performance.now();
    const ratio = fb / fa;
    const cycles = cyclesToClose(ratio);
    const draw = (now: number) => {
      const dt = (now - last) / 1000;
      last = now;
      phase += reduce ? 0 : dt * 0.25;
      g.setTransform(dpr, 0, 0, dpr, 0, 0);
      g.fillStyle = "#07081a";
      g.fillRect(0, 0, size, size);
      g.strokeStyle = "rgba(127, 212, 255, 0.85)";
      g.lineWidth = 1.4;
      g.beginPath();
      const R = size * 0.42, c = size / 2, N = 1600;
      for (let i = 0; i <= N; i++) {
        const t = (i / N) * 2 * Math.PI * cycles;
        const x = c + R * Math.sin(t), y = c + R * Math.sin(ratio * t + phase);
        if (i === 0) g.moveTo(x, y);
        else g.lineTo(x, y);
      }
      g.stroke();
      if (!reduce) raf = requestAnimationFrame(draw);
    };
    raf = requestAnimationFrame(draw);
    return () => cancelAnimationFrame(raf);
  }, [fa, fb, size]);
  return <canvas ref={ref} className="liss" style={{ width: size, height: size }} aria-label={`Lissajous figure of ${fa.toFixed(1)} Hz against ${fb.toFixed(1)} Hz`} />;
}
