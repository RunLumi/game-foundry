// Boards for Numberlink Paths 1.1.0 (tram lines): every square is used, one solution each.
// Three parts: a random cover of the grid by lines, an exact count of solutions (frontier
// dynamic programming, stops at two), and the same reasons the game's hints give (hints.gd).
// A board is kept only when those reasons alone finish it, so no board needs a guess.
// Build: clang++ -O2 -std=c++17 -o nl numberlink_books.cpp
// Use:   nl <width> <height> <wanted> <least level> <most level> <least hard steps> <most hard steps> <seed> <seconds>
// Prints: w h level hard-steps lines, each line "start:directions" (0 up, 1 right, 2 down, 3 left).
#include <algorithm>
#include <array>
#include <chrono>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <random>
#include <set>
#include <string>
#include <unordered_map>
#include <vector>
using namespace std;
typedef vector<vector<int>> Cover;
int W, H;
mt19937 rng;
int roll(int n) { return (int)(rng() % n); }
int step(int c, int d) {
    int x = c % W, y = c / W;
    if (d == 0) return y ? c - W : -1;
    if (d == 1) return x + 1 < W ? c + 1 : -1;
    if (d == 2) return y + 1 < H ? c + W : -1;
    return x ? c - 1 : -1;
}
bool nextTo(int a, int b) { for (int d = 0; d < 4; d++) if (step(a, d) == b) return true; return false; }

// ---- exact count of solutions, at most 2
struct Key { array<signed char, 12> v; bool operator==(const Key& o) const { return v == o.v; } };
struct Hash { size_t operator()(const Key& k) const { size_t h = 1469598103934665603ull; for (auto c : k.v) h = (h ^ (unsigned char)c) * 1099511628211ull; return h; } };
void tidy(Key& k) {  // open ends without a stop are numbered from 64 in order
    int names[128]; memset(names, 0, sizeof names); int n = 64;
    for (auto& c : k.v) if (c >= 64) { if (!names[(int)c]) names[(int)c] = n++; c = names[(int)c]; }
}
int countSolutions(const vector<int>& stop) {  // stop[c] = line + 1, or 0
    unordered_map<Key, int, Hash> now, then;
    Key e; e.v.fill(0); now[e] = 1;  // v[0..W-1] from above, v[W] from the left
    for (int c = 0; c < W * H; c++) {
        int x = c % W, y = c / W; then.clear();
        for (auto& it : now) {
            Key k = it.first; int n = it.second;
            if (x == 0) { if (k.v[W]) continue; }
            int up = k.v[x], left = k.v[W]; k.v[x] = 0; k.v[W] = 0;
            bool right = x + 1 < W, down = y + 1 < H;
            auto put = [&](Key q) { tidy(q); int& t = then[q]; t = min(2, t + n); };
            auto turn = [&](Key& q, int from, int to) { for (auto& v : q.v) if (v == from) { v = to; return; } };
            if (stop[c]) {
                if (up && left) continue;
                int in = up ? up : left;
                if (in) { if (in < 64) { if (in == stop[c]) put(k); } else { turn(k, in, stop[c]); put(k); } }
                else { if (right) { Key q = k; q.v[W] = stop[c]; put(q); } if (down) { Key q = k; q.v[x] = stop[c]; put(q); } }
            } else if (up && left) {
                if (up < 64 && left < 64) { if (up == left) put(k); }
                else if (up < 64) { turn(k, left, up); put(k); }
                else if (left < 64) { turn(k, up, left); put(k); }
                else if (up != left) { turn(k, up, left); put(k); }
            } else if (up || left) {
                int in = up ? up : left;
                if (right) { Key q = k; q.v[W] = in; put(q); }
                if (down) { Key q = k; q.v[x] = in; put(q); }
            } else if (right && down) { Key q = k; q.v[W] = 120; q.v[x] = 120; put(q); }
        }
        swap(now, then);
        if (now.size() > 400000) return 2;
    }
    auto it = now.find(e); return it == now.end() ? 0 : it->second;
}

