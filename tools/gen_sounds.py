"""Synthesizes the game's sound effects into audio/*.wav (16-bit mono, 22050 Hz).
Built from filtered noise and short low thumps with a little room reverb, so they sound
like physical things (taps, thuds, air) rather than synth tones.
Pure Python, no dependencies: python3 tools/gen_sounds.py ."""
import math
import os
import random
import struct
import sys
import wave

RATE = 22050
root = sys.argv[1] if len(sys.argv) > 1 else "."
out_dir = os.path.join(root, "audio")
os.makedirs(out_dir, exist_ok=True)
random.seed(11)


def n(seconds):
    return int(seconds * RATE)


def silence(seconds):
    return [0.0] * n(seconds)


def noise(seconds):
    return [random.uniform(-1, 1) for _ in range(n(seconds))]


def tone(freq, seconds, drop=0.0):
    """Sine with an optional slight downward drift, like a drum skin settling."""
    out, phase = [], 0.0
    total = n(seconds)
    for i in range(total):
        f = freq * (1 - drop * i / total)
        phase += 2 * math.pi * f / RATE
        out.append(math.sin(phase))
    return out


def svf(samples, cutoff, q=0.7, mode="band"):
    """State-variable filter. cutoff may be a number or a function of progress 0..1."""
    low = band = 0.0
    out = []
    total = len(samples)
    damp = 1.0 / q
    for i, x in enumerate(samples):
        c = cutoff(i / total) if callable(cutoff) else cutoff
        f = 2 * math.sin(math.pi * min(c, RATE / 6) / RATE)
        low += f * band
        high = x - low - damp * band
        band += f * high
        out.append({"low": low, "band": band, "high": high}[mode])
    return out


def shape(samples, attack, decay):
    """Attack in seconds, then exponential decay (time constant in seconds)."""
    out = []
    for i, s in enumerate(samples):
        t = i / RATE
        a = min(1.0, t / attack) if attack > 0 else 1.0
        out.append(s * a * math.exp(-t / decay))
    return out


def mix(*tracks):
    length = max(len(t) + int(off * RATE) for t, _, off in tracks)
    out = [0.0] * length
    for t, gain, off in tracks:
        start = int(off * RATE)
        for i, s in enumerate(t):
            out[start + i] += s * gain
    return out


def room(samples, amount=0.18, size=1.0):
    """Small-room reverb: a few feedback combs, then mixed under the dry sound."""
    delays = [int(d * size) for d in (557, 617, 683, 751)]
    tail = [0.0] * (len(samples) + n(0.35 * size))
    dry = samples + [0.0] * (len(tail) - len(samples))
    for d in delays:
        buf = [0.0] * d
        idx = 0
        for i in range(len(tail)):
            y = buf[idx]
            buf[idx] = dry[i] + y * 0.72
            idx = (idx + 1) % d
            tail[i] += y * 0.25
    tail = svf(tail, 2500, 0.7, "low")
    return [dry[i] + tail[i] * amount for i in range(len(tail))]


def save(name, samples, level):
    """level is the peak in 0..1; everything sits well below full scale."""
    peak = max(1e-6, max(abs(s) for s in samples))
    fade = n(0.01)
    data = []
    for i, s in enumerate(samples):
        v = s / peak * level
        if i > len(samples) - fade:
            v *= (len(samples) - i) / fade
        data.append(struct.pack("<h", int(max(-1.0, min(1.0, v)) * 32767)))
    with wave.open(os.path.join(out_dir, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(data))
    print("wrote", name)


# Your gun: a soft compressed-air "thup" rather than a laser.
save("shoot", room(mix(
    (shape(svf(noise(0.12), 1700, 1.2), 0.001, 0.018), 0.9, 0),
    (shape(tone(110, 0.12, 0.3), 0.002, 0.03), 0.7, 0),
    (shape(svf(noise(0.03), 5000, 0.8, "high"), 0.0, 0.004), 0.3, 0),
), 0.12), 0.5)

# Out of shots: the trigger clicking on nothing, twice.
click = shape(svf(noise(0.02), 3500, 2.0), 0.0, 0.003)
save("empty", mix((click, 1.0, 0), (click, 0.6, 0.022)), 0.35)

# The swap: a rush of air past you, no tone.
air = svf(noise(0.85), lambda p: 350 + 1500 * math.sin(math.pi * min(1.0, p * 1.1)), 1.4)
swell = [s * math.sin(math.pi * i / len(air)) ** 1.5 for i, s in enumerate(air)]
save("swap", room(swell, 0.25, 1.2), 0.32)

# Enemy shot: a dull, suppressed thud.
save("enemy_shot", room(mix(
    (shape(svf(noise(0.2), 700, 1.0, "low"), 0.001, 0.035), 1.0, 0),
    (shape(tone(75, 0.2, 0.2), 0.002, 0.05), 0.8, 0),
), 0.15), 0.4)

# Enemy breaking apart: a soft puff with some bits landing after.
puff = shape(svf(noise(0.3), 1800, 0.8, "low"), 0.004, 0.06)
bits = [(shape(svf(noise(0.015), random.uniform(2500, 4500), 2.5), 0.0, 0.004), random.uniform(0.2, 0.45),
         random.uniform(0.06, 0.32)) for _ in range(7)]
save("pop", room(mix((puff, 1.0, 0), *bits), 0.15), 0.4)

# You get hit: a heavy body thump and a longer puff.
save("death", room(mix(
    (shape(tone(58, 0.5, 0.25), 0.003, 0.12), 1.0, 0),
    (shape(svf(noise(0.7), 500, 0.8, "low"), 0.006, 0.18), 0.9, 0),
), 0.25, 1.3), 0.5)

# Keg: crack, then a rolling low body.
crack = shape(svf(noise(0.03), 4000, 0.8, "high"), 0.0, 0.006)
body = shape(svf(noise(1.6), lambda p: 1400 * (1 - p) ** 2 + 90, 0.8, "low"), 0.004, 0.35)
sub = shape(tone(42, 1.2, 0.2), 0.005, 0.3)
save("boom", room(mix((crack, 0.6, 0), (body, 1.0, 0), (sub, 0.9, 0)), 0.3, 1.5), 0.6)

# Jump pad: a pneumatic push.
save("boing", room(mix(
    (shape(svf(noise(0.25), lambda p: 300 + 900 * p, 1.0), 0.01, 0.06), 1.0, 0),
    (shape(tone(95, 0.25, 0.1), 0.005, 0.07), 0.6, 0),
), 0.12), 0.35)

# Level clear: two soft wooden notes.
def pluck(freq):
    t = mix((tone(freq, 0.6), 1.0, 0), (tone(freq * 4.0, 0.6), 0.25, 0))
    return shape(svf(t, 2500, 0.7, "low"), 0.003, 0.09)


save("clear", room(mix((pluck(523.25), 0.8, 0), (pluck(784.0), 0.7, 0.13)), 0.2), 0.3)

# Menu.
save("tick", shape(svf(noise(0.02), 3000, 3.0), 0.0, 0.003), 0.12)
save("click", room(mix((shape(svf(noise(0.05), 1800, 2.0), 0.0, 0.008), 1.0, 0),
                       (shape(tone(180, 0.05), 0.001, 0.012), 0.5, 0)), 0.08), 0.25)
