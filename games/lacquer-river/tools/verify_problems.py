#!/usr/bin/env python3
"""Independent check of the 60 crossings in scripts/problems.gd.

This file shares no code with tools/crossings.c or tools/make_problems.py. It reads LIST from
problems.gd and works in (column, row) coordinates: each piece lists the squares it attacks by
stepping from its own square, and a move is legal when no enemy piece attacks the own general
afterwards. Checks (DESIGN.md "Crossings: 60 small endings"):

Proof: legal start (one general per side in its palace, not facing, their general not in check,
at most 9 pieces, 7 in chapter 0, advisors, elephants and soldiers where they can be); exactly one
checking first move forces mate within n moves, every move of ours a check; no mate sooner; the
chapter's piece (rook 0, cannon 1, horse 2; general looks down the open file 3); no spare piece
of ours (black advisors and elephants may only block an escape).

Criteria: 7 another legal checking first move that does not work in every entry (chapter 0's
first three excepted), and two or more in half of chapters 4 and 5; 1 natural starts (no side-0 piece on row 0, at most one in the palace area, distinct
solving squares per chapter, left, middle and right balanced); 2 natural defenders (chapters 1, 2,
4, 5 all; 0 and 3 some; two or more in four entries of 1, 2, 4, 5); 3 black general on row 0 in six,
file 4 in three, row 1 or 2 in one per chapter; 4 long solutions (four points or more) in six of
chapters 0 and 3, and the chapter 0 first crossing shape; 5 two mating piece kinds in chapters 4
and 5, and four quiet first checks (target empty) in each.

Usage: python3 tools/verify_problems.py     (prints "60 of 60" when every check passes)
"""
import os
import re
import sys
import time

GAME = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PROBLEMS = os.path.join(GAME, "scripts", "problems.gd")
GENERAL, ADVISOR, ELEPHANT, HORSE, ROOK, CANNON, SOLDIER = 1, 2, 3, 4, 5, 6, 7
KINDS = {1: "general", 2: "advisor", 3: "elephant", 4: "horse", 5: "rook", 6: "cannon", 7: "soldier"}
NS = [1, 1, 1, 1, 2, 3]
MIN_APART = 4
ORTHO = [(1, 0), (-1, 0), (0, 1), (0, -1)]
DIAG = [(1, 1), (1, -1), (-1, 1), (-1, -1)]
KNIGHT = [(1, 2), (-1, 2), (1, -2), (-1, -2), (2, 1), (2, -1), (-2, 1), (-2, -1)]
NATURAL_ADVISORS = {3, 5, 13, 21, 23}
NATURAL_ELEPHANTS = {2, 6, 18, 22, 26, 38, 42}


def inside(c, r):
    return 0 <= c < 9 and 0 <= r < 10


def palace(c, r, side):
    if not 3 <= c <= 5:
        return False
    return 7 <= r <= 9 if side == 0 else 0 <= r <= 2


def own_half(r, side):
    return r >= 5 if side == 0 else r <= 4


