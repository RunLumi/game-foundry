// Paints every picture of Pumpkin Cellar: soft shapes given by distance functions, lit by one low autumn sun.
// Usage: paint sprite <what> <n> <pixels> | paint floor <part> <pixels per square> | paint scene <name> <w> <h>
// Writes raw RGBA to standard output; art/paint.py turns it into PNG files. No outside code or pictures.
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <string>
#include <thread>
#include <vector>
typedef float F;
struct V { F x, y, z; };
static V operator+(V a, V b) { return {a.x + b.x, a.y + b.y, a.z + b.z}; }
static V operator-(V a, V b) { return {a.x - b.x, a.y - b.y, a.z - b.z}; }
static V operator*(V a, F s) { return {a.x * s, a.y * s, a.z * s}; }
static V operator*(V a, V b) { return {a.x * b.x, a.y * b.y, a.z * b.z}; }
static F dot(V a, V b) { return a.x * b.x + a.y * b.y + a.z * b.z; }
static V cross(V a, V b) { return {a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x}; }
static F len(V a) { return std::sqrt(dot(a, a)); }
static V unit(V a) { return a * (1 / std::max(1e-9f, len(a))); }
static F clamp(F x, F a = 0, F b = 1) { return std::min(b, std::max(a, x)); }
static F mix(F a, F b, F t) { return a + (b - a) * t; }
static V mix(V a, V b, F t) { return a + (b - a) * t; }
static F smooth(F a, F b, F x) { F t = clamp((x - a) / (b - a)); return t * t * (3 - 2 * t); }
static F smin(F a, F b, F k) { F h = clamp(0.5f + 0.5f * (b - a) / k); return mix(b, a, h) - k * h * (1 - h); }
static V hex(int c) { auto f = [](int v) { return std::pow(v / 255.0f, 2.2f); }; return {f(c >> 16 & 255), f(c >> 8 & 255), f(c & 255)}; }
static F hash(int x, int y, int z) { uint32_t h = x * 374761393u + y * 668265263u + z * 2147483647u; h = (h ^ (h >> 13)) * 1274126177u; return ((h ^ (h >> 16)) & 0xffffff) / 16777215.0f; }
static F noise(V p) {
  int x = std::floor(p.x), y = std::floor(p.y), z = std::floor(p.z); F u = p.x - x, v = p.y - y, w = p.z - z;
  u = u * u * (3 - 2 * u); v = v * v * (3 - 2 * v); w = w * w * (3 - 2 * w);
  auto l = [&](int Z) { return mix(mix(hash(x, y, Z), hash(x + 1, y, Z), u), mix(hash(x, y + 1, Z), hash(x + 1, y + 1, Z), u), v); };
  return mix(l(z), l(z + 1), w);
}
static F fbm(V p) { return 0.5f * noise(p) + 0.25f * noise(p * 2.03f) + 0.125f * noise(p * 4.1f) + 0.0625f * noise(p * 8.3f); }
// the distance to the nearest of scattered points, for leaves and cobbles; id tells them apart
static F cells(V p, F& id) {
  int X = std::floor(p.x), Y = std::floor(p.y), Z = std::floor(p.z); F best = 9;
  for (int k = -1; k < 2; k++) for (int j = -1; j < 2; j++) for (int i = -1; i < 2; i++) {
    V c{X + i + hash(X + i, Y + j, Z + k), Y + j + hash(X + i, Y + j + 77, Z + k), Z + k + hash(X + i + 31, Y + j, Z + k)};
    F d = len(c - p); if (d < best) { best = d; id = hash(X + i, Y + j, Z + k + 999); }
  }
  return best;
}
static V turnY(V p, F a) { F c = std::cos(a), s = std::sin(a); return {c * p.x - s * p.z, p.y, s * p.x + c * p.z}; }
static V turnX(V p, F a) { F c = std::cos(a), s = std::sin(a); return {p.x, c * p.y - s * p.z, s * p.y + c * p.z}; }
static V turnZ(V p, F a) { F c = std::cos(a), s = std::sin(a); return {c * p.x - s * p.y, s * p.x + c * p.y, p.z}; }
static F ball(V p, V c, F r) { return len(p - c) - r; }
static F egg(V p, V c, V r) { V q = p - c; F k0 = len({q.x / r.x, q.y / r.y, q.z / r.z}), k1 = len({q.x / (r.x * r.x), q.y / (r.y * r.y), q.z / (r.z * r.z)}); return k1 < 1e-6f ? -std::min(r.x, std::min(r.y, r.z)) : k0 * (k0 - 1) / k1; }
static F rod(V p, V a, V b, F ra, F rb) { V pa = p - a, ba = b - a; F h = clamp(dot(pa, ba) / dot(ba, ba)); return len(pa - ba * h) - mix(ra, rb, h); }
static F box(V p, V b, F r) { V q{std::fabs(p.x) - b.x + r, std::fabs(p.y) - b.y + r, std::fabs(p.z) - b.z + r}; V m{std::max(q.x, 0.f), std::max(q.y, 0.f), std::max(q.z, 0.f)}; return len(m) + std::min(std::max(q.x, std::max(q.y, q.z)), 0.f) - r; }
static F tube(V p, F r, F h, F e) { F a = len({p.x, 0, p.z}) - r + e, b = std::fabs(p.y) - h + e; return std::min(std::max(a, b), 0.f) + len({std::max(a, 0.f), std::max(b, 0.f), 0}) - e; }

