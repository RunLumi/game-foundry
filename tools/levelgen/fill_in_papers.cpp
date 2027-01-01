// Makes fill-in papers for Daily Fill-In: a grid, a list of words (or numbers), one of them already printed.
// A paper is kept only when it can be finished by the three reasons the game's hints explain, one after another:
//   A  a place takes only one word of the list,
//   B  a word has only one place,
//   C  every other word for a place would leave a crossing place without a word.
// A paper solved that way has exactly one answer. fill_in_papers.py runs this and checks the answer a second way.
//
// c++ -O2 -std=c++17 fill_in_papers.cpp -o fill_in_papers
// fill_in_papers <word file or "numbers"> <seed> <size>:<count> [<size>:<count> ...]   -> one line per paper:
//   size cost steps_a steps_b steps_c starter grid     (rows joined, # is black)
#include <algorithm>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <fstream>
#include <iostream>
#include <map>
#include <random>
#include <set>
#include <string>
#include <vector>
using namespace std;

struct Slot { vector<int> cells; };
struct Cross { int slot, mine, theirs; };
struct Shape { int n; string grid; vector<Slot> slots; vector<vector<Cross>> cross; };

static mt19937 rng;
static int pick(int n) { return uniform_int_distribution<int>(0, n - 1)(rng); }
static vector<string> words[16];
static map<string, int> uses;
static bool numbers = false;
static string digits = "0123456789";  // a number page uses only some of them, so that many numbers look alike

static bool slots_of(Shape &s) {
  int n = s.n;
  s.slots.clear();
  vector<int> across(n * n, -1), down(n * n, -1);
  for (int dir = 0; dir < 2; dir++)
    for (int a = 0; a < n; a++)
      for (int b = 0; b < n;) {
        auto at = [&](int k) { return dir == 0 ? a * n + k : k * n + a; };
        if (s.grid[at(b)] == '#') { b++; continue; }
        int e = b;
        while (e < n && s.grid[at(e)] != '#') e++;
        int len = e - b;
        if (len == 2) return false;
        if (len >= 3) {
          if (len > 9) return false;
          Slot t;
          for (int k = b; k < e; k++) { t.cells.push_back(at(k)); (dir ? down : across)[at(k)] = s.slots.size(); }
          s.slots.push_back(t);
        }
        b = e;
      }
  for (int p = 0; p < n * n; p++) if (s.grid[p] != '#' && across[p] < 0 && down[p] < 0) return false;
  s.cross.assign(s.slots.size(), {});
  for (size_t i = 0; i < s.slots.size(); i++)
    for (size_t k = 0; k < s.slots[i].cells.size(); k++) {
      int p = s.slots[i].cells[k];
      int j = across[p] == (int)i ? down[p] : across[p];
      if (j < 0) continue;
      int t = find(s.slots[j].cells.begin(), s.slots[j].cells.end(), p) - s.slots[j].cells.begin();
      s.cross[i].push_back({j, (int)k, t});
    }
  // one piece, and every place crosses at least two others (one on the smallest page)
  vector<int> seen(s.slots.size(), 0), todo{0};
  if (s.slots.empty()) return false;
  seen[0] = 1;
  while (!todo.empty()) {
    int i = todo.back(); todo.pop_back();
    for (auto &c : s.cross[i]) if (!seen[c.slot]) { seen[c.slot] = 1; todo.push_back(c.slot); }
  }
  for (size_t i = 0; i < s.slots.size(); i++) if (!seen[i] || s.cross[i].size() < (n == 5 ? 1u : 2u)) return false;
  return true;
}

