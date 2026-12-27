/* Finds "win in N" positions for Four in a Row Table and proves them.
 *
 * A position is kept when the solid player (to move) can force a win in exactly N of their
 * own moves, exactly one first move does it, neither side has a win on the very next move,
 * and the position came from legal play. Bitboards as in scripts/ai.gd (7 bits a column).
 *
 *   cc -O2 -o gen_puzzles tools/gen_puzzles.c && ./gen_puzzles SEED COUNT2 COUNT3 COUNT4
 * Prints one line each: N quiet traps discs first_move moves(digits 0-6)
 *   quiet  1 when the first move does not itself threaten four (harder to see)
 *   traps  wrong first moves that do threaten four (tempting)
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
typedef uint64_t u64;
#define BOTTOM ((1ULL<<0)|(1ULL<<7)|(1ULL<<14)|(1ULL<<21)|(1ULL<<28)|(1ULL<<35)|(1ULL<<42))
#define FULL (BOTTOM * 63)
static u64 rs;
static uint32_t rnd(void) { rs ^= rs << 13; rs ^= rs >> 7; rs ^= rs << 17; return (uint32_t)(rs >> 32); }
static u64 col(int c) { return 63ULL << (7 * c); }
static u64 bot(int c) { return 1ULL << (7 * c); }
static int open_col(u64 mask, int c) { return !(mask & (1ULL << (7 * c + 5))); }
static u64 cell(u64 mask, int c) { return (mask + bot(c)) & col(c); }
static int align(u64 p) {
	u64 m = p & (p >> 7); if (m & (m >> 14)) return 1;
	m = p & (p >> 6); if (m & (m >> 12)) return 1;
	m = p & (p >> 8); if (m & (m >> 16)) return 1;
	m = p & (p >> 1); return (m & (m >> 2)) != 0;
}
static int wins_now(u64 p, u64 mask) { int c, n = 0; for (c = 0; c < 7; c++) if (open_col(mask, c) && align(p | cell(mask, c))) n++; return n; }
/* Can the owner of p, to move, win within k of their own moves whatever the answer? */
static int forced(u64 p, u64 mask, int k);
/* p has just moved; the other side answers. Still a win within k more moves of p? */
static int holds(u64 p, u64 mask, int k) {
	u64 o = p ^ mask; int c, any = 0;
	if (k < 1 || wins_now(o, mask)) return 0;
	for (c = 0; c < 7; c++) {
		if (!open_col(mask, c)) continue;
		any = 1;
		if (!forced(p, mask | cell(mask, c), k)) return 0;
	}
	return any;
}
static int forced(u64 p, u64 mask, int k) {
	int c;
	if (wins_now(p, mask)) return 1;
	if (k <= 1) return 0;
	for (c = 0; c < 7; c++)
		if (open_col(mask, c) && holds(p | cell(mask, c), mask | cell(mask, c), k - 1)) return 1;
	return 0;
}
static u64 mirror(u64 b) { u64 r = 0; int c; for (c = 0; c < 7; c++) r |= ((b >> (7 * c)) & 127ULL) << (7 * (6 - c)); return r; }
int main(int argc, char **argv) {
	int want[5] = {0, 0, atoi(argv[2]), atoi(argv[3]), atoi(argv[4])}, got[5] = {0}, nseen = 0;
	static u64 seen[4096][2];
	(void)argc; rs = strtoull(argv[1], 0, 10) * 0x9E3779B97F4A7C15ULL + 1;
	while (got[2] < want[2] || got[3] < want[3] || got[4] < want[4]) {
		u64 p[2] = {0, 0}; char mv[43]; int n = 0, len = 7 + rnd() % 20, turn, k, c, i, dup = 0, ok = 1;
		/* solid is p[0]; the opener is chosen so that solid is to move at the end */
		turn = len % 2 ? 1 : 0;
		while (n < len) {
			u64 mask = p[0] | p[1]; int pick = -1, legal[7], nl = 0;
			for (c = 0; c < 7; c++) if (open_col(mask, c)) legal[nl++] = c;
			for (c = 0; c < 7; c++) if (open_col(mask, c) && align(p[turn] | cell(mask, c))) ok = 0;
			if (!ok || !nl) { ok = 0; break; }
			for (c = 0; c < 7; c++) if (open_col(mask, c) && align(p[1 - turn] | cell(mask, c))) pick = c;
			if (pick < 0) { pick = legal[rnd() % nl]; if (rnd() % 2) { int q = legal[rnd() % nl]; if (abs(q - 3) < abs(pick - 3)) pick = q; } }
			p[turn] |= cell(mask, pick); mv[n++] = '0' + pick; turn = 1 - turn;
		}
		if (!ok) continue;
		mv[n] = 0;
		{
			u64 me = p[0], mask = p[0] | p[1]; int first = -1, sols = 0, traps = 0, quiet = 0;
			if (align(p[0]) || align(p[1]) || wins_now(p[0], mask) || wins_now(p[1], mask)) continue;
			for (k = 2; k <= 4; k++) if (forced(me, mask, k)) break;
			if (k > 4 || got[k] >= want[k]) continue;
			for (c = 0; c < 7; c++) {
				u64 b; if (!open_col(mask, c)) continue; b = cell(mask, c);
				if (holds(me | b, mask | b, k - 1)) { sols++; first = c; quiet = !wins_now(me | b, mask | b); }
				else if (wins_now(me | b, mask | b)) traps++;
			}
			if (sols != 1) continue;
			for (i = 0; i < nseen; i++) if ((seen[i][0] == me && seen[i][1] == mask) || (seen[i][0] == mirror(me) && seen[i][1] == mirror(mask))) dup = 1;
			if (dup || nseen >= 4096) continue;
			seen[nseen][0] = me; seen[nseen++][1] = mask; got[k]++;
			printf("%d %d %d %d %d %s\n", k, quiet, traps, n, first, mv);
		}
	}
	return 0;
}
