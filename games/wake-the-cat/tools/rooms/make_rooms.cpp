// Makes rooms.json: random rooms, kept only when exactly one set of mirrors does the job and no smaller set does.
// Build and run: tools/rooms/make_rooms.sh
// The rules are the ones of scripts/room.gd; tests/test_room.gd checks every room against that file.
#include <algorithm>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <random>
#include <set>
#include <string>
#include <vector>
using namespace std;

static const int DX[4] = {1, 0, -1, 0}, DY[4] = {0, 1, 0, -1};
static int turned(int d, int k) { static const int S[4] = {3, 2, 1, 0}, B[4] = {1, 0, 3, 2}; return k == 1 ? S[d] : B[d]; }

struct Sun { int x, y, d; };
struct Mirror { int x, y, k; };
struct Room {
    int w = 0, h = 0, n = 0;
    vector<string> rows;
    vector<Sun> sun;
    vector<Mirror> answer;
    double hard = 0;
};
struct Leg { int x, y, d; };

static vector<Leg> shine(const Room& r, const int put[8][8]) {
    vector<Leg> q;
    bool seen[8][8][4] = {};
    auto push = [&](int x, int y, int d) {
        if (x < 0 || y < 0 || x >= r.w || y >= r.h || seen[y][x][d]) return;
        seen[y][x][d] = true;
        q.push_back({x, y, d});
    };
    for (auto& s : r.sun) push(s.x, s.y, s.d);
    for (size_t i = 0; i < q.size(); i++) {
        Leg l = q[i];
        char c = r.rows[l.y][l.x];
        int k = c == '.' ? max(0, put[l.y][l.x]) : (c == '/' || c == 's') ? 1 : (c == '\\' || c == 'z') ? 2 : 0;
        bool stop = c == '#' || c == 'C' || c == 'B';
        if (stop) continue;
        if (k == 0 || c == 's' || c == 'z') push(l.x + DX[l.d], l.y + DY[l.d], l.d);
        if (k) { int d = turned(l.d, k); push(l.x + DX[d], l.y + DY[d], d); }
    }
    return q;
}

static bool done(const Room& r, const vector<Leg>& q) {
    bool lit[8][8] = {};
    for (auto& l : q) lit[l.y][l.x] = true;
    for (int y = 0; y < r.h; y++) for (int x = 0; x < r.w; x++) {
        char c = r.rows[y][x];
        if ((c == 'C' || c == 'F') && !lit[y][x]) return false;
        if (c == 'B' && lit[y][x]) return false;
    }
    return true;
}

// put: -1 decided to stay empty, 0 not decided, 1 and 2 a mirror
struct Search {
    const Room& r;
    int put[8][8] = {};
    long nodes = 0, near = 0;
    int found = 0, fewest = 99, limit;
    vector<Mirror> first;
    Search(const Room& room, int lim) : r(room), limit(lim) {}
    void go(int left, int used) {
        if (found >= limit) return;
        nodes++;
        auto q = shine(r, put);
        if (left > 0) for (auto& l : q) if (r.rows[l.y][l.x] == '.' && put[l.y][l.x] == 0) {
            for (int k : {-1, 1, 2}) {
                put[l.y][l.x] = k;
                go(k > 0 ? left - 1 : left, used + (k > 0));
            }
            put[l.y][l.x] = 0;
            return;
        }
        if (done(r, q)) {
            found++;
            fewest = min(fewest, used);
            first.clear();
            set<pair<int, int>> had;
            for (auto& l : q) if (put[l.y][l.x] > 0 && had.insert({l.x, l.y}).second) first.push_back({l.x, l.y, put[l.y][l.x]});
        } else {  // how often all but one is served: a room full of near misses is a hard one
            bool lit[8][8] = {};
            for (auto& l : q) lit[l.y][l.x] = true;
            int bad = 0;
            for (int y = 0; y < r.h; y++) for (int x = 0; x < r.w; x++) {
                char c = r.rows[y][x];
                bad += ((c == 'C' || c == 'F') && !lit[y][x]) || (c == 'B' && lit[y][x]);
            }
            near += bad == 1;
        }
    }
};

struct Plan { int w, h, n, windows, cats, flowers, nailed, glass, babies, blocks; bool decoys; };  // decoys: things that the light never meets
static mt19937_64 rng;
static int upto(int n) { return int(rng() % n); }