struct Hit { F d; V color; F gloss, soft, glow; };
static void put(Hit& h, F d, V c, F gloss = 0.1f, F soft = 0.2f, F glow = 0) { if (d < h.d) h = {d, c, gloss, soft, glow}; }

// ── things, each about one square wide, standing on y = 0 ─────────────────────────────────────────────────
static void pumpkin(V p, Hit& h, int kind, F lit, F roll, int axis) {
  V q = p - V{0, 0.30f, 0}; if (axis == 1) q = turnZ(q, roll); if (axis == 2) q = turnX(q, roll);
  F a = std::atan2(q.z, q.x), r = len({q.x, 0, q.z});
  F rib = std::pow(std::fabs(std::cos(a * 4.5f + 0.4f)), 0.55f);
  F tall = kind == 1 ? 0.92f : 1.06f;
  F d = (len({r - 0.15f, q.y * tall, 0}) - (0.235f + 0.040f * rib)) * 0.72f;
  V c = mix(hex(0xB83A06), hex(0xF27A12), smooth(0.1f, 0.95f, rib));
  c = mix(c, hex(0xFFB347), 0.35f * smooth(0.05f, 0.27f, q.y) * rib);
  c = c * (0.86f + 0.28f * fbm(q * 14)); F id; F s = cells(q * 17, id); if (id > 0.72f) c = mix(c, hex(0xFFD08A), 0.35f * smooth(0.22f, 0.08f, s));
  put(h, d, c, 0.38f, 0.55f, lit * (0.15f + 0.85f * (1 - rib)));
  V t = q - V{0, 0.19f, 0}; F bend = t.y * t.y * 2.2f; V u{t.x - bend, t.y, t.z};
  F ua = std::atan2(u.z, u.x); F stem = (rod(u, {0, -0.03f, 0}, {0, 0.19f, 0}, 0.062f, 0.040f) - 0.010f * std::cos(ua * 5)) * 0.7f;
  put(h, stem, mix(hex(0x4F6B22), hex(0xA8A04C), smooth(0.02f, 0.2f, t.y)), 0.15f, 0.3f, lit * 0.1f);
}

