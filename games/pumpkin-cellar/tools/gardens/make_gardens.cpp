// Makes the gardens of Pumpkin Cellar. See make_gardens.sh and ../../DESIGN.md.
// A garden is at most 7 wide and 9 tall, so a set of squares fits in one 63-bit number (bit = y * 7 + x).
// For a random shape with random hatches the whole space of positions is searched backwards (pulling pumpkins away
// from the hatches), so the number of pushes of every start is exact. The start that changes most often between
// pumpkins is kept. Floor that the solution does not need becomes hedge, as long as the garden stays as long.
#include <algorithm>
#include <array>
#include <atomic>
#include <chrono>
#include <cstdint>
#include <cstdio>
#include <mutex>
#include <random>
#include <set>
#include <string>
#include <thread>
#include <unordered_map>
#include <vector>
using u64 = uint64_t;
static const int W = 7, H = 9;
static const u64 ALL = (1ULL << 63) - 1;
static u64 column(int x) { u64 m = 0; for (int y = 0; y < H; y++) m |= 1ULL << (y * W + x); return m; }
static const u64 LEFT = column(0), RIGHT = column(6);
// 0 right, 1 down, 2 left, 3 up
static inline u64 go(u64 s, int d) {
  switch (d) { case 0: return (s & ~RIGHT) << 1; case 1: return (s << W) & ALL; case 2: return (s & ~LEFT) >> 1; default: return s >> W; }
}
static inline int back(int d) { return (d + 2) % 4; }
static u64 flood(u64 from, u64 free) {
  u64 r = from & free;
  for (;;) { u64 n = (r | go(r, 0) | go(r, 1) | go(r, 2) | go(r, 3)) & free; if (n == r) return r; r = n; }
}
struct Push { int8_t at, dir; };
struct Garden { u64 floor, goals, boxes, man; int pushes, turns, space, parts; std::string key; };

// Squares from which a single pumpkin can still reach a hatch.
static u64 living(u64 floor, u64 goals) {
  u64 live = goals;
  for (;;) {
    u64 n = live;
    for (int d = 0; d < 4; d++) n |= go(go(go(live, d) & floor, d) & floor, back(d));  // pulled by d, with room for the badger
    if (n == live) return live;
    live = n;
  }
}

// Every position that can be reached from the start, up to `cap`; the fewest pushes to the end, or -1.
static int forwards(u64 floor, u64 goals, u64 boxes, u64 man, int cap, int& space, std::vector<Push>* way) {
  u64 live = living(floor, goals);
  struct Node { u64 boxes, man; int from, far; Push p; };
  std::vector<Node> q{{boxes, man, -1, 0, {0, 0}}};
  std::unordered_map<u64, u64> seen;
  seen[boxes] = flood(man, floor & ~boxes);
  int found = boxes == goals ? 0 : -1, end = 0;
  for (size_t i = 0; i < q.size(); i++) {
    if ((int)q.size() > cap) { space = cap + 1; return found; }
    Node n = q[i];
    u64 reach = flood(n.man, floor & ~n.boxes);
    for (int d = 0; d < 4; d++) {
      u64 c = go(reach, d) & n.boxes & go(live & ~n.boxes, back(d));
      while (c) {
        u64 b = c & -c; c ^= b;
        u64 nb = (n.boxes ^ b) | go(b, d);
        auto it = seen.find(nb);
        if (it != seen.end() && (it->second & b)) continue;
        seen[nb] |= flood(b, floor & ~nb);
        q.push_back({nb, b, (int)i, n.far + 1, {(int8_t)__builtin_ctzll(b), (int8_t)d}});
        if (nb == goals && found < 0) { found = n.far + 1; end = (int)q.size() - 1; }
      }
    }
  }
  space = (int)q.size();
  if (way && found > 0) { for (int i = end; q[i].from >= 0; i = q[i].from) way->push_back(q[i].p); std::reverse(way->begin(), way->end()); }
  return found;
}

