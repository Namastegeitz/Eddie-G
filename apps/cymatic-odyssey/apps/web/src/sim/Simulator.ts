import { guardModulationHz, type SafetyGuardian } from "@clc/core-safety";
import { radialProfile } from "@clc/core-physics";
import { hexToRgb, renderCPU, type FieldParams, type ShadeParams } from "./field";
import { FRAG, VERT } from "./shaders";

export interface SimSettings extends FieldParams {
  view: "reflect" | "project";
  ringAngleDeg: number;
  focus: number;
  palette: [string, string, string];
  /** display rate of the standing wave, Hz; slowed down on purpose (the real water moves at 5-100 Hz) */
  motionHz: number;
  zoom: number;
  /** "projection mode" (full screen): contrast capped */
  projection: boolean;
}

export interface SimStats {
  fps: number;
  tier: number;
  tierLabel: string;
  backend: "webgl2" | "cpu";
  /** luminance-modulation rate actually shown (always under 3 Hz) */
  shownHz: number;
}

const TIERS = [1, 0.75, 0.5, 0.35];
const TIER_LABEL = ["High", "Medium", "Low", "Lowest"];
const PROFILE_W = 1024;
export const PROJECTION_CONTRAST = 0.6;

/**
 * The water simulator (spec 5.6). WebGL2 when available, a CPU renderer otherwise. Every frame's overall
 * brightness goes through the Safety Guardian's flicker guard, the standing wave is slowed to a gentle
 * breath (its brightness changes at most twice a second), and discrete changes (source, view, modes) dip
 * through a ≥333 ms fade instead of jumping. Quality tiers drop the resolution until it holds 30 fps.
 */
export class Simulator {
  private gl: WebGL2RenderingContext | null = null;
  private prog: WebGLProgram | null = null;
  private tex: WebGLTexture | null = null;
  private loc = new Map<string, WebGLUniformLocation | null>();
  private raf = 0;
  private t = 0;
  private last = 0;
  private frames = 0;
  private fpsT = 0;
  private fps = 0;
  private goodSecs = 0;
  private tier = 0;
  private s: SimSettings;
  private pending: SimSettings | null = null;
  private exposure = 0;
  private dim = false;
  private reduceMotion: boolean;
  private ctx2d: CanvasRenderingContext2D | null = null;
  private img: ImageData | null = null;
  private profileKey = "";
  onStats: ((s: SimStats) => void) | null = null;
  readonly backend: "webgl2" | "cpu";

  constructor(private readonly canvas: HTMLCanvasElement, initial: SimSettings, private readonly guardian: SafetyGuardian, opts: { forceCpu?: boolean } = {}) {
    this.s = initial;
    this.reduceMotion = typeof matchMedia !== "undefined" && matchMedia("(prefers-reduced-motion: reduce)").matches;
    const gl = opts.forceCpu ? null : canvas.getContext("webgl2", { antialias: false, alpha: false, preserveDrawingBuffer: false });
    if (gl && this.initGl(gl)) {
      this.gl = gl;
      this.backend = "webgl2";
    } else {
      this.backend = "cpu";
      this.ctx2d = canvas.getContext("2d");
      this.tier = 2;
    }
  }

