/* Deals Expert Killer Sudoku boards: no single-square cages, one answer, and an answer that the
 * reasons in scripts/expert.gd reach without a guess. Offline tool, never shipped.
 *   cc -O2 -o expert_gen dev/expert_gen.c && ./expert_gen <first seed> <boards> > pool.txt
 * One line per board: seed, effort, counts per reason, solution (81), cage letters (81).
 * Logic that finishes a board also proves that its answer is the only one; `count_solutions`
 * proves it a second time by plain search, without any of the reasons.
 */
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define FULL 511
#define POP(x) __builtin_popcount(x)
#define LOW(x) (__builtin_ctz(x) + 1)

enum { PLACE, SUM45, SETS, INNIES, LOCKED, POINTING, GROUPS, KINDS };

typedef struct { int n, cell[81][9], size[81], sum[81], of[81]; } Cages;
typedef struct { int v[81], c[81], left, count[KINDS]; } Board;

static uint64_t rng_state;
static uint32_t rnd(uint32_t n) {
    rng_state ^= rng_state << 13; rng_state ^= rng_state >> 7; rng_state ^= rng_state << 17;
    return (uint32_t)((rng_state >> 16) % n);
}

static int unit[27][9], peers[81][20], units_of[81][3];
static void init(void) {
    for (int i = 0; i < 81; i++) {
        int r = i / 9, c = i % 9, b = r / 3 * 3 + c / 3;
        unit[r][c] = i; unit[9 + c][r] = i; unit[18 + b][r % 3 * 3 + c % 3] = i;
        units_of[i][0] = r; units_of[i][1] = 9 + c; units_of[i][2] = 18 + b;
    }
    for (int i = 0; i < 81; i++) {
        int k = 0;
        for (int j = 0; j < 81; j++) {
            if (j == i) continue;
            for (int u = 0; u < 3; u++) if (units_of[i][u] == units_of[j][u]) { peers[i][k++] = j; break; }
        }
    }
}

/* ---- dealing ---- */
static int fill_grid(int *g, int i) {
    if (i == 81) return 1;
    int used = 0, order[9];
    for (int k = 0; k < 20; k++) if (g[peers[i][k]]) used |= 1 << (g[peers[i][k]] - 1);
    for (int k = 0; k < 9; k++) order[k] = k + 1;
    for (int k = 8; k > 0; k--) { int j = rnd(k + 1), t = order[k]; order[k] = order[j]; order[j] = t; }
    for (int k = 0; k < 9; k++) {
        if (used & 1 << (order[k] - 1)) continue;
        g[i] = order[k];
        if (fill_grid(g, i + 1)) return 1;
        g[i] = 0;
    }
    return 0;
}

static int around(int c, int *out) {
    int n = 0;
    if (c >= 9) out[n++] = c - 9;
    if (c < 72) out[n++] = c + 9;
    if (c % 9) out[n++] = c - 1;
    if (c % 9 < 8) out[n++] = c + 1;
    return n;
}

static int pick_size(void) { int r = rnd(100); return r < 24 ? 2 : r < 64 ? 3 : r < 90 ? 4 : 5; }

/* Grows cages over every square whose owner is -1. */
static void grow(const int *sol, int *of, int *next) {
    int order[81], n = 0, near[4];
    for (int i = 0; i < 81; i++) if (of[i] < 0) order[n++] = i;
    for (int k = n - 1; k > 0; k--) { int j = rnd(k + 1), t = order[k]; order[k] = order[j]; order[j] = t; }
    for (int k = 0; k < n; k++) {
        if (of[order[k]] >= 0) continue;
        int id = (*next)++, cells[5], m = 1, seen = 1 << (sol[order[k]] - 1), want = pick_size();
        cells[0] = order[k]; of[order[k]] = id;
        while (m < want) {
            int front[20], f = 0;
            for (int a = 0; a < m; a++) {
                int q = around(cells[a], near);
                for (int b = 0; b < q; b++) if (of[near[b]] < 0 && !(seen & 1 << (sol[near[b]] - 1))) front[f++] = near[b];
            }
            if (!f) break;
            int c = front[rnd(f)];
            of[c] = id; cells[m++] = c; seen |= 1 << (sol[c] - 1);
        }
    }
    /* A single square would be a number given away: fold it into a neighbor. */
    for (int k = 0; k < n; k++) {
        int c = order[k], size = 0, q, best[4], b = 0;
        for (int i = 0; i < 81; i++) size += of[i] == of[c];
        if (size > 1) continue;
        q = around(c, near);
        for (int a = 0; a < q; a++) {
            int o = of[near[a]], m = 0, clash = 0;
            for (int i = 0; i < 81; i++) if (of[i] == o) { m++; clash |= sol[i] == sol[c]; }
            if (m < 5 && !clash) best[b++] = o;
        }
        if (b) of[c] = best[rnd(b)];
    }
}