// How often the solution goes on with another pumpkin.
static int changes(const std::vector<Push>& way) {
  int n = 0, at = -1;
  for (auto p : way) { if (p.at != at) n++; u64 b = go(1ULL << p.at, p.dir); at = __builtin_ctzll(b); }
  return n;
}

static std::string canon(const Garden& g) {  // the same garden turned or mirrored has the same key
  std::string best;
  for (int t = 0; t < 8; t++) {
    std::vector<std::array<int, 3>> v; int mx = 99, my = 99;
    for (int i = 0; i < 63; i++) if (g.floor >> i & 1) {
      int x = i % W, y = i / W; if (t & 1) x = -x; if (t & 2) y = -y; if (t & 4) std::swap(x, y);
      v.push_back({y, x, (int)(g.goals >> i & 1) * 2 + (int)(g.boxes >> i & 1)}); mx = std::min(mx, x); my = std::min(my, y);
    }
    std::sort(v.begin(), v.end()); std::string s;
    for (auto& c : v) { s += char(40 + c[0] - my); s += char(40 + c[1] - mx); s += char('0' + c[2]); }
    if (best.empty() || s < best) best = s;
  }
  return best;
}

struct Want { int boxes, lo_floor, hi_floor, lo, hi, min_turns, space; };
static const Want WANT[6] = {{2, 9, 18, 3, 12, 2, 600}, {2, 13, 26, 9, 24, 4, 1500}, {3, 16, 28, 14, 30, 5, 5000},
                             {3, 18, 32, 22, 44, 7, 9000}, {4, 20, 33, 24, 50, 9, 16000}, {4, 22, 36, 30, 80, 14, 16000}};