static bool make(const Plan& p, Room& r) {
    r = Room();
    r.w = p.w; r.h = p.h; r.n = p.n;
    r.rows.assign(r.h, string(r.w, '.'));
    set<int> sides;
    while ((int)r.sun.size() < p.windows) {
        int d = upto(4);
        if (!sides.insert(d).second) continue;
        if (d == 0) r.sun.push_back({0, upto(r.h), 0});
        if (d == 2) r.sun.push_back({r.w - 1, upto(r.h), 2});
        if (d == 1) r.sun.push_back({upto(r.w), 0, 1});
        if (d == 3) r.sun.push_back({upto(r.w), r.h - 1, 3});
    }
    auto free_square = [&](int& x, int& y) {
        for (int t = 0; t < 60; t++) {
            x = upto(r.w); y = upto(r.h);
            bool sill = false;
            for (auto& s : r.sun) sill |= s.x == x && s.y == y;
            if (r.rows[y][x] == '.' && !sill) return true;
        }
        return false;
    };
    int x, y;
    for (int i = 0; i < p.blocks; i++) if (free_square(x, y)) r.rows[y][x] = '#';
    for (int i = 0; i < p.nailed; i++) if (free_square(x, y)) r.rows[y][x] = upto(2) ? '/' : '\\';
    for (int i = 0; i < p.glass; i++) if (free_square(x, y)) r.rows[y][x] = upto(2) ? 's' : 'z';
    int put[8][8] = {};
    for (int i = 0; i < p.n; i++) {  // each mirror somewhere on the light as it falls now
        vector<Leg> q = shine(r, put), can;
        for (auto& l : q) if (r.rows[l.y][l.x] == '.' && !put[l.y][l.x]) can.push_back(l);
        if (can.empty()) return false;
        Leg l = can[upto(can.size())];
        put[l.y][l.x] = 1 + upto(2);
    }
    for (int i = 0; i < p.cats + p.flowers; i++) {  // whoever wants light sits in it, the cat far from the window
        vector<Leg> q = shine(r, put), can;
        for (auto& l : q) if (r.rows[l.y][l.x] == '.' && !put[l.y][l.x]) can.push_back(l);
        if (can.empty()) return false;
        bool cat = i < p.cats;
        size_t from = cat ? can.size() * 2 / 3 : 0;
        Leg l = can[from + upto(can.size() - from)];
        r.rows[l.y][l.x] = cat ? 'C' : 'F';
    }
    {
        vector<Leg> q = shine(r, put);
        bool lit[8][8] = {};
        for (auto& l : q) lit[l.y][l.x] = true;
        for (int i = 0; i < p.babies; i++) {
            for (int t = 0; t < 40; t++) {
                x = upto(r.w); y = upto(r.h);
                if (r.rows[y][x] == '.' && !lit[y][x] && !put[y][x]) { r.rows[y][x] = 'B'; break; }
                if (t == 39) return false;
            }
        }
        for (int yy = 0; yy < r.h; yy++) for (int xx = 0; xx < r.w; xx++) {
            if (put[yy][xx] && !lit[yy][xx]) return false;
            char c = r.rows[yy][xx];
            if ((c == '/' || c == '\\' || c == 's' || c == 'z') && !lit[yy][xx] && (!p.decoys || upto(4))) return false;
        }
        if (!done(r, q)) return false;
    }
    Search s(r, 2);
    s.go(p.n, 0);
    if (s.found != 1 || s.fewest != p.n || (int)s.first.size() != p.n) return false;
    // Take away what the room does not need, so that everything that stands there means something.
    for (int yy = 0; yy < r.h; yy++) for (int xx = 0; xx < r.w; xx++) if (r.rows[yy][xx] == '#') {
        r.rows[yy][xx] = '.';
        Search again(r, 2);
        again.go(p.n, 0);
        if (again.found != 1 || upto(6) == 0) r.rows[yy][xx] = '#';
    }
    // What a part of the house brings must matter: with bare floor instead of every cradle, nailed mirror or pane
    // the room must not have the same single answer.
    for (string kind : {string("B"), string("/\\"), string("sz")}) {
        Room bare = r;
        bool there = false;
        for (auto& row : bare.rows) for (char& c : row) if (kind.find(c) != string::npos) { c = '.'; there = true; }
        if (!there) continue;
        Search again(bare, 2);
        again.go(p.n, 0);
        auto same = [&] {
            for (auto& m : again.first) {
                bool known = false;
                for (auto& o : s.first) known |= o.x == m.x && o.y == m.y && o.k == m.k;
                if (!known) return false;
            }
            return again.first.size() == s.first.size();
        };
        if (again.found == 1 && same()) return false;
    }
    {  // no room begins with a crying baby
        int none[8][8] = {};
        for (auto& l : shine(r, none)) if (r.rows[l.y][l.x] == 'B') return false;
    }
    Search last(r, 2);
    last.go(p.n, 0);
    if (last.found != 1 || last.fewest != p.n) return false;
    r.answer = last.first;
    r.hard = p.n * 2.0 + log(1.0 + last.nodes) + 0.5 * log(1.0 + last.near);
    return true;
}

