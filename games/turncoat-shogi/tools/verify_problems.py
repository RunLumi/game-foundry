#!/usr/bin/env python3
"""Independent check of the 60 small knots in scripts/problems.gd.

The move generator and the search are written in C here (embedded below, compiled into
$TMPDIR) and share no code with tools/make_problems.py or scripts/rules.gd. Python only reads
LIST from problems.gd, asks the C engine questions and applies the chapter, quality and
variety rules of DESIGN.md "Small knots: 60".

Checks per knot: legal start; the unique first move that mates by its n-th move and not sooner
equals the stored "first"; chapter conditions; no spare piece (removing any single piece or
pocket piece breaks the knot); no duplicates or left-right mirrors; variety per chapter; piece
counts and legal placement.

Usage: python3 tools/verify_problems.py
"""
import os
import re
import subprocess
import sys
import tempfile
import time

GAME = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PROBLEMS = os.path.join(GAME, "scripts", "problems.gd")
PER = 10
DROP = 81
TURN = 1 << 14

C_SRC = r"""
#include <stdio.h>
#include <string.h>

#define TURN_BIT (1 << 14)

typedef struct { int b[25]; int h[2][9]; } Pos;
typedef struct { int dc, f, sl; } St;
static St steps[16][8];
static int nsteps[16];

static void put(int t, const int (*a)[3], int n) {
    for (int i = 0; i < n; i++) {
        steps[t][nsteps[t]].dc = a[i][0];
        steps[t][nsteps[t]].f = a[i][1];
        steps[t][nsteps[t]].sl = a[i][2];
        nsteps[t]++;
    }
}

static void init(void) {
    static const int gold[6][3] = {{0,1,0},{-1,1,0},{1,1,0},{-1,0,0},{1,0,0},{0,-1,0}};
    static const int silv[5][3] = {{0,1,0},{-1,1,0},{1,1,0},{-1,-1,0},{1,-1,0}};
    static const int kg[8][3] = {{-1,-1,0},{0,-1,0},{1,-1,0},{-1,0,0},{1,0,0},{-1,1,0},{0,1,0},{1,1,0}};
    static const int dg[4][3] = {{-1,-1,1},{1,-1,1},{-1,1,1},{1,1,1}};
    static const int ot[4][3] = {{0,1,1},{0,-1,1},{-1,0,1},{1,0,1}};
    static const int dgs[4][3] = {{-1,-1,0},{1,-1,0},{-1,1,0},{1,1,0}};
    static const int ots[4][3] = {{0,1,0},{0,-1,0},{-1,0,0},{1,0,0}};
    static const int pw[1][3] = {{0,1,0}};
    static const int lc[1][3] = {{0,1,1}};
    static const int kn[2][3] = {{-1,2,0},{1,2,0}};
    memset(nsteps, 0, sizeof nsteps);
    put(1, pw, 1); put(2, lc, 1); put(3, kn, 2); put(4, silv, 5); put(5, gold, 6);
    put(6, dg, 4); put(7, ot, 4); put(8, kg, 8);
    put(9, gold, 6); put(10, gold, 6); put(11, gold, 6); put(12, gold, 6);
    put(14, dg, 4); put(14, ots, 4);
    put(15, ot, 4); put(15, dgs, 4);
}

static int unt(int v) { int t = v & 15; return t >= 9 ? t - 8 : t; }
static int dist(int s, int q) { int r = q / 5; return s == 0 ? r : 4 - r; }
static int dead(int s, int u, int q) {
    int d = dist(s, q);
    return ((u == 1 || u == 2) && d == 0) || (u == 3 && d < 2);
}
static int zone(int s, int q) { return dist(s, q) == 0; }

static int gen(const Pos *P, int s, int *out) {
    int n = 0;
    for (int p = 0; p < 25; p++) {
        int v = P->b[p];
        if (!v || (v >> 4) != s) continue;
        int t = v & 15;
        int r = p / 5, c = p % 5;
        for (int i = 0; i < nsteps[t]; i++) {
            St st = steps[t][i];
            int dr = s == 0 ? -st.f : st.f;
            int rr = r + dr, cc = c + st.dc;
            while (rr >= 0 && rr < 5 && cc >= 0 && cc < 5) {
                int q = rr * 5 + cc, w = P->b[q];
                if (w && (w >> 4) == s) break;
                int base = q | (p << 7);
                if (t >= 9 || t == 5 || t == 8) out[n++] = base;
                else if (dead(s, t, q)) out[n++] = base | TURN_BIT;
                else {
                    out[n++] = base;
                    if (zone(s, p) || zone(s, q)) out[n++] = base | TURN_BIT;
                }
                if (w || !st.sl) break;
                rr += dr; cc += st.dc;
            }
        }
    }
    for (int u = 1; u <= 7; u++) {
        if (P->h[s][u] == 0) continue;
        for (int q = 0; q < 25; q++) {
            if (P->b[q] || dead(s, u, q)) continue;
            if (u == 1) {
                int bad = 0;
                for (int r = 0; r < 5; r++) if (P->b[r * 5 + q % 5] == (1 | (s << 4))) bad = 1;
                if (bad) continue;
            }
            out[n++] = q | ((81 + u) << 7);
        }
    }
    return n;
}

static void play(Pos *P, int m, int s) {
    int to = m & 127, fr = (m >> 7) & 127;
    if (fr >= 81) {
        int u = fr - 81;
        P->b[to] = u | (s << 4);
        P->h[s][u]--;
        return;
    }
    int cap = P->b[to];
    if (cap) P->h[s][unt(cap)]++;
    int nv = P->b[fr];
    if ((m >> 14) & 1) nv = (unt(nv) + 8) | (s << 4);
    P->b[to] = nv;
    P->b[fr] = 0;
}

static int kingof(const Pos *P, int s) {
    for (int p = 0; p < 25; p++) if (P->b[p] == (8 | (s << 4))) return p;
    return -1;
}

static int attacked(const Pos *P, int sq, int by) {
    int buf[512];
    int n = gen(P, by, buf);
    for (int i = 0; i < n; i++) if ((buf[i] & 127) == sq && ((buf[i] >> 7) & 127) < 81) return 1;
    return 0;
}

static int legal(const Pos *P, int m, int s) {
    Pos Q = *P;
    play(&Q, m, s);
    if (s == 1) {
        int k = kingof(&Q, 1);
        return !(k >= 0 && attacked(&Q, k, 0));
    }
    if (((m >> 7) & 127) == 82) {
        int k = kingof(&Q, 1);
        if (k >= 0 && attacked(&Q, k, 0)) {
            int buf[512];
            int n = gen(&Q, 1, buf);
            for (int i = 0; i < n; i++) {
                if (legal(&Q, buf[i], 1)) return 1;
            }
            return 0;
        }
    }
    return 1;
}

static int legal_list(const Pos *P, int s, int *out) {
    int buf[512], n = gen(P, s, buf), k = 0;
    for (int i = 0; i < n; i++) if (legal(P, buf[i], s)) out[k++] = buf[i];
    return k;
}

static int gives_check(const Pos *P, int m) {
    Pos Q = *P;
    play(&Q, m, 0);
    int k = kingof(&Q, 1);
    return k >= 0 && attacked(&Q, k, 0);
}

static int mate_in(const Pos *P, int k);

static int forced(const Pos *P, int j) {
    int rs[512];
    int nr = legal_list(P, 1, rs);
    if (nr == 0) return 1;
    if (j <= 0) return 0;
    for (int i = 0; i < nr; i++) {
        Pos Q = *P;
        play(&Q, rs[i], 1);
        if (!mate_in(&Q, j)) return 0;
    }
    return 1;
}

static int mate_in(const Pos *P, int k) {
    if (k <= 0) return 0;
    int ms[512], buf[512];
    int n = gen(P, 0, buf), c = 0;
    for (int i = 0; i < n; i++) if (legal(P, buf[i], 0) && gives_check(P, buf[i])) ms[c++] = buf[i];
    for (int i = 0; i < c; i++) {
        Pos Q = *P;
        play(&Q, ms[i], 0);
        if (forced(&Q, k - 1)) return 1;
    }
    return 0;
}

static void readpos(Pos *P) {
    for (int i = 0; i < 25; i++) scanf("%d", &P->b[i]);
    for (int s = 0; s < 2; s++) for (int u = 0; u < 9; u++) scanf("%d", &P->h[s][u]);
}

int main(void) {
    init();
    char mode[8];
    while (scanf("%7s", mode) == 1) {
        Pos P;
        int n;
        if (mode[0] == 'A') {
            /* A n pos: the working first moves (exactly those that mate within n) and whether a mate
               exists within n-1; prints: count m1..mk faster */
            scanf("%d", &n);
            readpos(&P);
            int ms[512], buf[512], c = 0;
            int nb = gen(&P, 0, buf);
            for (int i = 0; i < nb; i++) {
                if (!legal(&P, buf[i], 0) || !gives_check(&P, buf[i])) continue;
                Pos Q = P;
                play(&Q, buf[i], 0);
                if (forced(&Q, n - 1)) ms[c++] = buf[i];
            }
            int faster = n >= 2 ? mate_in(&P, n - 1) : 0;
            printf("%d", c);
            for (int i = 0; i < c; i++) printf(" %d", ms[i]);
            printf(" %d\n", faster);
        } else if (mode[0] == 'T') {
            /* T n pos move: legal, gives check, the replies (count, then each reply) */
            int m;
            scanf("%d", &n);
            readpos(&P);
            scanf("%d", &m);
            int lg = 0, ck = 0, rs[512], nr = 0;
            int buf[512], nb = gen(&P, 0, buf);
            for (int i = 0; i < nb; i++) if (buf[i] == m && legal(&P, m, 0)) lg = 1;
            if (lg) {
                ck = gives_check(&P, m);
                Pos Q = P;
                play(&Q, m, 0);
                nr = legal_list(&Q, 1, rs);
            }
            printf("%d %d %d", lg, ck, nr);
            for (int i = 0; i < nr; i++) printf(" %d", rs[i]);
            printf("\n");
        } else if (mode[0] == 'I') {
            readpos(&P);
            int k = kingof(&P, 1);
            printf("%d\n", k >= 0 && !attacked(&P, k, 0));
        }
        fflush(stdout);
    }
    return 0;
}
"""


