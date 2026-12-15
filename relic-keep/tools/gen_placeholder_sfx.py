#!/usr/bin/env python3
"""Generates placeholder SFX wavs into assets/audio/sfx/ and writes data/audio/sound_bank.json.
Run from anywhere: python3 tools/gen_placeholder_sfx.py   (needs numpy)

Playtest: the old square/saw beeps sounded too electronic. Sounds are now built from softer,
more physical building blocks: filtered noise (whooshes, dust, impacts), pitch-dropping sine thumps,
plucked strings (Karplus-Strong), bell-like chimes (inharmonic partials) and a light room reverb.
Every sound is a placeholder: replace a .wav with the same file name to swap it (ids unchanged)."""
import json, os, wave
import numpy as np

RATE = 22050
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
RNG = np.random.default_rng(7)


def _t(dur):
    return np.arange(int(RATE * dur)) / RATE


def env(dur, decay, attack=0.004):
    t = _t(dur)
    e = np.exp(-decay * t) * np.minimum(1.0, t / attack)
    fade = np.minimum(1.0, (dur - t) / 0.01)  # no click at the end
    return e * fade


def lowpass(x, cutoff):
    """One-pole low-pass; cutoff (Hz) may be a scalar or an array (sweep)."""
    c = np.broadcast_to(np.asarray(cutoff, dtype=float), x.shape)
    a = 1.0 - np.exp(-2 * np.pi * c / RATE)
    y = np.empty_like(x)
    acc = 0.0
    for i in range(len(x)):
        acc += a[i] * (x[i] - acc)
        y[i] = acc
    return y


def bandnoise(dur, c0, c1):
    """Noise band that sweeps from c0 to c1 Hz (two low-passes subtracted, run twice = softer slope)."""
    n = RNG.uniform(-1, 1, int(RATE * dur))
    sweep = np.geomspace(c0, c1, len(n))
    hi = lowpass(lowpass(n, sweep), sweep)
    lo = lowpass(lowpass(n, sweep * 0.35), sweep * 0.35)
    return hi - lo


def whoosh(dur, c0, c1, vol, decay):
    x = bandnoise(dur, c0, c1)
    t = _t(dur)
    shape = np.sin(np.pi * np.minimum(1.0, t / dur)) ** 0.7  # swell in and out like air
    return norm(x * shape * env(dur, decay * 0.3, 0.01)) * vol


def dust(dur, cutoff, vol, decay):
    """Low-passed noise burst: impacts, debris, breath."""
    x = lowpass(lowpass(RNG.uniform(-1, 1, int(RATE * dur)), cutoff), cutoff)
    return norm(x * env(dur, decay, 0.002)) * vol


def thump(dur, f0, f1, vol, decay):
    """Body/drum impact: sine with a fast pitch drop + a little soft noise."""
    t = _t(dur)
    f = f1 + (f0 - f1) * np.exp(-t * 18.0)
    ph = 2 * np.pi * np.cumsum(f) / RATE
    x = np.sin(ph) + 0.15 * np.sin(2 * ph) + 0.25 * lowpass(RNG.uniform(-1, 1, len(t)), 900)
    return norm(np.tanh(1.5 * x) * env(dur, decay, 0.002)) * vol


def tone(dur, f0, f1, vol, decay):
    t = _t(dur)
    f = np.geomspace(f0, f1, len(t))
    return np.sin(2 * np.pi * np.cumsum(f) / RATE) * env(dur, decay, 0.01) * vol


def voice(dur, f0, f1, vol, decay, shape=0.1):
    """Breathy, slightly wobbly tone (vibrato + a few soft harmonics + breath noise), low-passed."""
    t = _t(dur)
    f = np.geomspace(f0, f1, len(t)) * (1 + 0.012 * np.sin(2 * np.pi * 5.5 * t))
    ph = 2 * np.pi * np.cumsum(f) / RATE
    x = np.sin(ph) + 0.35 * np.sin(2 * ph) + 0.15 * np.sin(3 * ph)
    x = np.tanh((1 + 4 * shape) * x) + 0.2 * lowpass(RNG.uniform(-1, 1, len(t)), 2500)
    return norm(lowpass(x, 2200) * env(dur, decay, 0.02)) * vol


