#!/usr/bin/env python3
"""Builds data/score.json (what the stave prints) and assets/music/*.mp3 (what is heard, one file a phrase) from
score_source.py. The piano is synthesised here: decaying, slightly stretched partials, a felt
hammer knock, two strings a hair apart and a small room. No recording or sample is used.

usage: make_music.py [folder for wav files]     needs numpy and ffmpeg (libmp3lame)
"""
import concurrent.futures, json, pathlib, subprocess, sys, tempfile, wave
import numpy as np
from score_source import PIECES

GAME = pathlib.Path(__file__).resolve().parents[1]
SR = 32000
STEP = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
TAIL = 1.6  # after the last beat; whole pieces are played by starting phrase n + 1 inside the tail of n
GAIN = 0.17  # the same for every phrase, so a piece keeps one loudness


def midi(name):
    return 12 * (int(name[-1]) + 1) + STEP[name[0]] + ("#" in name)


def notes(text):
    """[(start beat, length, [midi], [names])]; rests have no notes."""
    out, at = [], 0.0
    for tok in text.split():
        names, length = tok.split(":")
        names = [] if names == "R" else names.split("+")
        out.append((at, float(length), [midi(n) for n in names], names))
        at += float(length)
    return out, at


def tone(m, secs, vel, rng):
    f0 = 440.0 * 2 ** ((m - 69) / 12)
    hold = secs + 0.05
    n = int(SR * (hold + 0.45))
    t = np.arange(n) / SR
    y = np.zeros(n)
    stiff = 0.00022 * 2 ** ((m - 60) / 16)
    for k in range(1, 15):
        f = f0 * k * np.sqrt(1 + stiff * k * k)
        if f > SR * 0.45:
            break
        amp = (1.0 / k ** 1.35) * np.exp(-k * (1.05 - vel) * 0.30) * (0.35 if k % 8 == 0 else 1.0)
        rate = (0.55 + 0.42 * k) * 2 ** ((m - 60) / 22)
        env = 0.72 * np.exp(-t * rate * 1.9) + 0.28 * np.exp(-t * rate * 0.45)
        ph = rng.uniform(0, 6.28)
        y += amp * env * (np.sin(2 * np.pi * f * t + ph) + 0.6 * np.sin(2 * np.pi * f * 1.0007 * t + ph + 0.4))
    knock = rng.normal(size=n) * np.exp(-t * 190) * 0.05
    y += np.convolve(knock, np.ones(9) / 9, "same")
    y *= np.minimum(1, t / 0.004)
    y *= np.where(t < hold, 1, np.exp(-(t - hold) * 11))
    return y * vel


def render(phrases, piece):
    beat = 60.0 / piece["bpm"]
    rng = np.random.default_rng(7)
    total = sum(notes(m)[1] for m, _ in phrases) * beat
    buf = np.zeros(int(SR * (total + TAIL + 1.5)))
    at = 0.0
    for m, b in phrases:
        for text, vel in ((m, 0.78), (b, 0.46)):
            for start, length, keys, _ in notes(text)[0]:
                accent = 1.08 if start % piece["beats"] == 0 else 1.0
                for j, k in enumerate(keys):
                    y = tone(k, length * beat * (1.0 if text is m else 1.15), min(1, vel * accent * rng.uniform(0.94, 1.04)), rng)
                    i = int(SR * ((at + start) * beat + 0.02 + 0.006 * j + rng.uniform(0, 0.006)))
                    y = y[: max(0, len(buf) - i)]
                    buf[i:i + len(y)] += y
        at += notes(m)[1]
    ir = np.zeros(int(SR * 0.9))
    r2 = np.random.default_rng(3)
    ti = np.arange(len(ir)) / SR
    ir = r2.normal(size=len(ir)) * np.exp(-ti * 6.5)
    ir = np.convolve(ir, np.ones(6) / 6, "same")
    ir /= np.sqrt((ir ** 2).sum())
    size = 1 << int(np.ceil(np.log2(len(buf) + len(ir))))
    wet = np.fft.irfft(np.fft.rfft(buf, size) * np.fft.rfft(ir, size), size)[: len(buf)]
    out = buf + 0.16 * wet
    end = int(SR * (total + TAIL))
    out = out[:end]
    fade = int(SR * 0.7)
    out[-fade:] *= np.linspace(1, 0, fade) ** 2
    return np.tanh(out * GAIN)


def write(name, y, folder):
    wav = pathlib.Path(folder) / f"{name}.wav"
    with wave.open(str(wav), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((np.clip(y, -1, 1) * 32767).astype("<i2").tobytes())
    mp3 = GAME / "assets" / "music" / f"{name}.mp3"
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(wav), "-c:a", "libmp3lame", "-b:a", "56k", "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact", str(mp3)], check=True)
    return mp3.stat().st_size, float(np.abs(y).max())


def job(args):
    ci, pi, folder = args
    p = PIECES[ci]
    return write(f"bar_{ci}_{pi}", render([p["phrases"][pi]], p), folder)


def main():
    score = []
    for p in PIECES:
        assert len(p["phrases"]) == 10, p["title"]
        rows = []
        for i, (m, b) in enumerate(p["phrases"]):
            mel, lm = notes(m)
            _, lb = notes(b)
            assert abs(lm - lb) < 1e-6, (p["title"], i, lm, lb)
            rows.append({"beats": lm, "notes": [[s, l, n[0] if n else ""] for s, l, _, n in mel]})
        score.append({"title": p["title"], "by": p["by"], "beats": p["beats"], "bpm": p["bpm"], "sharps": p["sharps"], "phrases": rows})
    (GAME / "data").mkdir(exist_ok=True)
    (GAME / "data" / "score.json").write_text(json.dumps(score, ensure_ascii=False, separators=(",", ":")) + "\n")
    with tempfile.TemporaryDirectory() as tmp:
        folder = sys.argv[1] if len(sys.argv) > 1 else tmp
        jobs = [(c, i, folder) for c in range(6) for i in range(10)]
        with concurrent.futures.ThreadPoolExecutor(6) as ex:
            sizes = list(ex.map(job, jobs))
    print(len(sizes), "files,", sum(s for s, _ in sizes) // 1024, "KB, peaks", round(min(p for _, p in sizes), 2), "to", round(max(p for _, p in sizes), 2))


if __name__ == "__main__":
    main()
