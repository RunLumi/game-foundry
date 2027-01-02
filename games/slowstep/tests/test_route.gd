extends "res://tests/base.gd"
## The way across the sheet, the 24 pictures and their files.

const Route = preload("res://scripts/route.gd")
const TARGETS: Array = [20, 40, 80, 1, 7, 13, 21, 33, 39, 57, 79]


func run() -> void:
    for target in TARGETS:
        for kind in range(Route.KINDS):
            _one(target, kind)
    _pictures()
    finish("route")


func _one(target: int, kind: int) -> void:
    var tag: String = "%d steps, kind %d" % [target, kind]
    var cells: PackedInt32Array = Route.map(target, kind)
    var spots: PackedVector2Array = Route.places(target, kind)
    expect(cells.size() == Route.CELLS * Route.CELLS and spots.size() == target, tag + ": sizes")
    var owned: Array = []
    owned.resize(target)
    owned.fill(0)
    var stray: int = 0
    for cell in cells:
        if cell < 0 or cell >= target:
            stray += 1
        else:
            owned[cell] += 1
    expect(stray == 0, tag + ": every cell belongs to a step")
    expect(owned.min() >= ceili(cells.size() * 0.003), "%s: every step owns 0.3 %% of the sheet (least %d cells)" % [tag, owned.min()])
    var rows: int = int(Route.ROWS.get(target, maxi(1, roundi(sqrt(float(target))))))
    var columns: int = ceili(float(target) / rows)
    var outside: int = 0
    var jumps: int = 0
    for k in range(target):
        var p: Vector2 = spots[k]
        if p.x < 0.0 or p.x > 1.0 or p.y < 0.0 or p.y > 1.0:
            outside += 1
        if k > 0:
            var away: Vector2 = (p - spots[k - 1]).abs() * Vector2(columns, rows)
            if away.x + away.y > 2.11:   # one grid cell and the wobble
                jumps += 1
    expect(outside == 0, tag + ": places lie on the sheet")
    expect(jumps == 0, "%s: %d steps jump away from the one before" % [tag, jumps])
    Route._maps.clear()
    expect(Route.map(target, kind) == cells and Route.places(target, kind) == spots, tag + ": the same every time")


func _pictures() -> void:
    var first_bad: int = 0
    var seen_kinds: Dictionary = {}
    for start in range(1, 601):
        var seen: Dictionary = {}
        for n in range(start, start + 24):
            seen[Painting.index_for(Rules.seed_for_walk(n))] = true
        if seen.size() != 24 and first_bad == 0:
            first_bad = start
    expect(first_bad == 0, "24 walks in a row show 24 pictures; walks %d to %d do not" % [first_bad, first_bad + 23])
    for n in range(1, 200):
        seen_kinds[Route.kind_for(Rules.seed_for_walk(n))] = true
    expect(seen_kinds.size() == Route.KINDS, "all four ways are used")
    expect(Painting.NAMES.size() == 24, "24 names")
    var unique: Dictionary = {}
    for name_ in Painting.NAMES:
        unique[name_] = true
    expect(unique.size() == 24, "all names differ")
    for small in [false, true]:
        for i in range(24):
            var path: String = Painting.file(i, small)
            var art: Texture2D = load(path) if ResourceLoader.exists(path) else null
            expect(art != null and art.get_width() > 0 and art.get_width() == art.get_height(), path + " exists and is square")
