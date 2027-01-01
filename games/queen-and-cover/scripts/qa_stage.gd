extends RefCounted
## Puts the game into a known state for tests, tools/shots.gd and the store pictures. Every board here was played from
## the opening by the game's own players; the player's strokes are the ones the hint gives.

const Sim = preload("res://scripts/sim.gd")
const Table = preload("res://scripts/table.gd")
const Brain = preload("res://scripts/brain.gd")
const Display = preload("res://scripts/kit/display.gd")
const Save = preload("res://scripts/save.gd")
const Words = preload("res://scripts/words.gd")

static var _kept := {}  # boards that were found once: a test shows the same ones in 36 languages


static func reset(h, seed_value: int) -> void:
	_fresh(h)
	h.data["boards"] = 1 + seed_value % 7
	h.next_board()


static func think(t, who: Dictionary, seed_value: int = 1) -> Object:
	var b := Brain.new()
	b.begin(t, who, seed_value)
	while not b.is_done():
		b.step()
	return b


## Plays on with this hand and returns the tracks.
static func stroke(t, who: Dictionary, seed_value: int) -> Array:
	var s: Array = think(t, who, seed_value).stroke()
	t.sim.tracing = true
	t.strike(s[0], s[1], s[2])
	t.sim.finish()
	t.settle()
	var out: Array = []
	for i in Sim.COUNT:
		if t.sim.tracks[i].size() > 1:
			out.append([i, t.sim.tracks[i].duplicate()])
	return out


## The first board from `seed_value` on that comes to a place for which `fits` says yes: [board, its last tracks].
static func find(key: String, seed_value: int, fits: Callable, alone: bool = false) -> Array:
	if not _kept.has(key):
		for n in 60:
			var t = Table.new()
			t.start((seed_value + n) % 2, alone)
			var tracks: Array = []
			while not t.over and not fits.call(t):
				tracks = stroke(t, Brain.WHO["tara"], hash([seed_value + n, t.strokes]))
			if fits.call(t):
				if OS.has_environment("QA_SEEDS"):
					print("%s: %d" % [key, seed_value + n])
				_kept[key] = [t.to_dict(), tracks, t.last.duplicate()]
				break
	if not _kept.has(key):
		push_error("no board for " + key)
		var t2 = Table.new()
		t2.start(0, alone)
		return [t2, []]
	var back = Table.from_dict(_kept[key][0])
	back.last = _kept[key][2].duplicate()
	return [back, _kept[key][1].duplicate()]


## Settings stay; everything else becomes the match of somebody who has played for a while.
static func _fresh(h, who: String = "homi", target: int = 12) -> void:
	h.sheets.close_sheets()
	h._run += 1
	var keep := {}
	for k in ["lang", "look", "guide", "reduced_motion"]:
		keep[k] = h.data[k]
	h.data = Save.defaults()
	h.data.merge(keep, true)
	h.data.merge({"who": who, "next_who": who, "target": target, "next_target": target, "points": [0, 0] if who == "alone" else [5, 3], "laid": 3, "boards": 31, "best": 24,
		"record": {"nilu": [14, 17], "homi": [6, 11], "tara": [1, 3]}}, true)
	h._forget()
	h.took_back = false
	h.x = 37.0
	h.angle = 0.0
	h.power = 0.62


static func _show(h, found: Array, phase: String = "aim", who: String = "homi", target: int = 12) -> void:
	_fresh(h, who, target)
	h.table = found[0]
	h.board.tracks = found[1]
	h.board.older = []
	h.phase = phase
	if phase == "aim":
		h.x = h._free(37.0)
	h.rebuild()


## `n` strokes of the player, each what the hint says; the others answer.
static func play(h, n: int) -> void:
	for _k in n:
		if h.phase == "over":
			if h.is_match_over():
				return
			h.next_board()
			continue
		if not h.is_mine():
			return
		h.on_hint()
		h.on_go()


## "day+mid" or "night+menu" sets the look first; "+bigtext" switches Larger text on.
static func enter(h, mode: String) -> void:
	var slow: bool = not h.instant
	h.instant = true
	_enter(h, mode)
	h.instant = not slow


static func _enter(h, mode: String) -> void:
	for part in mode.split("+"):
		if part in ["day", "night"]:
			h.data["look"] = part
			h.rebuild()
		elif part == "bigtext":
			Display.set_large_text(true)
			h.rebuild()
		else:
			_state(h, part)


## The hint sends the queen a long way: a board worth a picture.
static func _far_queen(t) -> bool:
	var b = think(t, Brain.HINT)
	return Words.reason(b) == "queen" and Sim.pockets()[b.best[4]].distance_to(t.sim.pos[Sim.QUEEN]) > 38.0 and absf(b.best[0] - t.sim.pos[Sim.QUEEN].x) > 6.0


static func _did(key: String, value: Variant, side: int, least: int = 3) -> Callable:
	return func(t) -> bool: return not t.over and not t.last.is_empty() and t.last["side"] == side and t.last[key] is String == (value is String) and t.last[key] == value and t.strokes >= least


