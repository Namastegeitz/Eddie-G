import { describe, expect, it } from "vitest";
import { predictDrivePattern, sigmaWater, wavelengthMm } from "./index";

// spec 5.2 fixtures (Simulated, clean water at 20 °C), tolerance ±1 %
const FIXTURES: Array<[number, number, number]> = [
  [10, 55.5, 66.2], [20, 23.6, 23.7], [30, 15.5, 15.5], [40, 11.9, 11.9], [60, 8.6, 8.6],
  [80, 6.9, 6.9], [100, 5.9, 5.9], [150, 4.4, 4.4], [200, 3.6, 3.6],
];

describe("dispersion", () => {
  it("uses σ(20 °C) = 0.0728 N/m", () => expect(sigmaWater(20)).toBeCloseTo(0.0728, 6));
  for (const [drive, l10, l30] of FIXTURES) {
    it(`${drive} Hz drive: λ within 1 % at 10 mm and 30 mm`, () => {
      expect(Math.abs(wavelengthMm(drive, 10) / l10 - 1)).toBeLessThan(0.01);
      expect(Math.abs(wavelengthMm(drive, 30) / l30 - 1)).toBeLessThan(0.01);
    });
  }
  it("matches the ring counts the spec quotes for a 150 mm bowl (about 6 at 20 Hz, 13 at 40 Hz)", () => {
    // spec 5.3: rings ≈ k·R/π = (2π/λ)·R/π = D/λ; quoted for deep water
    expect(Math.round(150 / wavelengthMm(20, 30))).toBe(6);
    expect(Math.round(150 / wavelengthMm(40, 30))).toBe(13);
  });
});

describe("drive pattern prediction", () => {
  it("labels everything Estimated and flags experimental ratios", () => {
    const p = predictDrivePattern([40, 50])!;
    expect(p.label).toBe("Estimated");
    expect(p.fold).toBe(12);
    expect(p.experimental).toBe(true);
    expect(predictDrivePattern([40, 60])!.look).toMatch(/hexagons/);
    expect(predictDrivePattern([40])!.waterHz).toBe(20);
    expect(predictDrivePattern([])).toBeNull();
  });
});
