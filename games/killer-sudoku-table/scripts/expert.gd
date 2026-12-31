extends RefCounted
## Reasons for the Expert book. A step either fills a square or crosses out numbers that cannot
## go somewhere. Crossed-out numbers the player accepted come in as `ruled` (a mask per square);
## they follow from the board alone, so they stay true whatever is filled in or taken back.
##
## plan() finds the shortest line of thought to the next number: it widens round by round, every
## reason at once, until a square can be filled, then drops each step the ending does not need.
##
## A step: {"kind", "cell", "marks": lit squares, "text"} plus "digit" for a number, or
## "drop": {square: mask} for numbers to cross out.

const R = preload("res://scripts/rules.gd")
const S = preload("res://scripts/solver.gd")
const L = preload("res://scripts/logic.gd")
const Ruler = preload("res://scripts/ruler.gd")
const I18n = preload("res://scripts/i18n.gd")

const MAX_ROUNDS := 40


## Numbers each open square can still take: not in its row, column, box or cage, not ruled out.
static func candidates(p: Dictionary, vals: Array, ruled: Array = []) -> PackedInt32Array:
	var st := L._state(p, vals)
	var out := PackedInt32Array()
	out.resize(R.CELLS)
	for i in R.CELLS:
		if int(vals[i]) != 0:
			continue
		var gone: int = st["row"][R.row(i)] | st["col"][R.col(i)] | st["box"][R.box(i)] | st["used"][int(p["cage"][i])]
		if not ruled.is_empty():
			gone |= int(ruled[i])
		out[i] = R.FULL & ~gone
	return out


## The steps to the next number, the number last. Empty only on a full or a wrong board.
static func plan(p: Dictionary, vals: Array, ruled: Array = []) -> Array:
	var ctx := {"p": p, "vals": vals, "cages": R.cage_cells(p), "start": candidates(p, vals, ruled)}
	var cand: PackedInt32Array = ctx["start"].duplicate()
	var steps: Array = []
	for _round in MAX_ROUNDS:
		var end := _placement(ctx, cand)
		if not end.is_empty():
			return _trim(ctx, steps, end)
		var next := cand.duplicate()
		var moved := false
		for src in _sources(ctx, cand):
			var drop := _derive(ctx, src, cand)
			for c in drop.keys():
				if int(next[c]) & int(drop[c]) == 0:
					drop.erase(c)
				else:
					next[c] &= ~int(drop[c])
			if not drop.is_empty():
				steps.append({"src": src, "drop": drop})
				moved = true
		if not moved:
			return []
		cand = next
	return []


static func finishes(p: Dictionary) -> bool:
	var vals: Array = []
	vals.resize(R.CELLS)
	vals.fill(0)
	var ctx := {"p": p, "vals": vals, "cages": R.cage_cells(p)}
	var cand := candidates(p, vals)
	for _n in 400:
		var end := _placement(ctx, cand)
		if not end.is_empty():
			if int(end["digit"]) != int(p["solution"][end["cell"]]):
				return false
			vals[end["cell"]] = end["digit"]
			var fresh := candidates(p, vals)
			for i in R.CELLS:
				cand[i] &= fresh[i]
			continue
		if R.is_full(vals):
			return true
		var moved := false
		for src in _sources(ctx, cand):
			var drop := _derive(ctx, src, cand)
			for c in drop:
				moved = moved or int(cand[c]) & int(drop[c]) != 0
				cand[c] &= ~int(drop[c])
		if not moved:
			return false
	return false


# ── numbers ─────────────────────────────────────────────────────────────────
static func _placement(ctx: Dictionary, cand: PackedInt32Array) -> Dictionary:
	var vals: Array = ctx["vals"]
	var p: Dictionary = ctx["p"]
	for k in ctx["cages"].size():
		var open := _open(vals, ctx["cages"][k])
		if open.size() == 1:
			var rest := _left(p, vals, ctx["cages"][k], k)
			var total := int(p["sums"][k])
			return _number(open[0], rest, "cage_sum", ctx["cages"][k],
				I18n.t("This cage totals %d and the other cells add to %d, so this cell is %d.") % [total, total - rest, rest])
	for i in R.CELLS:
		if int(vals[i]) == 0 and R.pop(cand[i]) == 1:
			var d: int = R.digits_of(cand[i])[0]
			return _number(i, d, "naked", [], I18n.t("Only %d is left for this square.") % d)
	for u in 27:
		for d in range(1, 10):
			var spots := _spots(cand, u, d)
			if spots.size() == 1 and not _has(vals, u, d):
				return _number(spots[0], d, "hidden", R.units()[u], I18n.t("In this %s, %d has no other place to go.") % [R.unit_name(u), d])
	for u in 27:
		var sides := Ruler.sides(p, vals, [u], ctx["cages"])
		for m in sides:
			if m["lit"].size() != 1 or int(m["sum"]) < 1 or int(m["sum"]) > 9:
				continue
			var marks: Array = R.units()[u].duplicate()
			if m["inside"]:
				return _number(m["lit"][0], m["sum"], "innie", marks,
					I18n.t("Every %s adds up to 45. Whole cages and placed numbers make %d, so this square is %d.") % [R.unit_name(u), 45 - int(m["sum"]), m["sum"]], [u])
			marks.append(m["lit"][0])
			# With more squares outside, some filled, the sum in figures says it, as on the ruler.
			return _number(m["lit"][0], m["sum"], "outie", marks, m["text"] if m["count"] > 1 else
				I18n.t("The cages over this %s stick out by one cell, which must be %d.") % [R.unit_name(u), m["sum"]], [u])
	return {}


