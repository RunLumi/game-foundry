"""One-color icons of the card, dice, tile and board games. Each follows the picture on the game's color icon."""
from __future__ import annotations

from mono_kit import Mono, arc, grid, mid, smooth


def _card(m: Mono, x: float, y: float, half_w: float, half_h: float, degrees: float = 0, halo: float = 3.5) -> None:
    """A card turned about its middle; the canvas stays turned so the caller can cut its marks."""
    m.turn(degrees, x, y)
    m.box(x - half_w, y - half_h, x + half_w, y + half_h, 5, halo=halo)


def backgammon_table(m: Mono) -> None:
    for x in (-30, 0, 30):
        m.poly([(x - 13, 26), (x, -40 if x == 0 else -30), (x + 13, 26)])
    m.line([(-41, 33), (41, 33)], 7)
    m.disc(-15, 15, 11, halo=3.5)
    m.disc(15, 15, 11, halo=3.5)
    m.disc(15, 15, 5.5, 0)


def box_forecast(m: Mono) -> None:
    for x, n in ((-29, "7"), (0, "8"), (29, "9")):
        m.box(x - 13, -30, x + 13, 10)
        m.text(x, -10, n, 23)
    m.poly([(-44, 16), (44, 16), (36, 34), (-36, 34)])


def canasta_table(m: Mono) -> None:
    _card(m, -20, 4, 18, 28, -18)
    _card(m, -4, 0, 18, 29, -4)
    _card(m, 14, 0, 20, 31, 10)
    m.text(14, -4, "2", 30)
    m.turn()


def chalk_sixty_six(m: Mono) -> None:
    m.box(-39, -36, 39, 36, 6)
    m.text(-13, -5, "6", 31)
    m.text(13, -5, "6", 31)
    m.line([(-23, 20), (10, 20)], 5, 0)
    m.heart(20, 20, 6.5, 0)


def checkers_porch(m: Mono) -> None:
    m.turn(-14)
    for (r, c), b in grid(4, 4, 18, 0).items():
        if (r + c) % 2 == 0:
            m.box(*b, 0.5)
    m.frame(-38, -38, 38, 38, 4, 2)
    m.turn()
    m.disc(0, 0, 17, halo=4)
    m.poly([(-9, 6), (-10, -5), (-4, 0), (0, -8), (4, 0), (10, -5), (9, 6)], 0)


def chess_puzzles_table(m: Mono) -> None:
    m.ring(0, 0, 49, 5)
    m.line([(0, -36), (0, -22)], 5)
    m.line([(-6, -30), (6, -30)], 5)
    m.disc(0, -13, 11)
    m.poly([(-7, -6), (7, -6), (13, 20), (-13, 20)])
    m.box(-20, 22, 20, 31, 3)


def crazy_eights_table(m: Mono) -> None:
    m.turn(-12, -14, 2)
    m.frame(-34, -28, 8, 32, 5, 5)
    _card(m, 9, 0, 23, 33, 6)
    m.text(9, 0, "8", 40)
    m.turn()


def cribbage_table(m: Mono) -> None:
    for x in (-40, -25):
        for y in (-22, -7, 8, 23):
            m.disc(x, y, 4)
    m.line([(-25, -22), (-25, -38)], 7)
    _card(m, 15, 0, 23, 34, 12)
    m.text(5, -17, "5", 19)
    m.heart(17, 11, 15, 0)
    m.turn()


def dominoes_table(m: Mono) -> None:
    pips = {2: [(-1, -1), (1, 1)], 4: [(-1, -1), (1, -1), (-1, 1), (1, 1)], 6: [(-1, -1), (0, -1), (1, -1), (-1, 1), (0, 1), (1, 1)]}
    for y, left, right in ((-18, 6, 4), (18, 4, 2)):
        m.box(-37, y - 16, 37, y + 16, 5)
        m.line([(0, y - 11), (0, y + 11)], 3, 0)
        for x, n in ((-18.5, left), (18.5, right)):
            for dx, dy in pips[n]:
                m.disc(x + dx * 9.5, y + dy * 7.5, 3.3, 0)


