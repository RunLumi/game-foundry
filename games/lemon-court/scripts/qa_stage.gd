extends RefCounted
## Puts the game into a known state for tests, tools/qa_shot.gd and the store pictures. Every table here was
## played by the game's own players from a mixed bag.

const Tiles = preload("res://scripts/tiles.gd")
const Round = preload("res://scripts/round.gd")
const Seat = preload("res://scripts/seat.gd")
const Groups = preload("res://scripts/groups.gd")
const Display = preload("res://scripts/kit/display.gd")
const Save = preload("res://scripts/save.gd")


static var _kept := {}  # rounds that were found once: a test shows the same ones in 36 languages


static func reset(h, seed_value: int) -> void:
	stage(h, ["hen"], seed_value, 0)


## A round from a seed after `turns` turns, all played by the cat's rules, until the player is on turn and
## `fits` (a Callable that gets the round) says yes.
static func stage(h, company: Array, seed_value: int, turns: int, fits: Callable = Callable()) -> void:
	h.sheets.close_sheets()
	h.let_go()
	var keep := {}
	for k in ["lang", "look", "by_number", "look_twice", "reduced_motion"]:
		keep[k] = h.data[k]
	h.data = Save.defaults()
	h.data.merge(keep, true)
	h.data["who"] = company
	h.data["played"] = 12
	h.data["won"] = 7
	h.data["points"] = 86
	h.who = company.duplicate()
	var key := str([company, seed_value, turns, fits.is_valid()])
	var r = Round.from_dict(_kept[key]) if _kept.has(key) else null
	for more in (0 if r != null else 400):
		r = Round.deal(seed_value + more, company.size() + 1, 0, 30)
		var n := 0
		while not r.is_over() and (n < turns or r.turn != 0):
			step(r)
			n += 1
		if not r.is_over() and (not fits.is_valid() or fits.call(r)):
			break
	_kept[key] = r.to_dict().duplicate(true)
	h._deal(r)
	h.rebuild()


static func step(r, who: String = "cat") -> void:
	var after := Seat.choose(who, r.table, r.hands[r.turn], r.opened[r.turn], r.first, r.left() == 0)
	if after.is_empty():
		r.take()
	else:
		r.play(after)


## `n` turns of the player, each the best there is; the others answer.
static func play(h, n: int) -> void:
	for _k in n:
		if h.game.is_over() or not h.is_mine():
			return
		if not h.best().is_empty():
			h.on_hint()
			h.on_hint()
			h.on_go()
		else:
			h.on_go()
			if h.is_mine() and h.said == "look":
				h.on_go()


## "day+mid" or "dusk+menu" sets the look first; "+bigtext" switches Larger text on.
static func enter(h, mode: String) -> void:
	for part in mode.split("+"):
		if part in ["day", "dusk"]:
			h.data["look"] = part
			h.rebuild()
		elif part == "bigtext":
			Display.set_large_text(true)
			h.rebuild()
		else:
			_state(h, part)


static func _state(h, mode: String) -> void:
	match mode:
		"first":
			h.sheets.close_sheets()
			var d := Save.defaults()
			d["lang"] = h.data["lang"]
			d["look"] = h.data["look"]
			h._adopt(d)
		"mid":
			stage(h, ["hen", "goat"], 40, 16, func(r) -> bool: return r.opened[0] and r.table.size() >= 7 and r.table.size() <= 9 and r.hands[0].size() in range(8, 15))
		"chosen":
			_state(h, "mid")
			var b: Dictionary = h.best()
			h.on_pick(b["used"][0] if not b.is_empty() else h.mine[0])
		"hint":
			stage(h, ["goat", "cat"], 90, 14, func(r) -> bool: return r.opened[0] and r.table.size() >= 6 and Seat.best(r.table, r.hands[0], true, 30).get("used", []).size() >= 3)
			h.on_hint()
		"laid":
			_state(h, "hint")
			h.on_hint()
		"bad":
			_state(h, "mid")
			h.on_pick(h.mine[0])
			h.on_pick(h.mine[1])
			h.place(-1)
			h.on_go()
		"look":
			_state(h, "hint")
			h.hinted = []
			h.on_go()
		"crowded":
			stage(h, ["hen", "goat", "cat"], 300, 44, func(r) -> bool: return r.table.size() >= 16 and r.opened[0])
		"many":
			stage(h, ["hen"], 7, 0)
			while h.game.hands[0].size() < 31:
				h.game.hands[0].append(h.game.bag[h.game.taken])
				h.game.taken += 1
			h._begin_turn()
			h.render()
		"win":
			stage(h, ["hen", "cat"], 500, 0)
			for k in 60:  # a round that the player can end with this turn
				if _kept.has("win"):
					h._deal(Round.from_dict(_kept["win"]))
					h.render()
					break
				var r = Round.deal(500 + k, 3, 0, 30)
				while not r.is_over() and not (r.turn == 0 and r.opened[0] and r.hands[0].size() < 9 and Seat.best(r.table, r.hands[0], true, 30).get("used", []).size() == r.hands[0].size()):
					step(r)
				if not r.is_over():
					_kept["win"] = r.to_dict().duplicate(true)
					h._deal(r)
					h.render()
					break
			play(h, 1)
		"results":
			_state(h, "win")
			h._run += 1  # not a second time after the pause
			h.sheets.open_round()
		"over":
			_state(h, "win")
			h.sheets.close_sheets()
		"lemon":
			stage(h, ["goat"], 700, 10, func(r) -> bool: return r.opened[0] and r.table.size() in range(5, 8) and r.table.any(func(g: Array) -> bool: return g.any(Tiles.is_lemon)) and r.hands[0].any(Tiles.is_lemon))
		"menu":
			h.sheets.open_menu()
		"help":
			h.sheets.open_help()