static func _number(cell: int, digit: int, kind: String, marks: Array, text: String, units: Array = []) -> Dictionary:
	return {"cell": cell, "digit": digit, "kind": kind, "marks": marks, "text": text, "units": units}


# ── numbers to cross out ────────────────────────────────────────────────────
## Every place a reason could apply. A source holds all that _derive() needs to find it again.
static func _sources(ctx: Dictionary, cand: PackedInt32Array) -> Array:
	var out: Array = []
	var vals: Array = ctx["vals"]
	for k in ctx["cages"].size():
		var open := _open(vals, ctx["cages"][k])
		if open.size() < 2:
			continue
		out.append(["sets", k])
	for u in 27:
		out.append(["innies", u])
	for k in ctx["cages"].size():
		var open := _open(vals, ctx["cages"][k])
		if open.size() < 2:
			continue
		for u in _shared(open):
			out.append(["locked", k, u])
	for u in 27:
		for d in range(1, 10):
			var spots := _spots(cand, u, d)
			if spots.size() < 2 or spots.size() > 3:
				continue
			for v in _shared(spots):
				if v != u:
					out.append(["pointing", u, d, v])
	for u in 27:
		for size in [2, 3]:
			for group in _groups(cand, u, size):
				out.append(["group", u, group])
	return out


## What the reason at `src` rules out, given these candidates: {square: mask}.
static func _derive(ctx: Dictionary, src: Array, cand: PackedInt32Array) -> Dictionary:
	var vals: Array = ctx["vals"]
	match src[0]:
		"sets":
			var cells: Array = ctx["cages"][src[1]]
			return _misfits(cand, _open(vals, cells), _left(ctx["p"], vals, cells, src[1]))["drop"]
		"innies":
			var m: Dictionary = Ruler.sides(ctx["p"], vals, [src[1]], ctx["cages"])[0]
			if m["lit"].size() < 2 or m["lit"].size() > 4:
				return {}
			return _misfits(cand, m["lit"], m["sum"])["drop"]
		"locked":
			var cells: Array = ctx["cages"][src[1]]
			var open := _open(vals, cells)
			return _rest(cand, src[2], open, _misfits(cand, open, _left(ctx["p"], vals, cells, src[1]))["must"])
		"pointing":
			var spots := _spots(cand, src[1], src[2])
			return _rest(cand, src[3], spots, R.bit(src[2])) if src[3] in _shared(spots) else {}
		"group":
			var mask := 0
			for c in src[2]:
				mask |= cand[c]
			return _rest(cand, src[1], src[2], mask) if R.pop(mask) == src[2].size() else {}
	return {}


## Numbers that fit no way of filling `open` with different numbers adding to `total`, and the
## numbers every way needs.
static func _misfits(cand: PackedInt32Array, open: Array, total: int) -> Dictionary:
	var found := {"can": PackedInt32Array(), "must": R.FULL, "ways": 0}
	found["can"].resize(open.size())
	_walk(cand, open, 0, total, 0, found)
	if found["ways"] == 0:
		return {"drop": {}, "must": 0}
	var drop := {}
	for k in open.size():
		var gone: int = cand[open[k]] & ~int(found["can"][k])
		if gone != 0:
			drop[open[k]] = gone
	return {"drop": drop, "must": found["must"]}


static func _walk(cand: PackedInt32Array, open: Array, at: int, left: int, used: int, found: Dictionary) -> bool:
	if at == open.size() - 1:
		if left < 1 or left > 9 or (cand[open[at]] & ~used & R.bit(left)) == 0:
			return false
		found["can"][at] |= R.bit(left)
		found["must"] &= used | R.bit(left)
		found["ways"] += 1
		return true
	var any := false
	for d in range(1, mini(9, left - 1) + 1):
		var b := R.bit(d)
		if cand[open[at]] & ~used & b and _walk(cand, open, at + 1, left - d, used | b, found):
			found["can"][at] |= b
			any = true
	return any


static func _rest(cand: PackedInt32Array, u: int, keep: Array, mask: int) -> Dictionary:
	var drop := {}
	for c in R.units()[u]:
		if not c in keep and cand[c] & mask != 0:
			drop[c] = cand[c] & mask
	return drop