def euchre_table(m: Mono) -> None:
    m.ring(0, 0, 49, 7)
    m.box(-20, -31, 20, 31, 5)
    m.text(0, -8, "J", 29)
    m.star(0, 19, 9, ink=0)


def farkle_table(m: Mono) -> None:
    m.die(-17, 13, 23, 5, -6)
    m.die(23, -19, 19, 1, 24, halo=3.5)


def four_in_a_row_table(m: Mono) -> None:
    for (r, c), b in grid(4, 4, 16, 5).items():
        x, y = mid(b)
        if r + c == 3:
            m.disc(x, y, 10.5)
        elif r + c > 3:
            m.ring(x, y, 8, 4)
        else:
            m.disc(x, y, 4)
    m.line([(-31.5, 31.5), (31.5, -31.5)], 5)


def freecell_table(m: Mono) -> None:
    for i in range(4):
        x = -27 + i * 18
        if i == 0:
            m.box(x - 7, -40, x + 7, -20, 3)
        else:
            m.frame(x - 7, -40, x + 7, -20, 3.6, 3)
    m.box(-25, -14, 25, 44, 6)
    m.heart(0, 15, 19, 0)


def gin_rummy_table(m: Mono) -> None:
    for i in range(5):
        k = i - 2
        _card(m, k * 15, -9 + abs(k) * 4, 11, 25, k * 11, 3)
    m.turn()
    m.line([(-34, 35), (34, 35)], 7, halo=3)


def hanafuda_garden(m: Mono) -> None:
    _card(m, -20, 0, 19, 31, -8)
    m.flower(-20, -4, 15, 5, 0)
    _card(m, 21, 0, 19, 31, 8)
    m.poly([(21 + x * 0.95, -3 + y * 0.95) for x, y in ((0, -18), (4, -8), (10, -12), (9, -4), (16, -3), (10, 3), (12, 9), (2, 7), (1, 19), (-1, 19),
                                          (-2, 7), (-12, 9), (-10, 3), (-16, -3), (-9, -4), (-10, -12), (-4, -8))], 0)
    m.turn()


def hearts_table(m: Mono) -> None:
    m.frame(-34, -37, 8, 24, 5, 6)
    m.box(-17, -27, 32, 39, 6, halo=3.5)
    m.heart(7.5, 8, 21, 0)


def spades_table(m: Mono) -> None:
    m.frame(-34, -37, 8, 24, 5, 6)
    m.box(-17, -27, 32, 39, 6, halo=3.5)
    m.spade(7.5, 6, 23, 0)


def kitchen_cassino(m: Mono) -> None:
    _card(m, -17, 12, 17, 26, -13)
    m.poly([(-23, 5), (-16, 16), (-23, 27), (-30, 16)], 0)
    m.turn()
    _card(m, 17, 12, 17, 26, 13)
    m.spade(22, 18, 10, 0)
    m.turn()
    m.poly([(-9, -43), (9, -43), (10, -19), (5, -14), (5, -10), (10, -4), (8, 8), (-8, 8), (-10, -4), (-5, -10), (-5, -14), (-10, -19)], halo=3.5)
    m.line([(0, -43), (0, -23)], 3.5, 0)
    m.line([(-11, -12), (11, -12)], 4, 0)


def lacquer_river(m: Mono) -> None:
    """The gold horse on its scalloped lacquer piece, traced by eye from the color icon."""
    for a in arc(0, 0, 36, 0, 315):
        m.disc(*a, 1)
    for i in range(8):
        x, y = arc(0, 0, 33, i * 45, i * 45 + 1)[0]
        m.disc(x, y, 16)
    m.disc(0, 0, 36)
    head = [(200, 112), (212, 135), (238, 112), (240, 138), (290, 150), (330, 190), (355, 240), (352, 305), (300, 318), (230, 322),
            (182, 360), (190, 318), (236, 268), (240, 244), (205, 248), (178, 262), (150, 288), (134, 280), (130, 256), (160, 215), (182, 170), (202, 148)]
    m.poly([((x - 245) * 0.235, (y - 236) * 0.235) for x, y in head], 0)
    m.line([((x - 245) * 0.235, (y - 236) * 0.235) for x, y in ((262, 165), (306, 205), (318, 255), (306, 322))], 3)