// Looks along +x. `step`: 0 to 1 through one pace; `mood` 1: sits up and looks at us.
static void badger(V p, Hit& h, F step, int mood) {
  F w = std::sin(step * 6.2832f), lift = std::fabs(std::cos(step * 6.2832f)) * 0.012f;
  V grey = hex(0x77716F), dark = hex(0x2B2629), white = hex(0xFFF6E8), red = hex(0xC4302B);
  F up = mood ? 0.95f : 0.0f; V b = p - V{0, 0, 0};
  V q = b - V{0, 0.25f + lift, 0}; if (mood) q = turnZ(b - V{-0.10f, 0.25f, 0}, -up);
  F body = egg(q, {-0.10f, 0, 0}, {0.30f, 0.185f, 0.215f});
  body = smin(body, egg(q, {0.10f, 0.01f, 0}, {0.17f, 0.16f, 0.17f}), 0.08f);
  F fur = 0.010f * (noise({q.x * 16, q.y * 60, q.z * 60}) - 0.5f);
  V coat = mix(dark, grey, smooth(-0.07f, 0.03f, q.y + 0.03f * noise(q * 22)));
  coat = mix(coat, white, 0.22f * smooth(0.10f, 0.2f, q.y) * noise({q.x * 14, q.y * 50, q.z * 50}) * 1.6f);
  if (mood) coat = mix(mix(white, dark, 0.25f), grey, smooth(0.05f, -0.10f, -q.y + 0.02f));
  put(h, body + fur, coat, 0.05f, 0.25f);
  put(h, smin(rod(q, {-0.37f, 0.02f, 0}, {-0.47f, 0.06f, 0}, 0.055f, 0.030f), 9, 0.01f) + fur, mix(grey, white, 0.55f), 0.05f, 0.25f);
  for (int i = 0; i < 4; i++) {
    F sx = i < 2 ? 0.10f : -0.24f, sz = i % 2 ? 0.125f : -0.125f, sw = ((i == 0 || i == 3) ? 1 : -1) * w * 0.085f;
    V top{sx, 0.17f, sz}, foot{sx + sw + 0.02f, 0.045f, sz * 1.08f};
    if (mood && i < 2) { top = {0.03f, 0.40f, sz * 1.1f}; foot = {0.17f, 0.30f, sz * 0.75f}; if (mood == 2) foot = {0.27f, 0.345f, sz * 1.25f}; }
    if (mood && i >= 2) { top = {-0.05f, 0.11f, sz * 1.2f}; foot = {0.14f, 0.05f, sz * 1.5f}; }
    put(h, rod(b, top, foot, 0.066f, 0.055f), dark, 0.12f, 0.1f);
    for (int k = -1; k < 2; k++) put(h, rod(b, foot + V{0.045f, -0.02f, k * 0.026f}, foot + V{0.082f, -0.032f, k * 0.030f}, 0.012f, 0.006f), hex(0xE8DCC4), 0.3f, 0.2f);
  }
  // the head: white, with a broad dark band over each eye
  V n = b - V{0.25f, 0.315f + lift, 0}; if (mood) n = b - V{0.065f, 0.615f, 0};
  F head = egg(n, {0, 0, 0}, {0.150f, 0.125f, 0.138f});
  head = smin(head, rod(n, {0.06f, -0.025f, 0}, {0.195f, -0.050f, 0}, 0.080f, 0.046f), 0.06f);
  F off = std::fabs(n.z) - (0.064f - 0.14f * std::max(0.f, n.x) * 0.55f);
  F band = smooth(0.036f, 0.026f, std::fabs(off)) * smooth(0.185f, 0.150f, n.x) * smooth(-0.10f, -0.055f, n.y + 0.01f);
  put(h, head + fur * 0.4f, mix(white, dark, band), 0.10f, 0.3f);
  put(h, egg(n, {0.232f, -0.040f, 0}, {0.030f, 0.026f, 0.036f}), hex(0x1C1518), 0.9f, 0);
  for (int s = -1; s < 2; s += 2) {
    V e{0.102f, 0.046f, s * 0.070f};
    put(h, ball(n, e, 0.0230f), hex(0x0B0709), 1.0f, 0);
    put(h, ball(n, e + V{0.014f, 0.013f, s * 0.004f}, 0.0080f), {1.6f, 1.6f, 1.5f}, 0, 0, 0.6f);
    F ear = egg(n, {-0.085f, 0.080f, s * 0.112f}, {0.024f, 0.046f, 0.036f});
    put(h, ear, mix(dark, white, smooth(0.108f, 0.116f, n.y)), 0.05f, 0.3f);
  }
  // a knitted scarf
  V k = mood ? b - V{0.0f, 0.50f, 0} : turnZ(b - V{0.125f, 0.285f + lift, 0}, 1.25f);
  F ring = len({len({k.x, 0, k.z}) - 0.135f, k.y, 0}) - 0.046f; F wool = 0.006f * std::sin(std::atan2(k.z, k.x) * 34) * std::cos(k.y * 110);
  put(h, (ring + wool) * 0.85f, red * (0.85f + 0.3f * noise(k * 40)), 0.03f, 0.3f);
  V tail = mood ? b - V{0.155f, 0.40f, 0.075f} : b - V{0.02f, 0.345f + lift, 0.155f};
  V bar = mood ? V{0.022f, 0.10f, 0.042f} : V{0.085f, 0.022f, 0.042f}; if (!mood) tail = turnX(tail, -0.7f);
  F along = mood ? tail.y : tail.x; V stripe = std::fabs(along + 0.045f) < 0.016f ? white : red;
  put(h, (box(tail, bar, 0.016f) + wool) * 0.85f, stripe * (0.85f + 0.3f * noise(tail * 40)), 0.03f, 0.3f);
}