def chime(dur, f, vol, decay):
    """Bell/coin: inharmonic partials that decay at different speeds."""
    t = _t(dur)
    x = np.zeros_like(t)
    for ratio, amp, dk in ((1.0, 1.0, 1.0), (2.76, 0.4, 1.8), (5.4, 0.2, 3.0), (8.93, 0.08, 4.5)):
        x += amp * np.sin(2 * np.pi * f * ratio * t) * np.exp(-decay * dk * t)
    return norm(x * env(dur, 0.0, 0.002)) * vol


def pluck(dur, f, vol, damp=0.985):
    """Karplus-Strong plucked string / wooden tick."""
    n = int(RATE * dur)
    p = max(2, int(RATE / f))
    buf = list(lowpass(RNG.uniform(-1, 1, p), 4000))
    out = np.empty(n)
    for i in range(n):
        s = buf[i % p]
        nxt = buf[(i + 1) % p]
        buf[i % p] = damp * 0.5 * (s + nxt)
        out[i] = s
    return norm(out * env(dur, 3.0, 0.001)) * vol


def click(vol):
    return dust(0.03, 5000, vol, 120)


def creak(dur, vol):
    """Wood/hinge creak: noise through a resonant wobble."""
    t = _t(dur)
    x = bandnoise(dur, 900, 500) * (0.6 + 0.4 * np.sin(2 * np.pi * 37 * t) * np.sin(2 * np.pi * 3 * t))
    return norm(x * env(dur, 3.0, 0.03)) * vol


# Playtest 2: sword hits used pitch-dropping sine thumps, which read as "bouncing" off enemies.
# Blade sounds are noise only: a bright, very short slice + a dull, wet body impact. Own RNG so the
# other recipes keep their random sequence.
BLADE_RNG = np.random.default_rng(23)


def _bnoise(dur):
    return BLADE_RNG.uniform(-1, 1, int(RATE * dur))


def slice_(dur, vol, c0=7500, c1=2200):
    """Blade cutting through: bright noise sweeping down, sharp attack, very short."""
    n = _bnoise(dur)
    sweep = np.geomspace(c0, c1, len(n))
    x = lowpass(lowpass(n, sweep), sweep) - lowpass(n, sweep * 0.3)
    return norm(x * env(dur, 38, 0.0008)) * vol


def flesh(dur, vol, cutoff=650, decay=20):
    """Dull, wet body impact (no pitch = no "boing")."""
    x = lowpass(lowpass(_bnoise(dur), cutoff), cutoff)
    x = np.tanh(3.0 * norm(x))  # a little grit
    return norm(x * env(dur, decay, 0.002)) * vol


def splat(dur, vol):
    """Gory burst for kills: crunchy mid noise with a few random grains."""
    x = lowpass(_bnoise(dur), 1600) * env(dur, 11, 0.002)
    grains = np.zeros_like(x)
    for _ in range(7):
        i = int(BLADE_RNG.uniform(0, 0.5) * len(x))
        g = lowpass(_bnoise(0.03), BLADE_RNG.uniform(900, 2600)) * env(0.03, 60, 0.001)
        grains[i:i + len(g)] += g[:len(grains) - i] * BLADE_RNG.uniform(0.4, 0.9)
    return norm(norm(x) + grains) * vol


def steel(dur, vol):
    """Faint edge ring (inharmonic, quick): only on crits so normal hits don't clang."""
    t = _t(dur)
    x = sum(a * np.sin(2 * np.pi * f * t) * np.exp(-d * t) for f, a, d in ((3150, 1.0, 30), (4870, 0.6, 40), (6230, 0.35, 55)))
    return norm(x * env(dur, 1, 0.001)) * vol


