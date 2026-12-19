import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { BLE, chunk, encode, isEnvelope, LineFramer, PROTOCOL_VERSION, validate, WATCHDOG_FADE_MS, WATCHDOG_TIMEOUT_MS } from "./index";

const vectors = JSON.parse(readFileSync(new URL("../vectors.json", import.meta.url), "utf8")) as { cases: Array<{ name: string; in: unknown; out?: unknown; error?: string }> };

describe("protocol v1 (spec 3.2)", () => {
  it("accepts the spec's message types", () => {
    for (const t of ["hello", "drive", "light", "heartbeat", "status", "stop"]) expect(isEnvelope({ v: 1, type: t })).toBe(true);
    expect(isEnvelope({ v: 2, type: "hello" })).toBe(false);
    expect(PROTOCOL_VERSION).toBe(1);
  });
  it("watchdog: 3 s timeout, 2 s fade", () => {
    expect(WATCHDOG_TIMEOUT_MS).toBe(3000);
    expect(WATCHDOG_FADE_MS).toBe(2000);
  });
  for (const c of vectors.cases) {
    it(`vector: ${c.name}`, () => {
      const r = validate(c.in);
      if (c.error) {
        expect(r.ok).toBe(false);
        if (!r.ok) expect(r.code).toBe(c.error);
      } else {
        expect(r.ok).toBe(true);
        if (r.ok) expect(r.msg).toEqual(c.out);
      }
    });
  }
  it("frames lines across chunk boundaries and survives BLE-sized pieces", () => {
    const f = new LineFramer();
    const text = encode({ v: 1, type: "light", scene: { mode: "palette", colors: Array(8).fill("#aabbcc"), fade_ms: 1500, brightness: 1, n: 6, hz: 40 } }) + encode({ v: 1, type: "status" });
    const parts = chunk(text, 7);
    const lines = parts.flatMap((p) => f.push(p));
    expect(lines).toHaveLength(2);
    expect(JSON.parse(lines[1]!)).toEqual({ v: 1, type: "status" });
    expect(chunk(text).every((p) => p.length <= BLE.chunk)).toBe(true);
  });
});
