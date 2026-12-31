extends RefCounted
## Saws a picture into pieces. The board is always 300 by 400 units. A grid with uneven corners gets a
## knob on every inner edge, no two alike; then figures are cut out over some of the corners. The same
## seed gives the same cut. Pure: no nodes, no files.
##
## Piece numbers never depend on the seed: 0 to cols*rows-1 are the grid, row by row; the figures follow.

const Figures = preload("res://scripts/figures.gd")

const W := 300.0
const H := 400.0
## Sizes by name: columns, rows, figures.
const SIZES := {"small": [4, 5, 3], "middle": [5, 7, 5], "large": [6, 8, 6]}
const ORDER := ["small", "middle", "large"]
const TRIES := 40
const REPAIRS := 6

static var _outlines := {}
static var why := {}  # how often a try was thrown away, for tools/measure_cuts.gd


static func count(size_name: String) -> int:
	var s: Array = SIZES[size_name]
	return s[0] * s[1] + s[2]


## {"cell": Vector2, "pieces": [{"poly", "home", "box", "edge", "figure"}]}
static func make(size_name: String, figures: Array, seed_no: int) -> Dictionary:
	for k in TRIES:
		var got := _try(size_name, figures, hash([seed_no, size_name, k]))
		if not got.is_empty():
			return got
	return {}


static func outline(figure: String) -> PackedVector2Array:
	if not _outlines.has(figure):
		var raw: Array = Figures.OUTLINES[figure]
		var p := PackedVector2Array()
		for i in range(0, raw.size(), 2):
			p.append(Vector2(raw[i], raw[i + 1]))
		_outlines[figure] = p
	return _outlines[figure]


static func area(p: PackedVector2Array) -> float:
	var a := 0.0
	for i in p.size():
		a += p[i].cross(p[(i + 1) % p.size()])
	return absf(a) / 2.0