def lemon_court(m: Mono) -> None:
    m.turn(28, -6, 10)
    m.poly(smooth([(-6, -24), (1, -19), (16, -8), (20, 10), (13, 29), (-1, 37), (-6, 44), (-11, 37), (-25, 29), (-32, 10), (-28, -8), (-13, -19)]))
    m.turn()
    m.line(smooth([(-22, 12), (-20, 2), (-12, -6)], False), 4.5, 0)
    m.line([(9, -17), (20, -42)], 5)
    m.leaf(13, -30, -32, -28, 0.6, halo=2.5)
    m.leaf(16, -28, 38, 8, 0.6, halo=2.5)


def mancala_shore(m: Mono) -> None:
    m.poly([*arc(0, 44, 62, 222, 318), *arc(0, 44, 24, 318, 222)])
    for x, y in ((-26, 7), (0, 0), (26, 7)):
        m.disc(x, y, 8.5, 0)
        m.disc(x, y, 4)
    m.disc(0, -35, 9)


def night_train_durak(m: Mono) -> None:
    _card(m, 20, 8, 19, 29, 14, 0)
    m.heart(25, 9, 11, 0)
    m.turn()
    m.ring(-34, 14, 13, 5)
    m.poly([(-32, -22), (8, -22), (6, 2), (8, 2), (8, 38), (-32, 38), (-32, 2), (-30, 2)], halo=3.5)
    m.box(-26, -17, 2, -8, 1, 0)
    m.line([(-32, 2), (8, 2)], 3.5, 0)
    for x in (-21, -3):
        m.poly([(x, 10), (x + 6, 20), (x, 30), (x - 6, 20)], 0)
    for x in (-19, -5):
        m.line(smooth([(x, -29), (x + 4, -34), (x - 2, -39), (x + 2, -44)], False), 4)


def persimmon_go(m: Mono) -> None:
    m.oval(0, 7, 43, 38)
    for k in (-20, 20):
        m.line([(k, -40), (k, 50)], 3, 0)
        m.line([(-50, k + 8), (50, k + 8)], 3, 0)
    for x, y in ((-20, 8), (20, 8), (0, 28)):
        m.disc(x, y, 9.5, 0)
    m.disc(0, 8, 10.5, halo=2)
    for a in ((-24, -32), (24, -32), (-11, -47), (11, -47)):
        m.leaf(0, -27, *a, 0.8, halo=2)


def pinochle_parlor(m: Mono) -> None:
    _card(m, -17, -2, 21, 33, -14)
    m.text(-22, -3, "J", 29)
    _card(m, 17, 3, 22, 34, 10)
    m.text(17, 1, "Q", 31)
    m.turn()


def prop_and_cop(m: Mono) -> None:
    m.box(-25, -12, 25, 47, 5)
    m.spade(0, 20, 20, 0)
    m.turn(-7, 0, -25)
    m.poly([(-27, -17), (27, -17), (36, -6), (-20, -6)], halo=3)
    m.poly([(-27, -27), (-37, -36), (-22, -44), (0, -47), (22, -44), (37, -36), (27, -27)])
    m.box(-27, -23, 27, -14, 1)
    m.disc(0, -34, 4.5, 0)
    m.turn()


