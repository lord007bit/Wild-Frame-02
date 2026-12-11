"""Synthesises the wildlife-call one-shots in audio/sfx/calls/ (playtest #11).

Procedural, so the repo owns them outright. Run: python tools/audio/synth_wildlife_calls.py
"""
import os
import wave

import numpy as np

SR = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "audio", "sfx", "calls")
rng = np.random.default_rng(1102026)


def env_adsr(n, a, d, s_lvl, r):
    t = np.arange(n) / SR
    dur = n / SR
    e = np.ones(n) * s_lvl
    e[t < a] = t[t < a] / a
    m = (t >= a) & (t < a + d)
    e[m] = 1.0 - (1.0 - s_lvl) * (t[m] - a) / d
    m = t > dur - r
    e[m] *= np.clip((dur - t[m]) / r, 0, 1)
    return e


def tone(freq_curve, amp_env, harmonics=((1, 1.0),), breath=0.0, vibrato=(0.0, 0.0)):
    n = len(freq_curve)
    t = np.arange(n) / SR
    f = freq_curve * (1.0 + vibrato[1] * np.sin(2 * np.pi * vibrato[0] * t))
    ph = 2 * np.pi * np.cumsum(f) / SR
    sig = sum(a * np.sin(h * ph) for h, a in harmonics)
    if breath > 0:
        noise = rng.standard_normal(n)
        # crude band-pass around the fundamental: moving average then high-pass
        k = 6
        noise = np.convolve(noise, np.ones(k) / k, mode="same")
        noise = noise - np.convolve(noise, np.ones(40) / 40, mode="same")
        sig = sig + breath * noise * 3.0
    return sig * amp_env


def silence(sec):
    return np.zeros(int(sec * SR))


def glide(f0, f1, sec, shape=1.0):
    n = int(sec * SR)
    x = np.linspace(0, 1, n) ** shape
    return f0 + (f1 - f0) * x


def roe_fiep():
    """Roe-deer contact 'fiep': short nasal descending squeaks, beech-reed timbre."""
    parts = []
    for i, f0 in enumerate((1180, 1120, 1210)):
        sec = 0.26
        fc = glide(f0 + 220, f0 - 160, sec, 0.7)
        e = env_adsr(len(fc), 0.012, 0.08, 0.55, 0.09)
        parts.append(tone(fc, e, ((1, 1.0), (2, 0.45), (3, 0.22), (4, 0.1)), breath=0.05))
        parts.append(silence(0.38 if i < 2 else 0.1))
    return np.concatenate(parts)


def predator_squeaker():
    """Vole distress squeaks: rapid high chirps with irregular spacing."""
    parts = []
    gaps = (0.07, 0.05, 0.09, 0.06, 0.12, 0.05, 0.07, 0.2)
    for i, g in enumerate(gaps):
        sec = 0.07 + 0.02 * rng.random()
        f0 = 3300 + 500 * rng.random()
        fc = glide(f0, f0 + 900, sec, 0.5)
        e = env_adsr(len(fc), 0.005, 0.03, 0.6, 0.03)
        parts.append(tone(fc, e, ((1, 1.0), (2, 0.25)), breath=0.08, vibrato=(55.0, 0.03)))
        parts.append(silence(g))
    return np.concatenate(parts)


def songbird_whistle():
    """Boxwood whistle: rising-falling trill then two clean notes."""
    parts = []
    sec = 0.62
    t = np.linspace(0, sec, int(sec * SR))
    fc = 3600 + 380 * np.sin(2 * np.pi * 15.0 * t) + 600 * np.sin(np.pi * t / sec)
    parts.append(tone(fc, env_adsr(len(fc), 0.02, 0.1, 0.8, 0.12), ((1, 1.0), (2, 0.12)), breath=0.03))
    parts.append(silence(0.12))
    for f in (4200, 3700):
        fc = glide(f + 80, f - 120, 0.16)
        parts.append(tone(fc, env_adsr(len(fc), 0.01, 0.05, 0.7, 0.06), ((1, 1.0), (2, 0.1)), breath=0.03))
        parts.append(silence(0.07))
    return np.concatenate(parts)


def hand_whistle():
    """Player's two-note attention whistle when no call is equipped."""
    a = glide(1750, 2350, 0.22, 0.6)
    b = glide(2350, 1650, 0.32, 1.4)
    fc = np.concatenate([a, b])
    e = env_adsr(len(fc), 0.03, 0.1, 0.85, 0.12)
    return np.concatenate([tone(fc, e, ((1, 1.0), (2, 0.05)), breath=0.12, vibrato=(5.5, 0.006)), silence(0.08)])


def write(name, sig, peak=0.82):
    sig = sig / max(1e-6, np.max(np.abs(sig))) * peak
    pcm = (sig * 32767).astype("<i2")
    os.makedirs(OUT, exist_ok=True)
    with wave.open(os.path.join(OUT, name), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    print(name, round(len(sig) / SR, 2), "s")


if __name__ == "__main__":
    write("call_roe_fiep.wav", roe_fiep())
    write("call_predator_squeaker.wav", predator_squeaker(), 0.7)
    write("call_songbird_whistle.wav", songbird_whistle(), 0.7)
    write("call_hand_whistle.wav", hand_whistle(), 0.75)