// The same room turned or mirrored counts as the same, and so does one with only an empty row more.
static string shape(const Room& r) {
    string best;
    for (int t = 0; t < 8; t++) {
        vector<string> all;
        auto add = [&](int x, int y, char c) {
            if (t & 2) x = r.w - 1 - x;
            if (t & 4) y = r.h - 1 - y;
            if (t & 1) swap(x, y);
            if (((t >> 1) ^ (t >> 2)) & 1) c = c == '/' ? '\\' : c == '\\' ? '/' : c == 's' ? 'z' : c == 'z' ? 's' : c;
            all.push_back(to_string(x) + "," + to_string(y) + c);
        };
        for (int y = 0; y < r.h; y++) for (int x = 0; x < r.w; x++) if (r.rows[y][x] != '.') add(x, y, r.rows[y][x]);
        for (auto& s : r.sun) add(s.x - DX[s.d], s.y - DY[s.d], 'o');
        sort(all.begin(), all.end());
        string text;
        for (auto& one : all) text += one + " ";
        if (best.empty() || text < best) best = text;
    }
    return best;
}

int main(int argc, char** argv) {
    // Usage: make_rooms PART (0 to 5) prints the 30 rooms of one part; make_rooms.sh runs all six side by side.
    const int only = argc > 1 ? atoi(argv[1]) : 0;
    rng.seed(20270101 + only);
    const int EACH = 30;
    set<string> had;
    printf("[\n");
    for (int part = only; part <= only; part++) {
        vector<Room> all;
        for (int i = 0; i < EACH; i++) {
            double t = i / double(EACH - 1);
            vector<Room> some;
            for (long tries = 0; tries < 4000000 && some.size() < (i < 3 ? 6 : 40); tries++) {
                Plan p{};
                p.w = 5 + (t > 0.2 ? upto(2) : 0) + (t > 0.75 && upto(3) == 0);  // taller than wide, like a phone
                p.h = 6 + (t > 0.15 ? upto(2) : 0) + (t > 0.5 ? upto(2) : 0);
                p.h = min(p.h, 8);
                p.windows = 1; p.cats = 1; p.decoys = i > 5;
                int n = part == 0 ? 1 + int(t * 3.99) : 2 + int(t * 3.3);
                if (i < 3) n = part == 0 ? 1 : part == 3 ? 2 : 1 + (i > 0);  // with one mirror a baby cannot matter
                p.n = n;
                p.blocks = 2 + upto(5);
                if (part == 0) p.blocks = i < 2 ? upto(2) : 2 + upto(6);
                if (part >= 1) p.flowers = 1 + (n > 2 ? upto(2) : 0);
                if (part == 0 && n > 2) p.flowers = 0;
                if (part == 2) p.nailed = 1 + upto(3);
                if (part == 3) p.babies = 1 + (t > 0.4 ? upto(2) : 0);
                if (part == 4) { p.glass = 1 + (t > 0.5 ? upto(2) : 0); p.cats = 1 + upto(2); }
                if (part == 5) { p.windows = 2; p.cats = 1 + upto(2); p.nailed = upto(2); p.babies = upto(2); p.glass = t > 0.5 ? upto(2) : 0; }
                Room r;
                if (make(p, r) && !had.count(shape(r))) some.push_back(r);
            }
            if (some.empty()) { fprintf(stderr, "part %d room %d: nothing found\n", part, i); return 1; }
            sort(some.begin(), some.end(), [](const Room& a, const Room& b) { return a.hard < b.hard; });
            Room r = some[size_t((some.size() - 1) * min(1.0, i < 3 ? 0.0 : 0.15 + t))];
            had.insert(shape(r));
            all.push_back(r);
        }
        stable_sort(all.begin() + 3, all.end(), [](const Room& a, const Room& b) { return a.hard < b.hard; });
        for (int i = 0; i < EACH; i++) {
            Room& r = all[i];
            printf("{\"w\":%d,\"h\":%d,\"n\":%d,\"rows\":[", r.w, r.h, r.n);
            for (int y = 0; y < r.h; y++) {
                printf(y ? ",\"" : "\"");
                for (char c : r.rows[y]) printf(c == '\\' ? "\\\\" : "%c", c);
                printf("\"");
            }
            printf("],\"sun\":[");
            for (size_t k = 0; k < r.sun.size(); k++) printf("%s[%d,%d,%d]", k ? "," : "", r.sun[k].x, r.sun[k].y, r.sun[k].d);
            printf("],\"answer\":[");
            for (size_t k = 0; k < r.answer.size(); k++) printf("%s[%d,%d,%d]", k ? "," : "", r.answer[k].x, r.answer[k].y, r.answer[k].k);
            printf("]}%s\n", i == EACH - 1 ? "" : ",");
        }
        fprintf(stderr, "part %d: hard %.1f to %.1f\n", part, all[0].hard, all.back().hard);
    }
    printf("]\n");
}
