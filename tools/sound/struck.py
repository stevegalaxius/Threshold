#!/usr/bin/env python3
"""Measures a recording of a real thing being struck, for data/struck.lua.

  python3 tools/sound/struck.py bell=bell.wav > /tmp/struck.lua && mv /tmp/struck.lua data/struck.lua
  python3 tools/sound/struck.py +crash=crash.wav ...   (+: keep what isn't a resonance too)

What data/struck.lua already holds stays, unless it's measured again.

A thing that is struck answers with resonances, each starting at its own
moment and dying at its own speed. This finds them one at a time, the one
that explains most of what is left first, and prints them as numbers; the
game plays the numbers (wave = "struck"), never the recording. 16-bit mono
WAV at 44100 Hz, about a second at most. Only measure what you may: what is in
data/struck.lua came from CC0 recordings (Kenney's packs; the bell and the
car crashes from OpenGameArt). Needs numpy.

A crash isn't one thing ringing: most of it is metal crumpling, which is noise.
For those (+name) what the resonances leave over is kept as the level of each of
BANDS bands every STEP ms, and the game fills it with noise again.
"""
import os
import re
import sys
import wave

import numpy as np

RATE, WINDOW, COUNT = 44100, 8192, 140
TAUS = np.array([.0004, .0008, .0016, .003, .006, .012, .025, .05, .1, .25])


STEP, LOW, RATIO, BANDS = 4, 45, 2 ** (1 / 3), 26          # third octaves, 45 Hz to 14.5 kHz


def band(x, f):
    """The band at f, by the filter the game uses (two turns of it)."""
    g = np.tan(np.pi * min(.45, f / RATE))
    k = 1 / 4.3
    a1 = 1 / (1 + g * (g + k))
    # the state filter's band-pass as an ordinary two-pole one
    b, a = np.array([g * k, 0, -g * k]) * a1, np.array([1, 2 * (g * g - 1) * a1, (1 - g * k + g * g) * a1])
    for _ in range(2):
        y = np.zeros(len(x))
        x1 = x2 = y1 = y2 = 0.
        for i, v in enumerate(x.tolist()):
            o = b[0] * v + b[2] * x2 - a[1] * y1 - a[2] * y2
            y[i], x2, x1, y2, y1 = o, x1, v, y1, o
        x = y
    return x


def levels(x):
    """How loud each band is, every STEP ms."""
    hop, out = int(STEP * RATE / 1000), []
    for b in range(BANDS):
        p = band(x, LOW * RATIO ** b) ** 2
        p = np.convolve(p, np.hanning(2 * hop) / np.hanning(2 * hop).sum(), "same")
        out.append(np.sqrt(p[::hop] + 1e-12))
    return np.array(out).T


def texture(rest):
    """Levels that, filled with noise, give back the levels of what is left.
    (Neighbouring bands leak into each other, so the plain ones are too loud.)"""
    want, hop = levels(rest), int(STEP * RATE / 1000)
    rng, have = np.random.default_rng(1), want.copy()
    noises = [band(rng.standard_normal(len(rest)), LOW * RATIO ** b) for b in range(BANDS)]
    noises = [v / v.std() for v in noises]
    at = np.arange(len(rest)) / hop
    for _ in range(3):
        y = sum(v * np.interp(at, np.arange(len(have)), have[:, b]) for b, v in enumerate(noises))
        have *= np.clip(want / levels(y), .5, 1.6)
    return have


def load(path):
    with wave.open(path) as w:
        a = np.frombuffer(w.readframes(w.getnframes()), "<i2") / 32768
    a = a / abs(a).max()
    loud = np.where(abs(a) > .01)[0]
    return a[max(0, loud[0] - 20):loud[-1] + 200][:int(1.6 * RATE)]


def brighten(s):
    """The ear hears a quiet click as well as a loud thud: weigh them alike."""
    return s - .9 * np.concatenate([[0], s[:-1]])


