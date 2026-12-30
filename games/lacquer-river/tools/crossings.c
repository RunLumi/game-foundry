/* crossings.c - Xiangqi rules for the 60 crossings, a perft check and a seeded generator.
 *
 * Usage:
 *   crossings perft                      start position node counts, depths 1-4
 *   crossings <chapter> <seed> <tries> [seconds]
 *       prints one line per candidate that meets the chapter's conditions:
 *       chapter uniq n from to count p v p v ...   (p = row*9+col, v = type | side<<4)
 *
 * Rules as in DESIGN.md "Rules as built": row 0 is the top; side 0 (cinnabar) starts at the
 * bottom and moves up; the river lies between rows 4 and 5; palaces are files 3-5.
 * Every move of the attacker is a check; the defender tries every legal reply.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include <time.h>

enum { GEN = 1, ADV, ELE, HOR, ROO, CAN, SOL };
#define NP 90
#define MAXM 256
#define INF_DEPTH 99

typedef struct { int b[NP]; int g[2]; } Pos;

static const int DC[4] = {1, -1, 0, 0}, DR[4] = {0, 0, 1, -1};
static const int KC[8] = {1, 1, -1, -1, 2, 2, -2, -2}, KR[8] = {2, -2, 2, -2, 1, -1, 1, -1};
static const int EC[4] = {2, 2, -2, -2}, ER[4] = {2, -2, 2, -2};
static const int AC[4] = {1, 1, -1, -1}, AR[4] = {1, -1, 1, -1};

static inline int col(int p) { return p % 9; }
static inline int row(int p) { return p / 9; }
static inline int at(int c, int r) { return r * 9 + c; }
static inline int inb(int c, int r) { return c >= 0 && c < 9 && r >= 0 && r < 10; }
static inline int typ(int v) { return v & 15; }
static inline int sd(int v) { return v >> 4; }
static inline int mkv(int t, int s) { return t | (s << 4); }
static inline int onside(int r, int s) { return s == 0 ? r >= 5 : r <= 4; }
static inline int inpal(int c, int r, int s) { return c >= 3 && c <= 5 && (s == 0 ? (r >= 7 && r <= 9) : (r >= 0 && r <= 2)); }

/* Is point p attacked by side `by`? Generals count along an open file (facing). */
static int attacked(const Pos *P, int p, int by) {
	int c = col(p), r = row(p);
	for (int d = 0; d < 4; d++) {
		int nc = c + DC[d], nr = r + DR[d], seen = 0;
		while (inb(nc, nr)) {
			int v = P->b[at(nc, nr)];
			if (v) {
				if (!seen) {
					if (sd(v) == by && (typ(v) == ROO || (typ(v) == GEN && d >= 2))) return 1;
					seen = 1;
				} else {
					if (sd(v) == by && typ(v) == CAN) return 1;
					break;
				}
			}
			nc += DC[d]; nr += DR[d];
		}
	}
	for (int k = 0; k < 8; k++) {
		int hc = c + KC[k], hr = r + KR[k];
		if (!inb(hc, hr)) continue;
		int v = P->b[at(hc, hr)];
		if (!v || sd(v) != by || typ(v) != HOR) continue;
		/* the horse stands at h = p + (KC, KR); its leg is the point next to h toward p */
		int leg = abs(KC[k]) == 2 ? at(c + KC[k] / 2, r + KR[k]) : at(c + KC[k], r + KR[k] / 2);
		if (P->b[leg] == 0) return 1;
	}
	for (int k = 0; k < 4; k++) {
		int ec = c + EC[k], er = r + ER[k];
		if (!inb(ec, er) || !onside(r, by)) continue;
		int v = P->b[at(ec, er)];
		if (v && sd(v) == by && typ(v) == ELE && P->b[at(c + EC[k] / 2, r + ER[k] / 2)] == 0) return 1;
	}
	if (inpal(c, r, by)) {
		for (int k = 0; k < 4; k++) {
			int ac = c + AC[k], ar = r + AR[k];
			if (inb(ac, ar)) {
				int v = P->b[at(ac, ar)];
				if (v && sd(v) == by && typ(v) == ADV) return 1;
			}
			ac = c + DC[k]; ar = r + DR[k];
			if (k < 4 && inb(ac, ar)) {
				int v = P->b[at(ac, ar)];
				if (v && sd(v) == by && typ(v) == GEN) return 1;
			}
		}
	}
	int fr = by == 0 ? r + 1 : r - 1;
	if (inb(c, fr)) {
		int v = P->b[at(c, fr)];
		if (v && sd(v) == by && typ(v) == SOL) return 1;
	}
	if (!onside(r, by)) {
		for (int dc = -1; dc <= 1; dc += 2) {
			if (!inb(c + dc, r)) continue;
			int v = P->b[at(c + dc, r)];
			if (v && sd(v) == by && typ(v) == SOL) return 1;
		}
	}
	return 0;
}

