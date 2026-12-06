"""Pinky Promise little sounds — ORIGINAL, synthesised from scratch (no samples, no licence), like the lullaby.

  pop.wav    a round bubble pop (a button, a flower bud)
  bloom.wav  pop + a rising music-box sparkle (a flower blooms: the streak grows)
  hello.wav  two soft chimes (a gentle hello is sent)
Usage (from ml/ryma):  python compose_sfx.py   → ../../assets/audio/ryma/*.wav
"""
from pathlib import Path

import numpy as np
from scipy.io import wavfile

SR = 22050
OUT = Path(__file__).resolve().parents[2] / 'assets' / 'audio' / 'ryma'
rng = np.random.default_rng(15)


def t(sec):
    return np.arange(int(SR * sec)) / SR


def pop(start=380.0, end=1250.0, dur=0.12):
    """A bubble: a sine whose pitch jumps up while it dies away, with a tiny soft click."""
    x = t(dur)
    f = start + (end - start) * (1 - np.exp(-x / 0.012))
    s = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-x / 0.035)
    click = rng.normal(0, 1, len(x)) * np.exp(-x / 0.002) * 0.15
    return (s + click) * np.minimum(1, x / 0.002)


def tine(freq, dur=0.9):
    """A music-box tine: a few slightly inharmonic partials with fast decay."""
    x = t(dur)
    s = sum(a * np.sin(2 * np.pi * freq * k * x) * np.exp(-x * (5 + 4 * k)) for k, a in [(1, 1.0), (2.76, 0.35), (5.4, 0.12)])
    return s * np.minimum(1, x / 0.003)


def mix(parts, length):
    out = np.zeros(int(SR * length))
    for at, sig, gain in parts:
        i = int(SR * at)
        n = min(len(sig), len(out) - i)
        out[i:i + n] += gain * sig[:n]
    return out


def save(name, x):
    x = x / np.max(np.abs(x)) * 0.8
    OUT.mkdir(parents=True, exist_ok=True)
    wavfile.write(OUT / name, SR, (x * 32767).astype(np.int16))
    print(name, f'{len(x) / SR:.2f}s')


if __name__ == '__main__':
    save('pop.wav', mix([(0, pop(), 1.0)], 0.16))
    notes = [1046.5, 1318.5, 1568.0, 2093.0, 2637.0]                      # C6 E6 G6 C7 E7
    save('bloom.wav', mix([(0, pop(330, 1100), 0.9)] + [(0.07 + 0.075 * i, tine(f), 0.55 - 0.06 * i) for i, f in enumerate(notes)]
                          + [(0.5, tine(3136.0, 0.5), 0.15)], 1.3))
    save('hello.wav', mix([(0, tine(1568.0), 0.6), (0.14, tine(2093.0), 0.5)], 1.0))
