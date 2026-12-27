"""Writes tools/words_proof.txt: the wide vocabulary that proves a puzzle has one answer.

A reading that uses any of these words counts as a second answer. Sources: the game's own lists,
the hand-written lists of Word Ladder Lane, and every word of up to eight letters that this
repository's English documents use at least twice and that is in the public-domain web2 list
(/usr/share/dict/words) or is a regular form of a word in it. Nothing here is shown to players.
Usage: python3 tools/words_proof.py   (from the game folder; needs /usr/share/dict/words)
"""
import collections
import pathlib
import re

GAME = pathlib.Path(__file__).resolve().parents[1]
REPO = GAME.parents[1]


def forms(w: str) -> set:
    out = {w + e for e in ("s", "ed", "ing", "er", "es", "d", "r", "ly", "y", "est")}
    if w.endswith("e"):
        out |= {w[:-1] + "ing", w[:-1] + "ed"}
    if w.endswith("y"):
        out |= {w[:-1] + "ies", w[:-1] + "ied", w[:-1] + "ier"}
    return out | {w + w[-1:] + e for e in ("ing", "ed", "er")}


def main() -> None:
    known = {w.strip() for w in open("/usr/share/dict/words") if w.strip().islower()}
    known |= {f for w in list(known) for f in forms(w)}
    seen = collections.Counter()
    files = list(REPO.glob("docs/**/*.md")) + list(REPO.glob("games/*/DESIGN.md")) + list(REPO.glob("games/*/docs/store/en-US.json"))
    for f in files:
        seen.update(re.findall(r"\b[a-z]{1,8}\b", f.read_text(encoding="utf-8", errors="ignore").lower()))
    words = {w for w, n in seen.items() if n >= 2 and w in known and (len(w) > 1 or w in "ai")}
    for p in [GAME / "tools/words_fill.txt", GAME / "tools/sayings.txt"] + [
            REPO / f"games/word-ladder-lane/tools/words_{n}.txt" for n in ("common", "everyday", "more")]:
        text = "\n".join(x for x in p.read_text(encoding="utf-8").splitlines() if not x.startswith("#"))
        words |= {w for w in re.findall(r"[a-z]+", text.lower()) if len(w) <= 8}
    (GAME / "tools/words_proof.txt").write_text("\n".join(sorted(words)) + "\n")
    print(len(words), "words")


main()
