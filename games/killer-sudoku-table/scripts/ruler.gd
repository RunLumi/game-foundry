extends RefCounted
## The 45 ruler. Every row, column and box adds up to 45, so whole cages inside one leave a sum
## for the squares they do not cover, and cages that stick out leave a sum for the squares
## outside. Pure arithmetic on what the player can see; it never looks at the solution.

const R = preload("res://scripts/rules.gd")


## Rows, columns or the box a finger passed over, going from square `a` to square `b`.
static func units_between(a: int, b: int) -> Array:
	var rows := absi(R.row(a) - R.row(b))
	var cols := absi(R.col(a) - R.col(b))
	if cols > rows * 2 and cols > 0:
		return range(mini(R.row(a), R.row(b)), maxi(R.row(a), R.row(b)) + 1)
	if rows > cols * 2 and rows > 0:
		return range(9 + mini(R.col(a), R.col(b)), 9 + maxi(R.col(a), R.col(b)) + 1)
	return [18 + R.box(a)]


## {"cells", "lit", "sum", "text", "inside"}: the squares measured, the open squares the sum is
## for, that sum, and the arithmetic in figures only, so it reads the same in every language.
static func measure(p: Dictionary, vals: Array, units: Array) -> Dictionary:
	var both := sides(p, vals, units, R.cage_cells(p))
	var a: Dictionary = both[0]
	var b: Dictionary = both[1]
	var out := b if not b["lit"].is_empty() and (a["lit"].is_empty() or b["lit"].size() < a["lit"].size()) else a
	var cells := {}
	for u in units:
		for c in R.units()[u]:
			cells[c] = true
	out["cells"] = cells.keys()
	return out


## Both sums: for the squares inside that whole cages leave over, and for those sticking out.
static func sides(p: Dictionary, vals: Array, units: Array, cages: Array) -> Array:
	var area := {}
	for u in units:
		for c in R.units()[u]:
			area[c] = true
	var target := 45 * units.size()
	var whole := 0
	var over := 0
	var inside: Array = []
	var outside: Array = []
	var met := {}
	for c in area:
		met[int(p["cage"][c])] = true
	for k in met:
		var cells: Array = cages[k]
		var within: Array = cells.filter(func(c: int) -> bool: return area.has(c))
		over += int(p["sums"][k])
		if within.size() == cells.size():
			whole += int(p["sums"][k])
		else:
			inside.append_array(within)
			outside.append_array(cells.filter(func(c: int) -> bool: return not area.has(c)))
	return [_side(vals, inside, target, whole, true), _side(vals, outside, over, target, false)]


static func _side(vals: Array, squares: Array, from: int, minus: int, inside: bool) -> Dictionary:
	var lit: Array = []
	var text := "%d − %d" % [from, minus]
	var left := from - minus
	for c in squares:
		var d := int(vals[c])
		if d == 0:
			lit.append(c)
		else:
			left -= d
			text += " − %d" % d
	return {"lit": lit, "sum": left, "text": "%s = %d" % [text, left], "inside": inside, "count": squares.size()}
