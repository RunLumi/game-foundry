// What stands in each picture. Included by paint.cpp.
static void add(char kind, F x, F z, F turn = 0, F size = 1, int n = 0, F a = 0, int m = 0, F y = 0) { objs.push_back({kind, {x, y, z}, turn, size, n, a, m}); }
static void pit(F x, F z, F lit, bool full) {
  add('h', x, z, 0, 1, 0, lit > 0 ? 1 : 0); holes.push_back({x, 0, z}); if (lit > 0) holes_lit = lit;
  if (full) add('k', x, z, 0.3f + x, 0.84f, 0, 0.16f, 9, -0.04f);
}

static void sprite(const std::string& what, int n) {
  if (what == "badger") add('b', 0, 0, (n / 4) * 1.5707963f, 1.06f, 0, (n % 4) / 4.0f);  // right, up, left, down; 4 steps each
  else if (what == "glad") add('b', 0, 0.05f, 4.45f, 1.0f, 0, 0, 1);
  else if (what == "pumpkin") add('k', 0, 0, 0.3f, 1, 0, 0, 9);
  else if (what == "rollx") add('k', 0, 0, 0, 1, 0, n * 6.2831853f / 12, 1);
  else if (what == "rollz") add('k', 0, 0, 0, 1, 0, n * 6.2831853f / 12, 2);
  else if (what == "home") { pit(0, 0, 0.30f, true); }
  else if (what == "hatch") pit(0, 0, 0, false);
  else if (what == "thing") add('t', 0, 0, 0, 1, n % 10, 0, n / 10);
}

static void hedge(F x0, F x1, F z, int part, F size = 1.1f) { int i = 0; for (F x = x0; x <= x1; x += size * 0.9f, i++) add('t', x + 0.1f * rnd(i, part), z + 0.16f * (rnd(i, 7) - 0.5f), rnd(i, 3) * 6, size * (0.92f + 0.2f * rnd(i, 9)), i % 9, 0, part); }
static void litter(int count, F x0, F x1, F z0, F z1) { for (int i = 0; i < count; i++) add('l', mix(x0, x1, rnd(i, 11)), mix(z0, z1, rnd(i, 12)), rnd(i, 13) * 6.28f, 0.5f + 0.35f * rnd(i, 14), i % 2, 0, 0, -0.01f); }