/* Pseudo-legal moves of side s (may leave its own general open). Returns the count. */
static int gen(const Pos *P, int s, int *out) {
	int n = 0;
	for (int p = 0; p < NP; p++) {
		int v = P->b[p];
		if (!v || sd(v) != s) continue;
		int c = col(p), r = row(p), t = typ(v);
#define ADD(tc, tr) do { int q_ = at((tc), (tr)); if (!(P->b[q_] && sd(P->b[q_]) == s)) out[n++] = q_ | (p << 7); } while (0)
		switch (t) {
		case GEN:
			for (int d = 0; d < 4; d++) if (inpal(c + DC[d], r + DR[d], s)) ADD(c + DC[d], r + DR[d]);
			break;
		case ADV:
			for (int d = 0; d < 4; d++) if (inpal(c + AC[d], r + AR[d], s)) ADD(c + AC[d], r + AR[d]);
			break;
		case ELE:
			for (int d = 0; d < 4; d++) {
				int ec = c + EC[d], er = r + ER[d];
				if (!inb(ec, er) || !onside(er, s)) continue;
				if (P->b[at(c + EC[d] / 2, r + ER[d] / 2)]) continue;
				ADD(ec, er);
			}
			break;
		case HOR:
			for (int d = 0; d < 8; d++) {
				int hc = c + KC[d], hr = r + KR[d];
				if (!inb(hc, hr)) continue;
				int leg = abs(KC[d]) == 2 ? at(c + KC[d] / 2, r) : at(c, r + KR[d] / 2);
				if (P->b[leg]) continue;
				ADD(hc, hr);
			}
			break;
		case ROO:
			for (int d = 0; d < 4; d++) {
				int nc = c + DC[d], nr = r + DR[d];
				while (inb(nc, nr)) {
					int q = at(nc, nr);
					if (P->b[q]) { if (sd(P->b[q]) != s) out[n++] = q | (p << 7); break; }
					out[n++] = q | (p << 7);
					nc += DC[d]; nr += DR[d];
				}
			}
			break;
		case CAN:
			for (int d = 0; d < 4; d++) {
				int nc = c + DC[d], nr = r + DR[d], jumped = 0;
				while (inb(nc, nr)) {
					int q = at(nc, nr);
					if (!jumped) {
						if (P->b[q]) jumped = 1;
						else out[n++] = q | (p << 7);
					} else if (P->b[q]) {
						if (sd(P->b[q]) != s) out[n++] = q | (p << 7);
						break;
					}
					nc += DC[d]; nr += DR[d];
				}
			}
			break;
		case SOL: {
			int fr = s == 0 ? r - 1 : r + 1;
			if (inb(c, fr)) ADD(c, fr);
			if (!onside(r, s)) {
				if (inb(c - 1, r)) ADD(c - 1, r);
				if (inb(c + 1, r)) ADD(c + 1, r);
			}
			break;
		}
		}
#undef ADD
	}
	return n;
}

static int apply(Pos *P, int m) {
	int f = m >> 7, t = m & 127, v = P->b[f], cap = P->b[t];
	P->b[t] = v; P->b[f] = 0;
	if (typ(v) == GEN) P->g[sd(v)] = t;
	return cap;
}

