/* Mind the Piano: room generator and exact solver.
 * usage: rooms <chapter 0..5> <seed> <seconds>   prints one JSON candidate per line.
 *        rooms table w h pillars side goal n kind at kind at ...   writes the hint table of one room:
 *        the number of positions, all keys (32 bit, rising), all distances (8 bit). See guide.gd.
 * A move is one piece slid any distance along free floor, round corners included.
 * For each random room every position that can be reached is listed, and the distance of each
 * to the nearest position with the piano at the door is found by a breadth-first search backwards
 * (moves can be reversed). Distances are therefore exact. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include <time.h>
typedef uint64_t u64;
/* piece kinds; cells as (dx,dy) from the anchor, the top left corner of the bounding box */
enum { PIANO, ONE, WIDE, TALL, WIDE3, TALL3, L0, L1, L2, L3, KINDS };
static const int SZ[KINDS] = {4, 1, 2, 2, 3, 3, 3, 3, 3, 3};
static const int CX[KINDS][4] = {{0,1,0,1},{0},{0,1},{0,0},{0,1,2},{0,0,0},{0,0,1},{0,1,0},{0,1,1},{1,0,1}};
static const int CY[KINDS][4] = {{0,0,1,1},{0},{0,0},{0,1},{0,0,0},{0,1,2},{0,1,1},{0,0,1},{0,0,1},{0,1,1}};
#define CAP 60000
#define MAXP 16
static int W, H, NP, kind[MAXP]; static u64 pillars; static int goal;
static u64 mask[KINDS][64]; static u64 rng;
static uint8_t st[CAP][MAXP]; static u64 hs[CAP]; static int dist_[CAP]; static int n;
#define TS (1 << 18)
static int tab[TS];
static u64 rnd(void) { rng ^= rng << 13; rng ^= rng >> 7; rng ^= rng << 17; return rng; }
static int ri(int a, int b) { return a + (int)(rnd() % (u64)(b - a + 1)); }
static void masks(void) {
	for (int k = 0; k < KINDS; k++) for (int p = 0; p < W * H; p++) {
		u64 m = 0; int ok = 1;
		for (int c = 0; c < SZ[k]; c++) { int x = p % W + CX[k][c], y = p / W + CY[k][c]; if (x >= W || y >= H) { ok = 0; break; } m |= 1ull << (y * W + x); }
		mask[k][p] = ok ? m : 0;
	}
}
static u64 mix(u64 x) { x ^= x >> 30; x *= 0xbf58476d1ce4e5b9ull; x ^= x >> 27; x *= 0x94d049bb133111ebull; return x ^ (x >> 31); }
static u64 hash(const uint8_t *s) { u64 h = 0; for (int i = 0; i < NP; i++) h += mix((u64)(kind[i] * 64 + s[i] + 1) * 0x9E3779B97F4A7C15ull); return h | 1; }
static int find(u64 h, int *slot) { int i = (int)(h >> 20) & (TS - 1); while (tab[i] >= 0) { if (hs[tab[i]] == h) return tab[i]; i = (i + 1) & (TS - 1); } *slot = i; return -1; }
static u64 occ(const uint8_t *s) { u64 o = pillars; for (int i = 0; i < NP; i++) o |= mask[kind[i]][s[i]]; return o; }
/* anchors piece i can reach in one move */
static int reach(const uint8_t *s, int i, int *out) {
	u64 o = occ(s) & ~mask[kind[i]][s[i]]; u64 seen = 1ull << s[i]; int q[64], a = 0, b = 0; q[b++] = s[i];
	while (a < b) { int p = q[a++], x = p % W, y = p / W; int t[4] = {x > 0 ? p - 1 : -1, x < W - 1 ? p + 1 : -1, y > 0 ? p - W : -1, y < H - 1 ? p + W : -1};
		for (int d = 0; d < 4; d++) if (t[d] >= 0 && !(seen >> t[d] & 1) && mask[kind[i]][t[d]] && !(mask[kind[i]][t[d]] & o)) { seen |= 1ull << t[d]; q[b++] = t[d]; } }
	for (int k = 1; k < b; k++) out[k - 1] = q[k];
	return b - 1;
}
static int explore(const uint8_t *s0) {
	memset(tab, -1, sizeof tab); n = 0; int slot; hs[0] = hash(s0); find(hs[0], &slot); tab[slot] = 0; memcpy(st[0], s0, NP); n = 1; int goals = 0;
	for (int a = 0; a < n; a++) { if (st[a][0] == goal) goals++;
		for (int i = 0; i < NP; i++) { int r[64]; int c = reach(st[a], i, r);
			for (int k = 0; k < c; k++) { uint8_t t[MAXP]; memcpy(t, st[a], NP); t[i] = r[k]; u64 h = hash(t); if (find(h, &slot) < 0) { if (n >= CAP) return -1; tab[slot] = n; hs[n] = h; memcpy(st[n++], t, NP); } } } }
	return goals;
}
static int solve(void) { static int q[CAP]; int a = 0, b = 0, last = 0, slot;
	for (int i = 0; i < n; i++) { dist_[i] = st[i][0] == goal ? 0 : -1; if (!dist_[i]) q[b++] = i; }
	while (a < b) { int c = q[a++]; last = dist_[c]; for (int i = 0; i < NP; i++) { int r[64]; int m = reach(st[c], i, r);
		for (int k = 0; k < m; k++) { uint8_t t[MAXP]; memcpy(t, st[c], NP); t[i] = r[k]; int j = find(hash(t), &slot); if (dist_[j] < 0) { dist_[j] = dist_[c] + 1; q[b++] = j; } } } }
	return last; }