static void scene(const std::string& name, F) {
  whole_ground = true; ground_part = 0; haze = 0.05f;
  if (name == "icon") {  // the badger holds on to its pumpkin and looks at us
    SUN = unit({-0.62f, 0.70f, 0.66f}); SUN_C = {2.5f, 1.95f, 1.30f};
    add('b', 0.0f, -0.06f, 4.7124f, 1.62f, 0, 0, 2, 0.02f); add('k', 0.0f, 0.62f, 3.6f, 1.10f, 1, 0.0f, 9, -0.06f);
    hedge(-3, 3, -1.5f, 0, 1.5f); hedge(-3.4f, 3.4f, -2.5f, 0, 2.1f);
    look({0.0f, 1.30f, 3.3f}, {0.0f, 0.64f, 0}, 0.405f);
  } else if (name == "header") {  // evening: the last pumpkin on its way to the light
    SUN = unit({-0.75f, 0.36f, 0.42f}); SUN_C = {1.15f, 0.66f, 0.46f}; SKY = {0.22f, 0.22f, 0.46f}; LOW = {0.16f, 0.11f, 0.12f}; haze = 0.05f; night = 0.62f;
    add('b', -0.52f, 0.12f, -0.50f, 1.25f, 0, 0.17f); add('k', 0.36f, -0.10f, 0.2f, 1.05f, 0, 0.35f, 1); pit(1.38f, 0.0f, 1.0f, false);
    pit(2.75f, -0.75f, 1.0f, true); add('k', -2.25f, -0.55f, 0.6f, 1.1f, 1, 0, 9); add('k', -3.15f, 0.25f, 2.0f, 0.95f, 0, 0, 9);
    add('L', 2.15f, 0.48f, 0.3f, 1.0f); add('L', -1.55f, -0.75f, 0.3f, 1.05f); add('L', 0.45f, -1.05f, 0.3f, 0.9f);
    lamps.push_back({{1.38f, 0.18f, 0.0f}, {3.4f, 1.8f, 0.6f}, 0.55f}); lamps.push_back({{2.15f, 0.22f, 0.48f}, {3.6f, 2.0f, 0.8f}, 0.65f}); lamps.push_back({{-1.55f, 0.24f, -0.75f}, {3.4f, 1.9f, 0.7f}, 0.75f}); lamps.push_back({{0.45f, 0.22f, -1.05f}, {3.4f, 1.9f, 0.7f}, 0.6f}); lamps.push_back({{-0.3f, 0.9f, 1.6f}, {1.5f, 1.0f, 0.6f}, 0.9f});
    hedge(-7, 7, -2.0f, 0, 1.35f); hedge(-8, 8, -3.1f, 1, 1.8f); hedge(-10, 10, -4.6f, 0, 2.4f); add('t', 3.75f, 0.15f, 0.4f, 1.15f, 2, 0, 5); add('t', 4.5f, -0.75f, 0, 1.2f, 4, 0, 5); add('t', -4.1f, -0.45f, 0.5f, 1.15f, 1, 0, 3); litter(26, -5, 5, -1.4f, 1.9f);
    look({0.10f, 1.45f, 4.5f}, {0.10f, 0.33f, 0}, 1.16f);
  } else if (name == "feature") {  // for Google Play: dark hedges on the left for the name, the badger on the right
    SUN = unit({0.55f, 0.50f, 0.62f}); SUN_C = {1.5f, 0.95f, 0.62f}; SKY = {0.22f, 0.24f, 0.44f}; LOW = {0.16f, 0.11f, 0.12f}; haze = 0.04f; night = 0.6f;
    add('b', 1.02f, 0.0f, 3.9f, 1.25f, 0, 0, 2); add('k', 0.86f, 0.62f, 3.4f, 1.0f, 0, 0, 9); add('k', 2.02f, -0.15f, 0.8f, 1.05f, 1, 0, 9); add('L', 0.12f, 0.05f, 0.3f, 1.05f);
    lamps.push_back({{0.12f, 0.24f, 0.05f}, {3.4f, 1.9f, 0.7f}, 0.75f}); lamps.push_back({{0.6f, 0.9f, 1.7f}, {1.7f, 1.1f, 0.65f}, 0.9f});
    hedge(-5, 5, -1.5f, 0, 1.5f); hedge(-6, 6, -2.8f, 1, 2.0f); litter(10, -2, 2.4f, 0.3f, 1.3f);
    look({0.05f, 1.15f, 3.9f}, {0.05f, 0.56f, 0}, 0.98f);
  } else if (name == "search") {  // the garden from above, as in the game
    ground_part = 0; haze = 0; SUN = unit({-0.6f, 0.85f, 0.45f});
    static const char* G[] = {"#########", "###...###", "##.opb.##", "##....P##", "###.o.###", "#########", "#########"};
    for (int y = 0; y < 7; y++) for (int x = 0; x < 9; x++) { F X = x - 4.0f, Z = y - 2.1f; switch (G[y][x]) { case '#': add('t', X, Z, 0, 1.20f, (x * 7 + y * 3) % 9, 0, 0); break; case 'o': pit(X, Z, 0.9f, y == 4); break; case 'p': add('k', X - 0.02f, Z, 0.2f, 1.0f, 0, 0, 9); break; case 'P': add('k', X, Z, 1.2f, 1.0f, 0, 0, 9); break; case 'b': add('b', X + 0.02f, Z, 3.14159f, 1.08f, 0, 0.12f); break; } }
    litter(7, -2.6f, 2.6f, 0.7f, 1.3f); lamps.push_back({{-1.0f, 0.2f, -0.1f}, {2.2f, 1.2f, 0.4f}, 0.4f});
    look({0.0f, 5.6f, 3.1f}, {0.0f, 0.0f, 0.05f}, 0.80f);
  }
}
