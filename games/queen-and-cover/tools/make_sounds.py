"""Makes the board's four sounds (assets/table/*.wav) from sine waves and noise. Our own work, no samples.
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


def drop():
    """A piece over the rim, then into the net."""
    a = knock([(300, 1.0, 0.05), (520, 0.5, 0.03)], 0.06, 0.34, 1.0, 5)
    b = knock([(170, 1.0, 0.09), (255, 0.5, 0.06)], 0.1, 0.24, 0.5, 6)
    at = int(SR * 0.085)
    return [v + (0.8 * b[i - at] if 0 <= i - at < len(b) else 0.0) for i, v in enumerate(a)]


SOUNDS = {
    "flick": (knock([(900, 0.7, 0.02), (420, 1.0, 0.03)], 0.03, 0.12, 1.6, 1), 0.60),
    "hit": (knock([(1450, 1.0, 0.022), (2300, 0.5, 0.014), (760, 0.6, 0.03)], 0.03, 0.12, 0.9, 2), 0.78),
    "rail": (knock([(230, 1.0, 0.06), (390, 0.5, 0.04)], 0.06, 0.16, 0.8, 3), 0.55),
    "pocket": (drop(), 0.80),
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