static void undo(Pos *P, int m, int cap) {
	int f = m >> 7, t = m & 127, v = P->b[t];
	P->b[f] = v; P->b[t] = cap;
	if (typ(v) == GEN) P->g[sd(v)] = f;
}

/* Legal moves of side s: the own general must not be attacked after the move (facing included). */
static int legal(Pos *P, int s, int *out) {
	int pm[MAXM], n = gen(P, s, pm), k = 0;
	for (int i = 0; i < n; i++) {
		int cap = apply(P, pm[i]);
		if (P->g[s] >= 0 && !attacked(P, P->g[s], 1 - s)) out[k++] = pm[i];
		undo(P, pm[i], cap);
	}
	return k;
}

static long perft(Pos *P, int s, int d) {
	int ms[MAXM], n = legal(P, s, ms);
	if (d == 1) return n;
	long t = 0;
	for (int i = 0; i < n; i++) {
		int cap = apply(P, ms[i]);
		t += perft(P, 1 - s, d - 1);
		undo(P, ms[i], cap);
	}
	return t;
}

static int mate(Pos *P, int k);

/* Side 1 to move, having just been checked by our last move; k = our moves left including it. */
static int after(Pos *P, int k) {
	int rs[MAXM], n = legal(P, 1, rs);
	if (n == 0) return 1;
	if (k < 2) return 0;
	for (int i = 0; i < n; i++) {
		int cap = apply(P, rs[i]);
		int ok = mate(P, k - 1);
		undo(P, rs[i], cap);
		if (!ok) return 0;
	}
	return 1;
}

/* Side 0 to move: can it force mate within k moves, every move a check? */
static int mate(Pos *P, int k) {
	if (k <= 0) return 0;
	int ms[MAXM], n = legal(P, 0, ms);
	for (int i = 0; i < n; i++) {
		int cap = apply(P, ms[i]);
		int good = attacked(P, P->g[1], 0) && after(P, k);
		undo(P, ms[i], cap);
		if (good) return 1;
	}
	return 0;
}

/* Checking first moves that force mate within k. */
static int winners(Pos *P, int k, int *out) {
	int ms[MAXM], n = legal(P, 0, ms), w = 0;
	for (int i = 0; i < n; i++) {
		int cap = apply(P, ms[i]);
		int good = attacked(P, P->g[1], 0) && after(P, k);
		undo(P, ms[i], cap);
		if (good) out[w++] = ms[i];
	}
	return w;
}

static int mate_depth(Pos *P, int k) {
	for (int j = 1; j <= k; j++) if (mate(P, j)) return j;
	return k + 1;
}

/* Every longest defence after the first move m leads to a unique winning move in turn. */
static int defence_unique(Pos *P, int k) {
	int W[MAXM];
	if (winners(P, k, W) != 1) return 0;
	int m = W[0], cap = apply(P, m), rs[MAXM], n = legal(P, 1, rs), res = 1;
	if (n > 0 && k >= 2) {
		int dep[MAXM], maxd = 0;
		for (int i = 0; i < n; i++) {
			int c2 = apply(P, rs[i]);
			dep[i] = mate_depth(P, k - 1);
			undo(P, rs[i], c2);
			if (dep[i] > maxd) maxd = dep[i];
		}
		for (int i = 0; i < n && res; i++) {
			if (dep[i] != maxd) continue;
			int c2 = apply(P, rs[i]);
			res = defence_unique(P, maxd);
			undo(P, rs[i], c2);
		}
	}
	undo(P, m, cap);
	return res;
}