static void leaves(V p, V c, V r, Hit& h, V low, V high, F grain, F deep) {
  F d = egg(p, c, r); if (d > 0.12f) { put(h, d - 0.07f, low); return; }
  F id; F s = cells(p * grain, id); F q = d + deep * (s - 0.55f);
  V col = mix(low, high, clamp(0.25f + 0.75f * id)) * (1.20f - 0.75f * s); col = col * (0.65f + 0.6f * smooth(-0.2f, 0.35f, p.y - c.y + 0.15f));
  put(h, q * 0.62f, col, 0.18f, 0.5f);
}

static void thing(int part, int n, V p, Hit& h) {
  F r0 = hash(part, n, 5), r1 = hash(part, n, 6); p = turnY(p, r0 * 6.28f * (part == 4 ? 0 : 1) + (part == 4 ? (r0 - 0.5f) * 0.25f + (n % 2) * 1.5708f : 0));
  switch (part) {
    case 0:  // clipped box hedge
      leaves(p, {0, 0.30f, 0}, {0.50f, 0.34f + 0.05f * r1, 0.50f}, h, hex(0x1E4A2A), hex(0x6FA044), 13, 0.075f); break;
    case 1: {  // currant bush
      leaves(p, {0, 0.29f, 0}, {0.48f, 0.35f, 0.48f}, h, hex(0x6B4A12), hex(0xD79A2B), 10, 0.10f);
      for (int i = 0; i < 11; i++) { F a = i * 2.4f + n, e = 0.25f + 1.1f * hash(i, n, 3); V c{std::cos(a) * std::cos(e) * 0.47f, 0.29f + std::sin(e) * 0.345f, std::sin(a) * std::cos(e) * 0.47f}; put(h, ball(p, c, 0.040f), hex(0xB3152A), 0.9f, 0.4f); }
      break; }
    case 2: {  // field stones with moss
      V q = p - V{0, 0.22f, 0}; F d = egg(q, {0, 0, 0}, {0.47f, 0.33f + 0.05f * r1, 0.44f}); F b = fbm(q * 4.0f + V{n * 7.f, 0, 0});
      d += 0.16f * (b - 0.45f) + 0.012f * noise(q * 26); V c = mix(hex(0x6F737C), hex(0xB4AFA6), smooth(0.25f, 0.65f, b)) * (0.8f + 0.4f * noise(q * 30));
      F m = smooth(0.10f, 0.26f, q.y + 0.25f * (noise(q * 7) - 0.5f)); put(h, d * 0.7f, mix(c, hex(0x6E8B35) * (0.7f + 0.6f * noise(q * 44)), m * 0.85f), 0.12f, 0.1f); break; }
    case 3: {  // a cabbage in a clay pot
      F r = mix(0.25f, 0.36f, clamp(p.y / 0.34f)); F pot = tube(p - V{0, 0.17f, 0}, r, 0.17f, 0.02f) * 0.85f; V clay = hex(0xB65A34) * (0.82f + 0.36f * fbm(p * 9));
      put(h, pot, clay, 0.12f, 0.2f); put(h, tube(p - V{0, 0.33f, 0}, 0.395f, 0.045f, 0.02f), clay * 1.12f, 0.12f, 0.2f);
      V q = p - V{0, 0.44f, 0}; for (int i = 0; i < 9; i++) { F a = i * 0.698f + n * 0.5f; V u = turnY(q, a) - V{0.20f, 0.015f, 0}; u = turnZ(u, -0.55f); F e = egg(u, {0, 0, 0}, {0.17f, 0.030f, 0.135f}) + 0.010f * std::sin(u.x * 40 + u.z * 34); put(h, e * 0.6f, mix(hex(0x2F6E5A), hex(0xA9CC8A), smooth(0.02f, 0.0f, std::fabs(u.z)) * 0.8f + 0.25f * (i % 2)), 0.2f, 0.6f); }
      F id, s = cells(q * 9, id); put(h, (ball(q, {0, 0.04f, 0}, 0.165f) + 0.02f * (s - 0.5f)) * 0.8f, mix(hex(0x6FA36A), hex(0xD6E6A8), 1 - s), 0.25f, 0.6f); break; }
    case 4: {  // hay bale
      V q = p - V{0, 0.27f, 0}; F st = noise({q.x * 9, q.y * 70, q.z * 70}); F d = box(q, {0.48f, 0.27f, 0.40f}, 0.07f) - 0.022f * st - 0.02f * noise(q * 8);
      V c = mix(hex(0xA9741F), hex(0xF1CD6B), st) * (0.8f + 0.35f * noise(q * 20)); for (F s : {-0.2f, 0.2f}) if (std::fabs(q.x - s) < 0.022f) { c = hex(0x6B3A1E); d += 0.012f; }
      put(h, d * 0.8f, c, 0.08f, 0.35f); break; }
    default: {  // barrel
      F r = 0.435f - 0.55f * (p.y - 0.30f) * (p.y - 0.30f); F a = std::atan2(p.z, p.x), board = std::fabs(std::sin(a * 7)); V wood = mix(hex(0x5E3519), hex(0xA9693A), noise({a * 9, p.y * 3, std::floor(a * 2.23f)}));
      F d = tube(p - V{0, 0.30f, 0}, r, 0.30f, 0.02f) + 0.006f * smooth(0.25f, 0, board); bool lid = p.y > 0.572f; if (lid && len({p.x, 0, p.z}) < 0.37f) d = std::max(d, p.y - 0.555f);
      if (lid) { F w = p.x * 6.5f; wood = mix(hex(0x6B3F20), hex(0xBE8250), noise({std::floor(w) * 3.1f, p.z * 5, 1.f})) * (std::fabs(w - std::round(w)) < 0.07f ? 0.45f : 1.0f); } else wood = wood * (board < 0.15f ? 0.5f : 1.0f);
      put(h, d * 0.75f, wood, 0.18f, 0.15f);
      for (F y : {0.10f, 0.47f}) { F R = 0.435f - 0.55f * (y - 0.30f) * (y - 0.30f) + 0.012f; put(h, std::max(std::fabs(p.y - y) - 0.032f, std::fabs(len({p.x, 0, p.z}) - R) - 0.010f) * 0.8f, hex(0x4C5158), 0.7f, 0); } }
  }
}

