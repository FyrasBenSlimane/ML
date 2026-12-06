"""Pinky Promise lullaby — an ORIGINAL music-box + harp waltz, synthesised from scratch (no samples, no licence).

F major, 3/4, 66 bpm, 16 bars (~44 s) that loop seamlessly (the reverb tail is folded back onto the start).
  · melody   : music-box "tines" = a few slightly inharmonic partials with fast exponential decay
  · harp     : Karplus–Strong plucked strings playing gentle arpeggios
  · pad      : a very soft sustained chord for warmth
  · sparkles : quiet high notes in the second half
  · room     : convolution with a synthetic, softly filtered reverb tail
Usage (from ml/ryma):  python compose_lullaby.py   → ../../assets/audio/ryma/pinky_lullaby.wav
"""
from pathlib import Path

import numpy as np
from scipy.io import wavfile
from scipy.signal import fftconvolve

SR = 22050
BPM = 66
BEAT = 60 / BPM
BAR = 3 * BEAT
BARS = 16
LOOP = BARS * BAR
rng = np.random.default_rng(15)


def hz(name):
    """'A5', 'Bb4', 'C6' … → frequency."""
    names = {'C': 0, 'D': 2, 'E': 4, 'F': 5, 'G': 7, 'A': 9, 'B': 11}
    n, octave = name[:-1], int(name[-1])
    semi = names[n[0]] + (-1 if n.endswith('b') else 1 if n.endswith('#') else 0)
    return 440.0 * 2 ** ((semi + 12 * (octave + 1) - 69) / 12)


# ---------------------------------------------------------------- the score (original melody)
CHORDS = ['F', 'Dm', 'Bb', 'C', 'F', 'Am', 'Bb', 'C', 'Dm', 'Bb', 'F', 'C', 'Bb', 'C', 'F', 'F']
TRIADS = {'F': ['F3', 'C4', 'A4'], 'Dm': ['D3', 'A3', 'F4'], 'Bb': ['Bb2', 'F3', 'D4'], 'C': ['C3', 'G3', 'E4'], 'Am': ['A2', 'E3', 'C4']}
MELODY = [  # per bar: (beat, length in beats, note)
    [(0, 1, 'A5'), (1, 1, 'G5'), (2, 1, 'F5')],
    [(0, 2, 'D5'), (2, 1, 'F5')],
    [(0, 1, 'D5'), (1, 1, 'F5'), (2, 1, 'Bb5')],
    [(0, 2, 'A5'), (2, 1, 'G5')],
    [(0, 1, 'C6'), (1, 1, 'A5'), (2, 1, 'F5')],
    [(0, 1.5, 'E5'), (1.5, 0.5, 'F5'), (2, 1, 'A5')],
    [(0, 1, 'G5'), (1, 1, 'F5'), (2, 1, 'D5')],
    [(0, 2, 'C5'), (2, 1, 'E5')],
    [(0, 1, 'F5'), (1, 1, 'A5'), (2, 1, 'D6')],
    [(0, 2, 'D6'), (2, 0.5, 'C6'), (2.5, 0.5, 'Bb5')],
    [(0, 1, 'A5'), (1, 1, 'C6'), (2, 1, 'F6')],
    [(0, 2, 'E6'), (2, 1, 'C6')],
    [(0, 1, 'D6'), (1, 1, 'Bb5'), (2, 1, 'G5')],
    [(0, 1, 'A5'), (1, 1, 'G5'), (2, 1, 'E5')],
    [(0, 3, 'F5')],
    [(0, 2, 'F5'), (2, 1, 'C5')],
]
SPARKLES = [(8, 2.5, 'A6'), (9, 1.5, 'F6'), (10, 2.5, 'C7'), (11, 0.5, 'G6'), (12, 2.5, 'D7'), (13, 1.5, 'C7'), (14, 1.5, 'A6')]


# ---------------------------------------------------------------- instruments
def music_box(f, dur, amp=1.0):
    """A tine: a few slightly inharmonic partials, each decaying faster than the one below."""
    n = int(SR * max(dur + 1.6, 2.2))
    t = np.arange(n) / SR
    tone = np.zeros(n)
    k = (440 / f) ** 0.3
    for ratio, a, tau in [(1, 1.0, 1.3), (2.0, 0.42, 0.6), (3.01, 0.16, 0.32), (4.18, 0.1, 0.18), (5.43, 0.05, 0.1)]:
        if f * ratio < SR / 2.2:
            tone += a * np.sin(2 * np.pi * f * ratio * t + rng.uniform(0, 6.28)) * np.exp(-t / (tau * k))
    attack = np.minimum(t / 0.003, 1)
    return amp * tone * attack


def harp(f, amp=1.0, seconds=2.6):
    """Karplus–Strong plucked string, softened (low-passed noise burst, gentle damping)."""
    period = int(round(SR / f))
    buf = rng.uniform(-1, 1, period)
    buf = np.convolve(buf, np.ones(4) / 4, mode='same')
    n = int(SR * seconds)
    out = np.zeros(n)
    for i in range(n):
        j = i % period
        out[i] = buf[j]
        buf[j] = 0.996 * 0.5 * (buf[j] + buf[(j + 1) % period])
    return amp * out * np.minimum(np.arange(n) / (0.004 * SR), 1)


def pad(freqs, dur, amp=0.05):
    n = int(SR * dur)
    t = np.arange(n) / SR
    env = np.minimum(t / 0.8, 1) * np.minimum((dur - t) / 0.8, 1)
    return amp * env * sum(np.sin(2 * np.pi * f * t) + 0.3 * np.sin(4 * np.pi * f * t) for f in freqs)


# ---------------------------------------------------------------- render
total = int(SR * (LOOP + 4))
mix = np.zeros(total)


def add(signal, start_s):
    i = int(start_s * SR)
    j = min(total, i + len(signal))
    mix[i:j] += signal[: j - i]


for b, chord in enumerate(CHORDS):
    t0 = b * BAR
    root, fifth, third = TRIADS[chord]
    for k, note in enumerate([root, fifth, third, fifth, third, fifth]):   # gentle eighth-note arpeggio
        add(harp(hz(note), amp=0.32 if k == 0 else 0.22), t0 + k * BEAT / 2)
    add(pad([hz(n_) for n_ in (fifth, third)], BAR + 0.4), t0)
    for beat, length, note in MELODY[b]:
        add(music_box(hz(note), length * BEAT, amp=0.55), t0 + beat * BEAT)
for b, beat, note in SPARKLES:
    add(music_box(hz(note), 0.5, amp=0.14), b * BAR + beat * BEAT)

# room: exponentially decaying, low-passed noise
ir_t = np.arange(int(SR * 2.4)) / SR
ir = rng.normal(0, 1, len(ir_t)) * np.exp(-ir_t / 0.75)
ir = np.convolve(ir, np.ones(12) / 12, mode='same')
ir /= np.abs(ir).sum() / 4
wet = fftconvolve(mix, ir)[:total]
out = 0.72 * mix + 0.28 * wet

# seamless loop: fold everything after the loop point back onto the beginning
loop_n = int(SR * LOOP)
out[: total - loop_n] += out[loop_n:]
out = out[:loop_n]
out = out - out.mean()
out = 0.7 * out / np.abs(out).max()

dest = Path('../../assets/audio/ryma'); dest.mkdir(parents=True, exist_ok=True)
wavfile.write(dest / 'pinky_lullaby.wav', SR, (out * 32767).astype(np.int16))
print(f'ok · {LOOP:.1f} s loop · {(dest / "pinky_lullaby.wav").stat().st_size / 1e6:.1f} MB')
