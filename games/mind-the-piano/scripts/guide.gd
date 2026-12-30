extends RefCounted
## What a hint knows: the least number of moves to the door from any position that can be reached,
## looked up in data/rooms.bin (made by tools/rooms.c, proved by tools/verify_rooms.py).
## File: "MTP1", the number of rooms, then for each room its offset and its number of positions; at
## the offset all keys (32 bit, rising), then all distances (8 bit).

const R = preload("res://scripts/rules.gd")
const PATH := "res://data/rooms.bin"

static var _room := -1
static var _keys := PackedInt64Array()
static var _dist := PackedByteArray()


static func _open(i: int) -> bool:
	if _room == i:
		return true
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null or f.get_buffer(4).get_string_from_ascii() != "MTP1" or i >= f.get_32():
		push_error("The hint table cannot be read")
		return false
	f.seek(8 + i * 8)
	var at := f.get_32()
	var n := f.get_32()
	f.seek(at)
	var raw := f.get_buffer(n * 4).to_int32_array()
	_keys.resize(n)
	for k in n:
		_keys[k] = raw[k] & 0xFFFFFFFF
	_dist = f.get_buffer(n)
	_room = i
	return true


static func left(r: Dictionary, pos: PackedInt32Array) -> int:
	if not _open(r["i"]):
		return -1
	var key := R.key(r, pos)
	var at := _keys.bsearch(key)
	return _dist[at] if at < _keys.size() and _keys[at] == key else -1


## A move on a shortest way out. The same position always gives the same move.
static func next(r: Dictionary, pos: PackedInt32Array) -> Dictionary:
	var now := left(r, pos)
	if now <= 0:
		return {}
	for piece in pos.size():
		for to in R.reach(r, pos, piece):
			var then := pos.duplicate()
			then[piece] = to
			if left(r, then) == now - 1:
				return {"piece": piece, "to": to, "left": now}
	return {}