/* The defender's answer after m, as (longest delay, replies that reach it). */
static void answer_sig(Pos *P, int m, int n, int *maxd, int *list, int *cnt) {
	int cap = apply(P, m), rs[MAXM], k = legal(P, 1, rs), dep[MAXM];
	*maxd = 0;
	for (int i = 0; i < k; i++) {
		int c2 = apply(P, rs[i]);
		dep[i] = n;
		for (int j = 1; j < n; j++) if (mate(P, j)) { dep[i] = j; break; }
		undo(P, rs[i], c2);
		if (dep[i] > *maxd) *maxd = dep[i];
	}
	*cnt = 0;
	for (int i = 0; i < k; i++) if (dep[i] == *maxd) list[(*cnt)++] = rs[i];
	for (int i = 1; i < *cnt; i++)
		for (int j = i; j > 0 && list[j - 1] > list[j]; j--) { int t = list[j]; list[j] = list[j - 1]; list[j - 1] = t; }
	undo(P, m, cap);
}

static int same_sig(Pos *P, Pos *Q, int m, int n) {
	int a[MAXM], b[MAXM], ca, cb, ma, mb;
	answer_sig(P, m, n, &ma, a, &ca);
	answer_sig(Q, m, n, &mb, b, &cb);
	if (ma != mb || ca != cb) return 0;
	for (int i = 0; i < ca; i++) if (a[i] != b[i]) return 0;
	return 1;
}

/* All chapter conditions and the no-spare-piece rule. Returns 1 and the first move if met. */
static int evaluate(Pos *P, int n, int chapter, int *m_out, int *uniq) {
	int W[MAXM];
	if (winners(P, n, W) != 1) return 0;
	int m = W[0];
	if (n > 1) {
		int S[MAXM];
		if (winners(P, n - 1, S) != 0) return 0;
	}
	int t = typ(P->b[m >> 7]);
	switch (chapter) {
	case 0: if (t != ROO) return 0; break;
	case 1: if (t != CAN) return 0; break;
	case 2: if (t != HOR) return 0; break;
	case 3: {
		if (t == GEN) return 0;
		Pos Q = *P;
		Q.b[Q.g[0]] = 0; Q.g[0] = -1;
		int cap = apply(&Q, m), rs[MAXM];
		(void)cap;
		if (legal(&Q, 1, rs) == 0) return 0;
		break;
	}
	default: break;
	}
	*uniq = n > 1 ? defence_unique(P, n) : 1;
	for (int q = 0; q < NP; q++) {
		int v = P->b[q];
		if (!v || typ(v) == GEN) continue;
		Pos Q = *P;
		Q.b[q] = 0;
		int W2[MAXM], w2 = winners(&Q, n, W2);
		if (w2 == 1 && W2[0] == m) {
			if (sd(v) == 0) return 0;
			if (typ(v) == ADV || typ(v) == ELE) continue;  /* defenders may only block an escape */
			if (same_sig(P, &Q, m, n)) return 0;
		}
	}
	*m_out = m;
	return 1;
}

/* Number of legal first moves of ours that give check (the winning one included). */
static int count_checks(Pos *P) {
	int ms[MAXM], n = legal(P, 0, ms), k = 0;
	for (int i = 0; i < n; i++) {
		int cap = apply(P, ms[i]);
		if (attacked(P, P->g[1], 0)) k++;
		undo(P, ms[i], cap);
	}
	return k;
}

static int facing(const Pos *P) {
	if (col(P->g[0]) != col(P->g[1])) return 0;
	int c = col(P->g[0]), lo = row(P->g[0]), hi = row(P->g[1]);
	if (lo > hi) { int t = lo; lo = hi; hi = t; }
	for (int r = lo + 1; r < hi; r++) if (P->b[at(c, r)]) return 0;
	return 1;
}

static int legal_square(int t, int s, int p) {
	int c = col(p), r = row(p);
	if (s == 0 && r == 0) return 0;  /* no side-0 piece starts on row 0 */
	switch (t) {
	case ADV: return inpal(c, r, s) && (c + r) % 2 == s;
	case ELE: return onside(r, s) && c % 2 == 0 && r % 2 == (s == 0 ? 1 : 0);
	case SOL:
		if (s == 0) return r <= 6 && !((r == 5 || r == 6) && c % 2);
		return r >= 3 && !((r == 3 || r == 4) && c % 2);
	default: return 1;
	}
}