// A newspaper lattice: every second row and column, cut by black squares that look the same upside down.
static bool shape(int n, Shape &s) {
  s.n = n;
  int pr = n == 5 ? 0 : pick(3) == 0, pc = n == 5 ? 0 : pick(3) == 0;
  s.grid.assign(n * n, '.');
  for (int r = 0; r < n; r++) for (int c = 0; c < n; c++) if ((r % 2) != pr && (c % 2) != pc) s.grid[r * n + c] = '#';
  int cuts = n == 5 ? pick(2) : n == 7 ? 1 + pick(3) : n == 9 ? 3 + pick(4) : 6 + pick(5);
  for (int k = 0; k < cuts; k++) {
    int p = pick(n * n);
    s.grid[p] = '#';
    s.grid[n * n - 1 - p] = '#';
  }
  if (!slots_of(s)) return false;
  int want_lo = n == 5 ? 4 : n == 7 ? 8 : n == 9 ? 13 : 20, want_hi = n == 5 ? 6 : n == 7 ? 12 : n == 9 ? 19 : 30;
  if ((int)s.slots.size() < want_lo || (int)s.slots.size() > want_hi) return false;
  map<int, int> by;
  for (auto &t : s.slots) by[t.cells.size()]++;
  int alone = 0, longest = 0, threes = by[3];
  for (auto &b : by) { alone += b.second == 1; longest = max(longest, b.first); }
  if (alone > 1 || longest < (n == 5 ? 5 : 5)) return false;
  return threes * 3 <= (int)s.slots.size();  // not a page of scraps
}

static bool match(const string &w, const string &pat) {
  for (size_t i = 0; i < w.size(); i++) if (pat[i] != '.' && pat[i] != w[i]) return false;
  return true;
}
static string pattern(const Shape &s, const string &g, int i) {
  string out;
  for (int p : s.slots[i].cells) out += g[p];
  return out;
}

static int budget;
static bool fill(const Shape &s, string &g, vector<string> &ans, int cap) {
  if (--budget < 0) return false;
  int best = -1;
  vector<string> opts;
  for (size_t i = 0; i < s.slots.size(); i++) {
    if (!ans[i].empty()) continue;
    string pat = pattern(s, g, i);
    vector<string> f;
    if (numbers) {
      int free = count(pat.begin(), pat.end(), '.');
      int want = 12;
      for (int t = 0; t < want; t++) {
        string w = pat;
        for (size_t k = 0; k < w.size(); k++) if (w[k] == '.') w[k] = digits[pick(digits.size())];
        if (w[0] != '0') f.push_back(w);
        if (!free) break;
      }
    } else {
      for (auto &w : words[pat.size()]) if (match(w, pat) && uses[w] < cap) f.push_back(w);
    }
    f.erase(remove_if(f.begin(), f.end(), [&](const string &w) { return find(ans.begin(), ans.end(), w) != ans.end(); }), f.end());
    if (best < 0 || f.size() < opts.size()) { best = i; opts = f; if (f.empty()) return false; }
    if (numbers && pat.find_first_not_of('.') != string::npos) break;
  }
  if (best < 0) return true;
  shuffle(opts.begin(), opts.end(), rng);
  if (!numbers) stable_sort(opts.begin(), opts.end(), [&](const string &a, const string &b) { return uses[a] < uses[b]; });
  string keep = g;
  int tries = 0;
  for (auto &w : opts) {
    if (++tries > 14) break;
    for (size_t k = 0; k < w.size(); k++) g[s.slots[best].cells[k]] = w[k];
    ans[best] = w;
    if (fill(s, g, ans, cap)) return true;
    ans[best].clear();
    g = keep;
    if (budget < 0) return false;
  }
  return false;
}

struct Grade { bool ok; double cost; int a, b, c; };