static int build(const int *sol, const int *of, Cages *g) {
    int map[2000], singles = 0;
    memset(map, -1, sizeof map); g->n = 0;
    for (int i = 0; i < 81; i++) {
        if (map[of[i]] < 0) { map[of[i]] = g->n; g->size[g->n] = 0; g->sum[g->n] = 0; g->n++; }
        int k = map[of[i]];
        g->of[i] = k; g->cell[k][g->size[k]++] = i; g->sum[k] += sol[i];
    }
    for (int k = 0; k < g->n; k++) singles += g->size[k] == 1;
    return singles;
}

/* ---- the reasons ---- */
static void put(Board *b, int i, int d) {
    b->v[i] = d; b->c[i] = 0; b->left--;
    for (int k = 0; k < 20; k++) b->c[peers[i][k]] &= ~(1 << (d - 1));
}
static int place(Board *b, const Cages *g, int i, int d) {
    put(b, i, d);
    for (int k = 0; k < g->size[g->of[i]]; k++) b->c[g->cell[g->of[i]][k]] &= ~(1 << (d - 1));
    return 1;
}

/* Which numbers each open square of a group can take in some full assignment. */
static int walk(const int *cand, int n, int at, int left, int used, int *can, int *must) {
    int ok = 0;
    if (at == n) { if (left) return 0; *must &= used; return 1; }
    for (int m = cand[at] & ~used; m; m &= m - 1) {
        int d = LOW(m);
        if (d > left) break;
        if (walk(cand, n, at + 1, left - d, used | 1 << (d - 1), can, must)) { can[at] |= 1 << (d - 1); ok = 1; }
    }
    return ok;
}

static int fit(Board *b, const int *cells, int n, int sum, int *must) {
    int cand[9], can[9] = {0}, hit = 0;
    for (int k = 0; k < n; k++) cand[k] = b->c[cells[k]];
    *must = FULL;
    if (!walk(cand, n, 0, sum, 0, can, must)) return -1;
    for (int k = 0; k < n; k++) if (can[k] != cand[k]) { b->c[cells[k]] = can[k]; hit = 1; }
    return hit;
}

static int open_of(const Board *b, const Cages *g, int k, int *cells, int *sum) {
    int n = 0; *sum = g->sum[k];
    for (int a = 0; a < g->size[k]; a++) { int c = g->cell[k][a]; if (b->v[c]) *sum -= b->v[c]; else cells[n++] = c; }
    return n;
}

static int singles(Board *b, const Cages *g) {
    int cells[9], sum;
    for (int i = 0; i < 81; i++) if (!b->v[i] && POP(b->c[i]) == 1) return place(b, g, i, LOW(b->c[i]));
    for (int u = 0; u < 27; u++) for (int d = 0; d < 9; d++) {
        int n = 0, at = 0;
        for (int k = 0; k < 9; k++) if (b->c[unit[u][k]] >> d & 1) { n++; at = unit[u][k]; }
        if (n == 1) return place(b, g, at, d + 1);
    }
    for (int k = 0; k < g->n; k++) if (open_of(b, g, k, cells, &sum) == 1) return place(b, g, cells[0], sum);
    return 0;
}

/* Whole cages inside a unit leave a few squares over (inside), or cages stick out by one square. */
static int rule45(Board *b, const Cages *g, int single) {
    for (int u = 0; u < 27; u++) {
        int in = 0, over = 0, cells[9], n = 0, out[60], m = 0, outsum = 0, seen[81] = {0}, must;
        for (int k = 0; k < 9; k++) {
            int c = unit[u][k], q = g->of[c], whole = 1;
            for (int a = 0; a < g->size[q]; a++) {
                int x = g->cell[q][a];
                if (units_of[x][0] != u && units_of[x][1] != u && units_of[x][2] != u) whole = 0;
            }
            if (!seen[q]) {
                seen[q] = 1; over += g->sum[q];
                if (whole) in += g->sum[q];
                else for (int a = 0; a < g->size[q]; a++) {
                    int x = g->cell[q][a];
                    if (units_of[x][0] == u || units_of[x][1] == u || units_of[x][2] == u) continue;
                    if (b->v[x]) outsum += b->v[x]; else out[m++] = x;
                }
            }
            if (!whole) { if (b->v[c]) in += b->v[c]; else cells[n++] = c; }
        }
        if (single) {
            if (n == 1) return place(b, g, cells[0], 45 - in);
            if (m == 1) return place(b, g, out[0], over - 45 - outsum);
        } else if (n >= 2 && n <= 4 && fit(b, cells, n, 45 - in, &must) == 1) return 1;
    }
    return 0;
}

