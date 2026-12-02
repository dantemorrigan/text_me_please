#!/usr/bin/env python3
"""Synthesizes the event cues in assets/audio/events/.

Every kind of game event gets its own recognisable timbre, so the player learns
what happened before looking at the screen:
  cameras  -> CRT static and flyback whine     crews   -> radio squelch and roger beep
  police   -> teletype clatter                 doors   -> heavy solenoid bolt
  power    -> mains buzz and falling siren     locks   -> relay chatter and sizzle
  supplies -> soft low marimba                 personal-> pager beeps
  shop     -> dot-matrix receipt               parcel  -> cardboard box set down

Pure synthesis, no third-party recordings. Run from the repo root:
    python3 tools/event_sfx.py      (needs numpy + scipy)
Fixed seeds keep the output reproducible.
"""
import os
import wave

import numpy as np
from scipy.signal import butter, sosfilt

SR = 48000
OUT = os.path.join("assets", "audio", "events")


# --- building blocks --------------------------------------------------------------------

def t_axis(seconds):
    return np.arange(int(SR * seconds)) / SR


def band(x, lo=None, hi=None, order=4):
    if lo and hi:
        sos = butter(order, [lo, hi], btype="band", fs=SR, output="sos")
    elif lo:
        sos = butter(order, lo, btype="high", fs=SR, output="sos")
    else:
        sos = butter(order, hi, btype="low", fs=SR, output="sos")
    return sosfilt(sos, x)


def env(n, attack=0.004, release=0.03):
    e = np.ones(n)
    a = max(1, int(SR * attack))
    r = max(1, int(SR * release))
    e[:a] = np.linspace(0, 1, a)
    e[-r:] *= np.linspace(1, 0, r)
    return e


def decay(n, seconds):
    return np.exp(-np.arange(n) / (SR * seconds))


def tone(freq, seconds, shape="sine", phase=0.0):
    t = t_axis(seconds)
    if np.ndim(freq):
        ph = 2 * np.pi * np.cumsum(freq) / SR + phase
    else:
        ph = 2 * np.pi * freq * t + phase
    if shape == "square":
        return np.tanh(np.sin(ph) * 6)
    if shape == "saw":
        return 2 * ((ph / (2 * np.pi)) % 1.0) - 1
    return np.sin(ph)


def place(buffer, clip, at):
    start = max(0, int(SR * at))
    end = min(len(buffer), start + len(clip))
    buffer[start:end] += clip[:end - start]


def click(rng, body=2400, q=0.012, level=1.0):
    """A short mechanical tick: noise impulse through a ringing body."""
    n = int(SR * 0.05)
    x = rng.standard_normal(n) * decay(n, 0.0025)
    x = band(x, body * 0.7, min(body * 1.5, SR / 2 - 100), 2)
    ring = tone(body * rng.uniform(0.95, 1.05), 0.05) * decay(n, q)
    return (x * 3 + ring * 0.5) * level


def thump(freq=70, seconds=0.25, level=1.0):
    n = int(SR * seconds)
    f = freq * (1 + 0.8 * decay(n, 0.02))
    return tone(f, seconds) * decay(n, seconds / 4) * level


def crush(x, bits=5, hold=6):
    steps = 2 ** bits
    y = np.round(x * steps) / steps
    return np.repeat(y[::hold], hold)[:len(x)]


def finish(x, peak_db=-3.0, fade=0.012):
    x = x - np.mean(x)
    x *= env(len(x), 0.002, fade)
    peak = np.max(np.abs(x)) or 1.0
    return x / peak * 10 ** (peak_db / 20)


def write(name, x):
    os.makedirs(OUT, exist_ok=True)
    data = (np.clip(x, -1, 1) * 32767).astype("<i2")
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())


# --- cameras ----------------------------------------------------------------------------

