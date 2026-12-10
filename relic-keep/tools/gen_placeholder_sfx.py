#!/usr/bin/env python3
"""Generates placeholder SFX wavs into assets/audio/sfx/ and writes data/audio/sound_bank.json.
Run from relic-keep/: python3 tools/gen_placeholder_sfx.py"""
import json, math, os, random, struct, wave

RATE = 22050
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
random.seed(7)

def synth(dur, f0, f1=None, wave_kind="sine", noise=0.0, vol=0.6, decay=4.0):
    n = int(RATE * dur)
    f1 = f0 if f1 is None else f1
    out, ph = [], 0.0
    for i in range(n):
        t = i / n
        f = f0 + (f1 - f0) * t
        ph += 2 * math.pi * f / RATE
        if wave_kind == "square":
            s = 1.0 if math.sin(ph) >= 0 else -1.0
        elif wave_kind == "saw":
            s = ((ph / (2 * math.pi)) % 1.0) * 2 - 1
        else:
            s = math.sin(ph)
        s = s * (1 - noise) + (random.uniform(-1, 1) * noise)
        env = math.exp(-decay * t) * min(1.0, i / 80)
        out.append(s * env * vol)
    return out

def save(name, samples):
    path = os.path.join(ROOT, "assets", "audio", "sfx", name + ".wav")
    with wave.open(path, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, s)) * 32767)) for s in samples))

def seq(*parts):
    r = []
    for p in parts: r += p
    return r

SOUNDS = {
    "jump": (synth(0.15, 280, 520, "square", 0.0, 0.3, 5), -6, 0.05),
    "land": (synth(0.12, 120, 60, "sine", 0.4, 0.6, 6), -6, 0.05),
    "dash": (synth(0.2, 900, 200, "saw", 0.6, 0.3, 5), -6, 0.05),
    "swing": (synth(0.15, 600, 300, "saw", 0.7, 0.3, 6), -6, 0.1),
    "heavy_swing": (synth(0.3, 400, 120, "saw", 0.6, 0.4, 4), -4, 0.08),
    "hit": (synth(0.12, 220, 80, "square", 0.5, 0.45, 7), -3, 0.1),
    "crit": (seq(synth(0.08, 900, 900, "square", 0.2, 0.4, 5), synth(0.18, 1400, 700, "square", 0.3, 0.45, 5)), -3, 0.03),
    "hurt": (synth(0.25, 300, 90, "saw", 0.3, 0.5, 4), -3, 0.05),
    "enemy_death": (synth(0.4, 400, 40, "square", 0.5, 0.45, 4), -4, 0.08),
    "coin": (seq(synth(0.06, 988, 988, "square", 0, 0.3, 3), synth(0.14, 1319, 1319, "square", 0, 0.3, 5)), -8, 0.03),
    "key": (seq(synth(0.07, 660, 660, "sine", 0, 0.5, 3), synth(0.07, 880, 880, "sine", 0, 0.5, 3), synth(0.15, 1320, 1320, "sine", 0, 0.5, 5)), -6, 0.0),
    "pickup": (synth(0.25, 400, 900, "sine", 0.0, 0.5, 4), -6, 0.03),
    "ui_move": (synth(0.04, 700, 700, "square", 0, 0.25, 4), -10, 0.0),
    "ui_confirm": (seq(synth(0.06, 600, 600, "square", 0, 0.3, 3), synth(0.1, 900, 900, "square", 0, 0.3, 5)), -8, 0.0),
    "door": (synth(0.45, 90, 50, "saw", 0.5, 0.5, 3), -4, 0.05),
    "clock_tick": (seq(synth(0.03, 2400, 2000, "square", 0.3, 0.35, 9), synth(0.05, 1200, 900, "sine", 0.2, 0.3, 8)), -8, 0.04),
    "knife_throw": (synth(0.1, 1800, 700, "saw", 0.6, 0.3, 7), -8, 0.1),
    "crossbow_shot": (seq(synth(0.04, 300, 200, "square", 0.6, 0.5, 6), synth(0.2, 900, 250, "saw", 0.4, 0.4, 6)), -4, 0.05),
    "crossbow_reload": (seq(synth(0.05, 1500, 1500, "square", 0.3, 0.3, 8), synth(0.05, 1100, 1100, "square", 0.3, 0.3, 8)), -10, 0.03),
    "knife_regen": (synth(0.08, 1600, 2000, "sine", 0.0, 0.25, 6), -14, 0.02),
    # K3 skill pack B
    "skill_turret_shot": (synth(0.12, 900, 300, "square", 0.3, 0.4, 8), -10, 0.05),
    "skill_barrier": (synth(0.35, 300, 700, "sine", 0.0, 0.5, 3), -6, 0.05),
    "skill_barrier_break": (synth(0.3, 800, 150, "saw", 0.4, 0.45, 6), -6, 0.05),
    "skill_shadow_step": (synth(0.2, 200, 1200, "sine", 0.5, 0.4, 5), -6, 0.05),
}

def main():
    os.makedirs(os.path.join(ROOT, "assets", "audio", "sfx"), exist_ok=True)
    os.makedirs(os.path.join(ROOT, "assets", "audio", "music"), exist_ok=True)
    os.makedirs(os.path.join(ROOT, "data", "audio"), exist_ok=True)
    bank = {}
    for name, (samples, vol, pr) in SOUNDS.items():
        save(name, samples)
        bank[name] = {"file": "res://assets/audio/sfx/%s.wav" % name, "bus": "SFX" if not name.startswith("ui_") else "UI", "volume_db": vol, "pitch_rand": pr}
    path = os.path.join(ROOT, "data", "audio", "sound_bank.json")
    music = {}
    if os.path.exists(path):
        with open(path) as f:
            music = json.load(f).get("music", {})
    with open(path, "w") as f:
        json.dump({"sfx": bank, "music": music}, f, indent=1)
    print("wrote", len(bank), "sounds")

main()
