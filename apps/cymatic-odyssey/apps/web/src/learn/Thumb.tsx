import { useEffect, useRef } from "react";

/**
 * Small still picture of a field f(x, y) in [-1, 1] over the unit disc (or square), drawn on the CPU.
 * Diverging colours: troughs blue, crests gold, still water dark. Labelled SIMULATION by its caller.
 */
export function FieldThumb({ fn, size = 132, shape = "disc", label }: { fn: (x: number, y: number) => number; size?: number; shape?: "disc" | "square"; label: string }) {
  const ref = useRef<HTMLCanvasElement>(null);
  useEffect(() => {
    const cv = ref.current;
    if (!cv) return;
    const N = Math.min(140, size);
    cv.width = N;
    cv.height = N;
    const g = cv.getContext("2d");
    if (!g) return;
    const img = g.createImageData(N, N);
    const vals = new Float32Array(N * N);
    let m = 1e-9;
    for (let j = 0; j < N; j++)
      for (let i = 0; i < N; i++) {
        const x = ((i + 0.5) / N) * 2 - 1, y = 1 - ((j + 0.5) / N) * 2;
        const inside = shape === "square" || x * x + y * y <= 1;
        const v = inside ? fn(x, y) : NaN;
        vals[j * N + i] = v;
        if (inside && Number.isFinite(v)) m = Math.max(m, Math.abs(v));
      }
    for (let k = 0; k < N * N; k++) {
      const v = vals[k]! / m, o = k * 4;
      if (!Number.isFinite(v)) {
        img.data.set([7, 8, 26, 255], o);
        continue;
      }
      // dark at 0, blue for troughs, gold for crests; nodal lines (v ≈ 0) stay dark like Chladni sand lines
      const a = Math.min(1, Math.abs(v) * 1.15);
      const c = v >= 0 ? [255, 214, 140] : [110, 190, 255];
      img.data.set([12 + (c[0]! - 12) * a, 14 + (c[1]! - 14) * a, 32 + (c[2]! - 32) * a, 255], o);
    }
    g.putImageData(img, 0, 0);
  }, [fn, size, shape]);
  return <canvas ref={ref} className={`thumb ${shape}`} style={{ width: size, height: size }} role="img" aria-label={label} />;
}
