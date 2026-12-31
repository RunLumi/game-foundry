"""Pictures are imported lossy with mipmaps: about 0.5 MB each instead of 3. Run after a first import,
then import again. python3 tools/set_imports.py"""
import re
from pathlib import Path
for f in (Path(__file__).resolve().parents[1] / "assets").glob("*/*.jpg.import"):
    t = f.read_text()
    t = re.sub(r"compress/mode=\d", "compress/mode=1", t)
    t = re.sub(r"compress/lossy_quality=[\d.]+", "compress/lossy_quality=0.88", t)
    t = re.sub(r"mipmaps/generate=\w+", "mipmaps/generate=true", t)
    f.write_text(t)
