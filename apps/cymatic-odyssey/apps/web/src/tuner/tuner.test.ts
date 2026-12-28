import { describe, expect, it } from "vitest";
import { wavelengthMm } from "@clc/core-physics";
import { AUDIO } from "@clc/core-safety";
import { lintText } from "@clc/content";
import { BUILT_IN, harmonies, listTargets, logToText, nearestTarget, parseSaved, parseTargets, targetsToText, waterOptions } from "./model";

describe("tuner lists", () => {
  it("built-in lists: the 30 styles' drive frequencies, the tradition set and notes that follow A = 440 or 432", () => {
    const water = BUILT_IN.find((l) => l.id === "water")!;
    expect(water.targets.length).toBeGreaterThan(10);
    water.targets.forEach((t) => expect(t.hz).toBeGreaterThanOrEqual(AUDIO.driveHz[0]));
    const trad = BUILT_IN.find((l) => l.id === "tradition")!;
    expect(trad.targets.map((t) => t.hz)).toEqual([174, 285, 396, 417, 528, 639, 741, 852, 963]);
    expect(trad.kind).toBe("Tradition");
    expect(trad.claim).toBe("C-SOL-01");
    const notes = BUILT_IN.find((l) => l.id === "notes-a")!;
    const a440 = listTargets(notes, 440), a432 = listTargets(notes, 432);
    expect(a440.find((t) => t.name === "A4")!.hz).toBe(440);
    expect(a432.find((t) => t.name === "A4")!.hz).toBe(432);
    expect(a440[0]!.name).toBe("A2");
    expect(a440.at(-1)!.name).toBe("A5");
  });
  it("no built-in note text uses a never-say word", () => {
    for (const l of BUILT_IN) expect(lintText(`${l.name}. ${l.note ?? ""}`)).toEqual([]);
  });
  it("finds the nearest target in cents", () => {
    const n = nearestTarget(214, [{ hz: 213.4, name: "Bowl" }, { hz: 256, name: "C" }])!;
    expect(n.target.name).toBe("Bowl");
    expect(n.cents).toBeCloseTo(1200 * Math.log2(214 / 213.4), 6);
    expect(nearestTarget(100, [])).toBeNull();
  });
  it("shares a list as text and reads it back, ignoring junk lines", () => {
    const ts = [{ hz: 136.1, name: "Om" }, { hz: 213.4, name: "My bowl 1" }];
    expect(parseTargets(targetsToText(ts))).toEqual(ts);
    expect(parseTargets("432\n528,Love note\n hello \n0\n99999\n7,83 Schumann")).toEqual([
      { hz: 432, name: "432 Hz" }, { hz: 528, name: "Love note" }, { hz: 7.83, name: "Schumann" },
    ]);
  });
  it("a damaged save never breaks the page", () => {
    expect(parseSaved("{not json").lists[0]!.name).toBe("My bowls");
    const s = parseSaved(JSON.stringify({ lists: [{ id: "a", name: "Mine", targets: [{ hz: 200, name: "ok" }, { hz: "x", name: 3 }, null] }], activeId: "nope", a4: 9999, log: [{ t: "2026-01-01", hz: 1 }, { bad: 1 }], depthMm: 100 }));
    expect(s.lists[0]!.targets).toEqual([{ hz: 200, name: "ok" }]);
    expect(s.activeId).toBe("a");
    expect(s.a4).toBe(480);
    expect(s.log.length).toBe(1);
    expect(s.depthMm).toBe(20);
  });
});

describe("send to the water", () => {
  it("offers every octave of the note inside the drive range, with simulated ripple sizes", () => {
    const { options, best } = waterOptions(213.4, 5);
    expect(options.map((o) => o.octaves)).toEqual([-5, -4, -3, -2, -1, 0, 1, 2]);
    options.forEach((o) => {
      expect(o.hz).toBeGreaterThanOrEqual(AUDIO.driveHz[0]);
      expect(o.hz).toBeLessThanOrEqual(AUDIO.driveHz[1]);
      expect(o.wavelengthMm).toBeCloseTo(wavelengthMm(o.hz, 5), 9);
    });
    // lower octaves make bigger ripples
    for (let i = 1; i < options.length; i++) expect(options[i]!.wavelengthMm).toBeLessThan(options[i - 1]!.wavelengthMm);
    // the suggestion is the octave nearest 8 mm ripples
    const d = (x: number) => Math.abs(Math.log(x / 8));
    options.forEach((o) => expect(d(best!.wavelengthMm)).toBeLessThanOrEqual(d(o.wavelengthMm)));
  });
  it("brings very high and very low notes into range too", () => {
    expect(waterOptions(5000).options.every((o) => o.hz <= 1440 && o.hz >= 5)).toBe(true);
    expect(waterOptions(5000).options.length).toBeGreaterThan(5);
    expect(waterOptions(7.83).options[0]!.hz).toBeCloseTo(7.83, 9);
    expect(waterOptions(0).best).toBeNull();
  });
});

describe("harmony helper and log", () => {
  it("gives pure-interval partners inside the listening range", () => {
    const h = harmonies(200);
    expect(h.find((x) => x.ratio === "3:2")!.hz).toBe(300);
    expect(h.find((x) => x.ratio === "2:1")!.hz).toBe(400);
    expect(harmonies(1500).every((x) => x.hz <= AUDIO.listenHz[1])).toBe(true);
  });
  it("copies the log as plain text", () => {
    const t = logToText([{ t: "2026-12-28T10:00:00Z", hz: 213.4, note: "A3 −40 ¢", what: "bowl", partials: [213.4, 578.3] }]);
    expect(t).toMatch(/213\.4 Hz/);
    expect(t).toMatch(/bowl/);
    expect(t).toMatch(/partials 213\.4 \/ 578\.3 Hz/);
  });
});