static bool make(std::mt19937_64& r, const Want& w, Garden& out) {
  auto R = [&](int n) { return (int)(r() % n); };
  // 1. a shape: overlapping small patches
  int ww = 5 + R(3), hh = 5 + R(5), want = w.lo_floor + R(w.hi_floor - w.lo_floor + 1);
  u64 box = 0; for (int y = 0; y < hh; y++) for (int x = 0; x < ww; x++) box |= 1ULL << (y * W + x);
  u64 floor = 0; int cx = R(ww), cy = R(hh);
  for (int k = 0; k < 40 && __builtin_popcountll(floor) < want; k++) {
    static const int P[6][2] = {{2, 2}, {3, 2}, {2, 3}, {1, 3}, {3, 1}, {3, 3}};
    const int* p = P[R(6)]; if (k) { int pick = R(__builtin_popcountll(floor)); u64 f = floor; while (pick--) f &= f - 1; int i = __builtin_ctzll(f); cx = i % W; cy = i / W; }
    int ox = cx - R(p[0]), oy = cy - R(p[1]);
    for (int y = 0; y < p[1]; y++) for (int x = 0; x < p[0]; x++) { int X = ox + x, Y = oy + y; if (X >= 0 && Y >= 0 && X < ww && Y < hh) floor |= 1ULL << (Y * W + X); }
  }
  floor &= box;
  int n = __builtin_popcountll(floor); if (n < w.lo_floor || n > w.hi_floor + 3) return false;
  // 2. hatches: half of the time side by side
  u64 goals = 0; bool close = R(2);
  for (int k = 0; k < 60 && __builtin_popcountll(goals) < w.boxes; k++) {
    u64 from = floor & ~goals;
    if (close && goals) from &= go(goals, 0) | go(goals, 1) | go(goals, 2) | go(goals, 3);
    if (!from) return false;
    int pick = R(__builtin_popcountll(from)); while (pick--) from &= from - 1;
    goals |= from & -from;
  }
  if (__builtin_popcountll(goals) != w.boxes) return false;
  // 3. backwards from the end, through every position
  struct Node { u64 boxes, man; int from, far, turns; int8_t last; };
  std::vector<Node> q; std::unordered_map<u64, u64> seen;
  u64 rest = floor & ~goals;
  while (rest) { u64 f = flood(rest & -rest, rest); q.push_back({goals, f & -f, -1, 0, 0, -1}); seen[goals] |= f; rest &= ~f; }
  for (size_t i = 0; i < q.size(); i++) {
    if (q.size() > 90000) return false;
    Node nd = q[i]; u64 free = floor & ~nd.boxes, reach = flood(nd.man, free);
    for (int d = 0; d < 4; d++) {
      u64 c = go(reach, back(d)) & nd.boxes & go(go(free, back(d)), back(d));  // badger on the d side, room behind it
      while (c) {
        u64 b = c & -c; c ^= b; u64 to = go(b, d), nb = (nd.boxes ^ b) | to, man = go(to, d);
        auto it = seen.find(nb); if (it != seen.end() && (it->second & man)) continue;
        u64 f = flood(man, floor & ~nb); seen[nb] |= f;
        int at = __builtin_ctzll(b);
        q.push_back({nb, f & -f, (int)i, nd.far + 1, nd.turns + (at != nd.last), (int8_t)__builtin_ctzll(to)});
      }
    }
  }
  // 4. the start with the most changes between pumpkins
  int best = -1; double top = -1;
  for (size_t i = 0; i < q.size(); i++) {
    const Node& s = q[i];
    if (s.far < w.lo || s.far > w.hi || s.turns < w.min_turns || (s.boxes & goals)) continue;
    double v = s.turns * 4.0 - s.far * 0.45 + (r() % 100) * 0.01;
    if (v > top) { top = v; best = (int)i; }
  }
  if (best < 0) return false;
  Garden g; g.floor = floor; g.goals = goals; g.boxes = q[best].boxes;
  u64 reach = flood(q[best].man, floor & ~g.boxes), stand = reach & ~goals; if (!stand) return false;
  int pick = R(__builtin_popcountll(stand)); while (pick--) stand &= stand - 1;
  g.man = stand & -stand;
  // 5. floor nobody needs becomes hedge
  int space = 0; int len = forwards(g.floor, g.goals, g.boxes, g.man, 60000, space, nullptr); if (len != q[best].far) return false;
  std::vector<int> cells; for (int i = 0; i < 63; i++) if ((g.floor & ~(g.goals | g.boxes | g.man)) >> i & 1) cells.push_back(i);
  std::shuffle(cells.begin(), cells.end(), r);
  for (int i : cells) { u64 f = g.floor & ~(1ULL << i); int sp; if (forwards(f, g.goals, g.boxes, g.man, 60000, sp, nullptr) == len && R(5)) g.floor = f; }
  g.floor = flood(g.man, g.floor);
  std::vector<Push> way; len = forwards(g.floor, g.goals, g.boxes, g.man, 60000, space, &way);
  if (len < w.lo || space > w.space) return false;
  g.pushes = len; g.space = space; g.turns = changes(way);
  if (g.turns < w.min_turns || __builtin_popcountll(g.floor) < w.lo_floor - 2) return false;
  // every pumpkin has to move more than once
  for (int i = 0; i < 63; i++) if (g.goals & g.boxes & (1ULL << i)) return false;
  g.key = canon(g); out = g; return true;
}

static std::vector<std::string> rows(const Garden& g) {
  int x0 = 9, x1 = 0, y0 = 9, y1 = 0;
  for (int i = 0; i < 63; i++) if (g.floor >> i & 1) { x0 = std::min(x0, i % W); x1 = std::max(x1, i % W); y0 = std::min(y0, i / W); y1 = std::max(y1, i / W); }
  std::vector<std::string> v;
  for (int y = y0; y <= y1; y++) { std::string s; for (int x = x0; x <= x1; x++) { int i = y * W + x; u64 b = 1ULL << i; s += !(g.floor & b) ? '#' : g.boxes & b ? 'p' : g.man & b ? 'b' : g.goals & b ? 'o' : '.'; } v.push_back(s); }
  return v;
}