// ---- the reasons of hints.gd
struct State { vector<int> at; vector<array<int, 2>> head; vector<char> done; };
bool usable(const State& s, int c) { if (s.at[c] < 0) return true; int k = s.at[c]; return !s.done[k] && (s.head[k][0] == c || s.head[k][1] == c); }
int moves(const State& s, int k, int e, int out[4]) {
    int n = 0; for (int d = 0; d < 4; d++) { int q = step(s.head[k][e], d); if (q >= 0 && (s.at[q] < 0 || q == s.head[k][1 - e])) out[n++] = q; } return n;
}
void go(State& s, int k, int e, int to) { if (to == s.head[k][1 - e]) s.done[k] = 1; else { s.at[to] = k; s.head[k][e] = to; } }
bool broken(const State& s) {
    int out[4], N = W * H;
    for (size_t k = 0; k < s.head.size(); k++) if (!s.done[k]) for (int e = 0; e < 2; e++) if (!moves(s, k, e, out)) return true;
    vector<int> room(N, -1); int rooms = 0;
    for (int c = 0; c < N; c++) if (s.at[c] < 0) {
        int n = 0, heads[4];  int h = 0;
        for (int d = 0; d < 4; d++) { int q = step(c, d); if (q >= 0 && usable(s, q)) { n++; if (s.at[q] >= 0) heads[h++] = s.at[q]; } }
        if (n < 2 || (n == 2 && h == 2 && heads[0] != heads[1])) return true;
        if (room[c] < 0) { vector<int> todo{c}; room[c] = rooms; while (!todo.empty()) { int p = todo.back(); todo.pop_back(); for (int d = 0; d < 4; d++) { int q = step(p, d); if (q >= 0 && s.at[q] < 0 && room[q] < 0) { room[q] = rooms; todo.push_back(q); } } } rooms++; }
    }
    vector<char> served(rooms, 0);
    for (size_t k = 0; k < s.head.size(); k++) if (!s.done[k]) {
        bool ok = nextTo(s.head[k][0], s.head[k][1]);
        for (int a = 0; a < 4; a++) { int p = step(s.head[k][0], a); if (p < 0 || s.at[p] >= 0) continue; for (int b = 0; b < 4; b++) { int q = step(s.head[k][1], b); if (q >= 0 && s.at[q] < 0 && room[q] == room[p]) { ok = true; served[room[p]] = 1; } } }
        if (!ok) return true;
    }
    for (char v : served) if (!v) return true;
    return false;
}
const int AHEAD = 12;
bool fails(State s, int k, int e, int to, bool ahead) {
    go(s, k, e, to); if (broken(s)) return true; if (!ahead) return false;
    int out[4];
    for (int n = 0; n < AHEAD; n++) {
        bool moved = false;
        for (size_t j = 0; j < s.head.size() && !moved; j++) if (!s.done[j]) for (int f = 0; f < 2 && !moved; f++) if (moves(s, j, f, out) == 1) { go(s, j, f, out[0]); moved = true; }
        if (!moved) return false;
        if (broken(s)) return true;
    }
    return false;
}
// level 0..2 and how many steps needed the highest; -1 when the reasons run out
pair<int, int> grade(const Cover& c) {
    State s; s.at.assign(W * H, -1); int K = c.size();
    for (int k = 0; k < K; k++) { s.at[c[k][0]] = k; s.at[c[k].back()] = k; s.head.push_back({c[k][0], c[k].back()}); s.done.push_back(0); }
    int top = 0, n[3] = {0, 0, 0}, out[4];
    while (true) {
        bool all = true; for (char d : s.done) all = all && d;
        if (all) return {top, n[2] ? n[2] : n[1]};
        int found = -1, fk = 0, fe = 0, to = 0;
        for (int lv = 0; lv < 3 && found < 0; lv++) for (int k = 0; k < K && found < 0; k++) if (!s.done[k]) for (int e = 0; e < 2 && found < 0; e++) {
            int m = moves(s, k, e, out); if (!m) return {-1, 0};
            if (lv == 0) { if (m == 1) { found = 0; fk = k; fe = e; to = out[0]; } continue; }
            if (m == 1) continue;
            int good = 0, last = 0; for (int i = 0; i < m && good < 2; i++) if (!fails(s, k, e, out[i], lv == 2)) { good++; last = out[i]; }
            if (good == 1) { found = lv; fk = k; fe = e; to = last; }
        }
        if (found < 0) return {-1, 0};
        top = max(top, found); n[found]++; go(s, fk, fe, to);
    }
}

