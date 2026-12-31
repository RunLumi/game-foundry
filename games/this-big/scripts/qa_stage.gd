extends RefCounted
## Puts the game into a known state for tests, tools/qa_shot.gd and the store pictures. Every table here was
## rolled from a seed and talked over by the game's own players, and the player's claims are made by the hint.

const Round = preload("res://scripts/round.gd")
const Seat = preload("res://scripts/seat.gd")
const Display = preload("res://scripts/kit/display.gd")
const Save = preload("res://scripts/save.gd")

static var _kept := {}  # seeds that were found once: a test shows the same ones in 36 languages


static func reset(h, seed_value: int) -> void:
	stage(h, ["maud", "rita"], seed_value, [5, 5, 5])


## A roll in which seat 0 is on turn after the others have spoken, for which `fits` says yes.
static func stage(h, company: Array, seed_value: int, dice: Array, first: int = 0, fits: Callable = Callable()) -> void:
	h.sheets.close_sheets()
	var keep := {}
	for k in ["lang", "look", "likely", "reduced_motion"]:
		keep[k] = h.data[k]
	h.data = Save.defaults()
	h.data.merge(keep, true)
	h.data["who"] = company
	h.data["played"] = 12
	h.data["won"] = 5
	h.data["log"] = _log()
	h.who = company.duplicate()
	var key := str([company, seed_value, dice, first, fits.is_valid()])
	for more in 3000:
		var s: int = _kept.get(key, seed_value + more)
		var r = Round.start(s, company.size() + 1, first, true, true)
		r.left = dice.duplicate()
		r.rolled = dice.duplicate()
		r.roll = 15 - mini(15, r.total()) + (1 if dice.max() < 5 else 0)
		h.game = r
		while r.turn != 0:
			var c := Seat.choose(company[r.turn - 1], Seat.view(r), h._dream())
			if c["do"] != "claim" or not r.say(c["count"], c["face"]):
				break
		if r.turn == 0 and (not fits.is_valid() or fits.call(r)):
			_kept[key] = s
			break
	h._set_table(h.game)
	h.rebuild()


## Results of a dozen games played by the three among themselves, so that the log book can be shown.
static func _log() -> Dictionary:
	if _kept.has("log"):
		return _kept["log"].duplicate(true)
	var out: Dictionary = Save.defaults()["log"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for g in 30:
		var r = Round.start(900 + g, 4, g, true, true)
		while not r.is_over():
			var c := Seat.choose((["maud"] + Seat.WHO)[r.turn], Seat.view(r), rng.randf())
			if c["do"] == "claim":
				r.say(c["count"], c["face"])
			else:
				r.call_it(c["do"])
				out = Save.logged(out, r, Seat.WHO)
				r.next_roll()
	_kept["log"] = out.duplicate(true)
	return out


## `n` turns of the player, each what the hint says; the others answer.
static func play(h, n: int) -> void:
	for _k in n:
		if h.game.is_over():
			return
		if h.game.is_open():
			h.on_go()
			continue
		if not h.is_mine():
			return
		h.on_hint()
		match h.said.get_slice(" ", 0):
			"doubt":
				h.on_call("doubt")
			"spot":
				h.on_call("spot")
			_:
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
			stage(h, ["maud", "rita"], 40, [5, 4, 5], 1, func(r) -> bool: return r.claims.size() == 2 and r.claim()[0] in [4, 5] and r.dice(0).count(r.claim()[1]) == 2)
		"full":
			stage(h, ["maud", "olaf", "rita"], 90, [5, 5, 4, 5], 1, func(r) -> bool: return r.claims.size() == 3 and r.claim()[0] in [6, 7])
		"tale":  # a fish far bigger than the board makes likely
			stage(h, ["olaf", "rita"], 300, [5, 5, 5], 1, func(r) -> bool: return r.claims.size() == 2 and r.claim()[0] >= 7 and r.actual(r.claim()[1]) <= 4)
		"hint":
			_state(h, "tale")
			h.on_hint()
		"opened":
			_state(h, "tale")
			h.on_call("doubt")
		"held":
			stage(h, ["maud", "rita"], 700, [4, 5, 3], 1, func(r) -> bool: return r.claims.size() == 2 and r.actual(r.claim()[1]) >= r.claim()[0])
			h.on_call("doubt")
		"exact":
			stage(h, ["maud", "olaf", "rita"], 800, [5, 5, 4, 5], 1, func(r) -> bool: return r.claims.size() == 3 and r.actual(r.claim()[1]) == r.claim()[0] and r.claim()[0] >= 5)
			h.on_call("spot")
		"late":
			stage(h, ["maud", "olaf", "rita"], 500, [2, 1, 0, 2], 1, func(r) -> bool: return r.claims.size() == 2)
		"wait":
			_state(h, "mid")
			h.game.say(h.pick[0], h.pick[1])
			h.render()
		"win":
			stage(h, ["rita"], 600, [2, 1], 1, func(r) -> bool: return r.claims.size() == 1 and r.actual(r.claim()[1]) < r.claim()[0])
			h.on_call("doubt")
		"lose":
			stage(h, ["maud"], 600, [1, 3], 1, func(r) -> bool: return r.claims.size() == 1 and r.actual(r.claim()[1]) >= r.claim()[0])
			h.on_call("doubt")
		"over":
			_state(h, "win")
			h.sheets.close_sheets()
		"log":
			_state(h, "mid")
			h.sheets.open_log()
		"menu":
			h.sheets.open_menu()
		"help":
			h.sheets.open_help()
