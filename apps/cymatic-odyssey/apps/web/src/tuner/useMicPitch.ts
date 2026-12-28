import { useCallback, useEffect, useRef, useState } from "react";
import { detectPitch, partials, pitchFrameSize, PitchTracker, type Pitch } from "@clc/core-audio";

export interface MicState {
  on: boolean;
  error: string;
  /** latest frame (may be null between notes) */
  pitch: Pitch | null;
  /** steadied reading */
  reading: { hz: number; steady: boolean; spreadCents: number } | null;
  /** input level 0..1 (for the meter) */
  level: number;
}

export const canUseMic = () => typeof navigator !== "undefined" && !!navigator.mediaDevices?.getUserMedia;

/**
 * Listens to the microphone and reports the pitch about 20 times a second. Sound is analysed in memory on
 * this device and thrown away; nothing is recorded, stored or sent.
 */
export function useMicPitch() {
  const [st, setSt] = useState<MicState>({ on: false, error: "", pitch: null, reading: null, level: 0 });
  const tracker = useRef(new PitchTracker());
  const res = useRef<{ ctx: AudioContext; stream: MediaStream; timer: ReturnType<typeof setInterval> } | null>(null);
  const lastGood = useRef<{ frame: Float32Array; sr: number; rms: number; t: number } | null>(null);
  const hold = useRef(false);

  const stop = useCallback(() => {
    const r = res.current;
    res.current = null;
    if (r) {
      clearInterval(r.timer);
      r.stream.getTracks().forEach((t) => t.stop());
      void r.ctx.close().catch(() => {});
    }
    tracker.current.clear();
    setSt((s) => ({ ...s, on: false, pitch: null, reading: null, level: 0 }));
  }, []);

  const start = useCallback(async () => {
    if (res.current) return;
    if (!canUseMic()) {
      setSt((s) => ({ ...s, error: "This browser can't use the microphone." }));
      return;
    }
    try {
      // raw sound: no echo cancelling, noise suppression or automatic gain, which would bend the pitch
      const stream = await navigator.mediaDevices.getUserMedia({ audio: { echoCancellation: false, noiseSuppression: false, autoGainControl: false } });
      const ctx = new AudioContext();
      await ctx.resume();
      const src = ctx.createMediaStreamSource(stream);
      const an = ctx.createAnalyser();
      an.fftSize = pitchFrameSize(ctx.sampleRate);
      src.connect(an);
      const buf = new Float32Array(an.fftSize);
      const timer = setInterval(() => {
        if (hold.current) return;
        an.getFloatTimeDomainData(buf);
        const now = performance.now();
        const p = detectPitch(buf, ctx.sampleRate);
        tracker.current.push(p, now);
        if (p && p.clarity >= 0.8 && (!lastGood.current || p.rms >= lastGood.current.rms * 0.5 || now - lastGood.current.t > 500))
          lastGood.current = { frame: buf.slice(), sr: ctx.sampleRate, rms: p.rms, t: now };
        let peak = 0;
        for (let i = 0; i < buf.length; i++) peak = Math.max(peak, Math.abs(buf[i]!));
        setSt((s) => ({ ...s, pitch: p, reading: tracker.current.reading(now), level: Math.min(1, peak) }));
      }, 50);
      res.current = { ctx, stream, timer };
      setSt((s) => ({ ...s, on: true, error: "" }));
    } catch (e) {
      const name = (e as Error).name;
      setSt((s) => ({
        ...s,
        on: false,
        error: name === "NotAllowedError" ? "Microphone permission is off. Allow it for this app or site, then try again." : name === "NotFoundError" ? "No microphone found." : `Couldn't start the microphone: ${(e as Error).message}`,
      }));
    }
  }, []);

  useEffect(() => stop, [stop]);

  /** The bowl's pitch over the last 2 s and its strongest partials, if the sound was clear enough. */
  const captureBowl = useCallback(() => {
    const c = tracker.current.capture(performance.now(), 2000);
    if (!c) return null;
    const g = lastGood.current;
    const ps = g && performance.now() - g.t < 2500 ? partials(g.frame, g.sr) : [];
    return { ...c, partials: ps };
  }, []);

  const setHold = useCallback((on: boolean) => {
    hold.current = on;
  }, []);

  return { ...st, start, stop, captureBowl, setHold };
}
