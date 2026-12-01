#!/usr/bin/env python3
"""Synthesizes the phone babble banks in assets/audio/voices/.

Each voice profile gets short fake-syllable phrases in three lengths
(s ~0.45 s, m ~0.9 s, l ~1.4 s), three takes each, passed through a phone line.
Run from the repo root: python3 tools/voice_babble.py  (needs numpy + scipy).
Fixed seeds keep the output reproducible.
"""
import os
import wave

import numpy as np
from scipy.signal import butter, lfilter, sosfilt

SR = 48000
OUT = os.path.join("assets", "audio", "voices")

# Vowel formants (F1, F2, F3) for an adult male tract; scaled per profile.
VOWELS = {
    "a": (730, 1090, 2440), "e": (530, 1840, 2480), "i": (300, 2200, 2950),
    "o": (570, 840, 2410), "u": (330, 900, 2300), "y": (440, 1500, 2500),
}

# f0: base pitch, rng: semitone swing, rate: syllables/s, tract: formant scale,
# breath: noise share, jitter: pitch roughness, end: final contour (-1 falls, +1 rises),
# shake: tremolo depth, line: phone band, drive: line saturation, seed: base seed.
PROFILES = {
    "boss":           dict(f0=96,  rng=3.0, rate=9.0,  tract=0.94, breath=0.06, jitter=0.020, end=-1.0, shake=0.0,  line=(320, 3200), drive=1.8, seed=11),
    "police":         dict(f0=118, rng=1.2, rate=11.0, tract=1.00, breath=0.05, jitter=0.010, end=-0.3, shake=0.0,  line=(520, 2900), drive=3.2, seed=23),
    "male_calm":      dict(f0=108, rng=3.5, rate=8.5,  tract=0.98, breath=0.12, jitter=0.012, end=-0.6, shake=0.0,  line=(300, 3400), drive=1.4, seed=31),
    "male_nervous":   dict(f0=138, rng=6.0, rate=11.5, tract=1.04, breath=0.08, jitter=0.018, end=0.8,  shake=0.0,  line=(300, 3400), drive=1.5, seed=41),
    "male_gruff":     dict(f0=88,  rng=2.5, rate=9.5,  tract=0.92, breath=0.10, jitter=0.035, end=-0.8, shake=0.0,  line=(300, 3300), drive=2.0, seed=53),
    "watchman":       dict(f0=92,  rng=4.0, rate=8.0,  tract=0.95, breath=0.22, jitter=0.030, end=0.3,  shake=0.05, line=(340, 3000), drive=1.6, seed=67),
    "female_warm":    dict(f0=200, rng=4.0, rate=9.5,  tract=1.16, breath=0.10, jitter=0.010, end=-0.4, shake=0.0,  line=(300, 3400), drive=1.3, seed=71),
    "female_anxious": dict(f0=238, rng=7.0, rate=12.0, tract=1.20, breath=0.12, jitter=0.016, end=1.0,  shake=0.0,  line=(300, 3400), drive=1.5, seed=83),
    "female_bright":  dict(f0=222, rng=5.5, rate=10.5, tract=1.22, breath=0.06, jitter=0.010, end=0.2,  shake=0.0,  line=(300, 3400), drive=1.4, seed=97),
}

SIZES = {"s": (3, 5), "m": (6, 9), "l": (10, 14)}  # syllables per phrase
TEMPO = 0.82  # global speed: 1.0 was too fast in play
TAKES = 3


def resonator(freq, bw):
    r = np.exp(-np.pi * bw / SR)
    theta = 2 * np.pi * freq / SR
    a = [1.0, -2 * r * np.cos(theta), r * r]
    b = [1.0 - r]
    return b, a


def formant_filter(x, formants, tract):
    y = np.zeros_like(x)
    for freq, bw, gain in zip(formants, (80, 110, 160), (1.0, 0.7, 0.35)):
        b, a = resonator(min(freq * tract, SR / 2 - 500), bw * tract)
        y += gain * lfilter(b, a, x)
    return y


def glottal(f0_curve, breath, rng):
    phase = np.cumsum(f0_curve) / SR
    src = np.zeros_like(phase)
    top = int(4000 / max(f0_curve.min(), 60))
    for k in range(1, top + 1):
        src += np.sin(2 * np.pi * k * phase) / k ** 1.1
    noise = rng.standard_normal(len(src))
    src /= np.max(np.abs(src)) + 1e-9
    return src + breath * noise * 0.5