def gulp(i):
    return mix(voice(0.07, 220 + 30 * i, 360 + 30 * i, 0.4, 20, shape=0.05), dust(0.05, 900, 0.2, 40))


def shatter(dur, vol):
    out = np.zeros(int(RATE * dur))
    for _ in range(9):
        d = RNG.uniform(0.0, dur * 0.4)
        c = later(d, chime(dur * 0.5, RNG.uniform(1800, 4200), 1.0, RNG.uniform(8, 16)))[:len(out)]
        out[:len(c)] += c
    return norm(out) * vol


def later(delay, x):
    return np.concatenate([np.zeros(int(RATE * delay)), x])


def rev(x):
    """Reversed sound (swells in instead of decaying)."""
    return x[::-1].copy()


def trem(x, hz):
    t = np.arange(len(x)) / RATE
    return x * (0.75 + 0.25 * np.sin(2 * np.pi * hz * t))


def mix(*parts):
    n = max(len(p) for p in parts)
    out = np.zeros(n)
    for p in parts:
        out[:len(p)] += p
    return out


def norm(x):
    m = np.max(np.abs(x)) if len(x) else 0.0
    return x / m if m > 0 else x


def room(x):
    """Tiny, soft room: a few low-passed early reflections, so nothing sounds bone-dry/synthetic."""
    out = np.concatenate([x, np.zeros(int(RATE * 0.12))])
    for delay, g in ((0.023, 0.22), (0.041, 0.16), (0.067, 0.1), (0.089, 0.06)):
        d = int(RATE * delay)
        out[d:d + len(x)] += g * lowpass(x, 3500)
    return out


def finish(x):
    x = lowpass(room(x), 7000)  # take the harsh top off
    peak = np.max(np.abs(x))
    if peak > 0.9:
        x = x * (0.9 / peak)
    return np.tanh(x * 1.1) / np.tanh(1.1)


def save(name, samples):
    path = os.path.join(ROOT, "assets", "audio", "sfx", name + ".wav")
    data = (np.clip(samples, -1, 1) * 32767).astype("<i2").tobytes()
    with wave.open(path, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE)
        w.writeframes(data)


