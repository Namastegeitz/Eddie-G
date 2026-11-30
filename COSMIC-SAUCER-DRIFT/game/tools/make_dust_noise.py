#!/usr/bin/env python3
"""Seamless dust noise for the dust devil shader: assets/hazards/dust_noise.png.

  python3 tools/make_dust_noise.py

Red = fine streaky dust, green = big soft clumps. Made by filtering random
noise in frequency space, so it tiles perfectly in both directions.
"""
import os

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "assets", "hazards", "dust_noise.png")
N = 256
rng = np.random.default_rng(7)


def noise(beta, stretch=1.0):
    """1/f^beta noise; stretch > 1 makes it streaky along u (around the funnel)."""
    fx = np.fft.fftfreq(N)[None, :] * stretch   # damp x frequencies: long features along u
    fy = np.fft.fftfreq(N)[:, None]
    f = np.sqrt(fx * fx + fy * fy)
    f[0, 0] = 1.0
    spec = (rng.normal(size=(N, N)) + 1j * rng.normal(size=(N, N))) / f ** beta
    spec[0, 0] = 0.0
    img = np.real(np.fft.ifft2(spec))
    img = (img - img.min()) / (img.max() - img.min())
    return img


fine = noise(1.1, stretch=3.0)    # wispy streaks swept around the column
coarse = noise(1.8)               # big clumps of denser dust
rgb = np.stack([fine, coarse, np.zeros_like(fine)], axis=-1)
os.makedirs(os.path.dirname(OUT), exist_ok=True)
Image.fromarray((rgb * 255).astype(np.uint8), "RGB").save(OUT, optimize=True)
print("wrote", os.path.relpath(OUT, os.path.join(HERE, "..")))