// a round hatch with a wooden ring; the hole itself is painted by ground()
static void hatch(V p, Hit& h, F lit) {
  F r = len({p.x, 0, p.z}), a = std::atan2(p.z, p.x); F ring = len({std::max(std::fabs(r - 0.425f) - 0.030f, 0.f), std::max(std::fabs(p.y - 0.02f) - 0.022f, 0.f), 0}) - 0.014f;
  F seam = std::fabs(std::sin(a * 5)); V c = mix(hex(0x8A5427), hex(0xE0A460), noise({std::floor(a * 1.5916f) * 5.f, r * 30, a * 3})); put(h, ring * 0.8f, c * (seam < 0.10f ? 0.4f : 1.0f), 0.2f, 0.2f, lit * 0.15f);
}

struct Obj { char kind; V at; F turn, size; int n; F a; int m; };  // k: pumpkin, b: badger, t: thing, h: hatch, L: lantern, l: fallen leaf
static std::vector<Obj> objs; static int ground_part = -1; static bool whole_ground = false;
static std::vector<V> holes; static F holes_lit = 0;

static void lantern(V p, Hit& h) {
  put(h, tube(p - V{0, 0.03f, 0}, 0.13f, 0.03f, 0.01f), hex(0x3B3F45), 0.6f); put(h, tube(p - V{0, 0.37f, 0}, 0.12f, 0.025f, 0.01f), hex(0x3B3F45), 0.6f);
  put(h, egg(p, {0, 0.20f, 0}, {0.095f, 0.14f, 0.095f}), hex(0xFFD27A), 0.2f, 0.4f, 2.6f); for (int i = 0; i < 4; i++) { F a = i * 1.5708f + 0.5f; V c{std::cos(a) * 0.115f, 0, std::sin(a) * 0.115f}; put(h, rod(p, c + V{0, 0.04f, 0}, c + V{0, 0.37f, 0}, 0.010f, 0.010f), hex(0x3B3F45), 0.6f); }
  V q = p - V{0, 0.42f, 0}; put(h, std::max(len({len({q.x, q.y, 0}) - 0.10f, q.z, 0}) - 0.011f, -q.y), hex(0x3B3F45), 0.6f);
}

