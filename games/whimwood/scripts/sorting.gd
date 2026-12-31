extends RefCounted
## Which drawer a loose piece lies in. Every piece has exactly one: rim pieces in the first, figures in
## the second, and the rest in three equal parts from light to dark, so no drawer depends on telling
## colours apart. Pure.

const Cut = preload("res://scripts/cut.gd")

const DRAWERS := 5


## Piece number -> drawer. `small` is a small copy of the picture.
static func drawers(pieces: Array, small: Image) -> Array:
	var out := []
	var inner := []
	for i in pieces.size():
		var p: Dictionary = pieces[i]
		out.append(1 if p["figure"] != "" else 0)
		if p["figure"] == "" and not p["edge"]:
			inner.append([brightness(p, small), i])
	inner.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0] or (a[0] == b[0] and a[1] < b[1]))
	for k in inner.size():
		out[inner[k][1]] = 2 + k * 3 / inner.size()
	return out


## Mean brightness of the paint on a piece, 0 to 1.
static func brightness(piece: Dictionary, small: Image) -> float:
	var k := Vector2(small.get_width() / Cut.W, small.get_height() / Cut.H)
	var box: Rect2 = piece["box"]
	var sum := 0.0
	var n := 0
	for y in range(int(box.position.y * k.y), mini(small.get_height(), int(box.end.y * k.y) + 1)):
		for x in range(int(box.position.x * k.x), mini(small.get_width(), int(box.end.x * k.x) + 1)):
			if Geometry2D.is_point_in_polygon((Vector2(x, y) + Vector2(0.5, 0.5)) / k, piece["poly"]):
				sum += small.get_pixel(x, y).get_luminance()
				n += 1
	return sum / maxi(1, n)


## The order in a drawer: mixed, and the same for the same cut.
static func mixed(ids: Array, seed_no: int) -> Array:
	var keyed := ids.map(func(i: int) -> Array: return [hash([seed_no, i, "drawer"]), i])
	keyed.sort()
	return keyed.map(func(p: Array) -> int: return p[1])
