#!/usr/bin/env python3
"""Playtest 2: alternative music styles to compare in Settings > Music style.

Usage (from relic-keep/):  python3 tools/gen_music_styles.py [style ...] [--only=id,id]
Needs numpy + ffmpeg (OGG Vorbis output). Then: godot --headless --path . --import

Writes assets/audio/music/<style>/<track id>.ogg for every id of tools/gen_placeholder_music.py TRACKS
(same ids, roots, scales and tempos, so each region keeps its key/mood). The "classic" style is the
old chiptune set in assets/audio/music/*.wav. Audio.gd picks the file of the chosen style and falls
back to classic when a file is missing.

Styles:
  orchestral  string section pad, bowed cello bass, harp arpeggios (Karplus-Strong), soft choir,
              taiko-style drums on boss tracks, long hall reverb.
  ambient     dark drone + wind + sparse bells, very slow; boss tracks get a low war-drum pulse.
Own tracks (team / CC0): drop <id>.ogg into assets/audio/music/custom/ and pick "Custom".
Every sound is a placeholder; loops are seamless (all notes and the reverb wrap around the loop end).
"""
import os
import subprocess
import sys

import numpy as np

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
SR = 22050
MINOR = [0, 2, 3, 5, 7, 8, 10]
PHRYG = [0, 1, 3, 5, 7, 8, 10]
# id: (root midi, scale, bpm, boss/drums, seed) -- mirrors gen_placeholder_music.TRACKS
TRACKS = {
    "menu": (45, MINOR, 60, False, 1), "hub": (50, MINOR, 72, False, 2),
    "prison_depths": (43, PHRYG, 66, False, 3), "toxic_sewers": (46, MINOR, 78, False, 4),
    "ossuary": (41, PHRYG, 58, False, 5), "frozen_ramparts": (52, MINOR, 70, False, 6),
    "clock_tower": (47, MINOR, 90, False, 7), "throne_of_ash": (40, PHRYG, 64, False, 8),
    "sunken_catacombs": (44, MINOR, 62, False, 9), "collapsing_mine": (42, PHRYG, 84, False, 10),
    "cursed_cathedral": (48, PHRYG, 68, False, 11), "boss": (45, PHRYG, 132, True, 12),
    "final_boss": (38, PHRYG, 148, True, 13), "miniboss": (43, MINOR, 124, True, 15),
    "ending": (48, MINOR, 56, False, 14),
}
STYLES = ["orchestral", "ambient"]


def hz(m):
    return 440.0 * 2 ** ((m - 69) / 12.0)


def put(buf, start, x):
    """Adds x into the loop buffer at sample `start`, wrapping around the end (seamless loop)."""
    idx = (start + np.arange(len(x))) % len(buf)
    np.add.at(buf, idx, x)


def adsr(n, a, r, sustain_n):
    t = np.arange(n) / SR
    e = np.minimum(1.0, t / max(a, 1e-3))
    rel = np.clip((t - sustain_n / SR) / max(r, 1e-3), 0, 1)
    return e * (1 - rel)


def lowpass(x, cutoff):
    """FFT brick-ish low-pass with a soft slope (circular = loop safe)."""
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    X *= 1.0 / (1.0 + (f / cutoff) ** 4)
    return np.fft.irfft(X, len(x))


def reverb(x, seconds, mix, rng, damp=3000.0):
    """Circular convolution with a decaying noise impulse = hall reverb that wraps with the loop."""
    n = len(x)
    ln = min(int(seconds * SR), n)
    ir = rng.standard_normal(ln) * np.exp(-6.9 * np.arange(ln) / ln)
    ir = lowpass(np.concatenate([ir, np.zeros(n - ln)]), damp)
    ir /= np.sqrt(np.sum(ir ** 2)) + 1e-9
    wet = np.fft.irfft(np.fft.rfft(x) * np.fft.rfft(ir), n)
    return x * (1 - mix) + wet * mix * 1.2