static V earth(V p, int part, F& bump) {  // the floors
  F n = fbm({p.x * 1.3f, 0, p.z * 1.3f}), f = noise({p.x * 38, 0, p.z * 38}), id, s; V c; bump = 0;
  switch (part) {
    case 0: s = cells({p.x * 9, 0, p.z * 9}, id); c = mix(hex(0x9C7444), hex(0xC79A62), n * 1.1f); c = mix(c, hex(0x7E5B34), 0.45f * smooth(0.55f, 0.2f, s) * id); break;
    case 1: s = cells({p.x * 6, 0, p.z * 6}, id); c = mix(hex(0x6F7C3A), hex(0x9AA352), n * 1.2f); if (id > 0.62f) c = mix(c, id > 0.82f ? hex(0xD9762B) : hex(0xE2B04A), smooth(0.34f, 0.26f, s)); break;
    case 2: { F bx = p.x * 2, bz = p.z * 2; int row = std::floor(bz); bx += row % 2 ? 0.5f : 0; F u = bx - std::floor(bx), v = bz - row; F e = std::min(std::min(u, 1 - u), std::min(v, 1 - v)); id = hash(std::floor(bx), row, 3); c = mix(hex(0x83888F), hex(0xB5B1A8), id * 0.8f) * (0.85f + 0.25f * n); c = mix(hex(0x5C6446), c, smooth(0.02f, 0.10f, e + 0.03f * f)); break; }
    case 3: s = cells({p.x * 12, 0, p.z * 12}, id); c = mix(hex(0x8E8C86), hex(0xCFC6B4), id) * (1.12f - 0.55f * s); break;
    case 4: { F bz = p.z * 3; int row = std::floor(bz); F v = bz - row; id = hash(row, 4, 9); c = mix(hex(0x8A5A30), hex(0xB98350), id * 0.7f) * (0.78f + 0.42f * noise({p.x * 2.2f, row * 7.f, p.z * 26})); c = c * smooth(0.0f, 0.07f, std::min(v, 1 - v)); s = cells({p.x * 7, 0, p.z * 20}, id); if (id > 0.8f) c = mix(c, hex(0xEFCB70), smooth(0.3f, 0.2f, s)); break; }
    default: { F bx = p.x * 3, bz = p.z * 6; int row = std::floor(bz); bx += row % 2 ? 0.5f : 0; F u = bx - std::floor(bx), v = bz - row; F e = std::min(std::min(u, 1 - u) * 2, std::min(v, 1 - v)); id = hash(std::floor(bx), row, 8); c = mix(hex(0x94513A), hex(0xC07B58), id) * (0.8f + 0.35f * n); c = mix(hex(0x6A5346), c, smooth(0.03f, 0.14f, e + 0.04f * f)); }
  }
  return c * (0.9f + 0.2f * f);
}

// Only the things near a ray are looked at; each thread keeps its own list. near_ray() chooses them: `wide` is how
// far beside the ray a thing may lie and `cone` how much that grows on the way (for soft shadows).
static thread_local std::vector<int> around;
static void near_ray(V o, V d, F far, F wide, F cone) {
  around.clear();
  for (size_t i = 0; i < objs.size(); i++) { V c = objs[i].at + V{0, 0.33f * objs[i].size, 0} - o; F t = clamp(dot(c, d), 0, far); if (len(c - d * t) < 0.75f * objs[i].size + wide + cone * t) around.push_back(i); }
}

static Hit world(V p, bool floor = true) {
  Hit h{1e9f, {0, 0, 0}, 0, 0, 0};
  for (int i : around) { auto& o = objs[i];
    V q = (p - o.at) * (1 / o.size); F far = len(q - V{0, 0.33f, 0}) - 0.72f; if (far > 0.35f) { if (far * o.size < h.d) h.d = far * o.size; continue; }
    Hit k{1e9f, {0, 0, 0}, 0, 0, 0}; q = turnY(q, o.turn);
    switch (o.kind) { case 'k': pumpkin(q, k, o.n, o.a < 0 ? 0 : o.m == 9 ? o.a : 0, o.m == 9 ? 0 : o.a, o.m == 9 ? 0 : o.m); break; case 'b': badger(q, k, o.a, o.m); break; case 't': thing(o.m, o.n, q, k); break; case 'h': hatch(q, k, o.a); break; case 'L': lantern(q, k); break;
      case 'l': { V u = turnX(q - V{0, 0.05f, 0}, 0.3f); put(k, egg(u, {0, 0, 0}, {0.13f, 0.012f, 0.07f}) * 0.7f, o.n ? hex(0xD9762B) : hex(0xB3152A), 0.1f, 0.7f); } }
    k.d *= o.size; if (k.d < h.d) h = k;
  }
  if (floor && p.y < h.d) {
    F b; h = {p.y, whole_ground ? earth(p, std::max(ground_part, 0), b) : V{0.5f, 0.5f, 0.5f}, 0.05f, 0, 0};
    for (auto& o : holes) { F r = len({p.x - o.x, 0, p.z - o.z}); if (r < 0.42f) { h.soft = 0; h.color = mix(hex(0x120B0A), hex(0x3A2416), smooth(0.10f, 0.42f, r - 0.16f * (p.z - o.z))); if (holes_lit > 0) { h.color = mix(hex(0xFFC45A), hex(0xC4560F), smooth(0.02f, 0.42f, r)); h.glow = holes_lit * (0.62f - r * 0.9f); } } }
  }
  return h;
}
static F dist(V p) { return world(p).d; }