static func _try(size_name: String, figures: Array, seed_no: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_no
	var cols: int = SIZES[size_name][0]
	var rows: int = SIZES[size_name][1]
	var cell := Vector2(W / cols, H / rows)
	var corner := {}
	for y in rows + 1:
		for x in cols + 1:
			var p := Vector2(x * cell.x, y * cell.y)
			if x > 0 and x < cols:
				p.x += rng.randf_range(-0.09, 0.09) * cell.x
			if y > 0 and y < rows:
				p.y += rng.randf_range(-0.09, 0.09) * cell.y
			corner[Vector2i(x, y)] = p
	var spots := _spots(rng, cols, rows, SIZES[size_name][2])
	if spots.is_empty():
		return _no("no room")
	var holes: Array[PackedVector2Array] = []
	for i in spots.size():
		holes.append(_place(outline(figures[i]), corner[spots[i]], cell, rng))
	# Edges are named (x, y, 0) from corner (x, y) to the right and (x, y, 1) downwards.
	var edges := {}
	for y in rows + 1:
		for x in cols + 1:
			for way in 2:
				if (x < cols) if way == 0 else (y < rows):
					edges[Vector3i(x, y, way)] = _edge(corner, Vector3i(x, y, way), cols, rows, holes, rng, true)
	# Saw; wherever a piece would be a splinter, saw its edges again, at last without knobs.
	var small := minf(cell.x, cell.y)
	var grid := []
	var boxes: Array[Rect2] = []
	for h in holes:
		boxes.append(_box(h))
	var parts := {}  # cell -> what the figures leave of it; only cells with new edges are sawn again
	var fine := {}  # pieces already found solid, by their outline
	for turn in REPAIRS:
		grid = _saw(edges, cols, rows, holes, boxes, parts)
		if grid.is_empty():
			return _no("loose bit")
		var bad := []
		for i in grid.size():
			var id := hash(grid[i])
			if not fine.has(id):
				if _solid(grid[i], small):
					fine[id] = true
				else:
					bad.append(i)
		if bad.is_empty():
			break
		if turn == REPAIRS - 1:
			return _no("splinter")
		for i: int in bad:
			for e in _around(i % cols, i / cols):
				edges[e] = _edge(corner, e, cols, rows, holes, rng, turn < 2)
				parts.erase(Vector2i(e.x, e.y))
				parts.erase(Vector2i(e.x, e.y - 1) if e.z == 0 else Vector2i(e.x - 1, e.y))
	var pieces := []
	var total := 0.0
	for i in grid.size():
		var x := i % cols
		var y := i / cols
		pieces.append(_piece(grid[i], x == 0 or y == 0 or x == cols - 1 or y == rows - 1, ""))
	for i in holes.size():
		pieces.append(_piece(holes[i], false, figures[i]))
	for p in pieces:
		total += area(p["poly"])
	if absf(total - W * H) > 0.4:
		return _no("overlap")
	return {"cell": cell, "pieces": pieces}


static func _around(x: int, y: int) -> Array[Vector3i]:
	return [Vector3i(x, y, 0), Vector3i(x + 1, y, 1), Vector3i(x, y + 1, 0), Vector3i(x, y, 1)]


## The grid pieces without the figures. Where a figure saws a bit off a piece, the bit stays with the
## neighbour it touches. Empty when a bit has no neighbour.
static func _saw(edges: Dictionary, cols: int, rows: int, holes: Array[PackedVector2Array], boxes: Array[Rect2], known: Dictionary) -> Array:
	var out := []
	var bits := []
	for y in rows:
		for x in cols:
			var here := Vector2i(x, y)
			if not known.has(here):
				known[here] = _without(edges, here, holes, boxes)
			var parts: Array[PackedVector2Array] = known[here]
			if parts.is_empty():
				return []
			out.append(parts[0])
			for i in range(1, parts.size()):
				bits.append([Vector2i(x, y), parts[i]])
	for b in bits:
		if area(b[1]) < 0.05:
			continue
		var home := false
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n: Vector2i = b[0] + step
			if n.x < 0 or n.y < 0 or n.x >= cols or n.y >= rows:
				continue
			var both := Geometry2D.merge_polygons(out[n.y * cols + n.x], b[1])
			if both.size() == 1:
				out[n.y * cols + n.x] = both[0]
				home = true
				break
		if not home:
			return []
	return out


## One grid piece with the figures sawn out of it, the biggest part first.
static func _without(edges: Dictionary, here: Vector2i, holes: Array[PackedVector2Array], boxes: Array[Rect2]) -> Array[PackedVector2Array]:
	var poly := PackedVector2Array()
	var e := _around(here.x, here.y)
	_join(poly, edges[e[0]], false)
	_join(poly, edges[e[1]], false)
	_join(poly, edges[e[2]], true)
	_join(poly, edges[e[3]], true)
	var parts: Array[PackedVector2Array] = [poly]
	var box := _box(poly)
	for i in holes.size():
		if not box.intersects(boxes[i]):
			continue
		var next: Array[PackedVector2Array] = []
		for part in parts:
			next.append_array(Geometry2D.clip_polygons(part, holes[i]))
		parts = next
	if parts.size() > 1:
		parts.sort_custom(func(a: PackedVector2Array, b: PackedVector2Array) -> bool: return area(a) > area(b))
	return parts


static func _box(p: PackedVector2Array) -> Rect2:
	var box := Rect2(p[0], Vector2.ZERO)
	for q in p:
		box = box.expand(q)
	return box


static func _no(reason: String) -> Dictionary:
	why[reason] = int(why.get(reason, 0)) + 1
	return {}


## Corners for the figures, at least two apart, so that every figure lies among ordinary pieces.
static func _spots(rng: RandomNumberGenerator, cols: int, rows: int, n: int) -> Array[Vector2i]:
	for _k in 30:
		var free: Array[Vector2i] = []
		for y in range(1, rows):
			for x in range(1, cols):
				free.append(Vector2i(x, y))
		var out: Array[Vector2i] = []
		while out.size() < n and not free.is_empty():
			var p := free[rng.randi_range(0, free.size() - 1)]
			out.append(p)
			free = free.filter(func(q: Vector2i) -> bool: return maxi(absi(q.x - p.x), absi(q.y - p.y)) >= 2)
		if out.size() == n:
			return out
	return []


static func _place(shape: PackedVector2Array, where: Vector2, cell: Vector2, rng: RandomNumberGenerator) -> PackedVector2Array:
	var reach := 0.0
	for p in shape:
		reach = maxf(reach, maxf(absf(p.x), absf(p.y)))
	var s := minf(sqrt(cell.x * cell.y) * 1.02, 0.72 * minf(cell.x, cell.y) / reach)
	var turn := Transform2D(deg_to_rad(rng.randf_range(-16.0, 16.0)), Vector2(s, s), 0.0, where)
	return turn * shape


## The saw's way along an edge. The rim is straight. A knob keeps clear of the figures.
static func _edge(corner: Dictionary, e: Vector3i, cols: int, rows: int, holes: Array[PackedVector2Array], rng: RandomNumberGenerator, knob: bool) -> PackedVector2Array:
	var a: Vector2 = corner[Vector2i(e.x, e.y)]
	var b: Vector2 = corner[Vector2i(e.x + 1, e.y) if e.z == 0 else Vector2i(e.x, e.y + 1)]
	if (e.y == 0 or e.y == rows) if e.z == 0 else (e.x == 0 or e.x == cols):
		return PackedVector2Array([a, b])
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	var bow := rng.randf_range(-0.045, 0.045)
	if knob:
		for t: float in [rng.randf_range(0.43, 0.57), 0.3, 0.7, 0.24, 0.76]:
			var line := _knob(a, b, t, side, bow, rng)
			if not _touches(line, holes, a.distance_to(b) * 0.075):
				return line
	return _wave(a, b, bow)


## Would the knob (the middle of the line) come too near a figure?
static func _touches(line: PackedVector2Array, holes: Array[PackedVector2Array], gap: float) -> bool:
	var knob := line.slice(7, line.size() - 7)
	var near := _box(knob).grow(gap)
	for h in holes:
		if h[0].distance_squared_to(knob[0]) > 40000.0 or not near.intersects(_box(h)):
			continue
		if not Geometry2D.intersect_polygons(knob, h).is_empty():
			return true
		for i in range(7, line.size() - 7, 2):
			if Geometry2D.is_point_in_polygon(line[i], h):
				return true
			for k in range(0, h.size(), 3):
				if line[i].distance_squared_to(h[k]) < gap * gap:
					return true
	return false


static func _wave(a: Vector2, b: Vector2, bow: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := (b - a).orthogonal()
	for i in 13:
		var t := i / 12.0
		out.append(a.lerp(b, t) + n * sin(t * TAU) * bow)
	return out


## A line with one knob: a neck and a round, wide or leaning head.
static func _knob(a: Vector2, b: Vector2, t: float, side: float, bow: float, rng: RandomNumberGenerator) -> PackedVector2Array:
	var neck := rng.randf_range(0.050, 0.068)
	var rx := rng.randf_range(0.098, 0.128)
	var ry := rng.randf_range(0.085, 0.112)
	var lift := ry + rng.randf_range(0.055, 0.085)
	var lean := rng.randf_range(-0.30, 0.30)
	var pts := PackedVector2Array()
	for i in 8:  # from the corner to the foot of the neck
		var u := i / 7.0
		pts.append(Vector2(u * (t - neck * 1.5), sin(u * PI) * bow))
	var open := asin(clampf(neck / rx, 0.0, 0.95))
	for i in 21:  # round the head
		var ang := lerpf(PI / 2.0 + open, PI * 2.5 - open, i / 20.0)
		var q := Vector2(cos(ang) * rx, lift - sin(ang) * ry)
		pts.append(Vector2(t, 0.0) + q.rotated(lean * clampf(q.y / lift, 0.0, 1.0)))
	for i in 8:
		var u := i / 7.0
		pts.append(Vector2(lerpf(t + neck * 1.5, 1.0, u), -sin(u * PI) * bow))
	var along := b - a
	var up := along.orthogonal() * side
	var out := PackedVector2Array()
	for p in pts:
		out.append(a + along * p.x + up * p.y)
	return out


static func _join(poly: PackedVector2Array, line: PackedVector2Array, backwards: bool) -> void:
	var l := line.duplicate()
	if backwards:
		l.reverse()
	poly.append_array(l.slice(0, l.size() - 1))


## No splinters and no neck so thin that wood would break there.
static func _solid(poly: PackedVector2Array, small: float) -> bool:
	if Geometry2D.triangulate_polygon(poly).is_empty():
		return false
	var core := Geometry2D.offset_polygon(poly, -0.028 * small, Geometry2D.JOIN_ROUND)
	if core.size() != 1:
		return false
	return area(core[0]) > 0.42 * small * small


static func _piece(poly: PackedVector2Array, edge: bool, figure: String) -> Dictionary:
	var box := _box(poly)
	return {"poly": poly, "box": box, "home": box.get_center(), "edge": edge, "figure": figure,
		"tri": Geometry2D.triangulate_polygon(poly)}
