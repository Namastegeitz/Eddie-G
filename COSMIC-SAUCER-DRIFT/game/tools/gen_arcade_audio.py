"""Synthesises the walk-in arcade's sound effects as WAV files.

    python3 tools/gen_arcade_audio.py      # writes assets/audio/arc_*.wav

Every sound is made from scratch here (square/sine/saw/noise and envelopes,
in the spirit of early arcade sound chips), so nothing is copied from any
real game and there are no licensing questions. Shares the WAV writer and
the oscillators with tools/gen_audio.py.
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
import gen_audio as g  # noqa: E402  (oscillators, envelopes, writer)

SR = g.SR
t_axis, env, decay, sine, saw, square, noise, lowpass, mix = (
    g.t_axis, g.env, g.decay, g.sine, g.saw, g.square, g.noise, g.lowpass, g.mix)


def write(name, x, loop=False, gain=0.8):
    g.write("arc_" + name, x, loop=loop, gain=gain)


def tone(f0, f1, sec, wave="square", duty=0.5, a=0.004, k=None):
    """A pitch glide from f0 to f1 with a quick attack and a decay."""
    t = t_axis(sec)
    n = len(t)
    f = np.linspace(f0, f1, n)
    if wave == "square":
        x = square(f, t, duty)
    elif wave == "saw":
        x = saw(f, t)
    else:
        x = sine(f, t)
    e = env(n, a, 0.0, 1.0, sec * 0.3) if k is None else decay(n, k) * env(n, a, 0.0, 1.0, 0.01)
    return x * e


def notes(seq, step, wave="square", duty=0.5, tail=0.0):
    """Concatenate short notes (Hz, 0 = rest)."""
    out = []
    for i, f in enumerate(seq):
        sec = step + (tail if i == len(seq) - 1 else 0.0)
        t = t_axis(sec)
        n = len(t)
        if f <= 0:
            out.append(np.zeros(n))
            continue
        x = square(np.full(n, float(f)), t, duty) if wave == "square" else sine(np.full(n, float(f)), t)
        out.append(x * env(n, 0.003, 0.03, 0.7, min(0.04, sec * 0.4)))
    return np.concatenate(out)


def boom(sec, cut0, cut1, k):
    t = t_axis(sec)
    n = len(t)
    x = lowpass(noise(n), np.linspace(cut0, cut1, n)) * decay(n, k)
    x += 0.5 * sine(np.linspace(90, 40, n), t) * decay(n, k * 1.3)
    return x


def main():
    os.makedirs(g.OUT, exist_ok=True)
    # Menus, coins and the hall.
    write("blip", tone(880, 880, 0.05, "square", 0.25, k=40), gain=0.45)
    write("coin", np.concatenate([tone(988, 988, 0.07, "square", 0.5, k=10), tone(1319, 1319, 0.22, "square", 0.5, k=12)]), gain=0.5)
    write("door", lowpass(noise(int(SR * 0.6)), np.linspace(2500, 600, int(SR * 0.6))) * env(int(SR * 0.6), 0.05, 0.2, 0.6, 0.25), gain=0.4)
    t = t_axis(0.09)
    write("step", lowpass(noise(len(t)), 700) * decay(len(t), 45), gain=0.35)
    # Eating, scoring, bonuses.
    write("eat", tone(520, 1040, 0.07, "square", 0.3, k=30), gain=0.45)
    write("bonus", notes([784, 988, 1175, 1568], 0.06, tail=0.12), gain=0.5)
    write("extra", notes([659, 784, 1047, 784, 1047, 1319], 0.08, tail=0.15), gain=0.5)
    write("powerup", tone(300, 1500, 0.35, "square", 0.4, k=5), gain=0.45)
    write("level", notes([523, 659, 784, 1047, 0, 784, 1047], 0.09, tail=0.2), gain=0.5)
    # Shooting and explosions.
    write("shoot", tone(1600, 300, 0.12, "square", 0.5, k=22), gain=0.4)
    write("laser", tone(2400, 900, 0.09, "saw", k=30), gain=0.35)
    write("boom", boom(0.7, 3000, 200, 6), gain=0.8)
    write("pop", boom(0.22, 5000, 900, 18), gain=0.6)
    write("hit", tone(220, 90, 0.12, "square", 0.5, k=25), gain=0.55)
    # Bounces and pinball.
    write("bounce", tone(660, 660, 0.06, "sine", k=50), gain=0.5)
    write("bounce2", tone(990, 990, 0.05, "sine", k=55), gain=0.5)
    t = t_axis(0.08)
    write("flip", (lowpass(noise(len(t)), 1800) * 0.8 + 0.6 * sine(np.linspace(180, 90, len(t)), t)) * decay(len(t), 35), gain=0.55)
    t = t_axis(0.25)
    write("bumper", (square(np.linspace(1200, 600, len(t)), t, 0.3) * 0.6 + sine(np.full(len(t), 1800.0), t) * 0.5) * decay(len(t), 14), gain=0.5)
    write("target", tone(1400, 1400, 0.1, "square", 0.2, k=25), gain=0.45)
    write("spinner", np.concatenate([tone(2200, 2200, 0.018, "square", 0.2, k=150)] * 3), gain=0.35)
    write("ramp", tone(400, 1600, 0.5, "saw", k=4), gain=0.4)
    t = t_axis(0.45)
    write("launch", lowpass(noise(len(t)), np.linspace(600, 4000, len(t))) * env(len(t), 0.02, 0.1, 0.7, 0.2), gain=0.5)
    write("drain", tone(400, 70, 0.9, "square", 0.5, k=2.5), gain=0.5)
    write("multiball", notes([523, 784, 1047, 1319, 1047, 1319, 1568, 2093], 0.07, tail=0.25), gain=0.5)
    # Big win (Galaxy Flip at 20,000): a bright fanfare with a shimmer.
    fan = notes([523, 659, 784, 1047, 0, 784, 1047, 1319, 0, 1047, 1319, 1568, 2093], 0.11, tail=0.6)
    t = t_axis(len(fan) / SR)
    shimmer = sine(2093 + 30 * sine(6, t), t) * 0.25 * env(len(t), 0.4, 0.2, 0.8, 0.5)
    write("win", fan + shimmer, gain=0.6)
    # Moving, jumping, losing.
    write("move", tone(300, 300, 0.035, "square", 0.5, k=60), gain=0.3)
    write("jump", tone(280, 900, 0.18, "square", 0.25, k=10), gain=0.45)
    write("die", tone(900, 80, 0.8, "square", 0.5, k=3), gain=0.55)
    write("gameover", notes([523, 494, 440, 330, 0, 262], 0.16, tail=0.3), gain=0.5)
    t = t_axis(0.4)
    write("thrust", lowpass(noise(len(t)), 900) * env(len(t), 0.03, 0.05, 0.8, 0.1), gain=0.35)
    write("warp", tone(200, 2000, 0.3, "sine", k=6) + tone(2000, 200, 0.3, "square", 0.2, k=6) * 0.3, gain=0.45)


if __name__ == "__main__":
    main()
