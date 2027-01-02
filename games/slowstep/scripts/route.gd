extends RefCounted
## The way a walk takes across the sheet of paper. Pure and fixed: the same length and kind always
## give the same places. Step k makes the part of the picture round place k appear. Places are
## normalised to the sheet, 0.0 to 1.0, and every cell of the map belongs to exactly one step.

const CELLS: int = 64
const KINDS: int = 4   # 0 up the sheet from the left, 1 up from the right, 2 across, 3 inwards
const ROWS: Dictionary = {20: 5, 40: 8, 80: 10}

static var _maps: Dictionary = {}


static func kind_for(seed_value: int) -> int:
    return posmod(seed_value / 24, KINDS)


## Ordered places of the steps.
static func places(target: int, kind: int) -> PackedVector2Array:
    var rows: int = int(ROWS.get(target, maxi(1, roundi(sqrt(float(target))))))
    var columns: int = ceili(float(target) / float(rows))
    var cells: Array = _inwards(rows, columns) if kind == 3 else _to_and_fro(rows, columns, kind)
    var out := PackedVector2Array()
    for k in range(target):
        var cell: Vector2i = cells[k]
        var wobble := Vector2(unit(k, kind * 2 + 1) - 0.5, unit(k, kind * 2 + 2) - 0.5) * 0.55
        out.append(Vector2((float(cell.x) + 0.5 + wobble.x) / float(columns), (float(cell.y) + 0.5 + wobble.y) / float(rows)))
    return out


static func _to_and_fro(rows: int, columns: int, kind: int) -> Array:
    var out: Array = []
    if kind == 2:
        for x in range(columns):
            for i in range(rows):
                out.append(Vector2i(x, rows - 1 - i if x % 2 == 0 else i))
        return out
    for i in range(rows):
        for j in range(columns):
            var from_left: bool = (i % 2 == 0) == (kind == 0)
            out.append(Vector2i(j if from_left else columns - 1 - j, rows - 1 - i))
    return out


static func _inwards(rows: int, columns: int) -> Array:
    var out: Array = []
    var left: int = 0
    var right: int = columns - 1
    var top: int = 0
    var bottom: int = rows - 1
    while left <= right and top <= bottom:
        for x in range(left, right + 1):
            out.append(Vector2i(x, bottom))
        for y in range(bottom - 1, top - 1, -1):
            out.append(Vector2i(right, y))
        if top < bottom:
            for x in range(right - 1, left - 1, -1):
                out.append(Vector2i(x, top))
        if left < right:
            for y in range(top + 1, bottom):
                out.append(Vector2i(left, y))
        left += 1
        right -= 1
        top += 1
        bottom -= 1
    return out


## The number of the step that paints each cell, CELLS x CELLS, row by row. Kept once made.
static func map(target: int, kind: int) -> PackedInt32Array:
    var key: String = "%d:%d" % [target, kind]
    if _maps.has(key):
        return _maps[key]
    var spots: PackedVector2Array = places(target, kind)
    var out := PackedInt32Array()
    out.resize(CELLS * CELLS)
    for y in range(CELLS):
        for x in range(CELLS):
            var p := Vector2((float(x) + 0.5) / CELLS, (float(y) + 0.5) / CELLS)
            # Brush marks are not straight: bend the borders a little.
            p += Vector2(sin(p.y * 31.0 + p.x * 9.0), sin(p.x * 27.0 - p.y * 11.0)) * 0.012
            var best: int = 0
            var nearest: float = INF
            for k in range(target):
                var d: float = p.distance_squared_to(spots[k])
                if d < nearest:
                    nearest = d
                    best = k
            out[y * CELLS + x] = best
    _maps[key] = out
    return out


## Fixed pseudo-random number 0.0 .. 1.0 from whole numbers only, equal on every device.
static func unit(index: int, salt: int) -> float:
    var h: int = posmod(index * 12345 + salt * 2654435 + 1103515245, 2147483647)
    h = posmod(h * 48271 + 11, 2147483647)
    h = posmod(h * 48271 + 11, 2147483647)
    return float(h) / 2147483647.0
