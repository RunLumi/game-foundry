"""Makes the table's five sounds (assets/table/*.wav) from sine waves and noise. Our own work, no samples.
Usage: python3 tools/make_sounds.py   (standard library only; the same numbers give the same files)
"""
import math
import random
import struct
import wave
from pathlib import Path

SR = 44100
OUT = Path(__file__).resolve().parents[1] / "assets" / "table"


def knock(freqs, decay, seconds, click, seed):
    rnd = random.Random(seed)
    out, low = [], 0.0
    for i in range(int(SR * seconds)):
        t = i / SR
        low += 0.35 * (rnd.uniform(-1, 1) - low)
        v = sum(a * math.sin(2 * math.pi * f * t) * math.exp(-t / d) for f, a, d in freqs)
        out.append(v * math.exp(-t / decay) + click * low * math.exp(-t / 0.004))
    return out


def horn():
    out = []
    for i in range(int(SR * 0.55)):
        t = i / SR
        env = min(1.0, t / 0.03) * min(1.0, (0.55 - t) / 0.2)
        out.append(env * sum(math.sin(2 * math.pi * f * t + 0.3 * math.sin(2 * math.pi * 5 * t)) * a
                             for f, a in ((233.1, 1.0), (293.7, 0.8), (466.2, 0.35), (587.3, 0.25))))
    return out


SOUNDS = {
    "hit": (knock([(620, 1.0, 0.05), (1180, 0.5, 0.03), (330, 0.6, 0.07)], 0.06, 0.18, 1.4, 1), 0.80),
    "rail": (knock([(240, 1.0, 0.06), (410, 0.5, 0.04)], 0.06, 0.16, 0.8, 2), 0.55),
    "post": (knock([(380, 1.0, 0.07), (760, 0.4, 0.04)], 0.08, 0.2, 0.9, 3), 0.65),
    "bell": (knock([(1046.5, 1.0, 0.5), (2093, 0.35, 0.3), (2830, 0.2, 0.18), (523.3, 0.3, 0.6)], 0.5, 1.1, 0.3, 4), 0.55),
    "horn": (horn(), 0.60),
}

OUT.mkdir(parents=True, exist_ok=True)
for name, (samples, peak) in SOUNDS.items():
    fade = int(SR * 0.01)
    n = len(samples)
    samples = [s * min(1.0, (n - i) / fade) for i, s in enumerate(samples)]
    top = max(abs(s) for s in samples)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(b"".join(struct.pack("<h", int(s / top * peak * 32767)) for s in samples))
    print(name, n, "samples")