class Engine:
    def __init__(self, workdir):
        src = os.path.join(workdir, "knots_check.c")
        exe = os.path.join(workdir, "knots_check")
        with open(src, "w") as f:
            f.write(C_SRC)
        subprocess.run(["cc", "-O2", "-o", exe, src], check=True)
        self.p = subprocess.Popen([exe], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True)

    def ask(self, line):
        self.p.stdin.write(line + "\n")
        self.p.stdin.flush()
        return self.p.stdout.readline().split()

    def analyze(self, n, board, hands):
        out = self.ask("A %d %s" % (n, pos_text(board, hands)))
        count = int(out[0])
        moves = [int(x) for x in out[1:1 + count]]
        return moves, int(out[1 + count]) == 1

    def after(self, n, board, hands, move):
        out = self.ask("T %d %s %d" % (n, pos_text(board, hands), move))
        legal, check, nr = int(out[0]), int(out[1]), int(out[2])
        return bool(legal), bool(check), [int(x) for x in out[3:3 + nr]]

    def legal_start(self, board, hands):
        return self.ask("I " + pos_text(board, hands))[0] == "1"


def pos_text(board, hands):
    h0 = [0] + list(hands[0][1:8]) + [0]
    h1 = [0] + list(hands[1][1:8]) + [0]
    return " ".join(str(v) for v in list(board) + h0 + h1)


