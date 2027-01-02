"""One-color icons of the grid, number, word and path puzzles. Each follows the picture on the game's color icon."""
from __future__ import annotations

from mono_kit import Mono, arc, grid, mid, rounded, smooth


def _letters(m: Mono, rows: list[str], size: float, gap: float, h: float) -> None:
    """Solid tiles with letters cut out; a space leaves the tile out, '_' leaves it blank."""
    for (r, c), b in grid(len(rows), len(rows[0]), size, gap).items():
        ch = rows[r][c]
        if ch == " ":
            continue
        m.box(*b)
        if ch != "_":
            m.text(*mid(b), ch, h)


def akari_evening(m: Mono) -> None:
    m.disc(0, 0, 13)
    for x, y in ((0, -1), (1, 0), (0, 1), (-1, 0)):
        m.box(x * 32 - 8 - 7 * abs(x), y * 32 - 8 - 7 * abs(y), x * 32 + 8 + 7 * abs(x), y * 32 + 8 + 7 * abs(y), 3)
    for x in (-1, 1):
        for y in (-1, 1):
            m.disc(x * 25, y * 25, 5)


def battleship_harbor(m: Mono) -> None:
    m.line([(20, 20), (36, 36)], 13)
    m.disc(-7, -7, 36)
    m.disc(-7, -7, 29, 0)
    m.poly([(-27, 5), (13, 5), (6, 15), (-20, 15)])
    m.poly([(-9, -30), (-9, 1), (-25, 1)])
    m.poly([(-5, -26), (11, 1), (-5, 1)])


def bridge_isles(m: Mono) -> None:
    s = 26
    m.line([(-s, -s - 5), (s, -s - 5)], 5)
    m.line([(-s, -s + 5), (s, -s + 5)], 5)
    for a, b in (((-s, -s), (-s, s)), ((s, -s), (s, s)), ((-s, s), (s, s))):
        m.line([a, b], 5)
    for x, y, n in ((-s, -s, "3"), (s, -s, "3"), (-s, s, "2"), (s, s, "2")):
        m.disc(x, y, 17)
        m.text(x, y, n, 19)


def cage_hearth(m: Mono) -> None:
    for side in range(4):
        m.turn(90 * side)
        for x0, x1 in ((-36, -24), (-16, -4), (4, 16), (24, 36)):
            m.line([(x0 + 2, -36), (x1 - 2, -36)], 6)
    m.turn()
    m.box(-25, -25, 25, 25, 5)
    m.text(0, 0, "7", 34)


def codeword_press(m: Mono) -> None:
    _letters(m, ["KE", "Y "], 33, 5, 23)
    m.frame(2.5, 2.5, 35.5, 35.5, 6)


def every_field_once(m: Mono) -> None:
    for b in grid(2, 2, 35, 4).values():
        m.box(*b)
    loop = rounded(-20, -20, 20, 20, 7)
    m.line([*loop, loop[0]], 7, 0)


def futoshiki_terrace(m: Mono) -> None:
    for y, a, b, left in ((-18, "4", "2", False), (18, "1", "3", True)):
        m.box(-44, y - 15, -14, y + 15)
        m.box(14, y - 15, 44, y + 15)
        m.text(-29, y, a, 20)
        m.text(29, y, b, 20)
        k = 5 if left else -5
        m.line([(k, y - 9), (-k, y), (k, y + 9)], 5.5)


def half_turn(m: Mono) -> None:
    m.turn(-25)
    m.poly([(-12, -44), (30, -44), (30, -22), (13, -22), (13, 44), (-30, 44), (-30, 22), (-12, 22)])
    m.turn()
    m.disc(0, 0, 8, 0)


def hidato_walk(m: Mono) -> None:
    s = 30
    m.line([(-s, -s), (s, -s), (s, 0), (-s, 0), (-s, s), (s, s)], 6)
    for r in range(3):
        for c in range(3):
            m.disc((c - 1) * s, (r - 1) * s, 10.5)
    m.disc(-s, -s, 4.5, 0)
    m.disc(s, s, 4.5, 0)