// ---- random covers
Cover cover() {
    Cover c; bool rows = roll(2);
    if (rows) for (int y = 0; y < H; y++) { vector<int> p; for (int x = 0; x < W; x++) p.push_back(y * W + x); c.push_back(p); }
    else for (int x = 0; x < W; x++) { vector<int> p; for (int y = 0; y < H; y++) p.push_back(y * W + x); c.push_back(p); }
    vector<int> at(W * H); for (size_t k = 0; k < c.size(); k++) for (int q : c[k]) at[q] = k;
    for (int t = 0; t < W * H * 120; t++) {
        int a = roll(c.size()); if (roll(2)) reverse(c[a].begin(), c[a].end());
        int q = step(c[a].back(), roll(4)); if (q < 0) continue; int b = at[q]; if (b == a || c[b].size() < 4) continue;
        if (q != c[b][0] && q != c[b].back()) continue;
        int touch = 0; for (int d = 0; d < 4; d++) { int r = step(q, d); if (r >= 0 && at[r] == a) touch++; } if (touch != 1) continue;
        if (q == c[b][0]) c[b].erase(c[b].begin()); else c[b].pop_back();
        c[a].push_back(q); at[q] = a;
    }
    return c;
}
string shape(const Cover& c, int turn) {  // the stops, in one of eight views
    string s(W * H, '.'); int w = turn & 1 ? H : W; vector<pair<int, int>> ends;
    auto map = [&](int p) { int x = p % W, y = p / W; if (turn & 2) x = W - 1 - x; if (turn & 4) y = H - 1 - y; return turn & 1 ? x * w + y : y * w + x; };
    for (auto& p : c) { int a = map(p[0]), b = map(p.back()); ends.push_back({min(a, b), max(a, b)}); }
    sort(ends.begin(), ends.end()); string r = to_string(w) + ":"; for (auto& e : ends) r += to_string(e.first) + "-" + to_string(e.second) + ","; return r;
}
int main(int n, char** a) {
    W = atoi(a[1]); H = atoi(a[2]); int want = atoi(a[3]), lo = atoi(a[4]), hi = atoi(a[5]), few = atoi(a[6]), many = atoi(a[7]); rng.seed(atoi(a[8])); double limit = atof(a[9]);
    auto t0 = chrono::steady_clock::now(); set<string> seen; long tried = 0, one = 0, solved = 0; int kept = 0; int hist[3] = {0, 0, 0};
    while (kept < want && chrono::duration<double>(chrono::steady_clock::now() - t0).count() < limit) {
        Cover c = cover(); tried++; bool dull = false; int longest = 0;
        for (auto& p : c) { dull = dull || nextTo(p[0], p.back()); longest = max(longest, (int)p.size()); }
        if (dull || longest * 5 > W * H * 2) continue;
        sort(c.begin(), c.end(), [](const vector<int>& p, const vector<int>& q) { return min(p[0], p.back()) < min(q[0], q.back()); });
        for (auto& p : c) if (p[0] > p.back()) reverse(p.begin(), p.end());
        auto g = grade(c); if (g.first < 0) continue; solved++; hist[g.first]++;
        if (g.first < lo || g.first > hi || g.second < few || g.second > many) continue;
        vector<int> stop(W * H, 0); for (size_t k = 0; k < c.size(); k++) stop[c[k][0]] = stop[c[k].back()] = k + 1;
        if (countSolutions(stop) != 1) continue; one++;
        string best; for (int t = 0; t < 8; t++) { string s = shape(c, t); if (best.empty() || s < best) best = s; }
        if (!seen.insert(best).second) continue;
        printf("%d %d %d %d ", W, H, g.first, g.second);
        for (size_t k = 0; k < c.size(); k++) { printf("%s%d:", k ? ";" : "", c[k][0]); for (size_t i = 1; i < c[k].size(); i++) for (int d = 0; d < 4; d++) if (step(c[k][i - 1], d) == c[k][i]) putchar('0' + d); }
        putchar('\n'); kept++;
    }
    fprintf(stderr, "%dx%d tried %ld, finished by reasons %ld (levels %d %d %d), one solution %ld, kept %d\n", W, H, tried, solved, hist[0], hist[1], hist[2], one, kept);
}
