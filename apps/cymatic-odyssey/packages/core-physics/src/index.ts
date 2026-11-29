/**
 * @clc/core-physics - water physics (spec 5)
 * P1 (early, for the Ratio Composer): dispersion solver and the drive-pattern prediction.
 * P2: bowl modes, Chladni, N-wave simulator.
 */
export * from "./dispersion";
export * from "./predict";
export const STATUS = { phase: "P2", implemented: ["dispersion", "predictDrivePattern"] } as const;
