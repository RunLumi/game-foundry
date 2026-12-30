"""Turn the trainer's weight file into scripts/judge_weights.gd.

The trainer (td.c) plays backgammon against itself and writes 32-bit floats: input weights
[199 x 48], hidden biases, output weights, output bias. Run from the game folder:
    clang -O3 -ffast-math -o /tmp/td art/train/td.c -lm && /tmp/td 700000 22 b.bin
    python3 art/train/export_weights.py b.bin
"""
import base64
import sys
from pathlib import Path

data = Path(sys.argv[1]).read_bytes()
assert len(data) == 4 * (199 * 48 + 2 * 48 + 1), len(data)
out = Path(__file__).resolve().parents[2] / "scripts" / "judge_weights.gd"
text = base64.b64encode(data).decode()
out.write_text("extends RefCounted\n## Written by art/train/export_weights.py from the self-play trainer. Do not edit.\n\n"
               f'const DATA := "{text}"\n')
print(out.name, len(text))