def camera_lost(seed):
    """Picture tears: crackle, flyback whine diving down, stuttering snow, dead carrier."""
    rng = np.random.default_rng(seed)
    length = rng.uniform(1.25, 1.55)
    out = np.zeros(int(SR * length))
    # 1. crackle burst: gated, bit-crushed static
    n = int(SR * 0.32)
    snow = rng.standard_normal(n)
    gate = np.repeat(rng.random(n // 480 + 1) > 0.35, 480)[:n]
    burst = crush(band(snow, 400, 9000), bits=4, hold=int(rng.integers(3, 7))) * gate * decay(n, 0.25)
    place(out, burst * 1.0, 0.0)
    # 2. flyback whine diving from ~15.7 kHz with frame-rate wobble
    n = int(SR * 0.9)
    tt = np.arange(n) / SR
    dive = 15700 * np.exp(-tt * rng.uniform(2.8, 4.2)) + 900
    wobble = 1 + 0.03 * np.sin(2 * np.pi * 59.94 * tt)
    whine = tone(dive * wobble, 0.9) * decay(n, 0.45) * 0.35
    place(out, whine, 0.05)
    # 3. sync loss buzz: 60 Hz frame buzz under the tear
    n = int(SR * 0.7)
    buzz = band(tone(59.94, 0.7, "saw"), 80, 2500) * env(n, 0.05, 0.3) * 0.45
    buzz *= 0.6 + 0.4 * np.sign(np.sin(2 * np.pi * rng.uniform(9, 14) * np.arange(n) / SR))
    place(out, buzz, 0.12)
    # 4. snow stuttering faster and faster, closing filter
    start = 0.35
    n = int(SR * (length - start))
    tt = np.arange(n) / SR
    rate = 6 + 40 * tt
    chop = (np.sin(2 * np.pi * np.cumsum(rate) / SR) > -0.2).astype(float)
    snow = rng.standard_normal(n)
    closing = np.concatenate([band(seg, hi=hi) for seg, hi in zip(np.array_split(snow, 8), np.geomspace(9000, 700, 8))])
    tail = closing * chop * np.linspace(0.8, 0.0, n) ** 1.4 * 0.7
    place(out, tail, start)
    # 5. dead carrier: a thin hum that clicks off
    n = int(SR * 0.35)
    carrier = tone(rng.choice([440.0, 523.0, 392.0]), 0.35) * env(n, 0.04, 0.01) * 0.12
    place(out, carrier, length - 0.42)
    place(out, click(rng, 1800, level=0.5), length - 0.07)
    return finish(out, -2.0)


def camera_online():
    """Signal locks: rising whine, burst collapsing into a clean blip."""
    rng = np.random.default_rng(301)
    out = np.zeros(int(SR * 0.62))
    n = int(SR * 0.3)
    tt = np.arange(n) / SR
    rise = 1800 * np.exp(tt * 6.5)
    place(out, tone(np.minimum(rise, 15000), 0.3) * env(n, 0.03, 0.02) * 0.3, 0.0)
    n = int(SR * 0.22)
    snow = band(rng.standard_normal(n), 600, 8000) * np.linspace(0.2, 1, n) ** 2
    place(out, snow * 0.6, 0.12)
    place(out, click(rng, 2200, level=0.8), 0.34)
    n = int(SR * 0.2)
    blip = (tone(1000, 0.2) + 0.3 * tone(2000, 0.2)) * env(n, 0.003, 0.12) * 0.45
    place(out, blip, 0.36)
    return finish(out, -4.0)


# --- crews: radio ----------------------------------------------------------------------

def squelch(rng, seconds=0.12, level=1.0):
    n = int(SR * seconds)
    x = band(rng.standard_normal(n), 350, 3200) * env(n, 0.002, 0.02)
    return np.tanh(x * 2.5) * level


def crew_radio():
    """Crew message: squelch opens, a mumbled carrier, roger beep."""
    rng = np.random.default_rng(401)
    out = np.zeros(int(SR * 0.5))
    place(out, squelch(rng, 0.09, 0.7), 0.0)
    n = int(SR * 0.16)
    mumble = band(rng.standard_normal(n) * (0.5 + 0.5 * np.sin(2 * np.pi * 7 * np.arange(n) / SR)), 500, 2200)
    place(out, mumble * env(n, 0.01, 0.03) * 0.35, 0.08)
    for i, f in enumerate((1250, 1750)):
        n = int(SR * 0.055)
        place(out, tone(f, 0.055, "square") * env(n, 0.002, 0.006) * 0.28, 0.25 + i * 0.06)
    place(out, squelch(rng, 0.07, 0.6), 0.38)
    return finish(band(out, 250, 4000, 2), -4.0)


def crew_dispatched():
    """Crew assigned: radio key-up and a rising three-tone acknowledgement."""
    rng = np.random.default_rng(402)
    out = np.zeros(int(SR * 0.62))
    place(out, squelch(rng, 0.06, 0.6), 0.0)
    for i, f in enumerate((880, 1175, 1568)):
        n = int(SR * 0.085)
        place(out, tone(f, 0.085, "square") * env(n, 0.003, 0.01) * 0.3, 0.07 + i * 0.095)
    place(out, squelch(rng, 0.12, 0.55), 0.38)
    return finish(band(out, 250, 4200, 2), -4.0)


# --- police: teletype ------------------------------------------------------------------

def teletype(rng, count, start, gap=0.045, out=None):
    for i in range(count):
        jitter = rng.uniform(-0.008, 0.008)
        place(out, click(rng, rng.uniform(1600, 2600), 0.008, rng.uniform(0.5, 0.9)), start + i * gap + jitter)
        place(out, thump(140, 0.04, 0.25), start + i * gap + jitter)


def police_notice():
    """Police message: a burst of teletype and a hi-lo console tone."""
    rng = np.random.default_rng(501)
    out = np.zeros(int(SR * 0.75))
    teletype(rng, 7, 0.0, out=out)
    for i, f in enumerate((960, 770)):
        n = int(SR * 0.11)
        place(out, (tone(f, 0.11) + 0.25 * tone(f * 3, 0.11)) * env(n, 0.004, 0.02) * 0.45, 0.36 + i * 0.13)
    return finish(out, -4.0)


def police_sent():
    """Police report sent: a longer teletype run and the carriage bell."""
    rng = np.random.default_rng(502)
    out = np.zeros(int(SR * 1.05))
    teletype(rng, 12, 0.0, gap=0.04, out=out)
    n = int(SR * 0.55)
    bell = (tone(2637, 0.55) + 0.5 * tone(2637 * 2.76, 0.55) + 0.08 * tone(2637 * 5.4, 0.55) * decay(n, 0.03)) * decay(n, 0.16)
    place(out, bell * 0.4, 0.5)
    return finish(out, -4.0)


# --- security, power, locks ------------------------------------------------------------

def security_alert():
    """Something at a door or in the corridor: two low intercom buzzes."""
    out = np.zeros(int(SR * 0.55))
    for i in range(2):
        n = int(SR * 0.15)
        b = tone(233, 0.15, "square") * (0.7 + 0.3 * tone(31, 0.15))
        place(out, band(b, 150, 2400) * env(n, 0.006, 0.02) * 0.6, i * 0.23)
    return finish(out, -4.0)


def power_warning():
    """Generator or line in trouble: mains buzz swells under a falling two-note siren."""
    out = np.zeros(int(SR * 1.0))
    n = len(out)
    hum = sum(tone(120 * k, 1.0) / k for k in range(1, 7))
    place(out, band(hum, 90, 1500) * env(n, 0.15, 0.25) * 0.35, 0.0)
    for i in range(2):
        m = int(SR * 0.34)
        f = np.linspace(880, 520, m)
        place(out, tone(f, 0.34, "square") * env(m, 0.01, 0.06) * 0.25, 0.05 + i * 0.42)
    return finish(band(out, 70, 5000, 2), -4.0)


def lock_overheat():
    """Lock overheating: relay chatter, electrical sizzle and a climbing whine."""
    rng = np.random.default_rng(701)
    out = np.zeros(int(SR * 0.9))
    at = 0.0
    while at < 0.7:
        place(out, click(rng, rng.uniform(2800, 3600), 0.006, rng.uniform(0.35, 0.7)), at)
        at += rng.uniform(0.025, 0.06)
    n = int(SR * 0.85)
    sizzle = band(rng.standard_normal(n), 3000, 12000) * (rng.random(n) > 0.93) * env(n, 0.1, 0.2)
    place(out, sizzle * 1.2, 0.0)
    whine = tone(np.linspace(1400, 2600, n), 0.85) * env(n, 0.2, 0.1) * 0.18
    place(out, whine, 0.0)
    return finish(out, -4.0)


def door_bolt():
    """Door actuator: heavy solenoid thump, metal bolt click and a short rattle."""
    rng = np.random.default_rng(801)
    out = np.zeros(int(SR * 0.36))
    place(out, thump(62, 0.3, 1.0), 0.0)
    place(out, click(rng, 3400, 0.01, 0.9), 0.004)
    place(out, click(rng, 2900, 0.006, 0.35), 0.06)
    place(out, click(rng, 3100, 0.004, 0.2), 0.09)
    return finish(band(out, 40, 9000, 2), -3.0)


# --- supplies, personal, shop ----------------------------------------------------------

def marimba(freq, seconds=0.45):
    n = int(SR * seconds)
    return (tone(freq, seconds) + 0.35 * tone(freq * 4, seconds) * decay(n, 0.03)) * decay(n, 0.12) * env(n, 0.003, 0.05)


def supplies_low():
    """Hunger, thirst or fatigue: two soft wooden notes falling."""
    out = np.zeros(int(SR * 0.7))
    place(out, marimba(392.0) * 0.5, 0.0)
    place(out, marimba(293.7) * 0.5, 0.18)
    return finish(out, -6.0)


def pager_beep():
    """Personal message: the pager on the desk chirps three times."""
    out = np.zeros(int(SR * 0.55))
    for i in range(3):
        n = int(SR * 0.065)
        place(out, band(tone(3150, 0.065, "square"), 1500, 7000) * env(n, 0.002, 0.008) * 0.5, i * 0.11)
    n = int(SR * 0.12)
    place(out, band(tone(2350, 0.12, "square"), 1200, 6000) * env(n, 0.002, 0.02) * 0.45, 0.36)
    return finish(out, -6.0)


def order_placed():
    """Shop order: a dot-matrix printer prints the receipt and feeds the paper."""
    rng = np.random.default_rng(901)
    out = np.zeros(int(SR * 0.95))
    at = 0.0
    for _ in range(5):
        n = int(SR * rng.uniform(0.07, 0.1))
        buzz = tone(rng.uniform(1100, 1500), n / SR, "square") * (rng.random(n) > 0.5)
        place(out, band(buzz, 600, 5000) * env(n, 0.003, 0.01) * 0.35, at)
        at += n / SR + rng.uniform(0.02, 0.04)
    n = int(SR * 0.22)
    feed = band(rng.standard_normal(n), 200, 1800) * (0.6 + 0.4 * tone(42, 0.22, "square")) * env(n, 0.01, 0.05)
    place(out, feed * 0.5, at + 0.02)
    place(out, thump(110, 0.08, 0.4), at + 0.24)
    return finish(out, -4.0)


def parcel_received():
    """Courier handed over the order: a cardboard box set down on the desk."""
    rng = np.random.default_rng(951)
    out = np.zeros(int(SR * 0.45))
    for at, level in ((0.0, 1.0), (0.09, 0.45)):
        n = int(SR * 0.12)
        cardboard = band(rng.standard_normal(n), 150, 1400) * decay(n, 0.02)
        place(out, cardboard * level * 1.4 + thump(95, 0.18, level * 0.8)[:n], at)
    n = int(SR * 0.12)
    place(out, band(rng.standard_normal(n), 2000, 7000) * decay(n, 0.04) * 0.12, 0.16)
    return finish(out, -4.0)


CUES = {
    "camera_lost_1": lambda: camera_lost(101),
    "camera_lost_2": lambda: camera_lost(202),
    "camera_lost_3": lambda: camera_lost(303),
    "camera_online": camera_online,
    "crew_radio": crew_radio,
    "crew_dispatched": crew_dispatched,
    "police_notice": police_notice,
    "police_sent": police_sent,
    "security_alert": security_alert,
    "power_warning": power_warning,
    "lock_overheat": lock_overheat,
    "door_bolt": door_bolt,
    "supplies_low": supplies_low,
    "pager_beep": pager_beep,
    "order_placed": order_placed,
    "parcel_received": parcel_received,
}


if __name__ == "__main__":
    for name, make in CUES.items():
        write(name, make())
        print("wrote", os.path.join(OUT, name + ".wav"))
