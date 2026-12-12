/** Headphone Check (spec 4.12): a left-only cue, then a right-only cue (random order); the user says which side. */
export type Side = "L" | "R";
export type Answer = Side | "both" | "none";
export type HeadphoneResult = "pass" | "swapped" | "same" | "missed";

export function headphoneTrials(rand: () => number = Math.random): [Side, Side] {
  return rand() < 0.5 ? ["L", "R"] : ["R", "L"];
}

export function scoreHeadphoneCheck(trials: Side[], answers: Answer[]): { result: HeadphoneResult; message: string } {
  if (answers.some((a) => a === "both"))
    return { result: "same", message: "Both sides sounded the same. Your device's Mono Audio setting may be on, or the sound is coming from a speaker. Binaural and hemispheric modes stay off." };
  if (answers.length === trials.length && answers.every((a, i) => a === trials[i]))
    return { result: "pass", message: "Left and right are where they should be. Binaural and hemispheric modes are on." };
  if (answers.length === trials.length && answers.every((a, i) => a !== "none" && a !== trials[i]))
    return { result: "swapped", message: "Left and right are swapped: check which way round the headphones are, or your device's balance setting. Binaural and hemispheric modes stay off." };
  return { result: "missed", message: "One of the cues wasn't heard on the right side. Check the headphones are on and plugged in, then try again. Binaural and hemispheric modes stay off." };
}