static func _state(h, mode: String) -> void:
	match mode:
		"first":
			h.sheets.close_sheets()
			var d := Save.defaults()
			d["lang"] = h.data["lang"]
			d["look"] = h.data["look"]
			h.board.tracks = []
			h.board.older = []
			h.took_back = false
			h._adopt(d)
		"mid":
			_show(h, find("mid", 200, func(t) -> bool: return not t.over and t.turn == 0 and not t.last.is_empty() and not t.last["again"] and t.strokes >= 7 and t.left(0) in range(4, 7) and t.left(1) >= 4))
		"again":
			_show(h, find("again", 300, func(t) -> bool: return not t.over and not t.last.is_empty() and t.last["side"] == 0 and t.last["own"] >= 1 and t.last["queen"] == "" and t.last["again"] and t.strokes >= 6))
		"queenup":
			_show(h, find("queenup", 400, _did("queen", "up", 0)))
		"covered":
			_show(h, find("covered", 500, _did("queen", "covered", 0)))
		"queenback":
			_show(h, find("queenback", 637, func(t) -> bool: return not t.over and not t.last.is_empty() and t.last["queen"] == "back" and t.turn == 0))
		"foul", "lost", "kept", "early", "other", "his", "hisqueen", "hiscover", "hisother", "hisfoul":
			_told(h, mode)
		"think":
			_show(h, find("think", 700, func(t) -> bool: return not t.over and t.turn == 1 and not t.last.is_empty() and t.last["side"] == 0 and t.last["other"] == 0 and not t.last["foul"] and t.last["queen"] == "" and t.strokes > 5), "think")
		"hint":
			_state(h, "mid")
			h.on_hint()
		"hintqueen":
			_show(h, find("hintqueen", 900, func(t) -> bool: return not t.over and t.turn == 0 and t.strokes > 4 and t.left(0) in range(3, 7) and t.may_take_queen(0) and t.sim.pos[Sim.QUEEN].y > 26.0 and _far_queen(t)))
			h.on_hint()
		"hintbank":
			_state(h, "mid")
			h.said = "bank"
			h.render()
		"goneback":  # for the store: the stroke has been taken back and its lines are still there
			_state(h, "hintqueen")
			h.angle += deg_to_rad(1.4)
			h.on_go()
			var was: Dictionary = h.data["back"][-1]
			h.data["back"] = [was]
			h.phase = "aim"
			h.on_back()
		"aimed":
			_state(h, "mid")
			h.on_slide(30.0)
			h.on_aim(0.35)
		"two":
			_show(h, find("two", 1100, func(t) -> bool: return not t.over and t.turn == 1 and t.strokes > 8 and t.left(1) in range(4, 8)), "aim", "two")
			h.on_hint()
			h._forget()
			h.render()
		"alone":
			_show(h, find("alone", 1200, func(t) -> bool: return t.strokes > 6 and not t.over and t.left(0) in range(8, 13), true), "aim", "alone")
		"won":
			_show(h, find("won", 1300, func(t) -> bool: return t.over and t.winner == 0 and t.queen_by == 0 and t.points <= 6), "over")
			h._next()
		"defeat":
			_show(h, find("defeat", 1400, func(t) -> bool: return t.over and t.winner == 1), "over")
			h._next()
		"boardend":
			_state(h, "won")
			h.sheets.open_board()
		"matchend":
			_show(h, find("won", 1300, func(t) -> bool: return t.over and t.winner == 0 and t.queen_by == 0 and t.points <= 6), "over")
			h.data["points"] = [10, 6]
			h._next()
			h.sheets.open_board()
		"aloneend":
			_show(h, find("aloneend", 1500, func(t) -> bool: return t.over, true), "over", "alone")
			h._next()
			h.sheets.open_board()
		"record":
			_state(h, "mid")
			h.sheets.open_score()
		"menu":
			h.sheets.open_menu()
		"help":
			h.sheets.open_help()
		"languages":
			h.sheets.open_languages()


## The board of "mid" with another last stroke: for the sentences that are rare in play.
static func _told(h, mode: String) -> void:
	_state(h, "mid")
	var plain := {"side": 0, "own": 0, "other": 0, "queen": "", "foul": false, "paid": false, "kept": false, "again": false}
	var t = h.table
	var phase := "think"
	match mode:
		"foul":
			plain.merge({"foul": true, "paid": true}, true)
		"lost":
			plain.merge({"foul": true}, true)
		"kept":
			plain.merge({"own": 1, "kept": true}, true)
		"early":
			plain.merge({"queen": "early"}, true)
		"other":
			plain.merge({"other": 1}, true)
		"his":
			plain.merge({"side": 1, "own": 1, "again": true}, true)
		"hisqueen":
			plain.merge({"side": 1, "queen": "up", "again": true}, true)
		"hiscover":
			plain.merge({"side": 1, "own": 1, "queen": "covered", "again": true}, true)
		"hisother":
			plain.merge({"side": 1, "other": 1}, true)
			phase = "aim"
		"hisfoul":
			plain.merge({"side": 1, "foul": true, "paid": true}, true)
			phase = "aim"
	t.last = plain
	t.turn = 0 if phase == "aim" else 1
	h.phase = phase
	h.render()