static uint64_t rs_state = 88172645463325252ULL;
static uint64_t rnd(void) {
	rs_state ^= rs_state >> 12; rs_state ^= rs_state << 25; rs_state ^= rs_state >> 27;
	return rs_state * 2685821657736338717ULL;
}
static int rndn(int n) { return (int)(rnd() % (uint64_t)n); }

static const int DEF_A[5] = {3, 5, 13, 21, 23};          /* natural points for a black advisor */
static const int DEF_E[7] = {2, 6, 18, 22, 26, 38, 42};  /* natural points for a black elephant */

static int gen_pos(Pos *P, int chapter, int nmax) {
	memset(P, 0, sizeof *P);
	int g0 = at(3 + rndn(3), 7 + rndn(3));
	int g1 = rndn(10) < 6 ? at(3 + rndn(3), 0) : at(3 + rndn(3), rndn(3));
	P->b[g0] = mkv(GEN, 0); P->b[g1] = mkv(GEN, 1);
	P->g[0] = g0; P->g[1] = g1;
	if (facing(P)) return 0;
	int total = 4 + rndn(nmax - 3), np = total - 2, cnt[2][8], inpal_cnt = 0;
	memset(cnt, 0, sizeof cnt);
	if (rndn(10) < 6 && np > 0) {  /* a defender on a natural point */
		int p = rndn(2) ? DEF_A[rndn(5)] : DEF_E[rndn(7)];
		int t = (p == 3 || p == 5 || p == 13 || p == 21 || p == 23) ? ADV : ELE;
		if (!P->b[p]) { P->b[p] = mkv(t, 1); cnt[1][t]++; np--; }
	}
	if (rndn(10) < 3 && np > 0) {
		int p = rndn(2) ? DEF_A[rndn(5)] : DEF_E[rndn(7)];
		int t = (p == 3 || p == 5 || p == 13 || p == 21 || p == 23) ? ADV : ELE;
		if (!P->b[p]) { P->b[p] = mkv(t, 1); cnt[1][t]++; np--; }
	}
	int forced = chapter == 0 ? ROO : chapter == 1 ? CAN : chapter == 2 ? HOR : 0;
	for (int i = 0; i < np; i++) {
		int s = (i == 0 && forced) ? 0 : (rndn(10) < 6 ? 0 : 1);
		int t = (i == 0 && forced) ? forced : ADV + rndn(6);
		int cap = t == SOL ? 5 : 2;
		if (cnt[s][t] >= cap || (s == 1 && (t == ADV || t == ELE))) continue;  /* black defenders only on natural points */
		for (int a = 0; a < 80; a++) {
			int p;
			if (rndn(2)) {
				int c = col(g1) + rndn(5) - 2, r = row(g1) + rndn(7) - 3;
				if (!inb(c, r)) continue;
				p = at(c, r);
			} else p = rndn(NP);
			if (P->b[p] || !legal_square(t, s, p)) continue;
			if (s == 0 && inpal(col(p), row(p), 1) && inpal_cnt >= 1) continue;
			if (s == 0 && col(p) >= 3 && col(p) <= 5 && row(p) <= 2) inpal_cnt++;
			P->b[p] = mkv(t, s);
			cnt[s][t]++;
			break;
		}
	}
	if (attacked(P, g1, 0) || facing(P)) return 0;
	return 1;
}

/* The chapter 0 first crossing as a template: black general on row 0 in files 3-5, our general
 * anywhere in its palace, one rook on row 1 and one rook on an outer file below row 4. */
