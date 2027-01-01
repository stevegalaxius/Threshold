#!/usr/bin/env python3
"""Numbers for what sounds wrong. Render first, then from the repo root:

  luajit tools/sound/render.lua out && python3 tools/sound/measure.py out/*.wav

ring     how much it rings (dB). Recorded blasts and guns sit at -2 to -4; a
         struck pipe is -6 and below. All of them low means one shared bell.
bass     share of what the ear hears below 350 Hz, and top, above 1.5 kHz (A-weighted).
         A heavy sound with more than about 10% top is heard as tinny.
sustain  seconds until it has fallen 10 dB. A blast that dies at once is a tap.
nearest  the sound most like it: under about 7, two of them are the same sound.
Needs numpy.
"""
import os
import sys
import wave

import numpy as np

RATE = 44100
BANDS = [30, 90, 180, 350, 700, 1400, 2800, 5600, 12000]
TIMES = [0, .012, .03, .07, .15, .3, .6, 1.0, 1.6, 2.4, 3.5]


def read(path):
    w = wave.open(path)
    d = np.frombuffer(w.readframes(-1), "<i2").reshape(-1, w.getnchannels()) / 32768
    loud = abs(d).max(1)
    return d[np.argmax(loud > 0.05 * loud.max()):]


def ring(x):
    p, f = abs(np.fft.rfft(x)) ** 2 + 1e-15, np.fft.rfftfreq(len(x), 1 / RATE)
    total = weight = 0
    lo = 80
    while lo < 5000:
        b = p[(f >= lo) & (f < lo * 1.6)]
        lo *= 1.6
        if len(b) >= 12:
            total += b.sum() * 10 * np.log10(np.exp(np.log(b).mean()) / b.mean())
            weight += b.sum()
    return total / weight


def heard(x):
    p, f = abs(np.fft.rfft(x)) ** 2, np.fft.rfftfreq(len(x), 1 / RATE) + 1e-9
    q = f * f
    a = (12194 ** 2 * q * q / ((q + 20.6 ** 2) * np.sqrt((q + 107.7 ** 2) * (q + 737.9 ** 2)) * (q + 12194 ** 2))) ** 2
    p = p * a
    return p[f < 350].sum() / p.sum() * 100, p[f > 1500].sum() / p.sum() * 100


def level(x):
    return np.sqrt(np.convolve(x * x, np.ones(441) / 441)[::441] + 1e-14)


def outline(x):
    m = np.full((len(BANDS) - 1, len(TIMES) - 1), -70.0)
    for j in range(len(TIMES) - 1):
        s = x[int(TIMES[j] * RATE):int(TIMES[j + 1] * RATE)]
        if len(s) < 200:
            continue
        p = abs(np.fft.rfft(s, max(len(s), 4096))) ** 2 / len(s)
        f = np.linspace(0, RATE / 2, len(p))
        for i in range(len(BANDS) - 1):
            m[i, j] = 10 * np.log10(p[(f >= BANDS[i]) & (f < BANDS[i + 1])].sum() + 1e-12)
    m = np.maximum(m - m.max(), -60)
    e = level(x)
    e = np.maximum(20 * np.log10(e / e.max()), -60)[:200]
    e = np.pad(e, (0, 200 - len(e)), constant_values=-60)
    return np.concatenate([m.ravel() / m.size ** .5, e / 200 ** .5, [2 * ring(x)]])


names = [os.path.splitext(os.path.basename(p))[0] for p in sys.argv[1:]]
if not names:
    sys.exit(__doc__)
sounds = [read(p).mean(1) for p in sys.argv[1:]]
shapes = np.array([outline(x) for x in sounds])
print(f"{'':18s}{'ring':>6s}{'bass':>6s}{'top':>6s}{'sustain':>9s}  nearest")
for i, x in enumerate(sounds):
    bass, top = heard(x)
    e = level(x)
    far = np.sqrt(((shapes - shapes[i]) ** 2).sum(1))
    far[i] = 1e9
    k = far.argmin()
    print(f"{names[i]:18s}{ring(x):6.1f}{bass:5.0f}%{top:5.0f}%{np.where(e > e.max() * .316)[0][-1] * .01:8.2f}s  {names[k] + ' %.0f' % far[k] if len(names) > 1 else ''}")