  private initGl(gl: WebGL2RenderingContext): boolean {
    const sh = (type: number, src: string) => {
      const o = gl.createShader(type)!;
      gl.shaderSource(o, src);
      gl.compileShader(o);
      if (!gl.getShaderParameter(o, gl.COMPILE_STATUS)) throw new Error(gl.getShaderInfoLog(o) ?? "shader error");
      return o;
    };
    try {
      const p = gl.createProgram()!;
      gl.attachShader(p, sh(gl.VERTEX_SHADER, VERT));
      gl.attachShader(p, sh(gl.FRAGMENT_SHADER, FRAG));
      gl.linkProgram(p);
      if (!gl.getProgramParameter(p, gl.LINK_STATUS)) throw new Error(gl.getProgramInfoLog(p) ?? "link error");
      gl.useProgram(p);
      const buf = gl.createBuffer();
      gl.bindBuffer(gl.ARRAY_BUFFER, buf);
      gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 1, -1, -1, 1, 1, 1]), gl.STATIC_DRAW);
      const a = gl.getAttribLocation(p, "aPos");
      gl.enableVertexAttribArray(a);
      gl.vertexAttribPointer(a, 2, gl.FLOAT, false, 0, 0);
      this.tex = gl.createTexture();
      gl.bindTexture(gl.TEXTURE_2D, this.tex);
      gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR);
      gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.LINEAR);
      gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
      gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
      this.prog = p;
      return true;
    } catch (e) {
      console.warn("WebGL2 simulator unavailable, using the CPU renderer:", e);
      return false;
    }
  }

  private u(name: string) {
    if (!this.loc.has(name)) this.loc.set(name, this.gl!.getUniformLocation(this.prog!, name));
    return this.loc.get(name)!;
  }

  /** Continuous changes (frequency, steepness, colours) apply at once; discrete ones fade through dark first. */
  update(next: SimSettings) {
    const discrete = next.source !== this.s.source || next.view !== this.s.view || next.N !== this.s.N ||
      next.modes.map((m) => `${m.n}:${m.jp}`).join() !== this.s.modes.map((m) => `${m.n}:${m.jp}`).join();
    if (discrete && this.exposure > 0.2) {
      this.pending = next;
      this.dim = true;
    } else this.s = next;
  }

  start() {
    if (this.raf) return;
    this.last = performance.now();
    this.fpsT = this.last;
    const loop = (now: number) => {
      this.raf = requestAnimationFrame(loop);
      this.frame(now);
    };
    this.raf = requestAnimationFrame(loop);
  }

  stop() {
    cancelAnimationFrame(this.raf);
    this.raf = 0;
  }

  /** The standing wave's breathing rate actually shown: brightness changes twice per cycle, kept under 3 Hz. */
  shownHz(): number {
    if (this.reduceMotion) return 0;
    return guardModulationHz(2 * Math.min(0.5, Math.max(0, this.s.motionHz))).hz;
  }

  private frame(now: number) {
    const dt = Math.min(0.1, (now - this.last) / 1000);
    this.last = now;
    const shown = this.shownHz();
    this.t += dt * (shown / 2);
    // overall brightness target -> Safety Guardian flicker guard (slew-limited, ≤3 transitions/s)
    const target = this.dim ? 0.1 : 1;
    this.exposure = this.guardian.light("simulator", { r: target, g: target, b: target }, now).r;
    if (this.dim && this.exposure <= 0.15 && this.pending) {
      this.s = this.pending;
      this.pending = null;
      this.dim = false;
    }
    const osc = this.reduceMotion ? 1 : Math.cos(2 * Math.PI * this.t);
    this.resize();
    if (this.gl) this.drawGl(osc);
    else this.drawCpu(osc);
    this.frames++;
    if (now - this.fpsT >= 1000) {
      this.fps = (this.frames * 1000) / (now - this.fpsT);
      this.frames = 0;
      this.fpsT = now;
      if (this.fps < 30 && this.tier < TIERS.length - 1) {
        this.tier++;
        this.goodSecs = 0;
      } else if (this.fps > 55) {
        if (++this.goodSecs >= 3 && this.tier > 0 && this.backend === "webgl2") {
          this.tier--;
          this.goodSecs = 0;
        }
      } else this.goodSecs = 0;
      this.onStats?.({ fps: this.fps, tier: this.tier, tierLabel: TIER_LABEL[this.tier]!, backend: this.backend, shownHz: shown });
    }
  }

  private resize() {
    const css = this.canvas.getBoundingClientRect();
    const dpr = Math.min(2, globalThis.devicePixelRatio || 1);
    const scale = this.backend === "cpu" ? Math.min(1, 200 / Math.max(1, css.width)) : TIERS[this.tier]!;
    const w = Math.max(64, Math.round(css.width * dpr * scale)), h = Math.max(64, Math.round(css.height * dpr * scale));
    if (this.canvas.width !== w || this.canvas.height !== h) {
      this.canvas.width = w;
      this.canvas.height = h;
      this.img = null;
    }
  }

  private shadeParams(): ShadeParams {
    const s = this.s;
    return {
      view: s.view,
      ringAngle: (s.ringAngleDeg * Math.PI) / 180,
      ringWidth: 0.1,
      focus: s.focus,
      kEff: s.source === "nwave" ? s.k : Math.max(...s.modes.map((m) => m.jp), 1),
      steep: s.steep,
      palette: s.palette.map(hexToRgb) as [number, number, number][],
      contrast: s.projection ? PROJECTION_CONTRAST : 1,
      exposure: this.exposure,
    };
  }

  private drawGl(osc: number) {
    const gl = this.gl!, s = this.s, sp = this.shadeParams();
    gl.viewport(0, 0, this.canvas.width, this.canvas.height);
    const ar = this.canvas.width / this.canvas.height;
    gl.uniform2f(this.u("uAspect"), ar >= 1 ? ar : 1, ar >= 1 ? 1 : 1 / ar);
    gl.uniform1f(this.u("uZoom"), s.zoom);
    gl.uniform1i(this.u("uSource"), s.source === "nwave" ? 1 : 0);
    gl.uniform1i(this.u("uView"), s.view === "reflect" ? 0 : 1);
    gl.uniform1i(this.u("uN"), Math.max(1, Math.min(12, s.N)));
    gl.uniform1f(this.u("uK"), s.k);
    const ph = new Float32Array(12);
    s.phases.slice(0, 12).forEach((v, i) => (ph[i] = v));
    gl.uniform1fv(this.u("uPh"), ph);
    const modes = s.modes.slice(0, 4);
    gl.uniform1i(this.u("uModes"), modes.length);
    const f4 = (fn: (m: (typeof modes)[number]) => number) => { const a = new Float32Array(4); modes.forEach((m, i) => (a[i] = fn(m))); return a; };
    gl.uniform1fv(this.u("uMN"), f4((m) => m.n));
    gl.uniform1fv(this.u("uMJp"), f4((m) => m.jp));
    gl.uniform1fv(this.u("uMAmp"), f4((m) => m.amp));
    gl.uniform1fv(this.u("uMPh"), f4((m) => m.phase));
    this.uploadProfiles(modes);
    gl.uniform1i(this.u("uProf"), 0);
    gl.uniform1f(this.u("uSteep"), s.steep * osc);
    gl.uniform1f(this.u("uSteepAbs"), s.steep);
    gl.uniform1f(this.u("uKEff"), sp.kEff);
    gl.uniform1f(this.u("uFocus"), s.focus);
    gl.uniform1f(this.u("uRingA"), sp.ringAngle);
    gl.uniform1f(this.u("uRingW"), sp.ringWidth);
    gl.uniform3fv(this.u("uPal0"), sp.palette[0]!);
    gl.uniform3fv(this.u("uPal1"), sp.palette[1]!);
    gl.uniform3fv(this.u("uPal2"), sp.palette[2]!);
    gl.uniform1f(this.u("uContrast"), sp.contrast);
    gl.uniform1f(this.u("uExposure"), sp.exposure);
    gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4);
  }

  /** Radial Bessel profiles (J, J′/j′, J″/j′², kept within ±1 for half-float precision), one row per mode. */
  private uploadProfiles(modes: SimSettings["modes"]) {
    const key = modes.map((m) => `${m.n}:${m.jp}`).join("|");
    if (key === this.profileKey) return;
    this.profileKey = key;
    const gl = this.gl!;
    const data = new Float32Array(PROFILE_W * 4 * 4);
    modes.forEach((m, row) => {
      const p = radialProfile(m.n, m.jp, PROFILE_W);
      for (let i = 0; i < PROFILE_W; i++) {
        const o = (row * PROFILE_W + i) * 4;
        data[o] = p[i * 4]!;
        data[o + 1] = p[i * 4 + 1]! / m.jp;
        data[o + 2] = p[i * 4 + 2]! / (m.jp * m.jp);
        data[o + 3] = 1;
      }
    });
    gl.activeTexture(gl.TEXTURE0);
    gl.bindTexture(gl.TEXTURE_2D, this.tex);
    gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA16F, PROFILE_W, 4, 0, gl.RGBA, gl.FLOAT, data);
  }

  private drawCpu(osc: number) {
    const c = this.ctx2d;
    if (!c) return;
    const w = this.canvas.width, h = this.canvas.height;
    const px = renderCPU(w, h, this.s, this.shadeParams(), osc, this.s.zoom);
    if (!this.img || this.img.width !== w) this.img = c.createImageData(w, h);
    this.img.data.set(px);
    c.putImageData(this.img, 0, 0);
  }

  dispose() {
    this.stop();
    const gl = this.gl;
    if (gl) {
      if (this.tex) gl.deleteTexture(this.tex);
      if (this.prog) gl.deleteProgram(this.prog);
      gl.getExtension("WEBGL_lose_context")?.loseContext();
    }
  }
}