def measure(x, keep=False):
    n, rest, found = len(x), x.copy(), []
    windows = np.array([np.exp(-np.arange(WINDOW) / (t * RATE)) for t in TAUS])
    norms = np.sqrt((windows ** 2).sum(1) / 2)[:, None]
    starts, bright = np.arange(0, n - 64, 44), brighten(rest)
    score, pitch = np.zeros((len(starts), len(TAUS))), np.zeros((len(starts), len(TAUS)), int)

    def scan(which):
        for i in which:
            part = np.zeros(WINDOW)
            q = bright[starts[i]:starts[i] + WINDOW]
            part[:len(q)] = q
            S = abs(np.fft.rfft(windows * part, axis=1)) / norms
            S[:, :4] = 0
            S[:, int(16000 * WINDOW / RATE):] = 0
            pitch[i], score[i] = S.argmax(1), S.max(1)

    scan(range(len(starts)))
    for _ in range(COUNT):
        i, j = np.unravel_index(score.argmax(), score.shape)
        best = None
        for start in range(max(0, starts[i] - 33), min(n - 32, starts[i] + 34), 11):
            for tau in TAUS[j] * np.array([.7, 1, 1.4]):
                for f in (pitch[i, j] + np.array([-.5, 0, .5])) * RATE / WINDOW:
                    f, m = max(25, f), min(n - start, int(tau * RATE * 9) + 8)
                    t = np.arange(m) / RATE
                    A = np.exp(-t / tau)[:, None] * np.stack([np.cos(2 * np.pi * f * t), np.sin(2 * np.pi * f * t)], 1)
                    B = np.stack([brighten(A[:, 0]), brighten(A[:, 1])], 1)
                    y = bright[start:start + m]
                    c = np.linalg.lstsq(B, y, rcond=None)[0]
                    gain = (y ** 2).sum() - ((y - B @ c) ** 2).sum()
                    if best is None or gain > best[0]:
                        best = gain, start, f, tau, c, m, A
        _, start, f, tau, c, m, A = best
        rest[start:start + m] -= A @ c
        bright = brighten(rest)
        found.append((start / RATE, f, tau, np.hypot(*c), np.arctan2(c[0], c[1])))
        scan(np.where((starts > start - WINDOW) & (starts < start + m))[0])
    print("%.1f dB over what is left" % (10 * np.log10((x ** 2).sum() / (rest ** 2).sum())), file=sys.stderr)
    return found, texture(rest) if keep else None


HEAD = """-- Real things being struck, as numbers: made by tools/sound/struck.py, don't
-- edit by hand. Each is a list of resonances, five numbers apiece: when it
-- starts (ms), its pitch (Hz), how long it takes to die (ms), its level in
-- thousandths and its phase in hundredths. Measured from CC0
-- recordings (Kenney's packs, kenney.nl; the bell and the car crashes from OpenGameArt); no
-- recording is in the game. rest: what wasn't a resonance, as noise: a letter for
-- the level (dB over -75) of each band, lowest first, then again that many ms on.
return {"""


def main():
    import concurrent.futures as cf
    names = [a.split("=", 1) for a in sys.argv[1:]]
    keep = [n.startswith("+") for n, _ in names]
    names = [(n.lstrip("+"), p) for n, p in names]
    with cf.ProcessPoolExecutor(4) as pool:
        results = list(pool.map(measure, [load(p) for _, p in names], keep))
    print(HEAD)
    old = os.path.join(os.path.dirname(__file__), "..", "..", "data", "struck.lua")
    for name, body in re.findall(r"\t(\w+) = \{\n(.*?)\t\},", open(old).read(), re.S) if os.path.exists(old) else []:
        if name not in dict(names):
            print("\t%s = {\n%s\t}," % (name, body))
    for (name, _), (found, rest) in zip(names, results):
        print("\t%s = {" % name)
        rows = ["%.4g,%.0f,%.3g,%.0f,%.0f" % (t * 1000, f, tau * 1000, a * 1000, p * 100) for t, f, tau, a, p in sorted(found)]
        for i in range(0, len(rows), 7):
            print("\t\t" + ", ".join(rows[i:i + 7]) + ",")
        if rest is not None:
            letters = np.clip(np.round(20 * np.log10(rest) + 75), 0, 85).astype(int) + 35
            text = "".join(map(chr, letters.ravel())).replace("\\", "~")
            print('\t\trest = { %d, %d, %.6g, %d, "%s" },' % (STEP, LOW, RATIO, BANDS, text))
        print("\t},")
    print("}")


if __name__ == "__main__":
    main()