static void template0(void) {
	int nout = 0;
	for (int g = 3; g <= 5; g++)
	for (int ra = 0; ra < 9; ra++)
	for (int rb = 0; rb < 2; rb++)
	for (int rr = 5; rr <= 9; rr++)
	for (int og = 0; og < 9; og++) {
		Pos P;
		memset(&P, 0, sizeof P);
		int ga = at(g, 0), oa = at(3 + og % 3, 7 + og / 3), pa = at(ra, 1), pb = at(rb * 8, rr);
		if (pa == pb) continue;
		P.b[ga] = mkv(GEN, 1); P.b[oa] = mkv(GEN, 0);
		P.b[pa] = mkv(ROO, 0); P.b[pb] = mkv(ROO, 0);
		P.g[0] = oa; P.g[1] = ga;
		if (P.b[oa] && P.b[ga] == 0) continue;
		if (facing(&P) || attacked(&P, ga, 0)) continue;
		int m, uniq;
		if (!evaluate(&P, 1, 0, &m, &uniq)) continue;
		int cnt = 0;
		for (int p = 0; p < NP; p++) if (P.b[p]) cnt++;
		printf("%d %d %d %d %d %d %d", 0, uniq, 1, m >> 7, m & 127, cnt, count_checks(&P) - 1);
		for (int p = 0; p < NP; p++) if (P.b[p]) printf(" %d %d", p, P.b[p]);
		printf("\n");
		nout++;
	}
	fprintf(stderr, "template0: %d crossings\n", nout);
}

static void start_pos(Pos *P) {
	static const char *back = "rnbakabnr";
	memset(P, 0, sizeof *P);
	for (int c = 0; c < 9; c++) {
		int t = back[c] == 'r' ? ROO : back[c] == 'n' ? HOR : back[c] == 'b' ? ELE : back[c] == 'a' ? ADV : GEN;
		P->b[at(c, 0)] = mkv(t, 1);
		P->b[at(c, 9)] = mkv(t, 0);
	}
	P->b[at(1, 2)] = P->b[at(7, 2)] = mkv(CAN, 1);
	P->b[at(1, 7)] = P->b[at(7, 7)] = mkv(CAN, 0);
	for (int c = 0; c < 9; c += 2) { P->b[at(c, 3)] = mkv(SOL, 1); P->b[at(c, 6)] = mkv(SOL, 0); }
	P->g[0] = at(4, 9); P->g[1] = at(4, 0);
}

int main(int argc, char **argv) {
	if (argc >= 2 && strcmp(argv[1], "template0") == 0) {
		template0();
		return 0;
	}
	if (argc >= 2 && strcmp(argv[1], "perft") == 0) {
		Pos P;
		start_pos(&P);
		for (int d = 1; d <= 4; d++) printf("perft %d %ld\n", d, perft(&P, 0, d));
		return 0;
	}
	if (argc < 4) {
		fprintf(stderr, "usage: crossings perft | crossings <chapter 0-5> <seed> <tries> [seconds]\n");
		return 2;
	}
	int chapter = atoi(argv[1]);
	rs_state ^= (uint64_t)strtoull(argv[2], NULL, 10) * 0x9E3779B97F4A7C15ULL;
	if (!rs_state) rs_state = 1;
	long tries = atol(argv[3]);
	double secs = argc > 4 ? atof(argv[4]) : 30.0;
	int nmax = chapter == 0 ? 7 : 9, n = chapter <= 3 ? 1 : chapter - 2;
	clock_t t0 = clock();
	long hits = 0, t;
	for (t = 0; t < tries; t++) {
		if ((t & 1023) == 0 && (double)(clock() - t0) / CLOCKS_PER_SEC > secs) break;
		Pos P;
		if (!gen_pos(&P, chapter, nmax)) continue;
		int m, uniq;
		if (!evaluate(&P, n, chapter, &m, &uniq)) continue;
		int cnt = 0;
		for (int p = 0; p < NP; p++) if (P.b[p]) cnt++;
		printf("%d %d %d %d %d %d %d", chapter, uniq, n, m >> 7, m & 127, cnt, count_checks(&P) - 1);
		for (int p = 0; p < NP; p++) if (P.b[p]) printf(" %d %d", p, P.b[p]);
		printf("\n");
		hits++;
	}
	fprintf(stderr, "chapter %d seed %s: %ld tries, %ld hits, %.1f s\n", chapter, argv[2], t, hits,
		(double)(clock() - t0) / CLOCKS_PER_SEC);
	return 0;
}