static int put(int k, uint8_t *s, u64 *o) { for (int t = 0; t < 60; t++) { int p = ri(0, W * H - 1); if (mask[k][p] && !(mask[k][p] & *o)) { *o |= mask[k][p]; s[NP] = p; kind[NP++] = k; return 1; } } return 0; }
typedef struct { uint32_t key; uint8_t d; } Row;
static int byKey(const void *a, const void *b) { uint32_t x = ((const Row *)a)->key, y = ((const Row *)b)->key; return x < y ? -1 : x > y; }
static uint32_t key(const uint8_t *s) { uint32_t b[64] = {0}, h = 2166136261u; for (int i = 0; i < NP; i++) { uint32_t k = kind[i] + 1; b[s[i]] += b[s[i]] ? k * 16 : k; } for (int i = 0; i < W * H; i++) h = (h ^ b[i]) * 16777619u; return h; }
static int table(char **v) {
	W = atoi(v[2]); H = atoi(v[3]); pillars = strtoull(v[4], 0, 10); goal = atoi(v[6]); NP = atoi(v[7]); uint8_t s[MAXP]; masks();
	for (int i = 0; i < NP; i++) { kind[i] = atoi(v[8 + 2 * i]); s[i] = atoi(v[9 + 2 * i]); }
	if (explore(s) <= 0) { fprintf(stderr, "no way out\n"); return 1; }
	solve(); static Row r[CAP]; uint32_t m = n;
	for (int i = 0; i < n; i++) { r[i].key = key(st[i]); r[i].d = dist_[i]; if (dist_[i] < 0 || dist_[i] > 255) { fprintf(stderr, "distance %d\n", dist_[i]); return 1; } }
	qsort(r, n, sizeof(Row), byKey);
	for (int i = 1; i < n; i++) if (r[i].key == r[i - 1].key) { fprintf(stderr, "two positions share a key\n"); return 1; }
	fwrite(&m, 4, 1, stdout); for (int i = 0; i < n; i++) fwrite(&r[i].key, 4, 1, stdout); for (int i = 0; i < n; i++) fwrite(&r[i].d, 1, 1, stdout);
	return 0;
}
int main(int c, char **v) {
	if (c > 8 && !strcmp(v[1], "table")) return table(v);
	int ch = atoi(v[1]); rng = 0x1234567ull * (atoi(v[2]) + 1) + 977 * (ch + 1); for (int i = 0; i < 20; i++) rnd(); double secs = atof(v[3]); clock_t t0 = clock();
	static const int LO[6] = {2, 8, 10, 12, 18, 38}, HI[6] = {9, 26, 32, 38, 48, 200};
	while ((double)(clock() - t0) / CLOCKS_PER_SEC < secs) {
		pillars = 0; int npil = 0, nl = 0, n3 = 0, gaps = 2;
		switch (ch) { case 0: W = 4; H = 4; gaps = ri(2, 4); break; case 1: W = 4; H = 5; gaps = ri(2, 3); break;
			case 2: W = 5; H = 5; npil = ri(1, 2); gaps = ri(2, 4); break; case 3: W = ri(4, 5); H = 5; nl = ri(1, 3); gaps = ri(2, 4); break;
			case 4: W = 5; H = ri(5, 6); n3 = ri(1, 2); nl = ri(0, 1); npil = ri(0, 1); gaps = ri(3, 4); break; default: W = ri(4, 5); H = ri(5, 6); nl = ri(0, 2); n3 = ri(0, 1); npil = ri(0, 1); gaps = ri(2, 3); }
		masks(); NP = 0; u64 o = 0; uint8_t s[MAXP]; int side = ri(0, 3), gx, gy; /* the door: 0 bottom, 1 right, 2 left, 3 top */
		if (side == 0) { gx = ri(0, W - 2); gy = H - 2; } else if (side == 3) { gx = ri(0, W - 2); gy = 0; } else { gy = ri(0, H - 2); gx = side == 1 ? W - 2 : 0; }
		goal = gy * W + gx;
		for (int i = 0; i < npil; i++) { int p = ri(0, W * H - 1); if (mask[PIANO][goal] >> p & 1) { i--; continue; } pillars |= 1ull << p; } o = pillars;
		if (!put(PIANO, s, &o)) continue; int bad = 0;
		for (int i = 0; i < n3; i++) bad |= !put(ri(WIDE3, TALL3), s, &o); for (int i = 0; i < nl; i++) bad |= !put(ri(L0, L3), s, &o); if (bad) continue;
		int ones = 0, maxones = ri(1, ch == 0 ? 5 : 4);
		for (;;) { int fr = W * H - __builtin_popcountll(o); if (fr <= gaps || NP >= MAXP) break; if (fr - gaps >= 2 && put(ri(WIDE, TALL), s, &o)) continue; if (ones < maxones && put(ONE, s, &o)) ones++; else break; }
		int fr = W * H - __builtin_popcountll(o); if (fr > gaps + 1 || NP >= MAXP) continue;
		int g = explore(s); if (g <= 0 || n < 20) continue; int far = solve(); if (far < LO[ch]) continue;
		int want = far > HI[ch] ? ri(LO[ch], HI[ch]) : (ch >= 4 ? far : ri(LO[ch], far)); int cnt = 0, pick = -1;
		for (int i = 0; i < n; i++) if (dist_[i] == want && (rnd() % ++cnt) == 0) pick = i; if (pick < 0) continue;
		/* one shortest solution, and how many pieces it moves */
		int cur = pick, slot, used = 0, firsts = 0; char sol[4096]; int sl = 0; int gx0 = st[pick][0] % W, gy0 = st[pick][0] / W;
		for (int d = want; d > 0; d--) { int go = -1, gi = 0, gt = 0; for (int i = 0; i < NP; i++) { int r[64], m = reach(st[cur], i, r); for (int k = 0; k < m; k++) { uint8_t t[MAXP]; memcpy(t, st[cur], NP); t[i] = r[k]; int j = find(hash(t), &slot); if (dist_[j] == d - 1) { if (d == want) firsts++; if (go < 0) { go = j; gi = i; gt = r[k]; } } } }
			sl += sprintf(sol + sl, "%s[%d,%d]", sl ? "," : "", st[cur][gi], gt); used |= 1 << gi; cur = go; if (sl > 4000) break; }
		printf("{\"ch\":%d,\"w\":%d,\"h\":%d,\"pillars\":%llu,\"side\":%d,\"goal\":%d,\"min\":%d,\"far\":%d,\"states\":%d,\"firsts\":%d,\"used\":%d,\"np\":%d,\"away\":%d,\"pieces\":[", ch, W, H, pillars, side, goal, want, far, n, firsts, __builtin_popcount(used), NP, abs(gx0 - gx) + abs(gy0 - gy));
		for (int i = 0; i < NP; i++) printf("%s[%d,%d]", i ? "," : "", kind[i], st[pick][i]); printf("],\"sol\":[%s]}\n", sol);
	}
}
