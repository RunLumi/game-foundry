extends RefCounted
## Named deductions for Akari boards, without guessing. Port of tools/levelgen/akari_logic.py.
##
## A state ("known") maps a cell to LAMP (1) or DARK (2). A cell missing from it is undecided.
## The "full" rule is silent: a numbered house that already has all its lamps makes its other
## sides dark, and that is applied after every change. next_step() then offers one named reason,
## tried in this order: sides, only, short, cut, follow (follow tries a value and sees it fail).
## Houses without a number (-1) never constrain a deduction.

const Rules = preload("res://scripts/rules.gd")

const LAMP := 1
const DARK := 2
const RULE_RANK := {"full": 0, "sides": 1, "only": 2, "short": 3, "cut": 4, "follow": 5}


## Known state from the player's entries: lamps, crosses as DARK, every square a lamp sees
## as DARK, then the full rule until nothing changes.
static func known_from(level: Dictionary, entries: Array) -> Dictionary:
	var ctx := _context(level)
	var walls: Dictionary = ctx["walls"]
	var state := {}
	for p in range(entries.size()):
		if int(entries[p]) == LAMP and not walls.has(p):
			state = _place(ctx, state, p, LAMP)
	for p in range(entries.size()):
		if int(entries[p]) == DARK and not walls.has(p) and not state.has(p):
			state[p] = DARK
	return _close(ctx, state, [])


## One named deduction from a known state, or {} when none applies.
## {"rule", "cell", "value", "house", "square"}: house is the numbered wall the reason is about,
## square the dark square it is about (-1 when there is none).
static func next_step(level: Dictionary, known: Dictionary) -> Dictionary:
	var ctx := _context(level)
	return _step(ctx, _close(ctx, known.duplicate(), []))


## Solves a board from empty with the named rules. "solved" is true when the rules reach a
## complete, legal board; "rules" lists every rule used, the silent full rule included.
static func trace(level: Dictionary) -> Dictionary:
	var ctx := _context(level)
	var rules: Array = []
	var state := _close(ctx, {}, rules)
	while state.size() < ctx["open"].size():
		var found := _step(ctx, state)
		if found.is_empty():
			return {"solved": false, "rules": rules}
		rules.append(str(found["rule"]))
		state = _close(ctx, _place(ctx, state, int(found["cell"]), int(found["value"])), rules)
	return {"solved": not _broken(ctx, state), "rules": rules}


static func _context(level: Dictionary) -> Dictionary:
	var n := Rules.size_of(level)
	var walls := Rules.wall_map(level)
	var open: Array = []
	for p in range(n * n):
		if not walls.has(p):
			open.append(p)
	var sees := {}
	for p in open:
		var near: Array = []
		for q in open:
			if q != p and Rules.visible(p, q, walls, n):
				near.append(q)
		sees[p] = near
	var houses: Array = []
	var sides := {}
	var numbered: Array = []
	for w in walls:
		if int(walls[w]) != Rules.NO_NUMBER:
			numbered.append(int(w))
	numbered.sort()
	for w in numbered:
		var free_sides: Array = []
		for q in Rules.neighbors(w, n):
			if not walls.has(q):
				free_sides.append(q)
		houses.append(w)
		sides[w] = free_sides
	return {"n": n, "walls": walls, "open": open, "sees": sees, "houses": houses, "sides": sides}


static func _place(ctx: Dictionary, state: Dictionary, p: int, value: int) -> Dictionary:
	var out := state.duplicate()
	out[p] = value
	if value == LAMP:
		for q in ctx["sees"][p]:
			out[q] = DARK
	return out


## Applies the full rule until nothing changes. Each dark square it sets is logged as "full".
static func _close(ctx: Dictionary, state: Dictionary, log: Array) -> Dictionary:
	var out := state
	var changed := true
	while changed:
		changed = false
		for w in ctx["houses"]:
			var need := int(ctx["walls"][w])
			var lamps := 0
			var free: Array = []
			for q in ctx["sides"][w]:
				if int(out.get(q, 0)) == LAMP:
					lamps += 1
				elif not out.has(q):
					free.append(q)
			if lamps == need and not free.is_empty():
				for q in free:
					out = _place(ctx, out, int(q), DARK)
					log.append("full")
				changed = true
	return out


static func _dead(ctx: Dictionary, state: Dictionary, p: int) -> bool:
	if int(state.get(p, 0)) != DARK:
		return false
	for q in ctx["sees"][p]:
		if int(state.get(q, 0)) != DARK:
			return false
	return true


## A house that cannot reach its number, or a dark square no lamp can still light.
static func _broken(ctx: Dictionary, state: Dictionary) -> bool:
	for w in ctx["houses"]:
		var need := int(ctx["walls"][w])
		var lamps := 0
		var free := 0
		for q in ctx["sides"][w]:
			if int(state.get(q, 0)) == LAMP:
				lamps += 1
			elif not state.has(q):
				free += 1
		if lamps > need or lamps + free < need:
			return true
	for p in ctx["open"]:
		if _dead(ctx, state, p):
			return true
	return false


## The sides and only rules, the easy ones. Expects the full rule to be applied already.
static func _easy(ctx: Dictionary, state: Dictionary) -> Dictionary:
	for w in ctx["houses"]:
		var need := int(ctx["walls"][w])
		var lamps := 0
		var free: Array = []
		for q in ctx["sides"][w]:
			if int(state.get(q, 0)) == LAMP:
				lamps += 1
			elif not state.has(q):
				free.append(q)
		if not free.is_empty() and lamps + free.size() == need:
			return {"rule": "sides", "cell": int(free[0]), "value": LAMP, "house": w, "square": -1}
	for p in ctx["open"]:
		var around: Array = [p]
		around.append_array(ctx["sees"][p])
		var lit := false
		var free: Array = []
		for q in around:
			if int(state.get(q, 0)) == LAMP:
				lit = true
				break
			if not state.has(q):
				free.append(q)
		if lit:
			continue
		if free.size() == 1:
			return {"rule": "only", "cell": int(free[0]), "value": LAMP, "house": -1, "square": p}
	return {}


static func _step(ctx: Dictionary, state: Dictionary) -> Dictionary:
	var found := _easy(ctx, state)
	if not found.is_empty():
		return found
	var free: Array = []
	for p in ctx["open"]:
		if not state.has(p):
			free.append(p)
	for p in free:
		var after := _place(ctx, state, int(p), LAMP)
		for w in ctx["houses"]:
			var need := int(ctx["walls"][w])
			var lamps := 0
			var unknown := 0
			for q in ctx["sides"][w]:
				if int(after.get(q, 0)) == LAMP:
					lamps += 1
				elif not after.has(q):
					unknown += 1
			if lamps + unknown < need or lamps > need:
				return {"rule": "short", "cell": int(p), "value": DARK, "house": w, "square": -1}
	for p in free:
		var after := _place(ctx, state, int(p), LAMP)
		for q in ctx["open"]:
			if _dead(ctx, after, q):
				return {"rule": "cut", "cell": int(p), "value": DARK, "house": -1, "square": int(q)}
	for p in free:
		for value in [LAMP, DARK]:
			var other: int = DARK if value == LAMP else LAMP
			var after := _close(ctx, _place(ctx, state, int(p), value), [])
			while not _broken(ctx, after):
				var more := _easy(ctx, after)
				if more.is_empty():
					break
				after = _close(ctx, _place(ctx, after, int(more["cell"]), int(more["value"])), [])
			if _broken(ctx, after):
				return {"rule": "follow", "cell": int(p), "value": other, "house": -1, "square": -1}
	return {}