def hitori_grove(m: Mono) -> None:
    _letters(m, ["3 ", " 1"], 34, 4, 24)
    for x, y in ((19, -19), (-19, 19)):
        m.leaf(x - 15, y + 15, x + 16, y - 16, 0.75)
        m.line([(x - 9, y + 9), (x + 6, y - 6)], 3.2, 0)


def kakuro_compass(m: Mono) -> None:
    for b in grid(2, 2, 34, 4).values():
        m.box(*b)
    m.line([(-38, -38), (0, 0)], 4, 0)
    m.text(-12, -28, "7", 12)
    m.text(-27, -11, "4", 12)
    m.star(19, 19, 15, 4, 0.28, 0)


def killer_sudoku_table(m: Mono) -> None:
    for side in range(4):
        m.turn(90 * side)
        m.box(-38, -38, 16, -20, 3)
    m.turn()
    m.box(-16, -16, 16, 16, 3)
    m.text(0, 0, "9", 23)


def kropki_pairs(m: Mono) -> None:
    _letters(m, ["12", "34"], 35, 4, 19)
    for x, y in ((0, -19.5), (0, 19.5), (19.5, 0)):
        m.disc(x, y, 5, halo=2.5)
    m.disc(0, 19.5, 2.2, 0)


def kuromasu_windows(m: Mono) -> None:
    cells = grid(3, 3, 26, 4)
    for at in ((0, 1), (1, 0), (1, 1), (1, 2), (2, 1)):
        m.box(*cells[at])
    m.text(0, 0, "5", 19)


def ledger_math(m: Mono) -> None:
    m.box(-29, -38, 29, 38, 5)
    m.line([(-15, -22), (-15, -6)], 5, 0)
    m.line([(-23, -14), (-7, -14)], 5, 0)
    m.line([(7, -18), (21, -18)], 5, 0)
    m.line([(7, -9), (21, -9)], 5, 0)
    m.line([(-21, 8), (21, 8)], 4, 0)
    m.line([(-21, 22), (4, 22)], 4, 0)
    m.disc(24, 24, 15, 0)
    m.ring(24, 24, 13, 5)


def long_acre(m: Mono) -> None:
    m.frame(-34, -34, 34, 34, 6, 2)
    for k in (-26, 0, 26):
        lo, hi = max(-22, k - 22), min(22, k + 22)
        m.line([(lo, k - lo), (hi, k - hi)], 7)
    for x in (-31, 31):
        for y in (-31, 31):
            m.disc(x, y, 8, halo=2.5)


def loop_lantern(m: Mono) -> None:
    s = 33
    m.line([(-s, -s), (11, -s), (11, -11), (s, -11), (s, s), (-s, s), (-s, -s)], 8)
    m.disc(s, -s, 5)
    for x, y in ((-11, -11), (-11, 11), (11, 11)):
        m.disc(x, y, 5)


def mine_sweep_table(m: Mono) -> None:
    _letters(m, ["_1", "2_"], 35, 4, 23)
    m.line([(-26, -30), (-26, -9)], 4.5, 0)
    m.poly([(-26, -32), (-8, -24), (-26, -16)], 0)
    m.line([(-31, -8), (-16, -8)], 4.5, 0)


def nonogram_canvas(m: Mono) -> None:
    heart = ["01010", "11111", "11111", "01110", "00100"]
    for (r, c), b in grid(5, 5, 14, 3).items():
        if heart[r][c] == "1":
            m.box(*b, 2)
        else:
            m.disc(*mid(b), 2.6)


def number_pyramid(m: Mono) -> None:
    for r, row in enumerate(("8", "35", "123")):
        for k, n in enumerate(row):
            x, y = (k - r / 2) * 30, -26 + r * 26
            m.box(x - 13.5, y - 11.5, x + 13.5, y + 11.5, 2)
            m.text(x, y, n, 16)