// Plays the paper with the three reasons only. Cost: harder reasons cost more, and a step is dearer when few are open.
static Grade solve(const Shape &s, const vector<string> &ans, int starter) {
  int m = s.slots.size();
  vector<string> bank = ans;
  vector<int> put(m, -1), used(m, 0);
  string g(s.n * s.n, '.');
  auto place = [&](int slot, int w) {
    put[slot] = w; used[w] = 1;
    for (size_t k = 0; k < bank[w].size(); k++) g[s.slots[slot].cells[k]] = bank[w][k];
  };
  place(starter, starter);
  Grade out{false, 0, 0, 0, 0};
  for (int left = m - 1; left > 0; left--) {
    vector<vector<int>> fits(m);
    vector<int> places(m, 0), last(m, -1);
    for (int i = 0; i < m; i++) {
      if (put[i] >= 0) continue;
      string pat = pattern(s, g, i);
      for (int w = 0; w < m; w++) if (!used[w] && bank[w].size() == pat.size() && match(bank[w], pat)) { fits[i].push_back(w); places[w]++; last[w] = i; }
    }
    set<pair<int, int>> easy, other;
    for (int i = 0; i < m; i++) if (put[i] < 0 && fits[i].size() == 1) easy.insert({i, fits[i][0]});
    for (int w = 0; w < m; w++) if (!used[w] && places[w] == 1 && !easy.count({last[w], w})) other.insert({last[w], w});
    if (!easy.empty() || !other.empty()) {
      double open = easy.size() + 0.5 * other.size();
      auto st = !easy.empty() ? *easy.begin() : *other.begin();
      if (!easy.empty()) { out.a++; out.cost += 1.0 / open; } else { out.b++; out.cost += 2.5 / open; }
      if (ans[st.first] != bank[st.second]) return out;
      place(st.first, st.second);
      continue;
    }
    vector<pair<int, int>> deep;
    for (int i = 0; i < m; i++) {
      if (put[i] >= 0) continue;
      vector<int> keep;
      for (int w : fits[i]) {
        bool good = true;
        for (auto &c : s.cross[i]) {
          if (put[c.slot] >= 0) continue;
          bool any = false;
          for (int v : fits[c.slot]) if (v != w && bank[v][c.theirs] == bank[w][c.mine]) { any = true; break; }
          if (!any) { good = false; break; }
        }
        if (good) keep.push_back(w);
      }
      if (keep.size() == 1) deep.push_back({i, keep[0]});
      if (keep.empty()) return out;
    }
    if (deep.empty()) return out;
    out.c++;
    out.cost += 6.0 / deep.size();
    if (ans[deep[0].first] != bank[deep[0].second]) return out;
    place(deep[0].first, deep[0].second);
  }
  out.ok = true;
  return out;
}

int main(int argc, char **argv) {
  if (argc < 4) return 2;
  string src = argv[1];
  rng.seed(atoi(argv[2]));
  numbers = src == "numbers";
  if (!numbers) {
    ifstream f(src);
    string w;
    while (f >> w) if (w.size() >= 3 && w.size() <= 9) words[w.size()].push_back(w);
  }
  set<string> seen;
  for (int a = 3; a < argc; a++) {
    int n, want;
    if (sscanf(argv[a], "%d:%d", &n, &want) != 2) return 2;
    int made = 0;
    long tried = 0;
    int cap = 1;
    while (made < want) {
      if (++tried % 4000 == 0) cap++;
      if (tried > 4000000) { fprintf(stderr, "gave up at %d of %d, size %d\n", made, want, n); return 1; }
      Shape s;
      if (!shape(n, s)) { tried--; continue; }
      if (numbers) {
        digits = "0123456789";
        shuffle(digits.begin(), digits.end(), rng);
        digits.resize(n == 5 ? 5 : 4 + pick(4));
      }
      vector<string> ans(s.slots.size());
      string g(n * n, '.');
      budget = numbers ? 400 : 260;
      if (!fill(s, g, ans, cap)) continue;
      for (int p = 0; p < n * n; p++) if (s.grid[p] == '#') g[p] = '#';
      if (set<string>(ans.begin(), ans.end()).size() != ans.size() || seen.count(g)) continue;
      // The printed word: of up to eight tried, the one that leaves the most to think about.
      vector<int> order(ans.size());
      for (size_t i = 0; i < order.size(); i++) order[i] = i;
      shuffle(order.begin(), order.end(), rng);
      Grade best{false, -1, 0, 0, 0};
      int starter = -1;
      for (size_t k = 0; k < order.size() && k < 8; k++) {
        int len = ans[order[k]].size();
        if (n > 5 && (len < 4 || len > 7)) continue;
        Grade x = solve(s, ans, order[k]);
        if (x.ok && x.cost > best.cost) { best = x; starter = order[k]; }
      }
      if (starter < 0) continue;
      seen.insert(g);
      for (auto &w : ans) uses[w]++;
      printf("%d %.3f %d %d %d %d %s\n", n, best.cost, best.a, best.b, best.c, starter, g.c_str());
      made++;
    }
    int most = 0;
    for (auto &u : uses) most = max(most, u.second);
    fprintf(stderr, "size %d: %d papers, %ld fills tried, a word used at most %d times\n", n, made, tried, most);
  }
}