def pumpkin_cellar(m: Mono) -> None:
    for x in (-15, 15):
        m.disc(x, -37, 7)
    m.disc(0, -23, 21)
    for x in (-10, 10):
        m.poly([(x - 3.5, -36), (x + 3.5, -36), (x * 0.7 + 4, -10), (x * 0.7 - 4, -10)], 0)
        m.disc(x, -26, 2.2)
    for x, rx in ((-22, 20), (22, 20), (-9, 17), (9, 17)):
        m.oval(x, 23, rx, 21, halo=2.5)
    m.oval(0, 23, 10, 21, halo=2.5)
    m.line([(0, 2), (-5, -6)], 7, halo=2.5)


def pyramid_table(m: Mono) -> None:
    for r in range(3):
        for k in range(r + 1):
            x, y = (k - r / 2) * 27, -42 + r * 22
            m.box(x - 11.5, y, x + 11.5, y + 34, 3.5, halo=3)
    m.spade(0, -31, 7.5, 0)


def queen_and_cover(m: Mono) -> None:
    m.disc(13, -13, 33)
    m.disc(13, -13, 27, 0)
    m.disc(0, 2, 22, halo=4)
    m.ring(0, 2, 16, 3.5, 0)
    m.disc(0, 2, 6, 0)
    for a, b in (((-26, 16), (-39, 27)), ((-18, 26), (-28, 36)), ((-7, 31), (-13, 41))):
        m.line([a, b], 5)


def reversi_table(m: Mono) -> None:
    m.ring(14, 14, 31, 7)
    m.disc(-12, -12, 31, halo=4)


def rooftop_two(m: Mono) -> None:
    m.line([(-27, -24), (-27, -42)], 4)
    m.poly([(-27, -45), (-8, -38), (-27, -31)])
    m.box(-31, -26, 31, 18, 3)
    m.spade(0, -4, 17, 0)
    for i in range(5):
        x = -35 + i * 14
        m.poly([(x + 1, 22), (x + 13, 22), (x + 13, 31), *arc(x + 7, 31, 6, 0, 180)])


def sixgate(m: Mono) -> None:
    m.line([(-12, 32), (-32, 32), (-32, -32), (32, -32), (32, 32), (12, 32)], 8)
    for x in (-10, 10):
        for y in (-18, -3, 12):
            m.disc(x, y, 5)
    m.disc(0, 34, 12, halo=3)
    m.disc(0, 34, 5, 0)


def tripeaks_table(m: Mono) -> None:
    for peak in (-31, 0, 31):
        m.box(peak - 6.5, -27, peak + 6.5, -2, 2.5)
        for x in (peak - 7, peak + 7):
            m.box(x - 5.7, -4, x + 5.7, 22, 2.5, halo=2.6)
    m.line([(-36, 31), (36, 31)], 5)


def turncoat_shogi(m: Mono) -> None:
    m.poly([(0, -46), (22, -36), (29, 10), (7, 38), (-33, 38), (-22, -36)])
    m.poly([(29, 10), (7, 38), (9, 15)], halo=3)
    m.disc(-3, -9, 14, 0)
    m.disc(-3, -9, 10.5)
    for x in (-6.6, 0.6):
        for y in (-12.6, -5.4):
            m.disc(x, y, 1.9, 0)


def yatzy_veranda(m: Mono) -> None:
    m.turn(-16, -10, -6)
    m.box(-36, -28, 2, 10, 5)
    m.turn(16, 14, -6)
    m.box(0, -28, 38, 10, 5)
    m.turn()
    m.box(-22, -34, 26, 14, 7, halo=3.5)
    for x, y in ((-11, -23), (15, -23), (2, -10), (-11, 3), (15, 3)):
        m.disc(x, y, 4.6, 0)
    m.leaf(4, 22, -36, 30, 0.6)
    m.line([(-6, 24), (-24, 28)], 3, 0)


def slowstep(m: Mono) -> None:
    for x, y, r in ((-27, 27, 14), (-5, 7, 11), (11, -11, 9), (24, -26, 7), (34, -37, 5)):
        m.disc(x, y, r)


DESIGNS = {name.replace("_", "-"): fn for name, fn in list(globals().items())
           if callable(fn) and getattr(fn, "__module__", "") == __name__ and not name.startswith("_")}