def numberlink_paths(m: Mono) -> None:
    a, b = [(-32, -30), (4, -30), (4, 0)], [(-4, 30), (-32, 30), (-32, 0)]
    c = [(34, -14), (34, 30), (26, 30)]
    for pts in (a, b, c):
        m.line(pts, 9)
    for x, y in (a[0], a[-1], b[0], b[-1], c[0], c[-1]):
        m.disc(x, y, 11)
    for x, y in (a[0], a[-1]):
        m.disc(x, y, 5, 0)


def nurikabe_bay(m: Mono) -> None:
    cells = grid(3, 3, 23, 4)
    for at, b in cells.items():
        if at in ((0, 0), (0, 1), (1, 2), (2, 1)):
            m.box(*b)
        else:
            x, y = mid(b)
            m.line(smooth([(x - 9, y + 2), (x - 4, y - 3), (x + 4, y + 3), (x + 9, y - 2)], False), 5)
    m.text(*mid(cells[(0, 0)]), "3", 17)
    m.text(*mid(cells[(2, 1)]), "2", 17)


def odd_bloom(m: Mono) -> None:
    for x, y in ((-21, -21), (21, -21), (-21, 21)):
        m.flower(x, y, 20)
    m.disc(21, 21, 20)
    m.flower(21, 21, 15, 6, 0)


def one_path(m: Mono) -> None:
    p = [(-21, -34), (21, -34), (40, 0), (21, 34), (-21, 34), (-40, 0)]
    m.line([*p, p[0], p[3]], 6)
    for x, y in p:
        m.disc(x, y, 9.5)
        m.disc(x, y, 4, 0)


def pipe_garden(m: Mono) -> None:
    for b in grid(3, 3, 21, 4).values():
        m.box(*b)
    m.line([(-41, -25), (-14, -25), (-14, 0), (13, 0), (13, 25), (32, 25)], 9, halo=3.5)
    m.leaf(30, 22, 46, 4, 0.8, halo=2.5)


def quiet_camp(m: Mono) -> None:
    m.poly([(-46, 28), (-16, -24), (14, 28)])
    m.poly([(-24, 28), (-16, 8), (-8, 28)], 0)
    m.box(25, 12, 32, 31, 2)
    m.disc(28, -6, 16)
    m.disc(28, -20, 11)
    m.line([(-44, 36), (42, 36)], 5)


def renzoku_meadow(m: Mono) -> None:
    _letters(m, ["34", "21"], 30, 12, 21)
    for box in ((-9, -26, 9, -16), (-9, 16, 9, 26), (16, -9, 26, 9)):
        m.box(*box, 1)


def ripple_rooms(m: Mono) -> None:
    for start in (-35, 55, 145, 235):
        m.line(arc(0, 0, 46, start, start + 70), 5)
    _letters(m, ["12", "_1"], 25, 4, 18)


def shikaku_garden(m: Mono) -> None:
    for (x0, y0, x1, y1), n in (((-37, -37, 2, -10), "4"), ((6, -37, 37, 2), "4"), ((-37, -6, 2, 37), "6"), ((6, 6, 37, 37), "2")):
        m.box(x0, y0, x1, y1)
        m.text((x0 + x1) / 2, (y0 + y1) / 2, n, 20)


def skyline_steps(m: Mono) -> None:
    for i, h in enumerate((34, 56, 43, 66)):
        x = -36 + i * 19
        m.box(x, 32 - h, x + 15, 32, 2)
        for y in range(40 - h, 28, 11):
            m.box(x + 5, y, x + 10, y + 5, 1, 0)
    m.line([(-38, 38), (38, 38)], 5)
    m.disc(-29, -15, 7.5)


def takuzu_lab(m: Mono) -> None:
    pattern = ["ABAB", "BAAB", "ABBA", "BABA"]
    for (r, c), b in grid(4, 4, 15, 4).items():
        m.disc(*mid(b), 8)
        if pattern[r][c] == "B":
            m.disc(*mid(b), 4, 0)