static V SUN = unit({-0.55f, 0.95f, 0.42f}), SUN_C{2.35f, 1.88f, 1.30f}, SKY{0.46f, 0.50f, 0.64f}, LOW{0.34f, 0.24f, 0.16f};
struct Lamp { V at, c; F r; }; static std::vector<Lamp> lamps;

static F shadow(V p, V d, F far, F wide) { near_ray(p, d, far, 0.05f, wide); F s = 1, t = 0.03f; for (int i = 0; i < 48 && t < far; i++) { F h = dist(p + d * t); s = std::min(s, 0.5f + 0.5f * h / (wide * t)); if (s < 0) break; t += clamp(h, 0.012f, 0.25f); } s = std::max(s, 0.f); return s * s * (3 - 2 * s); }
static F nook(V p, V n) { near_ray(p, n, 0.25f, 0.30f, 0); F o = 0, k = 1; for (int i = 1; i <= 5; i++) { F h = 0.05f * i; o += (h - dist(p + n * h)) * k; k *= 0.72f; } return clamp(1 - 2.2f * o); }

static bool march(V o, V d, F far, F& t) { near_ray(o, d, far, 0.02f, 0); t = 0; for (int i = 0; i < 220 && t < far; i++) { F h = dist(o + d * t); if (h < 0.0006f * (1 + t * 0.3f)) return true; t += h * 0.9f; } return t < far; }

static V light(V p, V d, const Hit& h, V n, F& sh, F& ao) {
  F ndl = dot(n, SUN), wrap = h.soft * 0.5f; sh = shadow(p + n * 0.004f, SUN, 6, 0.10f); ao = nook(p, n);
  F dif = clamp((ndl + wrap) / (1 + wrap)) * mix(sh, 1, h.soft * 0.12f); V half = unit(SUN - d); F spec = std::pow(clamp(dot(n, half)), mix(12, 90, h.gloss)) * h.gloss * sh;
  F rim = std::pow(clamp(1 + dot(n, d)), 3) * 0.35f * ao; V amb = mix(LOW, SKY, 0.5f + 0.5f * n.y) * ao;
  V e = SUN_C * dif + amb; for (auto& l : lamps) { V to = l.at - p; F q = len(to); to = to * (1 / q); F a = l.r * l.r / (q * q + 0.05f) * clamp((dot(n, to) + 0.3f) / 1.3f); if (a > 0.01f) e = e + l.c * (a * shadow(p + n * 0.01f, to, std::max(0.05f, q - 0.35f), 0.25f)); }
  return h.color * e + SUN_C * (spec * 0.55f) + SKY * rim * 0.5f + mix(h.color, {1.0f, 0.62f, 0.18f}, 0.6f) * (h.glow * 2.2f);
}
static V normal(V p) { F e = 0.0012f; F d = dist(p); return unit({dist(p + V{e, 0, 0}) - d, dist(p + V{0, e, 0}) - d, dist(p + V{0, 0, e}) - d}); }
static F tone(F x) { x *= 0.62f; x = (x * (2.51f * x + 0.03f)) / (x * (2.43f * x + 0.59f) + 0.14f); return std::pow(clamp(x), 1 / 2.2f); }

struct Cam { bool flat; F lean; V o, f, r, u; F zoom; } cam; static V HAZE{0.9f, 0.55f, 0.3f}; static F haze = 0;
static F night = 0;
static V air(V d) { F t = clamp(d.y * 2.6f + 0.15f); V day = mix(mix(hex(0xFFC27A), hex(0xF08A4B), smooth(0, 0.25f, t)), hex(0x5A4A7A), smooth(0.2f, 1.0f, t)) * 1.1f; return mix(day, mix(hex(0xC9605A), hex(0x2A2450), smooth(0, 0.45f, t)), night); }