def bowed(freq, dur, amp, attack, rng, voices=3, bright=10, vib=0.004):
    """String-like tone: harmonic series (1/k), several slightly detuned players, vibrato."""
    n = int((dur + 0.6) * SR)
    t = np.arange(n) / SR
    out = np.zeros(n)
    for v in range(voices):
        det = 1 + rng.uniform(-0.004, 0.004)
        ph0 = rng.uniform(0, 6.28)
        vibr = 1 + vib * np.sin(2 * np.pi * rng.uniform(4.5, 6.0) * t + ph0)
        inst = 2 * np.pi * np.cumsum(freq * det * vibr) / SR
        for k in range(1, bright + 1):
            if freq * k > 5000:
                break
            out += np.sin(k * inst + ph0 * k) / k ** 1.2
    return out * adsr(n, attack, 0.6, int(dur * SR)) * amp / voices


def choir(freq, dur, amp, rng):
    """Soft 'ah' voices: harmonics shaped by vowel formants (~750 Hz, ~1150 Hz), slow vibrato."""
    n = int((dur + 0.8) * SR)
    t = np.arange(n) / SR
    out = np.zeros(n)
    for v in range(3):
        vibr = 1 + 0.006 * np.sin(2 * np.pi * rng.uniform(4.8, 5.6) * t + rng.uniform(0, 6.28))
        inst = 2 * np.pi * np.cumsum(freq * (1 + rng.uniform(-0.005, 0.005)) * vibr) / SR
        for k in range(1, 20):
            fk = freq * k
            if fk > 4000:
                break
            g = np.exp(-((fk - 750) / 260) ** 2) + 0.6 * np.exp(-((fk - 1150) / 300) ** 2) + 0.25 / k
            out += g * np.sin(k * inst)
    breath = lowpass(rng.standard_normal(n), 2200) * 0.04
    return (out + breath) * adsr(n, 0.9, 0.8, int(dur * SR)) * amp / 3


def pluck(freq, dur, amp, rng, damp=0.996):
    """Karplus-Strong plucked string (harp/lute), computed one period-block at a time."""
    p = max(2, int(SR / freq))
    n = int(dur * SR)
    y = np.zeros(n + p)
    y[:p] = rng.uniform(-1, 1, p)
    y[:p] = lowpass(y[:p], 3500) if p > 8 else y[:p]
    for s in range(p, n + p, p):
        e = min(s + p, n + p)
        prev = y[s - p:e - p]
        prev2 = y[s - p - 1:e - p - 1] if s - p - 1 >= 0 else np.concatenate([[0.0], y[s - p:e - p - 1]])
        y[s:e] = 0.5 * (prev + prev2[:len(prev)]) * damp
    return y[p:] * amp


def bell(freq, dur, amp):
    t = np.arange(int(dur * SR)) / SR
    x = sum(a * np.sin(2 * np.pi * freq * r * t) * np.exp(-t * d) for r, a, d in
            ((1, 1, 1.2), (2.76, 0.5, 2.2), (5.4, 0.25, 3.5), (8.9, 0.12, 5)))
    return x * np.minimum(1, t / 0.003) * amp


def drum(dur, amp, rng, f0=90, f1=45):
    """Taiko-ish: low pitched skin + a slap of noise."""
    n = int(dur * SR)
    t = np.arange(n) / SR
    f = f1 + (f0 - f1) * np.exp(-t * 25)
    body = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 7)
    slap = lowpass(rng.standard_normal(n), 1500) * np.exp(-t * 40) * 0.5
    return (body + slap) * amp


def wind(n, amp, rng):
    x = lowpass(rng.standard_normal(n), 600)
    lfo = 0.6 + 0.4 * np.sin(2 * np.pi * np.arange(n) / n * 3)  # whole cycles -> loops
    return x / (np.max(np.abs(x)) + 1e-9) * lfo * amp


