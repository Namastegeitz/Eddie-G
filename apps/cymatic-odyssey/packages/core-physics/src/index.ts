/**
 * @clc/core-physics - water physics (spec 5): dispersion, Bessel functions and bowl modes, Chladni's law,
 * N-wave superposition, the Symmetry Map data and the drive-pattern prediction. Everything here is a model:
 * its results are labelled Simulated or Estimated in the UI.
 */
export * from "./dispersion";
export * from "./predict";
export * from "./bessel";
export * from "./bowl";
export * from "./chladni";
export * from "./nwave";
export * from "./symmetry";
export const STATUS = { phase: "P2", implemented: true } as const;