# ── the shortest line of thought ────────────────────────────────────────────
## Drops, from the last step back, every step (and every square of a step) the ending can do
## without, then writes the sentences.
static func _trim(ctx: Dictionary, steps: Array, end: Dictionary) -> Array:
	var kept: Array = steps.duplicate(true)
	for k in range(kept.size() - 1, -1, -1):
		var without := kept.duplicate()
		without.remove_at(k)
		if _holds(ctx, without, end):
			kept = without
	var out: Array = []
	var cand: PackedInt32Array = ctx["start"].duplicate()
	for s in kept:
		# Show everything the reason rules out here, not only what the ending needs.
		var drop := _derive(ctx, s["src"], cand)
		if drop.is_empty():
			continue  # an earlier step already said it
		out.append(_explain(ctx, s["src"], drop, cand))
		for c in drop:
			cand[c] &= ~int(drop[c])
	out.append(end)
	return out


static func _holds(ctx: Dictionary, steps: Array, end: Dictionary) -> bool:
	var cand: PackedInt32Array = ctx["start"].duplicate()
	for s in steps:
		var drop := _derive(ctx, s["src"], cand)
		for c in drop:
			cand[c] &= ~int(drop[c])
	match end["kind"]:
		"naked":
			return R.pop(cand[end["cell"]]) == 1
		"hidden":
			var b := R.bit(end["digit"])
			return end["marks"].all(func(c: int) -> bool: return c == end["cell"] or cand[c] & b == 0)
	return true


static func _explain(ctx: Dictionary, src: Array, drop: Dictionary, cand: PackedInt32Array) -> Dictionary:
	var p: Dictionary = ctx["p"]
	var vals: Array = ctx["vals"]
	var marks: Array = []
	var text := ""
	var units: Array = []
	match src[0]:
		"sets":
			marks = ctx["cages"][src[1]]
			text = I18n.t("The open squares of this cage add up to %d. The crossed numbers cannot be part of that.") % _left(p, vals, marks, src[1])
		"innies":
			var m: Dictionary = Ruler.sides(p, vals, [src[1]], ctx["cages"])[0]
			marks = m["lit"]
			units = [src[1]]
			text = I18n.t("Every %s adds up to 45, so the lit squares add up to %d. The crossed numbers cannot be part of that.") % [R.unit_name(src[1]), m["sum"]]
		"locked":
			marks = _open(vals, ctx["cages"][src[1]])
			var must: int = _misfits(cand, marks, _left(p, vals, ctx["cages"][src[1]], src[1]))["must"]
			text = I18n.t("The lit cage must hold %s, so no other square in this %s can.") % [L.digits_text(must), R.unit_name(src[2])]
		"pointing":
			marks = _spots(cand, src[1], src[2])
			text = I18n.t("In this %s, %d fits only in the lit squares, so it cannot be in the crossed ones.") % [R.unit_name(src[1]), src[2]]
		"group":
			marks = src[2]
			var mask := 0
			for c in marks:
				mask |= cand[c]
			text = I18n.t("The lit squares share %s, so no other square in this %s can hold them.") % [L.digits_text(mask), R.unit_name(src[1])]
	return {"kind": "cross", "why": src[0], "cell": drop.keys()[0], "drop": drop, "marks": marks.duplicate(), "text": text, "units": units}


# ── small helpers ───────────────────────────────────────────────────────────
static func _open(vals: Array, cells: Array) -> Array:
	return cells.filter(func(c: int) -> bool: return int(vals[c]) == 0)


static func _left(p: Dictionary, vals: Array, cells: Array, k: int) -> int:
	var left := int(p["sums"][k])
	for c in cells:
		left -= int(vals[c])
	return left


static func _spots(cand: PackedInt32Array, u: int, d: int) -> Array:
	var b := R.bit(d)
	return R.units()[u].filter(func(c: int) -> bool: return cand[c] & b != 0)


static func _has(vals: Array, u: int, d: int) -> bool:
	return R.units()[u].any(func(c: int) -> bool: return int(vals[c]) == d)


## Rows, columns and boxes that hold all of `cells`.
static func _shared(cells: Array) -> Array:
	var out: Array = []
	for u in [R.row(cells[0]), 9 + R.col(cells[0]), 18 + R.box(cells[0])]:
		if cells.all(func(c: int) -> bool: return R.row(c) == u or 9 + R.col(c) == u or 18 + R.box(c) == u):
			out.append(u)
	return out


static func _groups(cand: PackedInt32Array, u: int, size: int) -> Array:
	var cells: Array = R.units()[u].filter(func(c: int) -> bool: return cand[c] != 0 and R.pop(cand[c]) <= size)
	var out: Array = []
	for a in cells.size():
		for b in range(a + 1, cells.size()):
			var two: int = cand[cells[a]] | cand[cells[b]]
			if size == 2:
				if R.pop(two) == 2:
					out.append([cells[a], cells[b]])
				continue
			for c in range(b + 1, cells.size()):
				if R.pop(two | cand[cells[c]]) == 3:
					out.append([cells[a], cells[b], cells[c]])
	return out
