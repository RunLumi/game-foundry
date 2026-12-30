/* Search core of tools/make_problems.py: random 5x5 checkmate knots, shrunk until no piece is spare.
 * usage: knots <chapter 0-5> <seed> <seconds>   prints one candidate a line:
 *   25 board values, 7 pocket counts of ours, 7 of theirs, first move, difficulty
 * Rules: DESIGN.md "Rules as built" and "Small knots". Moves are encoded as in scripts/rules.gd. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include <time.h>
#define N 5
#define NN 25
#define TURN (1 << 14)
enum { P = 1, L, K_, S, G, B, R, KING };
typedef struct { int b[NN]; int h[2][9]; } Pos;
static uint64_t rs;
static uint32_t rnd(void) { rs ^= rs << 13; rs ^= rs >> 7; rs ^= rs << 17; return (uint32_t)(rs >> 16); }
static int rr(int a, int b) { return a + (int)(rnd() % (uint32_t)(b - a + 1)); }
static long nodes, limit_;
/* steps: dc, forward, slides */
static const int GS[][3] = {{0,1,0},{-1,1,0},{1,1,0},{-1,0,0},{1,0,0},{0,-1,0},{9}};
static const int SS[][3] = {{0,1,0},{-1,1,0},{1,1,0},{-1,-1,0},{1,-1,0},{9}};
static const int KS[][3] = {{-1,-1,0},{0,-1,0},{1,-1,0},{-1,0,0},{1,0,0},{-1,1,0},{0,1,0},{1,1,0},{9}};
static const int BS[][3] = {{-1,-1,1},{1,-1,1},{-1,1,1},{1,1,1},{9}};
static const int RS[][3] = {{0,1,1},{0,-1,1},{-1,0,1},{1,0,1},{9}};
static const int HS[][3] = {{-1,-1,1},{1,-1,1},{-1,1,1},{1,1,1},{0,1,0},{0,-1,0},{-1,0,0},{1,0,0},{9}};
static const int DS[][3] = {{0,1,1},{0,-1,1},{-1,0,1},{1,0,1},{-1,-1,0},{1,-1,0},{-1,1,0},{1,1,0},{9}};
static const int PS[][3] = {{0,1,0},{9}};
static const int LS[][3] = {{0,1,1},{9}};
static const int NS[][3] = {{-1,2,0},{1,2,0},{9}};
static const int (*ST(int t))[3] {
  switch (t) { case P: return PS; case L: return LS; case K_: return NS; case S: return SS; case B: return BS; case R: return RS;
    case KING: return KS; case 14: return HS; case 15: return DS; default: return GS; }
}
static int un(int v) { int t = v & 15; return t > 8 ? t - 8 : t; }
static int row_of(int s, int p) { int r = p / N; return s ? N - 1 - r : r; } /* 0 = the last row for s */
static int dead(int s, int t, int q) { return ((t == P || t == L) && row_of(s, q) == 0) || (t == K_ && row_of(s, q) < 2); }
static int attacked(const Pos *x, int sq, int by) {
  for (int p = 0; p < NN; p++) {
    int v = x->b[p]; if (!v || (v >> 4) != by) continue;
    for (const int (*s)[3] = ST(v & 15); (*s)[0] != 9; s++) {
      int c = p % N, r = p / N, dr = by ? (*s)[1] : -(*s)[1];
      for (;;) { c += (*s)[0]; r += dr; if (c < 0 || r < 0 || c >= N || r >= N) break;
        if (r * N + c == sq) return 1; if (x->b[r * N + c] || !(*s)[2]) break; }
    }
  }
  return 0;
}
static int king(const Pos *x) { for (int p = 0; p < NN; p++) if (x->b[p] == (KING | 16)) return p; return -1; }
static int gen(const Pos *x, int s, int *o) {
  int n = 0;
  for (int p = 0; p < NN; p++) {
    int v = x->b[p]; if (!v || (v >> 4) != s) continue; int t = v & 15;
    for (const int (*e)[3] = ST(t); (*e)[0] != 9; e++) {
      int c = p % N, r = p / N, dr = s ? (*e)[1] : -(*e)[1];
      for (;;) { c += (*e)[0]; r += dr; if (c < 0 || r < 0 || c >= N || r >= N) break;
        int q = r * N + c, w = x->b[q]; if (w && (w >> 4) == s) break;
        int m = q | p << 7;
        if (t > 8 || t == G || t == KING) o[n++] = m;
        else if (dead(s, t, q)) o[n++] = m | TURN;
        else { o[n++] = m; if (row_of(s, p) == 0 || row_of(s, q) == 0) o[n++] = m | TURN; }
        if (w || !(*e)[2]) break; }
    }
  }
  for (int t = P; t <= R; t++) if (x->h[s][t]) for (int q = 0; q < NN; q++) {
    if (x->b[q] || dead(s, t, q)) continue;
    if (t == P) { int two = 0; for (int r = 0; r < N; r++) two |= x->b[r * N + q % N] == (P | s << 4); if (two) continue; }
    o[n++] = q | (81 + t) << 7; }
  return n;
}
static Pos play(const Pos *x, int m, int s) {
  Pos y = *x; int to = m & 127, f = m >> 7 & 127;
  if (f > 80) { y.b[to] = (f - 81) | s << 4; y.h[s][f - 81]--; return y; }
  if (y.b[to]) y.h[s][un(y.b[to])]++;
  y.b[to] = m & TURN ? (un(y.b[f]) + 8) | s << 4 : y.b[f]; y.b[f] = 0; return y;
}
static int replies(const Pos *x, int *o) {
  int a[700], n = gen(x, 1, a), k = 0;
  for (int i = 0; i < n; i++) { Pos y = play(x, a[i], 1); if (!attacked(&y, king(&y), 0)) o[k++] = a[i]; }
  return k;
}
static int checks(const Pos *x, int *o) {
  int a[700], z[700], n = gen(x, 0, a), k = 0, kp = king(x);
  for (int i = 0; i < n; i++) { if ((a[i] & 127) == kp) continue; Pos y = play(x, a[i], 0); if (!attacked(&y, kp, 0)) continue;
    if ((a[i] >> 7 & 127) == 81 + P && !replies(&y, z)) continue; o[k++] = a[i]; }
  return k;
}
static int mate_in(const Pos *x, int k);
static int forced(const Pos *x, int j) { /* theirs to answer a check; mate within j more moves of ours */
  int o[700], n = replies(x, o); nodes++;
  if (!n) return 1; if (j <= 0 || nodes > limit_) return 0;
  for (int i = 0; i < n; i++) { Pos y = play(x, o[i], 1); if (!mate_in(&y, j)) return 0; }
  return 1;
}
static int mate_in(const Pos *x, int k) {
  if (k <= 0) return 0; int o[700], n = checks(x, o);
  for (int i = 0; i < n; i++) { Pos y = play(x, o[i], 0); if (forced(&y, k - 1)) return 1; }
  return 0;
}
static int valid(const Pos *x, int n) { /* the unique first move, or 0 (never a move: from is never 0 and to 0 at once) */
  int o[700], c = checks(x, o), w = 0, k = 0; nodes = 0;
  if (n > 1 && mate_in(x, n - 1)) return -1;
  for (int i = 0; i < c; i++) { Pos y = play(x, o[i], 0); if (forced(&y, n - 1)) { w = o[i]; if (++k > 1) return -1; } }
  return k == 1 && nodes <= limit_ ? w : -1;
}
static int legal(const Pos *x) {
  if (attacked(x, king(x), 0)) return 0;
  for (int p = 0; p < NN; p++) { int v = x->b[p]; if (v && (v & 15) < 9 && dead(v >> 4, v & 15, p)) return 0; }
  for (int s = 0; s < 2; s++) for (int c = 0; c < N; c++) { int k = 0; for (int r = 0; r < N; r++) k += x->b[r * N + c] == (P | s << 4); if (k > 1) return 0; }
  return 1;
}
static void shrink(Pos *x, int n) {
  for (int again = 1; again;) { again = 0; int off = rr(0, NN - 1);
    for (int i = 0; i < NN; i++) { int p = (i + off) % NN, v = x->b[p]; if (!v || v == (KING | 16)) continue; x->b[p] = 0; if (legal(x) && valid(x, n) > 0) again = 1; else x->b[p] = v; }
    for (int s = 0; s < 2; s++) for (int t = P; t <= R; t++) if (x->h[s][t]) { x->h[s][t]--; if (valid(x, n) > 0) again = 1; else x->h[s][t]++; } }
}
int main(int ac, char **av) {
  if (ac < 4) return 2;
  int ch = atoi(av[1]), n = (int[]){1,1,1,2,2,3}[ch]; rs = 88172645463325252ULL ^ ((uint64_t)atoi(av[2]) * 0x9E3779B97F4A7C15ULL) ^ (uint64_t)ch << 40; if (!rs) rs = 1;
  for (int i = 0; i < 20; i++) rnd();
  long tries = atol(av[3]); limit_ = n == 3 ? 60000 : 20000; /* a fixed number of tries, so the output never depends on speed */
  static const int W[] = {P,P,L,K_,K_,S,S,S,G,G,G,B,B,R,R};
  for (long it = 0; it < tries; it++) {
    Pos x; memset(&x, 0, sizeof x);
    int plain = ch == 2 && rnd() % 2; /* a silver beside a king on the second row: often better plain */
    int kr = plain ? 1 : rnd() % 10 < 7 ? 0 : rr(1, 2), kp = kr * N + rr(0, N - 1); x.b[kp] = KING | 16;
    if (plain) { int q = rr(0, 1) * N + rr(0, N - 1); if (!x.b[q]) x.b[q] = S; }
    for (int s = 0; s < 2; s++) { int c = s ? rr(0, 3 + ch / 2) : rr(1, 3 + ch / 2);
      while (c--) { int p = s ? (int)(rnd() % 20) : (int)(rnd() % NN); if (x.b[p]) continue;
        if (s && rnd() % 3) { int q = kp + (rr(-1, 1)) * N + rr(-1, 1); if (q >= 0 && q < NN && !x.b[q]) p = q; }
        int t = W[rnd() % 15]; if (t != G && rnd() % 6 == 0) t += 8; x.b[p] = t | s << 4; } }
    int hc = ch == 1 || ch == 4 ? rr(1, 3) : rr(0, 2); while (hc--) { int t = W[rnd() % 15]; if (x.h[0][t] < 2) x.h[0][t]++; }
    if (rnd() % 3 == 0) x.h[1][W[rnd() % 15]]++;
    if (!legal(&x) || valid(&x, n) < 0) continue;
    shrink(&x, n); int m = valid(&x, n); if (m < 0 || !legal(&x)) continue;
    int drop = (m >> 7 & 127) > 80, z[700], a = 0, b = 0; Pos y = play(&x, m, 0);
    for (int p = 0; p < NN; p++) if (x.b[p]) { if (x.b[p] >> 4) b++; else a++; }
    if (a > 3 + ch || b > 3 + ch) continue;
    if (ch == 1 && !drop) continue;
    if (ch == 2) { if (drop) continue; /* turned: the plain twin must be a check too; plain (a silver): turning over need only be possible */
      int o[700], c = m & TURN ? checks(&x, o) : gen(&x, 0, o), tw = 0; for (int i = 0; i < c; i++) tw |= o[i] == (m ^ TURN); if (!tw) continue; }
    if (ch == 4) { int c = replies(&y, z), t = 0; for (int i = 0; i < c; i++) if ((z[i] & 127) == (m & 127)) { t = 1; } if (!t) continue; }
    int o[700], c = checks(&x, o), diff = c * 100; for (int i = 0; i < c; i++) { Pos w = play(&x, o[i], 0); diff += replies(&w, z); }
    for (int p = 0; p < NN; p++) printf("%d ", x.b[p]);
    for (int s = 0; s < 2; s++) for (int t = P; t <= R; t++) printf("%d ", x.h[s][t]);
    printf("%d %d\n", m, diff); fflush(stdout);
  }
  return 0;
}