static void picture(int w, int h, F units, F cx, F cy, bool clear, int aa, std::vector<uint8_t>& out) {
  out.assign((size_t)w * h * 4, 0); std::vector<std::thread> T; int N = std::min(4u, std::thread::hardware_concurrency());
  for (int k = 0; k < N; k++) T.emplace_back([&, k] {
    for (int y = k; y < h; y += N) for (int x = 0; x < w; x++) {
      V sum{0, 0, 0}; F alpha = 0;
      for (int j = 0; j < aa; j++) for (int i = 0; i < aa; i++) {
        F sx = (x + (i + 0.5f) / aa) / w - 0.5f, sy = (y + (j + 0.5f) / aa) / h - 0.5f; V o, d; F far;
        if (cam.flat) { V g{cx + sx * units, 0, cy + sy * units * h / w}; d = unit({0, -1, -cam.lean}); o = g - d * (2.2f / -d.y); far = 9; } else { d = unit(cam.f + cam.r * (sx * cam.zoom) + cam.u * (-sy * cam.zoom * h / w)); o = cam.o; far = 60; }
        F t; V c; F a = 1;
        if (!march(o, d, far, t)) { if (clear) continue; c = air(d); }
        else {
          V p = o + d * t; near_ray(p, d, 0, 0.1f, 0); bool ground = p.y < 0.004f; V n = ground && p.y < 0.002f ? V{0, 1, 0} : normal(p); Hit m = world(p); F sh, ao;
          if (clear && ground && m.glow <= 0 && len(m.color - V{0.5f, 0.5f, 0.5f}) < 0.01f) { sh = shadow(p + n * 0.004f, SUN, 6, 0.10f); ao = nook(p, n); a = clamp((1 - mix(0.45f, 1, sh) * mix(0.55f, 1, ao)) * 1.05f); F edge = std::max(std::fabs(sx), std::fabs(sy)) * 2; a *= smooth(1.0f, 0.86f, edge); sum = sum + V{0.06f, 0.035f, 0.05f} * a; alpha += a; continue; }
          c = light(p, d, m, n, sh, ao); if (haze > 0) c = mix(c, air({d.x, 0.02f, d.z}), 1 - std::exp(-haze * std::max(0.f, t - 4)));
        }
        c = {tone(c.x), tone(c.y), tone(c.z)}; sum = sum + c * a; alpha += a;
      }
      uint8_t* q = &out[((size_t)y * w + x) * 4]; if (alpha > 0) { q[0] = clamp(sum.x / alpha) * 255 + 0.5f; q[1] = clamp(sum.y / alpha) * 255 + 0.5f; q[2] = clamp(sum.z / alpha) * 255 + 0.5f; } q[3] = alpha / (aa * aa) * 255 + 0.5f;
    }
  });
  for (auto& t : T) t.join();
}
static void look(V from, V at, F zoom) { cam.flat = false; cam.o = from; cam.f = unit(at - from); cam.r = unit(cross(cam.f, {0, 1, 0})); cam.u = cross(cam.r, cam.f); cam.zoom = zoom; }
static F rnd(int i, int s) { return hash(i, s, 41); }

#include "scenes.h"

int main(int argc, char** argv) {
  std::string mode = argc > 1 ? argv[1] : ""; std::vector<uint8_t> out; cam = {true, 0.42f, {}, {}, {}, {}, 1};
  if (mode == "sprite" && argc > 4) {  // a picture of 1.5 x 1.5 squares; the square itself is in the lower middle
    std::string what = argv[2]; int n = atoi(argv[3]), px = atoi(argv[4]); sprite(what, n); picture(px, px, 1.5f, 0, -0.13f, true, 3, out);
  } else if (mode == "floor" && argc > 3) {
    ground_part = atoi(argv[2]); whole_ground = true; int px = atoi(argv[3]); picture(px * 8, px * 10, 8, 4, 5, false, 2, out);
  } else if (mode == "scene" && argc > 4) { int w = atoi(argv[3]), h = atoi(argv[4]); scene(argv[2], (F)w / h); picture(w, h, 1, 0, 0, false, argc > 5 ? atoi(argv[5]) : 2, out);
  } else { fprintf(stderr, "see the first lines of paint.cpp\n"); return 2; }
  fwrite(out.data(), 1, out.size(), stdout);
}
