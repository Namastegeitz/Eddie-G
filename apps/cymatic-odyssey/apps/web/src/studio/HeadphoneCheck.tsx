import { useState } from "react";
import { headphoneTrials, scoreHeadphoneCheck, type Answer, type Side } from "@clc/core-audio";
import type { AudioEngine } from "@clc/core-audio/engine";

export type HpState = "unchecked" | "pass" | "fail";

/** Headphone Check (spec 4.12): a left-only cue and a right-only cue in random order; tap the side you heard. */
export function HeadphoneCheck({ engine, state, onResult }: { engine: AudioEngine | null; state: HpState; onResult: (ok: boolean) => void }) {
  const [open, setOpen] = useState(false);
  const [trials, setTrials] = useState<Side[]>([]);
  const [answers, setAnswers] = useState<Answer[]>([]);
  const [played, setPlayed] = useState(false);
  const [msg, setMsg] = useState("");
  const step = answers.length;

  const begin = () => {
    setTrials(headphoneTrials());
    setAnswers([]);
    setPlayed(false);
    setMsg("");
    setOpen(true);
  };
  const play = async () => {
    if (!engine) return;
    await engine.init();
    engine.cue(trials[step]!);
    setPlayed(true);
  };
  const answer = (a: Answer) => {
    const next = [...answers, a];
    setAnswers(next);
    setPlayed(false);
    if (next.length === trials.length) {
      const r = scoreHeadphoneCheck(trials, next);
      setMsg(r.message);
      onResult(r.result === "pass");
    }
  };

  return (
    <section className="card hp" aria-labelledby="hp-h">
      <div className="row-head">
        <h2 id="hp-h">Headphone Check</h2>
        <span className={`gbadge ${state === "pass" ? "ok" : "lim"}`}>{state === "pass" ? "Passed" : state === "fail" ? "Not passed" : "Not checked"}</span>
      </div>
      <p className="fine">Binaural and hemispheric modes need headphones with left and right the right way round. They stay off until this check passes.</p>
      {!open && (
        <button className="btn" onClick={begin} disabled={!engine}>
          {state === "pass" ? "Check again" : "Run the check"}
        </button>
      )}
      {open && step < trials.length && (
        <div className="hp-step" role="group" aria-label={`Cue ${step + 1} of ${trials.length}`}>
          <p>
            <b>Cue {step + 1} of {trials.length}.</b> Put your headphones on with the volume low, then play the cue.
          </p>
          <button className="btn primary" onClick={play}>Play cue {step + 1}</button>
          {played && (
            <div className="hp-answers">
              <p>Which side did you hear it on?</p>
              <button className="btn" onClick={() => answer("L")}>Left</button>
              <button className="btn" onClick={() => answer("R")}>Right</button>
              <button className="btn" onClick={() => answer("both")}>Both the same</button>
              <button className="btn" onClick={() => answer("none")}>Didn't hear it</button>
            </div>
          )}
        </div>
      )}
      {open && step >= trials.length && (
        <div className="hp-step">
          <p role="status">{msg}</p>
          <button className="btn" onClick={() => setOpen(false)}>Done</button>
        </div>
      )}
    </section>
  );
}
