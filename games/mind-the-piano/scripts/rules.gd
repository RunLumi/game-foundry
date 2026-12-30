extends RefCounted
## The rules of a room (DESIGN.md › Rules): pure functions, no nodes, no randomness. A position is a
## PackedInt32Array with the anchor square of every piece; piece 0 is the piano. Nothing here
## changes its arguments.

const PIANO := 0
const FLOOR := -1
const PILLAR := -2
const PATH := "res://data/rooms.json"
const PER_CHAPTER := 10
const CELLS := [
	[Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)],
	[Vector2i(0, 0)],
	[Vector2i(0, 0), Vector2i(1, 0)],
	[Vector2i(0, 0), Vector2i(0, 1)],
	[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)],
	[Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2)],
	[Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1)],
	[Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1)],
	[Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1)],
	[Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)],
]

static var _rooms: Array = []


static func _load() -> void:
	if not _rooms.is_empty():
		return
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if not raw is Array:
		push_error("Rooms cannot be read: " + PATH)
		return
	for i in (raw as Array).size():
		var r: Dictionary = raw[i]
		var w := int(r["w"])
		var h := int(r["h"])
		var pillars: Array[int] = []
		for c in w * h:
			if int(r["pillars"]) >> c & 1:
				pillars.append(c)
		var kinds := PackedInt32Array()
		var start := PackedInt32Array()
		for p in r["pieces"]:
			kinds.append(int(p[0]))
			start.append(int(p[1]))
		_rooms.append({"i": i, "ch": int(r["ch"]), "w": w, "h": h, "pillars": pillars, "side": int(r["side"]),
			"goal": int(r["goal"]), "min": int(r["min"]), "states": int(r["states"]), "kinds": kinds, "start": start})


static func count() -> int:
	_load()
	return _rooms.size()


static func room(i: int) -> Dictionary:
	_load()
	return _rooms[i]


static func chapter_of(i: int) -> int:
	return i / PER_CHAPTER


## The squares a piece of this kind covers from anchor `at`; [] when it would leave the room.
static func cells_of(r: Dictionary, kind: int, at: int) -> Array[int]:
	var out: Array[int] = []
	var w: int = r["w"]
	if at < 0 or at >= w * int(r["h"]):
		return out
	for c in CELLS[kind]:
		var x: int = at % w + c.x
		var y: int = at / w + c.y
		if x >= w or y >= int(r["h"]):
			return [] as Array[int]
		out.append(y * w + x)
	return out


## Every square: the piece on it, FLOOR or PILLAR.
static func grid(r: Dictionary, pos: PackedInt32Array) -> PackedInt32Array:
	var g := PackedInt32Array()
	g.resize(int(r["w"]) * int(r["h"]))
	g.fill(FLOOR)
	for c in r["pillars"]:
		g[c] = PILLAR
	for i in pos.size():
		for c in cells_of(r, r["kinds"][i], pos[i]):
			g[c] = i
	return g


static func piece_at(r: Dictionary, pos: PackedInt32Array, cell: int) -> int:
	if cell < 0 or cell >= int(r["w"]) * int(r["h"]):
		return PILLAR
	return grid(r, pos)[cell]


static func _fits(r: Dictionary, g: PackedInt32Array, piece: int, at: int) -> bool:
	var cells := cells_of(r, r["kinds"][piece], at)
	if cells.is_empty():
		return false
	for c in cells:
		if g[c] != FLOOR and g[c] != piece:
			return false
	return true


## Breadth first over anchors: {anchor: the anchor before it}, in the order found.
static func _flood(r: Dictionary, pos: PackedInt32Array, piece: int) -> Dictionary:
	var from := {pos[piece]: -1}
	var g := grid(r, pos)
	var queue: Array[int] = [pos[piece]]
	var w: int = r["w"]
	var n: int = w * int(r["h"])
	var head := 0
	while head < queue.size():
		var p := queue[head]
		head += 1
		for t in [p - 1 if p % w > 0 else -1, p + 1 if p % w < w - 1 else -1, p - w, p + w]:
			if t >= 0 and t < n and not from.has(t) and _fits(r, g, piece, t):
				from[t] = p
				queue.append(t)
	return from


## The anchors a piece can reach in one move, nearest first.
static func reach(r: Dictionary, pos: PackedInt32Array, piece: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	if piece < 0 or piece >= pos.size():
		return out
	for a in _flood(r, pos, piece):
		if a != pos[piece]:
			out.append(a)
	return out


## The way there, one square at a time, both ends included; empty when it cannot be reached.
static func path(r: Dictionary, pos: PackedInt32Array, piece: int, to: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	if piece < 0 or piece >= pos.size():
		return out
	var from := _flood(r, pos, piece)
	if not from.has(to):
		return out
	var p := to
	while p != -1:
		out.insert(0, p)
		p = from[p]
	return out


## The position after a move; the same position when the move is not legal.
static func slide(r: Dictionary, pos: PackedInt32Array, piece: int, to: int) -> PackedInt32Array:
	if solved(r, pos) or not to in reach(r, pos, piece):
		return pos
	var out := pos.duplicate()
	out[piece] = to
	return out


static func solved(r: Dictionary, pos: PackedInt32Array) -> bool:
	return pos[PIANO] == int(r["goal"])


## Plays saved moves from the start. Empty when one is not legal.
static func replay(r: Dictionary, moves: Array) -> PackedInt32Array:
	var pos: PackedInt32Array = r["start"]
	for m in moves:
		if not m is Array or (m as Array).size() != 2 or not (m[0] is int or m[0] is float) or not (m[1] is int or m[1] is float):
			return PackedInt32Array()
		var next := slide(r, pos, int(m[0]), int(m[1]))
		if next == pos:
			return PackedInt32Array()
		pos = next
	return pos


## The key of a position in data/rooms.bin; tools/rooms.c computes the same one.
static func key(r: Dictionary, pos: PackedInt32Array) -> int:
	var b := PackedInt32Array()
	b.resize(int(r["w"]) * int(r["h"]))
	for i in pos.size():
		var v := int(r["kinds"][i]) + 1
		b[pos[i]] += v * 16 if b[pos[i]] != 0 else v
	var h := 2166136261
	for v in b:
		h = ((h ^ v) * 16777619) & 0xFFFFFFFF
	return h