# id: (recipe, volume_db, pitch_rand). Ids, volumes and pitch randomisation are unchanged from the
# old generator; only the recipes are new.
SOUNDS = {
    "jump": (lambda: mix(whoosh(0.16, 700, 2200, 0.5, 9), tone(0.12, 200, 300, 0.12, 14)), -6, 0.05),
    "land": (lambda: mix(thump(0.14, 110, 45, 0.7, 14), dust(0.12, 900, 0.35, 18)), -6, 0.05),
    "dash": (lambda: whoosh(0.24, 2600, 500, 0.6, 7), -6, 0.05),
    "swing": (lambda: whoosh(0.16, 1200, 3200, 0.55, 10), -6, 0.1),
    "heavy_swing": (lambda: whoosh(0.32, 500, 1800, 0.7, 6), -4, 0.08),
    "hit": (lambda: mix(slice_(0.09, 0.75), later(0.006, flesh(0.16, 0.85))), -3, 0.1),
    "crit": (lambda: mix(slice_(0.11, 0.85, 9000, 2600), later(0.006, flesh(0.2, 0.9, 800, 16)), later(0.01, steel(0.25, 0.2))), -3, 0.05),
    "hurt": (lambda: mix(thump(0.18, 220, 90, 0.6, 10), voice(0.22, 330, 170, 0.35, 8)), -3, 0.05),
    "enemy_death": (lambda: mix(slice_(0.12, 0.6, 6000, 1800), flesh(0.35, 0.8, 450, 9), later(0.03, splat(0.4, 0.7))), -4, 0.08),
    "coin": (lambda: mix(chime(0.3, 1900, 0.45, 10), later(0.05, chime(0.3, 2530, 0.4, 10))), -8, 0.03),
    "key": (lambda: mix(chime(0.25, 880, 0.45, 8), later(0.07, chime(0.25, 1175, 0.45, 8)), later(0.14, chime(0.4, 1760, 0.45, 7))), -6, 0.0),
    "pickup": (lambda: mix(voice(0.25, 400, 800, 0.35, 6, shape=0.1), later(0.08, chime(0.3, 1600, 0.3, 9))), -6, 0.03),
    "ui_move": (lambda: pluck(0.07, 820, 0.45), -10, 0.0),
    "ui_confirm": (lambda: mix(pluck(0.08, 600, 0.45), later(0.05, pluck(0.14, 900, 0.45))), -8, 0.0),
    "door": (lambda: mix(thump(0.45, 85, 45, 0.7, 5), creak(0.4, 0.3)), -4, 0.05),
    "clock_tick": (lambda: mix(pluck(0.05, 2200, 0.4, damp=0.6), later(0.03, pluck(0.06, 1400, 0.3, damp=0.6))), -8, 0.04),
    "knife_throw": (lambda: whoosh(0.12, 3000, 1500, 0.5, 14), -8, 0.1),
    "crossbow_shot": (lambda: mix(pluck(0.25, 160, 0.6, damp=0.93), whoosh(0.15, 2500, 900, 0.35, 12)), -4, 0.05),
    "crossbow_reload": (lambda: mix(click(0.4), later(0.07, click(0.35))), -10, 0.03),
    "knife_regen": (lambda: chime(0.2, 2400, 0.25, 12), -14, 0.02),
    "skill_turret_shot": (lambda: mix(pluck(0.14, 240, 0.5), whoosh(0.1, 2400, 1200, 0.3, 14)), -10, 0.05),
    "skill_barrier": (lambda: mix(voice(0.4, 280, 520, 0.4, 3, shape=0.05), chime(0.45, 1320, 0.2, 5)), -6, 0.05),
    "skill_barrier_break": (lambda: mix(dust(0.25, 4000, 0.5, 10), shatter(0.35, 0.4)), -6, 0.05),
    "skill_shadow_step": (lambda: rev(whoosh(0.22, 800, 2500, 0.55, 8)), -6, 0.05),
    "air_jump": (lambda: mix(whoosh(0.16, 1000, 3000, 0.45, 9), tone(0.12, 300, 420, 0.1, 14)), -7, 0.05),
    "slam_start": (lambda: rev(whoosh(0.2, 900, 2400, 0.5, 6)), -7, 0.05),
    "slam_land": (lambda: mix(thump(0.4, 95, 28, 1.0, 6), dust(0.3, 1200, 0.6, 9)), -3, 0.05),
    "heavy_charge": (lambda: trem(mix(voice(0.32, 140, 380, 0.35, 1.2, shape=0.15), whoosh(0.32, 400, 1500, 0.2, 1)), 18), -9, 0.03),
    "player_death": (lambda: mix(voice(0.8, 300, 110, 0.5, 2.5, shape=0.2), later(0.1, thump(0.5, 90, 30, 0.8, 5))), -2, 0.0),
    "flask_drink": (lambda: mix(gulp(0), later(0.1, gulp(1)), later(0.2, gulp(2))), -7, 0.04),
    "flask_heal": (lambda: mix(chime(0.35, 523, 0.35, 6), later(0.1, chime(0.35, 659, 0.35, 6)), later(0.2, chime(0.5, 784, 0.4, 5))), -6, 0.0),
    "flask_cancel": (lambda: voice(0.15, 380, 240, 0.35, 10, shape=0.1), -8, 0.0),
    "block": (lambda: mix(thump(0.12, 160, 90, 0.6, 18), chime(0.18, 820, 0.3, 18), dust(0.06, 3000, 0.35, 35)), -4, 0.08),
    "parry": (lambda: mix(click(0.5), chime(0.5, 1760, 0.5, 5), later(0.02, chime(0.4, 2640, 0.25, 7))), -3, 0.04),
    "enemy_attack": (lambda: whoosh(0.15, 900, 2200, 0.45, 9), -9, 0.12),
    "enemy_shoot": (lambda: mix(pluck(0.18, 210, 0.5, damp=0.93), whoosh(0.1, 2200, 900, 0.3, 14)), -10, 0.1),
    "boss_windup": (lambda: mix(rev(dust(0.3, 700, 0.5, 4)), voice(0.3, 90, 200, 0.4, 1.5, shape=0.3)), -6, 0.05),
    "boss_roar": (lambda: trem(mix(voice(0.85, 140, 70, 0.7, 2, shape=0.45), dust(0.85, 700, 0.5, 2.5)), 28), -2, 0.03),
    "boss_intro": (lambda: mix(thump(0.4, 110, 70, 0.9, 4), later(0.3, thump(0.7, 82, 45, 1.0, 3))), -4, 0.0),
    "boss_death": (lambda: mix(trem(voice(0.5, 280, 90, 0.6, 3, shape=0.4), 24), later(0.3, thump(0.9, 80, 25, 1.0, 3)), later(0.3, dust(0.8, 900, 0.5, 3))), -2, 0.0),
    "shard": (lambda: mix(chime(0.2, 1568, 0.35, 10), later(0.05, chime(0.35, 2093, 0.35, 8))), -8, 0.03),
    "health_orb": (lambda: mix(voice(0.25, 520, 860, 0.3, 5, shape=0.05), later(0.06, chime(0.3, 1290, 0.25, 9))), -7, 0.04),
    "sell": (lambda: mix(chime(0.15, 1319, 0.35, 10), later(0.06, chime(0.15, 988, 0.35, 10)), later(0.12, chime(0.3, 1319, 0.4, 8))), -7, 0.0),
    "shop_buy": (lambda: mix(chime(0.15, 784, 0.35, 10), later(0.07, chime(0.15, 988, 0.35, 10)), later(0.14, chime(0.35, 1568, 0.4, 7))), -6, 0.0),
    "shop_deny": (lambda: mix(thump(0.12, 200, 150, 0.45, 12), later(0.09, thump(0.18, 150, 110, 0.45, 10))), -8, 0.0),
    "gate_unlock": (lambda: mix(click(0.5), later(0.05, thump(0.35, 120, 65, 0.7, 6)), later(0.05, creak(0.3, 0.25))), -4, 0.03),
    "door_seal": (lambda: mix(thump(0.5, 70, 38, 0.9, 4), dust(0.4, 600, 0.45, 5)), -3, 0.03),
    "door_open": (lambda: mix(creak(0.45, 0.4), thump(0.5, 55, 80, 0.5, 4)), -4, 0.03),
    "relic_break": (lambda: mix(dust(0.3, 4500, 0.6, 8), shatter(0.6, 0.5), thump(0.3, 120, 50, 0.6, 8)), -3, 0.03),
    "ui_back": (lambda: mix(pluck(0.07, 700, 0.45), later(0.05, pluck(0.12, 480, 0.45))), -8, 0.0),
    "ui_pause": (lambda: voice(0.14, 420, 620, 0.3, 8, shape=0.05), -8, 0.0),
    # Juice pass (append only: keeps the random sequence of the sounds above identical)
    "kill_pop": (lambda: mix(splat(0.25, 0.6), flesh(0.12, 0.4, 1200, 25)), -8, 0.08),
}


def main(only=None):
    """only = list of ids: write just those wavs (others untouched). Recipes still run in order."""
    os.makedirs(os.path.join(ROOT, "assets", "audio", "sfx"), exist_ok=True)
    os.makedirs(os.path.join(ROOT, "data", "audio"), exist_ok=True)
    bank = {}
    for name, (recipe, vol, pr) in SOUNDS.items():
        samples = finish(recipe())
        if not only or name in only:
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


if __name__ == "__main__":
    import sys
    main([a for a in sys.argv[1:] if not a.startswith("-")])
