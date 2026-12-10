#!/usr/bin/env python3
"""Generates placeholder music loops (dark ambient + chiptune) into assets/audio/music/<id>.wav
and registers them in data/audio/sound_bank.json ("music" section; sfx entries are kept).
22050 Hz mono 16-bit, ~20-28 s, seamless (note tails wrap around the loop end). stdlib only."""
import json, math, os, random, struct, sys, wave

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SR = 22050
MINOR = [0, 2, 3, 5, 7, 8, 10]
PHRYG = [0, 1, 3, 5, 7, 8, 10]

# id: (root midi, scale, bpm, bars, lead wave, pad wave, drums, volume_db, seed)
TRACKS = {
    "menu":             (45, MINOR, 60, 8, "tri",    "sine", False, -8, 1),
    "hub":              (50, MINOR, 72, 8, "square", "tri",  False, -9, 2),
    "prison_depths":    (43, PHRYG, 66, 8, "pulse",  "sine", False, -9, 3),
    "toxic_sewers":     (46, MINOR, 78, 8, "saw",    "tri",  False, -10, 4),
    "ossuary":          (41, PHRYG, 58, 8, "tri",    "sine", False, -9, 5),
    "frozen_ramparts":  (52, MINOR, 70, 8, "sine",   "tri",  False, -9, 6),
    "clock_tower":      (47, MINOR, 90, 10, "pulse", "tri",  False, -10, 7),
    "throne_of_ash":    (40, PHRYG, 64, 8, "saw",    "sine", False, -10, 8),
    "sunken_catacombs": (44, MINOR, 62, 8, "sine",   "sine", False, -9, 9),
    "collapsing_mine":  (42, PHRYG, 84, 10, "pulse", "saw",  False, -10, 10),
    "cursed_cathedral": (48, PHRYG, 68, 8, "tri",    "tri",  False, -9, 11),
    "boss":             (45, PHRYG, 132, 14, "pulse", "saw", True, -9, 12),
    "final_boss":       (38, PHRYG, 148, 16, "saw",  "saw",  True, -9, 13),
    "miniboss":         (43, MINOR, 124, 12, "square", "saw", True, -9, 15),
    "ending":           (48, MINOR, 56, 8, "sine",   "tri",  False, -8, 14),
}


def osc(kind, ph):
    ph %= 1.0
    if kind == "sine": return math.sin(ph * 2 * math.pi)
    if kind == "tri": return 4 * abs(ph - 0.5) - 1
    if kind == "square": return 1.0 if ph < 0.5 else -1.0
    if kind == "pulse": return 1.0 if ph < 0.25 else -1.0
    return 2 * ph - 1  # saw


def add_note(buf, start, dur, midi, kind, amp, attack=0.01, release=0.3, vibrato=0.0):
    f = 440.0 * 2 ** ((midi - 69) / 12)
    n = int((dur + release) * SR)
    ln = len(buf)
    ph = 0.0
    for i in range(n):
        t = i / SR
        env = min(1.0, t / attack) if attack > 0 else 1.0
        if t > dur:
            env *= max(0.0, 1 - (t - dur) / release)
        ph += f * (1 + vibrato * math.sin(t * 5.5)) / SR
        buf[(start + i) % ln] += osc(kind, ph) * env * amp  # wraps -> seamless loop


def add_noise(buf, start, dur, amp, rng, lowpass=1.0):
    n = int(dur * SR)
    ln = len(buf)
    y = 0.0
    for i in range(n):
        y += (rng.uniform(-1, 1) - y) * lowpass
        buf[(start + i) % ln] += y * amp * (1 - i / n) ** 2


def add_kick(buf, start, amp):
    n = int(0.18 * SR)
    ln = len(buf)
    ph = 0.0
    for i in range(n):
        t = i / SR
        ph += (130 * math.exp(-t * 22) + 40) / SR
        buf[(start + i) % ln] += math.sin(ph * 2 * math.pi) * amp * (1 - i / n)


def render(tid):
    root, scale, bpm, bars, lead, pad, drums, _vol, seed = TRACKS[tid]
    rng = random.Random(seed)
    beat = 60.0 / bpm
    bar = beat * 4
    bars = max(4, round(22.0 / bar / 4) * 4)  # multiple of the 4-chord progression, ~22 s
    total = int(bar * bars * SR)
    buf = [0.0] * total
    # chord progression: scale degrees (0-indexed) per bar, repeated
    prog = rng.choice([[0, 5, 3, 6], [0, 3, 5, 4], [0, 6, 5, 3], [0, 2, 3, 4]])
    for b in range(bars):
        deg = prog[b % len(prog)]
        t0 = int(b * bar * SR)
        notes = [scale[(deg + k) % 7] + 12 * ((deg + k) // 7) for k in (0, 2, 4)]
        # pad: root-position triad, slow swell
        for nt in notes:
            add_note(buf, t0, bar * 0.95, root + 12 + nt, pad, 0.05, attack=bar * 0.3, release=bar * 0.3, vibrato=0.002)
        # bass: root note pulses
        step = beat if not drums else beat / 2
        for k in range(int(bar / step)):
            add_note(buf, t0 + int(k * step * SR), step * 0.8, root - 12 + notes[0], "tri", 0.16, attack=0.01, release=0.1)
        # arpeggio
        astep = beat / 2 if not drums else beat / 4
        for k in range(int(bar / astep)):
            if rng.random() < (0.85 if drums else 0.6):
                nt = notes[k % 3] + 12 * (1 if (k // 3) % 2 else 0)
                add_note(buf, t0 + int(k * astep * SR), astep * 0.7, root + 24 + nt, lead, 0.035, attack=0.005, release=0.15)
        if drums:
            for k in range(8):
                add_noise(buf, t0 + int(k * beat / 2 * SR), 0.05, 0.10, rng, 0.9)  # hats
            for k in (0, 1, 2, 3):
                if k in (0, 2) or (k == 3 and b % 2):
                    add_kick(buf, t0 + int(k * beat * SR), 0.45)
            add_noise(buf, t0 + int(1 * beat * SR), 0.12, 0.2, rng, 0.35)  # snare
            add_noise(buf, t0 + int(3 * beat * SR), 0.12, 0.2, rng, 0.35)
    peak = max(abs(x) for x in buf) or 1.0
    k = 0.8 / peak
    # one-pole lowpass (soften) -- circular so the loop stays seamless
    a = 0.55 if not drums else 0.75
    y = buf[-1] * k
    out = []
    for x in buf:
        y += (x * k - y) * a
        out.append(y)
    return out


def save(tid, samples):
    path = os.path.join(ROOT, "assets", "audio", "music", tid + ".wav")
    with wave.open(path, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, s)) * 32767)) for s in samples))


def main():
    os.makedirs(os.path.join(ROOT, "assets", "audio", "music"), exist_ok=True)
    bank_path = os.path.join(ROOT, "data", "audio", "sound_bank.json")
    bank = {"sfx": {}, "music": {}}
    if os.path.exists(bank_path):
        with open(bank_path) as f:
            bank = json.load(f)
    bank["music"] = {}
    only = sys.argv[1:]  # optional: track ids to (re)render; all ids are always registered
    for tid, spec in TRACKS.items():
        if not only or tid in only:
            s = render(tid)
            save(tid, s)
            print(tid, round(len(s) / SR, 1), "s")
        bank["music"][tid] = {"file": "res://assets/audio/music/%s.wav" % tid, "volume_db": spec[7]}
    with open(bank_path, "w") as f:
        json.dump(bank, f, indent=1)


main()