def tangram_atelier(m: Mono) -> None:
    m.box(-35, -35, 35, 35, 0.5)
    for a, b in (((-35, 35), (35, -35)), ((-35, -35), (0, 0)), ((0, 35), (35, 0)), ((17.5, 17.5), (0, 0)), ((-17.5, 17.5), (0, 35)), ((17.5, 17.5), (17.5, -17.5))):
        m.line([a, b], 4, 0)


def ten_pair_table(m: Mono) -> None:
    m.line([(-24, -24), (24, 24)], 7)
    m.box(-40, -40, -6, -6, 5, halo=3)
    m.box(6, 6, 40, 40, 5, halo=3)
    m.text(-23, -23, "3", 24)
    m.text(23, 23, "7", 24)
    for x, y in ((23, -23), (-23, 23)):
        m.disc(x, y, 5)


def thermometer_studio(m: Mono) -> None:
    for x, top in ((-29, -20), (0, 4), (29, -10)):
        m.line([(x, -36), (x, 20)], 15)
        m.disc(x, 27, 13)
        m.line([(x, -36), (x, top - 8)], 6, 0)


def vowel_garden(m: Mono) -> None:
    m.box(-27, 0, 27, 46, 8)
    m.text(0, 23, "A", 27)
    m.line([(0, 0), (0, -22)], 5)
    m.leaf(0, -6, -25, -18, 0.6)
    m.leaf(0, -6, 25, -18, 0.6)
    m.flower(0, -33, 15)


def word_ladder_lane(m: Mono) -> None:
    m.poly([(0, -47), (25, -26), (-25, -26)])
    m.box(-18, -25, 18, -7, 1)
    m.box(-5, -18, 5, -7, 1, 0)
    for y, half in ((-1, 15), (13, 23), (27, 32)):
        m.poly([(-half, y), (half, y), (half + 5, y + 10), (-half - 5, y + 10)])


def word_search_shores(m: Mono) -> None:
    for b in grid(3, 3, 20, 5).values():
        m.box(*b)
    m.line([(-25, -25), (25, 25)], 37, 0)
    m.line([(-25, -25), (25, 25)], 32)
    m.line([(-25, -25), (25, 25)], 22, 0)
    for k in (-25, 0, 25):
        m.disc(k, k, 7.5)


def word_square_studio(m: Mono) -> None:
    for (r, c), b in grid(3, 3, 23, 3.5).items():
        if r == c:
            m.box(*b, 3)
            m.text(*mid(b), "AUN"[r], 16)
        else:
            m.frame(*b, 4.5, 3)


def stone_passage(m: Mono) -> None:
    at = lambda u, v: ((u - v) * 11.5, 10 + (u + v) * 6.5)
    m.poly([at(-2, -2), at(2, -2), at(2, 2), at(-2, 2)])
    for k in (-1, 0, 1):
        m.line([at(k, -2.2), at(k, 2.2)], 2.8, 0)
        m.line([at(-2.2, k), at(2.2, k)], 2.8, 0)
    m.poly([(-10, 8), (-10, -32), (0, -38), (10, -32), (10, 8), (0, 14)], halo=3)
    m.line([(-10, -32), (0, -26), (10, -32)], 3, 0)
    m.line([(0, -26), (0, 14)], 3, 0)
    m.disc(31, -28, 10)
    m.disc(26, -31, 8.5, 0)


def millpond(m: Mono) -> None:
    m.frame(-34, -34, 34, 34, 5, 2)
    m.frame(-16, -16, 16, 16, 5, 2)
    for side in range(4):
        m.turn(90 * side)
        m.line([(0, -32), (0, -16)], 5)
    m.turn()
    for x, y in ((-31, -31), (0, -31), (31, -31)):
        m.disc(x, y, 11, halo=2.5)
    for x, y in ((-31, 0), (31, 31)):
        m.disc(x, y, 11, halo=2.5)
        m.disc(x, y, 5, 0)


DESIGNS = {name.replace("_", "-"): fn for name, fn in list(globals().items())
           if callable(fn) and getattr(fn, "__module__", "") == __name__ and not name.startswith("_")}