def envelope(n, attack, release):
    env = np.ones(n)
    a, r = min(int(attack * SR), n // 2), min(int(release * SR), n // 2)
    env[:a] = np.linspace(0, 1, a) ** 1.5
    env[n - r:] = np.linspace(1, 0, r) ** 1.5
    return env


def band_noise(n, low, high, rng):
    sos = butter(2, [low, high], btype="band", fs=SR, output="sos")
    return sosfilt(sos, rng.standard_normal(n))


def syllable(p, f0, stress, rng):
    beat = 1.0 / (p["rate"] * TEMPO)
    parts = []
    kind = rng.choice(["stop", "fric", "nasal", "none"], p=[0.38, 0.22, 0.22, 0.18])
    if kind == "stop":
        parts.append(np.zeros(int(beat * 0.10 * SR)))
        burst = band_noise(int(0.014 * SR), 1500 * p["tract"], 4200, rng)
        burst /= np.max(np.abs(burst)) + 1e-9
        parts.append(burst * envelope(len(burst), 0.003, 0.009) * 0.18)
    elif kind == "fric":
        fric = band_noise(int(beat * 0.30 * SR), 2600, 7000, rng)
        fric /= np.max(np.abs(fric)) + 1e-9
        parts.append(fric * envelope(len(fric), 0.012, 0.015) * 0.10)
    vowel_len = beat * rng.uniform(0.55, 0.85) * (1.25 if stress else 1.0)
    n = int(vowel_len * SR)
    t = np.arange(n) / SR
    glide = 1 + 0.06 * rng.uniform(-1, 1) * t / max(vowel_len, 1e-3)
    wobble = 1 + p["jitter"] * np.sin(2 * np.pi * rng.uniform(4, 7) * t + rng.uniform(0, 6))
    shake = 1 + p["shake"] * np.sin(2 * np.pi * 9 * t)
    f0_curve = f0 * glide * wobble * shake
    src = glottal(f0_curve, p["breath"], rng)
    vowel = VOWELS[rng.choice(list(VOWELS))]
    if kind == "nasal":
        nasal = formant_filter(src[: int(0.04 * SR)], (280, 1300, 2300), p["tract"])
        nasal *= 0.45 / (np.max(np.abs(nasal)) + 1e-9)
        parts.append(nasal * envelope(len(nasal), 0.006, 0.01))
    voiced = formant_filter(src, vowel, p["tract"])
    voiced /= np.max(np.abs(voiced)) + 1e-9
    voiced *= envelope(n, 0.012, 0.03) * (1.0 if stress else 0.72) * shake
    parts.append(voiced)
    if rng.random() < 0.18:
        parts.append(np.zeros(int(beat * 0.25 * SR)))
    return np.concatenate(parts)


def phrase(p, syllables, rng):
    out = []
    base = p["f0"] * 2 ** (rng.uniform(-1, 1) / 12)
    for i in range(syllables):
        pos = i / max(syllables - 1, 1)
        contour = -2.0 * pos  # natural declination in semitones
        if pos > 0.7:
            contour += p["end"] * 4.0 * (pos - 0.7) / 0.3
        stress = rng.random() < 0.3
        semis = contour + rng.uniform(-1, 1) * p["rng"] * 0.5 + (p["rng"] * 0.4 if stress else 0)
        out.append(syllable(p, base * 2 ** (semis / 12), stress, rng))
        if rng.random() < 0.08 and 1 < i < syllables - 2:
            out.append(np.zeros(int(rng.uniform(0.06, 0.11) * SR)))
    x = np.concatenate(out)
    return np.concatenate([np.zeros(int(0.015 * SR)), x, np.zeros(int(0.04 * SR))])


def phone_line(x, p, rng):
    sos = butter(4, p["line"], btype="band", fs=SR, output="sos")
    y = sosfilt(sos, x)
    y = y / (np.max(np.abs(y)) + 1e-9)
    y = np.tanh(y * p["drive"]) / np.tanh(p["drive"])
    hiss = band_noise(len(y), 400, 3000, rng) * 0.004
    y = y + hiss
    rms = np.sqrt(np.mean(y[np.abs(y) > 0.02] ** 2))
    y *= 0.16 / rms  # about -16 dBFS on the voiced part
    return np.clip(y, -0.89, 0.89)


def write(path, x):
    data = (x * 32767).astype(np.int16)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())


def main():
    os.makedirs(OUT, exist_ok=True)
    for name, p in PROFILES.items():
        for size_index, (size, (lo, hi)) in enumerate(SIZES.items()):
            for take in range(TAKES):
                rng = np.random.default_rng(p["seed"] * 100 + size_index * 10 + take)
                x = phone_line(phrase(p, int(rng.integers(lo, hi + 1)), rng), p, rng)
                path = os.path.join(OUT, f"{name}_{size}{take + 1}.wav")
                write(path, x)
                print(f"{path} {len(x) / SR:.2f}s")


if __name__ == "__main__":
    main()