static int sets(Board *b, const Cages *g) {
    int cells[9], sum, must;
    for (int k = 0; k < g->n; k++) { int n = open_of(b, g, k, cells, &sum); if (n > 1 && fit(b, cells, n, sum, &must) == 1) return 1; }
    return 0;
}

static int clear_rest(Board *b, int u, const int *keep, int n, int mask) {
    int hit = 0;
    for (int k = 0; k < 9; k++) {
        int c = unit[u][k], skip = 0;
        for (int a = 0; a < n; a++) skip |= keep[a] == c;
        if (!skip && b->c[c] & mask) { b->c[c] &= ~mask; hit = 1; }
    }
    return hit;
}

static int locked(Board *b, const Cages *g) {
    int cells[9], sum, must;
    for (int k = 0; k < g->n; k++) {
        int n = open_of(b, g, k, cells, &sum);
        if (n < 2 || fit(b, cells, n, sum, &must) < 0) continue;
        for (int u = 0; u < 3; u++) {
            int same = 1;
            for (int a = 1; a < n; a++) same &= units_of[cells[a]][u] == units_of[cells[0]][u];
            if (same && must && clear_rest(b, units_of[cells[0]][u], cells, n, must)) return 1;
        }
    }
    return 0;
}

static int pointing(Board *b) {
    for (int u = 0; u < 27; u++) for (int d = 0; d < 9; d++) {
        int cells[9], n = 0;
        for (int k = 0; k < 9; k++) if (b->c[unit[u][k]] >> d & 1) cells[n++] = unit[u][k];
        if (n < 2 || n > 3) continue;
        for (int w = 0; w < 3; w++) {
            int v = units_of[cells[0]][w], same = v != u;
            for (int a = 1; a < n; a++) same &= units_of[cells[a]][w] == v;
            if (same && clear_rest(b, v, cells, n, 1 << d)) return 1;
        }
    }
    return 0;
}

static int groups(Board *b) {
    for (int size = 2; size <= 3; size++) for (int u = 0; u < 27; u++) {
        int cells[9], n = 0;
        for (int k = 0; k < 9; k++) if (b->c[unit[u][k]] && POP(b->c[unit[u][k]]) <= size) cells[n++] = unit[u][k];
        for (int x = 0; x < n; x++) for (int y = x + 1; y < n; y++) {
            int pair[3] = {cells[x], cells[y], 0}, m = b->c[cells[x]] | b->c[cells[y]];
            if (size == 2) { if (POP(m) == 2 && clear_rest(b, u, pair, 2, m)) return 1; continue; }
            for (int z = y + 1; z < n; z++) {
                pair[2] = cells[z];
                if (POP(m | b->c[cells[z]]) == 3 && clear_rest(b, u, pair, 3, m | b->c[cells[z]])) return 1;
            }
        }
    }
    return 0;
}

static void solve(const Cages *g, Board *b, int with45) {
    memset(b, 0, sizeof *b); b->left = 81;
    for (int i = 0; i < 81; i++) b->c[i] = FULL;
    while (b->left) {
        int kind;
        if (singles(b, g)) kind = PLACE;
        else if (with45 && rule45(b, g, 1)) kind = SUM45;
        else if (sets(b, g)) kind = SETS;
        else if (with45 && rule45(b, g, 0)) kind = INNIES;
        else if (locked(b, g)) kind = LOCKED;
        else if (pointing(b)) kind = POINTING;
        else if (groups(b)) kind = GROUPS;
        else break;
        b->count[kind]++;
    }
}

