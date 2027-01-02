"""Makes Slowstep's four sounds from nothing but arithmetic (own work). Run: python3 dev/make_sounds.py"""
import math, random, struct, wave
from pathlib import Path
RATE = 32000
OUT = Path(__file__).resolve().parents[1] / "assets/sfx"

def write(name, xs, peak):
    top = max(abs(x) for x in xs)
    n = len(xs); fade = int(RATE * 0.03)
    xs = [x / top * peak * min(1, i / 40) * min(1, (n - i) / fade) for i, x in enumerate(xs)]
    with wave.open(str(OUT / name), "wb") as f:
        f.setnchannels(1); f.setsampwidth(2); f.setframerate(RATE)
        f.writeframes(b"".join(struct.pack("<h", int(x * 32767)) for x in xs))

def pluck(freq=146.83, seconds=1.7):
    """A plucked string (Karplus and Strong) with a soft nail and a wooden body."""
    rnd = random.Random(7); n = RATE / freq; size = int(n)
    line = [rnd.uniform(-1, 1) for _ in range(size)]
    for _ in range(3): line = [(line[i] + line[i - 1]) / 2 for i in range(size)]
    tap = size // 5; line = [line[i] - 0.7 * line[i - tap] for i in range(size)]
    out = []; body = 0.0; i = 0
    for k in range(int(RATE * seconds)):
        a, b = line[i], line[(i + 1) % size]
        line[i] = 0.9972 * (0.58 * a + 0.42 * b); i = (i + 1) % size
        body += 0.12 * (a - body)
        out.append(0.55 * a + 0.75 * body)
    return out

def thud(seconds=0.42):
    rnd = random.Random(3); out = []; low = 0.0; phase = 0.0
    for k in range(int(RATE * seconds)):
        t = k / RATE; phase += 2 * math.pi * (62 + 70 * math.exp(-t * 30)) / RATE
        low += 0.06 * (rnd.uniform(-1, 1) - low)
        out.append(math.sin(phase) * math.exp(-t * 15) + 1.8 * low * math.exp(-t * 20))
    return out

def bell(seconds=3.4):
    parts = [(1, 1, 1.0), (2.0, .55, 1.6), (2.74, .32, 2.6), (4.1, .18, 4.2), (5.43, .1, 6), (1.004, .5, 1.1)]
    return [sum(a * math.sin(2 * math.pi * 293.66 * f * k / RATE) * math.exp(-k / RATE * d * 1.25) for f, a, d in parts) for k in range(int(RATE * seconds))]

def paper(seconds=0.3):
    rnd = random.Random(5); out = []; a = b = 0.0
    for k in range(int(RATE * seconds)):
        t = k / RATE; x = rnd.uniform(-1, 1); a += 0.45 * (x - a); b += 0.08 * (x - b)
        out.append((a - b) * math.sin(math.pi * t / seconds) ** 2 * (0.6 + 0.4 * math.sin(t * 170)))
    return out

OUT.mkdir(parents=True, exist_ok=True)
write("pluck.wav", pluck(), 0.8); write("thud.wav", thud(), 0.75); write("bell.wav", bell(), 0.7); write("paper.wav", paper(), 0.5)
(OUT / "CREDITS.txt").write_text("Own work, made by dev/make_sounds.py (Game Foundry, 2027-01-02). No samples of others.\n")