def attack_set(pieces, sq):
    """Squares the piece on sq attacks, occupied or not (a general includes an enemy general it faces)."""
    c, r = sq
    kind, side = pieces[sq]
    out = set()
    if kind == GENERAL:
        for dc, dr in ORTHO:
            if palace(c + dc, r + dr, side):
                out.add((c + dc, r + dr))
        for dr in (1, -1):
            cc, rr = c, r + dr
            while inside(cc, rr) and (cc, rr) not in pieces:
                rr += dr
            if inside(cc, rr) and pieces[(cc, rr)] == (GENERAL, 1 - side):
                out.add((cc, rr))
    elif kind == ADVISOR:
        for dc, dr in DIAG:
            if palace(c + dc, r + dr, side):
                out.add((c + dc, r + dr))
    elif kind == ELEPHANT:
        for dc, dr in DIAG:
            tc, tr = c + 2 * dc, r + 2 * dr
            if inside(tc, tr) and own_half(tr, side) and (c + dc, r + dr) not in pieces:
                out.add((tc, tr))
    elif kind == HORSE:
        for dc, dr in KNIGHT:
            tc, tr = c + dc, r + dr
            if not inside(tc, tr):
                continue
            leg = (c + dc // 2, r) if abs(dc) == 2 else (c, r + dr // 2)
            if leg not in pieces:
                out.add((tc, tr))
    elif kind == ROOK:
        for dc, dr in ORTHO:
            cc, rr = c + dc, r + dr
            while inside(cc, rr):
                out.add((cc, rr))
                if (cc, rr) in pieces:
                    break
                cc, rr = cc + dc, rr + dr
    elif kind == CANNON:
        for dc, dr in ORTHO:
            cc, rr = c + dc, r + dr
            screen = False
            while inside(cc, rr):
                if (cc, rr) in pieces:
                    if screen:
                        out.add((cc, rr))
                        break
                    screen = True
                cc, rr = cc + dc, rr + dr
    elif kind == SOLDIER:
        fwd = -1 if side == 0 else 1
        if inside(c, r + fwd):
            out.add((c, r + fwd))
        if not own_half(r, side):
            for dc in (1, -1):
                if inside(c + dc, r):
                    out.add((c + dc, r))
    return out


def attacked(pieces, target, by):
    return any(s == by and target in attack_set(pieces, sq) for sq, (_k, s) in pieces.items())


def moves_of_piece(pieces, sq):
    kind, side = pieces[sq]
    out = set()
    if kind == CANNON:
        c, r = sq
        for dc, dr in ORTHO:
            cc, rr = c + dc, r + dr
            while inside(cc, rr) and (cc, rr) not in pieces:
                out.add((cc, rr))
                cc, rr = cc + dc, rr + dr
    for t in attack_set(pieces, sq):
        if t in pieces:
            if pieces[t][1] != side and pieces[t][0] != GENERAL:
                out.add(t)  # a capture
        elif kind != CANNON:
            out.add(t)
    return out


def play(pieces, frm, to):
    out = dict(pieces)
    out[to] = out.pop(frm)
    return out


def general_of(pieces, side):
    for sq, v in pieces.items():
        if v == (GENERAL, side):
            return sq
    return None


def legal_moves(pieces, side):
    moves = []
    for sq in [q for q, (_k, s) in pieces.items() if s == side]:
        for to in moves_of_piece(pieces, sq):
            after = play(pieces, sq, to)
            if not attacked(after, general_of(after, side), 1 - side):
                moves.append((sq, to))
    return moves


def checks(pieces, side):
    out = []
    for f, t in legal_moves(pieces, side):
        after = play(pieces, f, t)
        if attacked(after, general_of(after, 1 - side), side):
            out.append((f, t))
    return out


def forced(pieces, k):
    """Side 0 to move: a checking first move mates within k of its moves."""
    if k <= 0:
        return False
    return any(after_check(play(pieces, f, t), k) for f, t in checks(pieces, 0))


def after_check(pieces, k):
    replies = legal_moves(pieces, 1)
    if not replies:
        return True
    if k < 2:
        return False
    return all(forced(play(pieces, f, t), k - 1) for f, t in replies)


def winners(pieces, k):
    return {(f, t) for f, t in checks(pieces, 0) if after_check(play(pieces, f, t), k)}


def answer_signature(pieces, first, n):
    """Longest delay the defender can reach after our first move, and the replies that reach it."""
    after = play(pieces, *first)
    delays = {}
    for f, t in legal_moves(after, 1):
        nxt = play(after, f, t)
        d = n
        for j in range(1, n):
            if forced(nxt, j):
                d = j
                break
        delays[(f, t)] = d
    if not delays:
        return (0, ())
    top = max(delays.values())
    return (top, tuple(sorted(r for r, d in delays.items() if d == top)))


def read_list():
    text = open(PROBLEMS, encoding="utf-8").read()
    block = text.split("# BEGIN GENERATED PROBLEMS", 1)[1].split("# END GENERATED PROBLEMS", 1)[0]
    entries = []
    for m in re.finditer(r'\{"chapter": (\d+), "at": \[([^\]]*)\], "n": (\d+)\}', block):
        nums = [int(x) for x in m.group(2).split(",") if x.strip()]
        pieces = {}
        for k in range(0, len(nums), 2):
            p, v = nums[k], nums[k + 1]
            pieces[(p % 9, p // 9)] = (v & 15, v >> 4)
        entries.append({"chapter": int(m.group(1)), "pieces": pieces, "n": int(m.group(3)),
                        "count": len(nums) // 2, "pairs": len(nums)})
    return entries


def mirror_key(pieces):
    straight = tuple(sorted(((c, r), v) for (c, r), v in pieces.items()))
    flipped = tuple(sorted(((8 - c, r), v) for (c, r), v in pieces.items()))
    return min(straight, flipped)


def distance(a, b):
    sa, sb = set(a.items()), set(b.items())
    flipped = {((8 - c, r), v) for (c, r), v in b.items()}
    return min(len(sa ^ sb), len(sa ^ flipped))


def side_name(c):
    return "M" if 3 <= c <= 5 else ("L" if c < 3 else "R")


def main():
    started = time.time()
    entries = read_list()
    failures = []

    def bad(i, message):
        failures.append(f"crossing {i:02d}: {message}" if i >= 0 else message)

    if len(entries) != 60:
        bad(-1, f"LIST has {len(entries)} entries, expected 60")
    for c in range(6):
        if sum(1 for e in entries if e["chapter"] == c) != 10:
            bad(-1, f"chapter {c} does not have 10 entries")

    seen = {}
    stats = {c: {"row0": 0, "col4": 0, "row12": 0, "def1": 0, "def2": 0, "long": 0, "quiet": 0,
                 "kinds": set(), "two": 0} for c in range(6)}
    sides = {"L": 0, "M": 0, "R": 0}
    for i, e in enumerate(entries):
        pieces, ch, n = e["pieces"], e["chapter"], e["n"]
        if n != NS[ch]:
            bad(i, f"allows {n} moves, chapter {ch} wants {NS[ch]}")
        if e["pairs"] != 2 * e["count"] or len({p for p in pieces}) != e["count"]:
            bad(i, "a square holds two pieces in the list")
        key = mirror_key(pieces)
        if key in seen:
            bad(i, f"same as or mirror of crossing {seen[key]:02d}")
        seen[key] = i
        if e["count"] > 9 or (ch == 0 and e["count"] > 7):
            bad(i, f"{e['count']} pieces is too many")
        if sorted(v[1] for v in pieces.values() if v[0] == GENERAL) != [0, 1]:
            bad(i, "needs exactly one general per side")
            continue
        g0 = general_of(pieces, 0)
        g1 = general_of(pieces, 1)
        for (c, r), (kind, side) in pieces.items():
            if kind == GENERAL and not palace(c, r, side):
                bad(i, "general outside its palace")
            if kind == ADVISOR and not (palace(c, r, side) and (c + r) % 2 == side):
                bad(i, f"advisor on {c},{r} cannot be there")
            if kind == ELEPHANT and not (own_half(r, side) and c % 2 == 0 and r % 2 == (1 if side == 0 else 0)):
                bad(i, f"elephant on {c},{r} cannot be there")
            if kind == SOLDIER:
                if side == 0:
                    ok = r <= 6 and not (r in (5, 6) and c % 2 == 1)
                else:
                    ok = r >= 3 and not (r in (3, 4) and c % 2 == 1)
                if not ok:
                    bad(i, f"soldier on {c},{r} cannot be there")
        if g0[0] == g1[0] and all((g0[0], r) not in pieces for r in range(min(g0[1], g1[1]) + 1, max(g0[1], g1[1]))):
            bad(i, "generals face each other")
        if attacked(pieces, g1, 0):
            bad(i, "their general is already in check")

        won = winners(pieces, n)
        if len(won) != 1:
            bad(i, f"{len(won)} first moves force mate within {n}, need exactly 1")
            continue
        (frm, to), = won
        e["frm"] = frm
        others = len(checks(pieces, 0)) - 1  # criterion 7: other legal checks, none of which works
        if others < 1 and not (ch == 0 and i < 3):
            bad(i, "no other legal checking first move (criterion 7)")
        if ch in (4, 5) and others >= 2:
            stats[ch]["two"] += 1
        kind = pieces[frm][0]
        if n > 1 and winners(pieces, n - 1):
            bad(i, "a shorter forced mate exists")
        want = {0: ROOK, 1: CANNON, 2: HORSE}.get(ch)
        if want is not None and kind != want:
            bad(i, f"chapter {ch} is mated by a {KINDS[kind]}, not the required piece")
        if ch == 3:
            if kind == GENERAL:
                bad(i, "chapter 3 mated by the general")
            alone = {q: v for q, v in pieces.items() if v != (GENERAL, 0)}
            if not legal_moves(play(alone, frm, to), 1):
                bad(i, "chapter 3: without our general it is still mate")
        if ch == 0 and i == 0:
            outer = frm[0] in (0, 8) and frm[1] >= 5 and to == (frm[0], 0) and g1[1] == 0 and g1[0] in (3, 4, 5)
            rooks = [q for q, v in pieces.items() if v == (ROOK, 0)]
            only = sorted(v for v in pieces.values()) == sorted([(GENERAL, 0), (ROOK, 0), (ROOK, 0), (GENERAL, 1)])
            row1 = any(q[1] == 1 for q in rooks if q != frm)
            if not (outer and only and row1):
                bad(i, "chapter 0 first crossing is not the rook slide to the top edge described in DESIGN.md")
        if n > 1 and forced(pieces, n - 1):
            bad(i, "mate sooner than the chapter allows")

        base = answer_signature(pieces, (frm, to), n)
        for sq, (kind2, side2) in pieces.items():
            if kind2 == GENERAL:
                continue
            if side2 == 1 and kind2 in (ADVISOR, ELEPHANT):
                continue
            reduced = {q: v for q, v in pieces.items() if q != sq}
            won2 = winners(reduced, n)
            if won2 == {(frm, to)} and (side2 == 0 or answer_signature(reduced, (frm, to), n) == base):
                bad(i, f"{'our' if side2 == 0 else 'their'} {KINDS[kind2]} on {sq[0]},{sq[1]} does nothing")

        # criteria, gathered per chapter
        st = stats[ch]
        sides[side_name(frm[0])] += 1
        g = g1
        st["row0"] += g[1] == 0
        st["col4"] += g[0] == 4
        st["row12"] += g[1] in (1, 2)
        defenders = [q for q, v in pieces.items() if v[1] == 1 and (
            (v[0] == ADVISOR and q[0] + q[1] * 9 in NATURAL_ADVISORS) or
            (v[0] == ELEPHANT and q[0] + q[1] * 9 in NATURAL_ELEPHANTS))]
        e["defenders"] = len(defenders)
        st["def1"] += len(defenders) >= 1
        st["def2"] += len(defenders) >= 2
        if ch in (1, 2, 4, 5) and not defenders:
            bad(i, "needs a natural black advisor or elephant")
        for q, v in pieces.items():
            if v[1] == 0 and (q[1] == 0):
                bad(i, "our piece starts on row 0")
            if v[1] == 0 and 3 <= q[0] <= 5 and q[1] <= 2:
                e["palace_ours"] = e.get("palace_ours", 0) + 1
        if e.get("palace_ours", 0) > 1:
            bad(i, "more than one of our pieces starts in the palace area")
        length = max(abs(frm[0] - to[0]), abs(frm[1] - to[1]))
        st["long"] += length >= 4
        if ch in (4, 5):
            st["kinds"].add(kind)
        st["quiet"] += to not in pieces

    for c in range(6):
        st = stats[c]
        if st["row0"] < 6:
            bad(-1, f"chapter {c}: black general on row 0 in {st['row0']}, need 6")
        if st["col4"] < 3:
            bad(-1, f"chapter {c}: black general on file 4 in {st['col4']}, need 3")
        if st["row12"] < 1:
            bad(-1, f"chapter {c}: no black general on row 1 or 2")
        need_def1 = {0: 5, 3: 3}.get(c, 10)
        if st["def1"] < need_def1:
            bad(-1, f"chapter {c}: {st['def1']} entries with a defender, need {need_def1}")
        if c in (1, 2, 4, 5) and st["def2"] < 4:
            bad(-1, f"chapter {c}: {st['def2']} entries with two or more defenders, need 4")
        if c in (0, 3) and st["long"] < 6:
            bad(-1, f"chapter {c}: {st['long']} solutions move four points or more, need 6")
        if c in (4, 5):
            if len(st["kinds"]) < 2:
                bad(-1, f"chapter {c}: only {len(st['kinds'])} mating piece kind(s), need 2")
            if st["quiet"] < 4:
                bad(-1, f"chapter {c}: {st['quiet']} quiet first checks, need 4")
    for c in (4, 5):
        if stats[c]["two"] < 5:
            bad(-1, f"chapter {c}: {stats[c]['two']} entries with two other checks, need 5")
    for c in range(6):
        starts = [e["frm"] for e in entries if e["chapter"] == c and "frm" in e]
        if len(set(starts)) != len(starts):
            bad(-1, f"chapter {c}: two entries start the solving piece on the same point")
    if min(sides.values()) < 12:
        bad(-1, f"solving pieces: left {sides['L']}, middle {sides['M']}, right {sides['R']}; need 12 each")
    for i in range(len(entries)):
        for j in range(i + 1, len(entries)):
            if distance(entries[i]["pieces"], entries[j]["pieces"]) < MIN_APART:
                bad(j, f"within {MIN_APART - 1} pieces of crossing {i:02d}")

    for line in failures:
        print("FAIL: " + line)
    print(f"solving pieces: left {sides['L']}, middle {sides['M']}, right {sides['R']}")
    if not failures and len(entries) == 60:
        print("60 of 60")
    else:
        print(f"{len(failures)} failures")
    print(f"{time.time() - started:.1f} s")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