/* ---- plain search, sharing nothing with the reasons ---- */
static long nodes;
static int count_solutions(const Cages *g, int *v, int *row, int *col, int *box, int *used, int *rem, int *open) {
    int best = -1, bm = 0, bn = 10, total = 0;
    if (++nodes > 20000000) return 9;
    for (int i = 0; i < 81 && bn > 1; i++) {
        if (v[i]) continue;
        int k = g->of[i], m = FULL & ~(row[i / 9] | col[i % 9] | box[i / 27 * 3 + i % 9 / 3] | used[k]), keep = 0;
        for (int t = m; t; t &= t - 1) {
            int d = LOW(t), r = rem[k] - d, o = open[k] - 1, lo = 0, hi = 0, n = 0, f = FULL & ~(used[k] | 1 << (d - 1));
            for (int e = 1; e <= 9 && n < o; e++) if (f >> (e - 1) & 1) { lo += e; n++; }
            n = 0;
            for (int e = 9; e >= 1 && n < o; e--) if (f >> (e - 1) & 1) { hi += e; n++; }
            if (r >= lo && r <= hi) keep |= 1 << (d - 1);
        }
        if (POP(keep) < bn) { bn = POP(keep); bm = keep; best = i; }
    }
    if (best < 0) return 1;
    int k = g->of[best], r = best / 9, c = best % 9, x = r / 3 * 3 + c / 3;
    for (; bm && total < 2; bm &= bm - 1) {
        int d = LOW(bm), bit = 1 << (d - 1);
        v[best] = d; row[r] |= bit; col[c] |= bit; box[x] |= bit; used[k] |= bit; rem[k] -= d; open[k]--;
        total += count_solutions(g, v, row, col, box, used, rem, open);
        v[best] = 0; row[r] ^= bit; col[c] ^= bit; box[x] ^= bit; used[k] ^= bit; rem[k] += d; open[k]++;
    }
    return total;
}

int main(int argc, char **argv) {
    int first = argc > 1 ? atoi(argv[1]) : 1, want = argc > 2 ? atoi(argv[2]) : 10;
    init();
    for (int seed = first; seed < first + want; seed++) {
        int sol[81] = {0}, of[81], next = 0, bad;
        Cages g, q; Board b, t;
        rng_state = 0x9E3779B97F4A7C15ull * (uint64_t)(seed + 77); for (int i = 0; i < 9; i++) rnd(2);
        fill_grid(sol, 0);
        for (int i = 0; i < 81; i++) of[i] = -1;
        grow(sol, of, &next); bad = build(sol, of, &g); solve(&g, &b, 1);
        /* Re-deal two neighboring cages around an open square while that does not make it worse. */
        for (int round = 0; round < 6000 && (b.left || bad); round++) {
            int try[81], c, near[4], other, k, tb, renum = 1000;
            memcpy(try, of, sizeof of);
            do c = rnd(81); while (b.left && b.v[c]);
            if (!b.left) for (int i = 0; i < 81; i++) if (g.size[g.of[i]] == 1) c = i;
            k = around(c, near); other = of[near[rnd(k)]]; k = of[c];
            for (int i = 0; i < 81; i++) if (try[i] == k || try[i] == other) try[i] = -1;
            grow(sol, try, &renum);
            tb = build(sol, try, &q); solve(&q, &t, 1);
            if (t.left + 6 * tb <= b.left + 6 * bad) {
                int map[2000], n = 0; memset(map, -1, sizeof map);
                for (int i = 0; i < 81; i++) { if (map[try[i]] < 0) map[try[i]] = n++; of[i] = map[try[i]]; }
                g = q; b = t; bad = tb;
            }
        }
        if (b.left || bad) { fprintf(stderr, "seed %d: %d open, %d single\n", seed, b.left, bad); continue; }
        /* A Killer Sudoku for experts needs the rule of 45; boards that do without are dropped. */
        solve(&g, &t, 0);
        if (!t.left) { fprintf(stderr, "seed %d: does without 45\n", seed); continue; }
        int v[81] = {0}, row[9] = {0}, col[9] = {0}, box[9] = {0}, used[81] = {0}, rem[81], open[81];
        memcpy(rem, g.sum, sizeof rem); memcpy(open, g.size, sizeof open); nodes = 0;
        int answers = count_solutions(&g, v, row, col, box, used, rem, open);
        if (answers != 1 || memcmp(sol, b.v, sizeof sol)) { fprintf(stderr, "seed %d: %d answers\n", seed, answers); continue; }
        int effort = 3 * b.count[SUM45] + 2 * b.count[SETS] + 5 * b.count[INNIES] + 5 * b.count[LOCKED] + 6 * b.count[POINTING] + 8 * b.count[GROUPS];
        printf("%d %d", seed, effort);
        for (int i = 0; i < KINDS; i++) printf(" %d", b.count[i]);
        printf(" ");
        for (int i = 0; i < 81; i++) printf("%d", sol[i]);
        printf(" ");
        for (int i = 0; i < 81; i++) putchar(g.of[i] < 26 ? 'a' + g.of[i] : 'A' + g.of[i] - 26);
        printf("\n"); fflush(stdout);
    }
    return 0;
}