def read_list():
    text = open(PROBLEMS, encoding="utf-8").read()
    block = text[text.index("# BEGIN GENERATED PROBLEMS"):text.index("# END GENERATED PROBLEMS")]
    pat = re.compile(r'\{"chapter": (\d+), "board": \[([^\]]*)\], "hand": \[([^\]]*)\], '
                     r'"their": \[([^\]]*)\], "n": (\d+), "first": (-?\d+)\}')
    out = []
    for m in pat.finditer(block):
        ints = lambda s: [int(x) for x in s.split(",")]
        out.append({"chapter": int(m.group(1)), "board": ints(m.group(2)),
                    "hand": ints(m.group(3)), "their": ints(m.group(4)),
                    "n": int(m.group(5)), "first": int(m.group(6))})
    return out


def fwd(side, row):
    return row if side == 0 else 4 - row


def dead_piece(side, t, p):
    d = fwd(side, p // 5)
    return ((t in (1, 2)) and d == 0) or (t == 3 and d < 2)


def static_ok(board, hands, ch):
    """Piece counts, legal placement of unturned pieces, one king each, no pocket king."""
    reasons = []
    if len(board) != 25 or len(hands[0]) != 9 or len(hands[1]) != 9:
        return ["shape"]
    kings = [v for v in board if v in (8, 24)]
    if sorted(kings) != [24]:
        reasons.append("needs exactly their king and no king of ours")
    side0 = sum(1 for v in board if v and v < 16)
    side1 = sum(1 for v in board if v >= 16)
    if side0 > 3 + ch or side1 > 3 + ch:
        reasons.append("too many pieces (%d ours, %d theirs)" % (side0, side1))
    for p, v in enumerate(board):
        if not v:
            continue
        side, t = (v >> 4), (v & 15)
        u = t - 8 if t >= 9 else t
        if t < 9 and dead_piece(side, u, p):
            reasons.append("dead piece at %d" % p)
    for side in (0, 1):
        for col in range(5):
            pawns = sum(1 for r in range(5) if board[r * 5 + col] == 1 | (side << 4))
            if pawns > 1:
                reasons.append("two pawns on a file")
    return reasons


def chapter_fit(ch, board, hands, first, eng, n):
    """Chapter conditions on the unique first move."""
    reasons = []
    frm = (first >> 7) & 127
    to = first & 127
    if ch == 1 and frm < DROP:
        reasons.append("the working move is not from the pocket")
    if ch == 2:
        if frm >= DROP:
            reasons.append("chapter 2 working move is a drop")
        else:
            twin = first ^ TURN
            legal, check, reps = eng.after(n, board, hands, twin)
            if not legal:
                reasons.append("turn twin is not a legal move")
            elif not check and first & TURN:
                reasons.append("turn twin is not a check")
            elif not reps:
                reasons.append("turn twin is mate too")
    if ch == 4:
        legal, check, reps = eng.after(n, board, hands, first)
        if not any((r & 127) == to for r in reps):
            reasons.append("no capture of the moved piece among the replies")
    return reasons


def move_type(board, first):
    if ((first >> 7) & 127) >= DROP:
        return ("drop", ((first >> 7) & 127) - DROP)
    return ("move", board[(first >> 7) & 127] & 15, (first >> 14) & 1)


def canon(board, hands):
    mir = []
    for r in range(5):
        mir.extend(reversed(board[r * 5:(r + 1) * 5]))
    key = lambda b: tuple(b) + tuple(hands[0]) + tuple(hands[1])
    return min(key(board), key(mir))


def main():
    global PROBLEMS
    t0 = time.time()
    args = [a for a in sys.argv[1:] if a != "--scratch"]
    if args:
        PROBLEMS = args[0]
    scratch = "--scratch" in sys.argv
    knots = read_list()
    if len(knots) != 60 and not scratch:
        print("verifier: found %d knots, need 60" % len(knots))
        return 1
    work = tempfile.mkdtemp(prefix="knots_check_", dir=os.environ.get("TMPDIR"))
    eng = Engine(work)
    failures = {}
    seen = {}
    types = {}
    kings = {}
    for i, k in enumerate(knots):
        ch, n = k["chapter"], k["n"]
        b, h0, h1 = k["board"], [0] + k["hand"][1:8] + [0], [0] + k["their"][1:8] + [0]
        hands = [h0, h1]
        reasons = []
        if not scratch and (i // PER != ch or n != [1, 1, 1, 2, 2, 3][ch]):
            reasons.append("chapter or n wrong")
        reasons += static_ok(b, hands, ch)
        if not eng.legal_start(b, hands):
            reasons.append("side 1 king in check at the start")
        if not reasons:
            moves, faster = eng.analyze(n, b, hands)
            if moves != [k["first"]]:
                reasons.append("working first moves %s, stored %s" % (moves, k["first"]))
            if faster:
                reasons.append("mate sooner than move %d" % n)
            if not reasons:
                reasons += chapter_fit(ch, b, hands, k["first"], eng, n)
                # no spare piece
                spares = []
                for p, v in enumerate(b):
                    if not v or v == 24:
                        continue
                    b2 = list(b)
                    b2[p] = 0
                    m2, f2 = eng.analyze(n, b2, hands)
                    if len(m2) == 1 and not f2:
                        spares.append("board %d" % p)
                for side in (0, 1):
                    for t in range(1, 8):
                        if hands[side][t] == 0:
                            continue
                        hh = [list(hands[0]), list(hands[1])]
                        hh[side][t] -= 1
                        m2, f2 = eng.analyze(n, b, hh)
                        if len(m2) == 1 and not f2:
                            spares.append("pocket %d/%d" % (side, t))
                if spares:
                    reasons.append("spare pieces: " + ", ".join(spares))
                if i // PER not in types:
                    types[i // PER] = {}
                    kings[i // PER] = {}
                tp = move_type(b, k["first"])
                types[i // PER][tp] = types[i // PER].get(tp, 0) + 1
                kings[i // PER][b.index(24)] = kings[i // PER].get(b.index(24), 0) + 1
        c = canon(b, hands)
        if c in seen:
            reasons.append("duplicate or mirror of knot %d" % seen[c])
        seen[c] = i
        if reasons:
            failures[i] = reasons
    for ch in types:
        for tp, cnt in types[ch].items():
            if cnt > 4:
                failures.setdefault(ch * PER, []).append("chapter %d: %d share first move %s" % (ch, cnt, tp))
        for sq, cnt in kings[ch].items():
            if cnt > 4:
                failures.setdefault(ch * PER, []).append("chapter %d: %d have king on %d" % (ch, cnt, sq))
    good = len(knots) - len(failures)
    for i in sorted(failures):
        print("knot %02d: %s" % (i, "; ".join(failures[i])))
    print("verifier: good=%d of %d (%.1f s)" % (good, len(knots), time.time() - t0))
    return 0 if good == len(knots) else 1


if __name__ == "__main__":
    sys.exit(main())
