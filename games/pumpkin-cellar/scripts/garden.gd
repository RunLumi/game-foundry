extends RefCounted
## The rules. A garden is at most 7 squares wide and 9 tall, so a set of squares is one whole number: bit y * 7 + x.
## Everything here is a pure function of such sets; no nodes, no chance.
## garden: {"floor", "goals", "start", "man", "live", "pushes", "w", "h"}; `live` are the squares from which a single
## pumpkin can still reach a hole.

const W := 7
const H := 9
const ALL := 9223372036854775807
const RIGHT := 0
const DOWN := 1
const LEFT := 2
const UP := 3
const STEP := [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]

static var _first := _column(0)
static var _last := _column(W - 1)
static var _index := {}


static func _column(x: int) -> int:
	var m := 0
	for y in H:
		m |= 1 << (y * W + x)
	return m


static func read(rows: Array) -> Dictionary:
	var g := {"floor": 0, "goals": 0, "start": 0, "man": 0, "w": String(rows[0]).length(), "h": rows.size()}
	for y in rows.size():
		for x in String(rows[y]).length():
			var bit := 1 << (y * W + x)
			var c: String = rows[y][x]
			if c != "#":
				g["floor"] |= bit
			if c == "o":
				g["goals"] |= bit
			if c == "p":
				g["start"] |= bit
			if c == "b":
				g["man"] = bit
	g["live"] = _living(g["floor"], g["goals"])
	return g


# ── sets of squares ─────────────────────────────────────────────────────────
## The set moved by one square; what would leave the sheet is dropped.
static func go(s: int, d: int) -> int:
	match d:
		RIGHT:
			return (s & ~_last) << 1
		DOWN:
			return (s << W) & ALL
		LEFT:
			return (s & ~_first) >> 1
	return s >> W


static func back(d: int) -> int:
	return (d + 2) % 4


static func flood(from: int, free: int) -> int:
	var r := from & free
	while true:
		var n := (r | ((r & ~_last) << 1) | ((r << W) & ALL) | ((r & ~_first) >> 1) | (r >> W)) & free
		if n == r:
			break
		r = n
	return r


static func count(s: int) -> int:
	var n := 0
	while s:
		s &= s - 1
		n += 1
	return n


## The squares of a set, one bit each, in reading order.
static func each(s: int) -> Array[int]:
	var out: Array[int] = []
	while s:
		out.append(s & -s)
		s &= s - 1
	return out


static func number(bit: int) -> int:
	if _index.is_empty():
		for i in W * H:
			_index[1 << i] = i
	return _index.get(bit, -1)


static func at(bit: int) -> Vector2i:
	var i := number(bit)
	return Vector2i(i % W, i / W)


static func bit_of(p: Vector2i) -> int:
	return 1 << (p.y * W + p.x) if p.x >= 0 and p.y >= 0 and p.x < W and p.y < H else 0


## A pumpkin is pulled backwards from the holes; the badger needs a free square behind it.
static func _living(ground: int, goals: int) -> int:
	var live := goals
	while true:
		var n := live
		for d in 4:
			n |= go(go(go(live, d) & ground, d) & ground, back(d))
		if n == live:
			break
		live = n
	return live


# ── play ────────────────────────────────────────────────────────────────────
static func is_done(g: Dictionary, boxes: int) -> bool:
	return boxes == g["goals"]


static func reach(g: Dictionary, boxes: int, man: int) -> int:
	return flood(man, g["floor"] & ~boxes)


## The badger's way as a list of directions; empty when there is none.
static func walk(free: int, from: int, to: int) -> Array[int]:
	var out: Array[int] = []
	if from == to or not flood(from, free) & to:
		return out
	var rings: Array[int] = [from]
	var seen := from
	while not rings[-1] & to:
		var r := rings[-1]
		var n := (go(r, 0) | go(r, 1) | go(r, 2) | go(r, 3)) & free & ~seen
		seen |= n
		rings.append(n)
	var here := to
	for k in range(rings.size() - 2, -1, -1):
		for d in 4:
			var before := go(here, back(d))
			if before & rings[k]:
				out.push_front(d)
				here = before
				break
	return out


## Every square the pumpkin `box` can be rolled to while the others stay: square -> pushes [[square, direction], ...],
## as few as possible.
static func trips(g: Dictionary, boxes: int, man: int, box: int) -> Dictionary:
	var others := boxes & ~box
	var ground: int = g["floor"] & ~others
	var nodes: Array = [[box, man, -1, -1]]
	var seen := {box: flood(man, ground & ~box)}
	var first := {}
	var i := 0
	while i < nodes.size():
		var b: int = nodes[i][0]
		var can := flood(nodes[i][1], ground & ~b)
		for d in 4:
			var to := go(b, d)
			if not go(can, d) & b or not to & ground:
				continue
			if int(seen.get(to, 0)) & b:
				continue
			seen[to] = int(seen.get(to, 0)) | flood(b, ground & ~to)
			nodes.append([to, b, i, d])
			if to != box and not first.has(to):
				first[to] = nodes.size() - 1
		i += 1
	var out := {}
	for to in first:
		var way := []
		var k: int = first[to]
		while nodes[k][2] >= 0:
			way.push_front([nodes[nodes[k][2]][0], nodes[k][3]])
			k = nodes[k][2]
		out[to] = way
	return out


## The pushes with the badger's walks between them: {"steps": [[direction, pushed], ...], "boxes", "man"}.
## Empty steps when a push is against the rules.
static func perform(g: Dictionary, boxes: int, man: int, pushes: Array) -> Dictionary:
	var steps := []
	var now := boxes
	var who := man
	for p in pushes:
		var b: int = p[0]
		var d: int = p[1]
		var behind := go(b, back(d))
		var to := go(b, d)
		var free: int = g["floor"] & ~now
		if not b & now or not to & free or not flood(who, free) & behind:
			return {"steps": [], "boxes": boxes, "man": man}
		for s in walk(free, who, behind):
			steps.append([s, false])
		steps.append([d, true])
		now = (now ^ b) | to
		who = b
	return {"steps": steps, "boxes": now, "man": who}


## The pumpkins that can never reach a hole again: on a dead square, or wedged for good.
static func stuck(g: Dictionary, boxes: int) -> int:
	var held := boxes  # taken as wedged until one of them turns out to move
	var ground: int = g["floor"]
	while true:
		var loose := 0
		for b in each(held):
			for d in [RIGHT, DOWN]:
				var a := go(b, d)
				var z := go(b, back(d))
				if a & ground & ~held and z & ground & ~held:
					loose |= b
		if not loose:
			break
		held &= ~loose
	return (held & ~int(g["goals"])) | (boxes & ~int(g["live"]))


# ── saved positions: [badger, pumpkin, pumpkin, ...] as square numbers ──────
static func pack(boxes: int, man: int) -> Array:
	var out := [number(man)]
	for b in each(boxes):
		out.append(number(b))
	return out


## [boxes, man], or [] when it is no position of this garden.
static func unpack(g: Dictionary, v: Variant) -> Array:
	if not v is Array or v.size() != count(g["goals"]) + 1:
		return []
	var bits: Array[int] = []
	for n in v:
		if not (n is int or n is float) or is_nan(float(n)) or float(n) != floorf(float(n)) or n < 0 or n >= W * H:
			return []
		bits.append(1 << int(n))
	var boxes := 0
	for b in bits.slice(1):
		if boxes & b or not b & int(g["floor"]):
			return []
		boxes |= b
	return [boxes, bits[0]] if bits[0] & int(g["floor"]) & ~boxes else []
