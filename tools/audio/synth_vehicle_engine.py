"""Synthesises the Safari Cruiser engine and tyre loops in audio/sfx/vehicle/ (playtest #18).

Both loops are periodic by construction (integer cycles, circular filtering), so they loop
without a click. The engine loop is an idle diesel firing at 28 Hz; the controller raises
`pitch_scale` with speed to fake RPM. Run: python tools/audio/synth_vehicle_engine.py
"""
import os
import wave

import numpy as np

SR = 44100
LOOP_SEC = 2.0
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "audio", "sfx", "vehicle")
rng = np.random.default_rng(18072026)


def circular_lowpass(x, cutoff_hz):
    spec = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1.0 / SR)
    spec *= 1.0 / (1.0 + (f / cutoff_hz) ** 4)
    return np.fft.irfft(spec, len(x))


def circular_bandpass(x, lo, hi):
    spec = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1.0 / SR)
    spec *= np.exp(-0.5 * ((np.log(np.maximum(f, 1.0)) - np.log(np.sqrt(lo * hi))) / np.log(hi / lo) * 2.5) ** 2)
    return np.fft.irfft(spec, len(x))


def engine_idle():
    n = int(SR * LOOP_SEC)
    t = np.arange(n) / SR
    firing = 28.0  # 56 firing cycles (14 crank cycles) in 2 s: periodic
    ph = 2 * np.pi * firing * t
    # Firing pulses: a sharp periodic bump per cylinder event, slightly uneven per cylinder.
    pulse = np.zeros(n)
    for k in range(4):
        amp = 1.0 + 0.08 * (k - 1.5)
        pulse += amp * np.maximum(np.cos(ph / 4.0 - k * np.pi / 2.0), 0) ** 14
    body = sum(a * np.sin(h * ph + p) for h, a, p in ((1, 1.0, 0.0), (2, 0.55, 0.6), (3, 0.3, 1.1), (4, 0.18, 0.3), (6, 0.08, 2.0)))
    noise = circular_bandpass(rng.standard_normal(n), 180.0, 1400.0)
    noise *= 0.6 + 0.4 * np.maximum(np.sin(ph), 0)  # combustion noise follows the firing
    clatter = circular_bandpass(rng.standard_normal(n), 1800.0, 5200.0) * (0.5 + 0.5 * np.cos(ph * 2)) ** 6
    sig = 0.55 * body + 0.9 * circular_lowpass(pulse - pulse.mean(), 900.0) + 0.35 * noise / np.std(noise) * 0.25 + 0.06 * clatter / np.std(clatter)
    return sig


def tyre_rumble():
    n = int(SR * LOOP_SEC)
    brown = np.cumsum(rng.standard_normal(n))
    brown -= np.linspace(brown[0], brown[-1], n)  # remove drift so the loop seam matches
    rumble = circular_lowpass(brown - brown.mean(), 260.0)
    grit = circular_bandpass(rng.standard_normal(n), 900.0, 4000.0)
    return rumble / np.std(rumble) + 0.18 * grit / np.std(grit)


def write(name, sig, peak=0.7):
    sig = sig / np.max(np.abs(sig)) * peak
    data = (sig * 32767).astype("<i2")
    path = os.path.join(OUT, name)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())
    print("wrote", os.path.normpath(path), f"{len(sig) / SR:.2f}s")


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    write("cruiser_engine_loop.wav", engine_idle())
    write("cruiser_tyre_rumble_loop.wav", tyre_rumble(), 0.6)