def progression(rng, scale):
    prog = [[0, 5, 3, 4], [0, 3, 5, 4], [0, 6, 5, 3], [0, 5, 6, 4], [0, 3, 1, 4]][rng.integers(0, 5)]
    return [[scale[(d + k) % 7] + 12 * ((d + k) // 7) for k in (0, 2, 4)] for d in prog]


def render(style, tid):
    root, scale, bpm, boss, seed = TRACKS[tid]
    rng = np.random.default_rng(seed * 31 + len(style))
    if style == "ambient":
        bpm = bpm * (0.6 if not boss else 0.75)
    beat = 60.0 / bpm
    bar = beat * 4
    bars = max(4, int(round(26.0 / bar / 4)) * 4)
    n = int(bar * bars * SR)
    buf = np.zeros(n)
    chords = progression(rng, scale)
    for b in range(bars):
        ch = chords[b % 4]
        t0 = int(b * bar * SR)
        if style == "orchestral":
            for nt in ch:  # string section, two octaves of the triad
                put(buf, t0, bowed(hz(root + 12 + nt), bar * 0.98, 0.06, bar * 0.25, rng))
            put(buf, t0, bowed(hz(root - 12 + ch[0]), bar * 0.95, 0.16, 0.15 if boss else 0.4, rng, voices=2, bright=14))
            if not boss and b % 2 == 1:
                put(buf, t0, choir(hz(root + 12 + ch[2]), bar * 0.9, 0.05, rng))
            step = beat / 2 if not boss else beat / 4
            for k in range(int(round(bar / step))):  # harp arpeggio
                if rng.random() < (0.7 if not boss else 0.5):
                    nt = ch[k % 3] + 12 * ((k // 3) % 2)
                    put(buf, t0 + int(k * step * SR), pluck(hz(root + 24 + nt), 1.6, 0.11, rng))
            if boss:
                for k in range(8):  # driving low strings + taiko
                    put(buf, t0 + int(k * beat / 2 * SR), bowed(hz(root - 12 + ch[0]), beat * 0.4, 0.09, 0.01, rng, voices=2, bright=12))
                for k, a in ((0, 0.5), (1.5, 0.3), (2, 0.45), (3, 0.3), (3.5, 0.25)):
                    put(buf, t0 + int(k * beat * SR), drum(0.6, a, rng))
        else:  # ambient
            put(buf, t0, bowed(hz(root - 12 + ch[0]), bar, 0.12, bar * 0.5, rng, voices=2, bright=6, vib=0.001))
            put(buf, t0, bowed(hz(root - 5 + ch[0]), bar, 0.05, bar * 0.5, rng, voices=2, bright=4, vib=0.001))
            for k in range(4):
                if rng.random() < 0.45:
                    nt = ch[rng.integers(0, 3)] + 12 * rng.integers(1, 3)
                    put(buf, t0 + int((k * beat + rng.uniform(0, beat * 0.5)) * SR), bell(hz(root + 12 + nt), 3.0, 0.07))
            if boss:
                for k in (0, 2):
                    put(buf, t0 + int(k * beat * SR), drum(1.0, 0.45, rng, 70, 38))
    if style == "ambient":
        buf += wind(n, 0.05, rng)
    buf = reverb(buf, 3.2 if style == "ambient" else 2.2, 0.45 if style == "ambient" else 0.3, rng)
    buf = lowpass(buf, 6000)
    buf = np.tanh(buf / (np.max(np.abs(buf)) + 1e-9) * 1.2) * 0.8
    return buf


def save(style, tid, x):
    d = os.path.join(ROOT, "assets/audio/music", style)
    os.makedirs(d, exist_ok=True)
    pcm = (np.clip(x, -1, 1) * 32767).astype("<i2").tobytes()
    out = os.path.join(d, tid + ".ogg")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(SR), "-ac", "1", "-i", "-",
                    "-c:a", "libvorbis", "-q:a", "3", out], input=pcm, check=True)
    return out


def main(argv):
    styles = [a for a in argv if not a.startswith("--")] or STYLES
    only = []
    for a in argv:
        if a.startswith("--only="):
            only = a[7:].split(",")
    for st in styles:
        for tid in TRACKS:
            if only and tid not in only:
                continue
            x = render(st, tid)
            print(st, tid, "%.1f s" % (len(x) / SR), os.path.getsize(save(st, tid, x)) // 1024, "KB")


if __name__ == "__main__":
    main(sys.argv[1:])