int main(int argc, char** argv) {
  double seconds = argc > 1 ? atof(argv[1]) : 50; int threads = argc > 2 ? atoi(argv[2]) : 6; u64 seed = argc > 3 ? atoll(argv[3]) : 20270101;
  std::vector<Garden> found[6]; std::mutex m; std::vector<std::thread> t; auto t0 = std::chrono::steady_clock::now();
  for (int k = 0; k < threads; k++) t.emplace_back([&, k] {
    std::mt19937_64 r(seed * 1000 + k); int part = k % 6;
    while (std::chrono::duration<double>(std::chrono::steady_clock::now() - t0).count() < seconds) {
      part = (part + 1) % 6; if (part < 2 && r() % 3) continue; Garden g;
      for (int n = 0; n < 40; n++) if (make(r, WANT[part], g)) { std::lock_guard<std::mutex> l(m); found[part].push_back(g); }
    }
  });
  for (auto& x : t) x.join();
  std::set<std::string> used; printf("[\n");
  for (int p = 0; p < 6; p++) {
    auto score = [p](const Garden& g) { return g.turns * 4.0 + g.pushes * (p == 5 ? 0.5 : -0.45) - __builtin_popcountll(g.floor) * 0.15; };
    auto& v = found[p]; std::sort(v.begin(), v.end(), [&](auto& a, auto& b) { return score(a) != score(b) ? score(a) > score(b) : a.key < b.key; });
    std::vector<Garden> keep;
    auto take = [&](const Garden& g) {  // no garden twice, and no two with the same hedges
      Garden bare = g; bare.goals = bare.boxes = 0;
      if (!used.insert(canon(bare)).second) return false;
      keep.push_back(g); return true;
    };
    if (p < 2) {  // an even climb: for each step of effort the garden with the least floor to look at
      std::vector<Garden> w2 = v; auto effort = [](const Garden& g) { return g.turns * 2 + g.pushes; };
      std::sort(w2.begin(), w2.end(), [&](auto& a, auto& b) { int x = effort(a), y = effort(b); return x != y ? x < y : a.key < b.key; });
      int lo = effort(w2.front()), hi = effort(w2.back());
      for (int k = 0; k < 30; k++) {
        double at = lo + (hi - lo) * (p ? 0.10 + 0.9 * k / 29.0 : k / 29.0);
        std::vector<Garden> near; for (auto& g : w2) near.push_back(g);
        std::stable_sort(near.begin(), near.end(), [&](auto& a, auto& b) { return std::abs(effort(a) - at) < std::abs(effort(b) - at); });
        for (auto& g : near) if (take(g)) break;
      }
    } else for (auto& g : v) { if ((int)keep.size() >= 30) break; take(g); }
    std::sort(keep.begin(), keep.end(), [](auto& a, auto& b) { return a.turns * 2 + a.pushes < b.turns * 2 + b.pushes; });
    fprintf(stderr, "part %d: %zu found, %zu kept", p, v.size(), keep.size());
    if (keep.size()) fprintf(stderr, ", pushes %d to %d, turns %d to %d", keep.front().pushes, keep.back().pushes, keep.front().turns, keep.back().turns);
    int big = 0; for (auto& g : keep) big = std::max(big, g.space); fprintf(stderr, ", most positions %d\n", big);
    if (!p && keep.size() > 3) {  // the first three are made by hand and teach one thing each
      keep.erase(keep.begin(), keep.begin() + 3);
      puts("{\"part\":0,\"pushes\":3,\"turns\":1,\"space\":20,\"rows\":[\"b.p..o\"]},");
      puts("{\"part\":0,\"pushes\":3,\"turns\":1,\"space\":20,\"rows\":[\"b....\",\"..p..\",\"....o\"]},");
      puts("{\"part\":0,\"pushes\":3,\"turns\":1,\"space\":20,\"rows\":[\"ob.p.\",\".....\"]},");
    }
    for (size_t i = 0; i < keep.size(); i++) {
      auto v2 = rows(keep[i]); printf("{\"part\":%d,\"pushes\":%d,\"turns\":%d,\"space\":%d,\"rows\":[", p, keep[i].pushes, keep[i].turns, keep[i].space);
      for (size_t j = 0; j < v2.size(); j++) printf("%s\"%s\"", j ? "," : "", v2[j].c_str());
      printf("]}%s\n", p == 5 && i + 1 == keep.size() ? "" : ",");
    }
  }
  printf("]\n");
}
