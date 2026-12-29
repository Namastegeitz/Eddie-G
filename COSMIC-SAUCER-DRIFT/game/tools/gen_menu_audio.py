"""Synthesises the front screen's sounds: the ground rumbling and a letter landing.

    python3 tools/gen_menu_audio.py      # writes ground_rumble.wav, letter_thud.wav

Made from scratch (filtered noise and low sines), like tools/gen_audio.py,
whose writer and oscillators it shares.
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
import gen_audio as g  # noqa: E402

g.rng = np.random.default_rng(27)


def main():
    # The ground shakes: low noise that swells, with stones ticking on top.
    sec = 2.4
    n = int(sec * g.SR)
    t = g.t_axis(sec)
    low = g.lowpass(g.lowpass(g.noise(n), 190.0), 150.0) * 6.0
    wobble = 0.7 + 0.3 * np.sin(2 * np.pi * (7.0 * t + 0.6 * np.sin(2 * np.pi * 1.1 * t)))
    body = low * wobble + 0.35 * g.sine(np.linspace(46.0, 34.0, n), t)
    stones = np.zeros(n)
    for _ in range(46):
        at = int(g.rng.uniform(0.05, 0.8) * n)
        m = int(g.rng.uniform(0.012, 0.035) * g.SR)
        m = min(m, n - at)
        stones[at:at + m] += g.lowpass(g.noise(m), g.rng.uniform(900.0, 2600.0)) * g.decay(m, 130) * g.rng.uniform(0.15, 0.5)
    g.write("ground_rumble", (body + stones) * g.env(n, 0.12, 0.7, 0.7, 1.2), gain=0.85)

    # A letter locks into place: a stone thud with a little ring to it.
    sec = 0.32
    n = int(sec * g.SR)
    t = g.t_axis(sec)
    thud = g.sine(np.linspace(150.0, 62.0, n), t) * g.decay(n, 17)
    grit = g.lowpass(g.noise(n), 1500.0) * g.decay(n, 45) * 0.8
    ring = (g.sine(784.0, t) + 0.6 * g.sine(1177.0, t)) * g.decay(n, 20) * 0.1
    g.write("letter_thud", thud + grit + ring, gain=0.8)


if __name__ == "__main__":
    main()
