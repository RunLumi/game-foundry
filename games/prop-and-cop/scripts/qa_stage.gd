extends RefCounted
## Puts the game into a known state for tests, tools/qa_shot.gd and the store pictures. Every table here was dealt
## from a seed and played by the game's own players; the player's moves are the ones the hint would name.

const Hand = preload("res://scripts/hand.gd")
const Brain = preload("res://scripts/brain.gd")
const Display = preload("res://scripts/kit/display.gd")
const Save = preload("res://scripts/save.gd")
const Words = preload("res://scripts/words.gd")

const TRIES := 6

static var _kept := {}  # hands that were found once: a test shows the same ones in 36 languages


static func reset(h, seed_value: int) -> void:
	_table(h, 3)
	h._deal(seed_value, 3)
	h.render()


## The best move of whoever is on turn.
static func think(g, tries: int = TRIES) -> int:
	var b := Brain.new()
	b.begin(Brain.look(g, g.turn), tries, hash("%d/%d/%d" % [g.seed_value, g.bids.size(), g.plays.size()]))
	while not b.is_done():
		b.step()
	return b.best(Brain.NERVE["arthur"])[0]


static func move(g) -> void:
	var m := think(g)
	match g.phase:
		"bid":
			g.say(m)
		"suit":
			g.name_trumps(m)
		"play":
			g.play(m)


## The first hand from `seed_value` on that comes to a place for which `fits` says yes; `bids` are said first.
static func find(key: String, seed_value: int, dealer: int, bids: Array, fits: Callable) -> Object:
	if _kept.has(key):
		return Hand.from_dict(_kept[key])
	for n in 400:
		var g = Hand.deal(seed_value + n, dealer)
		for b in bids:
			if b < 0:
				if g.phase == "bid":
					move(g)
			else:
				g.say(b)
		while g.phase != "over" and not fits.call(g):
			move(g)
		if fits.call(g):
			_kept[key] = g.to_dict()
			return g
	push_error("no hand for " + key)
	return Hand.deal(seed_value, dealer)


## What the score sheet shows was really dealt by the game, 103 times.
static func _deals() -> Array:
	if not _kept.has("deals"):
		var out := [0, 0, 0, 0, 0]
		for n in 103:
			out = Save.dealt(out, Hand.deal(20270101 + n, n))
		_kept["deals"] = out
	return _kept["deals"].duplicate()


## Settings stay; everything else becomes a journey under way.
static func _table(h, hand_no: int) -> void:
	h.sheets.close_sheets()
	h._run += 1
	var keep := {}
	for k in ["lang", "look", "four_colors", "reduced_motion"]:
		keep[k] = h.data[k]
	h.data = Save.defaults()
	h.data.merge(keep, true)
	h.data.merge({"hand_no": hand_no, "totals": [4, -3, 2, -3], "played": 12, "won": 5, "deals": _deals(),
		"bids": {"you": [[14, 10], [21, 15], [6, 3], [2, 1], [1, 0], [0, 0]], "others": [[43, 27], [48, 33], [13, 6], [5, 3], [1, 1], [0, 0]]}}, true)
	h._forget()


static func _show(h, g, hand_no: int = 3) -> void:
	_table(h, hand_no)
	h.game = g
	h.window_view.travel = g.plays.size() / 4.0
	h._guarded = 0
	h.rebuild()


## `n` moves of the player, each what the hint says; the others answer.
static func play(h, n: int) -> void:
	for _k in n:
		if h.game.phase == "over":
			if h.is_journey_over():
				return
			h.on_go()
			continue
		if not h.is_mine():
			return
		h.on_hint()
		if h.game.phase == "play":
			h.on_go()
		elif h.advised_bid >= 0:
			h.on_ticket(h.advised_bid)
		else:
			h.on_go()


## "day+mid" or "night+menu" sets the look first; "+bigtext" switches Larger text on.
static func enter(h, mode: String) -> void:
	for part in mode.split("+"):
		if part in ["day", "night"]:
			h.data["look"] = part
			h.rebuild()
		elif part == "bigtext":
			Display.set_large_text(true)
			h.rebuild()
		elif part == "four":
			h.data["four_colors"] = true
			h.rebuild()
		else:
			_state(h, part)


static func _courts(g) -> int:
	return g.hand(0).filter(func(c: int) -> bool: return Hand.rank(c) in [9, 10, 11]).size()


static func _state(h, mode: String) -> void:
	match mode:
		"first":
			h.sheets.close_sheets()
			var d := Save.defaults()
			d["lang"] = h.data["lang"]
			d["look"] = h.data["look"]
			h._adopt(d)
		"bid":  # the first to speak, every ticket but cop
			_show(h, find("bid", 100, 3, [], func(g) -> bool: return g.turn == 0 and _courts(g) >= 4))
		"proposed":
			_show(h, find("proposed", 200, 1, [1, 0], func(g) -> bool: return g.turn == 0 and g.phase == "bid"))
		"overcalled":  # somebody has said abundance: three tickets are left
			_show(h, find("overcalled", 300, 2, [5], func(g) -> bool: return g.turn == 0 and g.phase == "bid"))
		"alone":
			_show(h, find("alone", 400, 3, [1, 0, 0, 0], func(g) -> bool: return g.is_left_alone()))
		"suit":
			_show(h, find("suit", 500, 3, [5, 0, 0, 0], func(g) -> bool: return g.phase == "suit"))
		"hintbid":
			_show(h, find("hintbid", 600, 3, [], func(g) -> bool: return g.turn == 0 and g.phase == "bid" and think(g, 30) == Hand.SOLO and _courts(g) >= 3))
			h.on_hint()
		"lead":
			_show(h, find("lead", 700, 3, [3, 0, 0, 0], func(g) -> bool: return g.phase == "play" and g.turn == 0 and g.trick().is_empty() and g.plays.size() == 8 and g.made() >= 1))
		"mid":  # three cards lie, a court among them, and the player's turn has come
			_show(h, find("mid", 800, 0, [0, 0, -1, -1, -1, -1, -1], func(g) -> bool: return g.phase == "play" and g.turn == 0 and g.trick().size() == 3 and g.plays.size() < 12 and g.trick().any(func(p: Array) -> bool: return Hand.rank(p[1]) in [10, 11]) and _courts(g) >= 3))
		"court":  # for the store: court cards on the rug and in the hand
			_show(h, find("court", 5000, 0, [0, 3, 0, 0], func(g) -> bool: return g.phase == "play" and g.turn == 0 and g.trick().size() == 3 and g.trick().filter(func(p: Array) -> bool: return Hand.rank(p[1]) in [9, 10, 11]).size() >= 2 and _courts(g) >= 4 and g.hand(0).size() >= 11), 2)
		"hint":
			_state(h, "mid")
			h.on_hint()
		"refused":
			h.sheets.close_sheets()
			_show(h, find("refused", 900, 0, [0, 3, 0, 0], func(g) -> bool: return g.phase == "play" and g.turn == 0 and g.trick().size() > 0 and g.legal(0).size() < g.hand(0).size()))
			h.on_card(h.game.hand(0).filter(func(c: int) -> bool: return not c in h.game.legal(0))[0])
		"peek":
			_show(h, find("peek", 1000, 0, [0, 3, 0, 0], func(g) -> bool: return g.phase == "play" and g.turn == 0 and g.trick().size() > 0 and g.plays.size() > 7))
			h.on_last()
		"wait":
			_show(h, find("wait", 1100, 0, [0, 3, 0, 0], func(g) -> bool: return g.phase == "play" and g.turn == 2))
		"took":  # a whole trick, and its winner has not led yet
			_show(h, find("took", 1200, 3, [3, 0, 0, 0], func(g) -> bool: return g.phase == "play" and g.plays.size() == 12 and g.turn == 3))
		"misere":
			_show(h, find("misere", 1300, 3, [4, 0, 0, 0], func(g) -> bool: return g.phase == "play" and g.turn == 0 and g.plays.size() > 17 and g.trick().size() > 1))
		"open":  # Arthur's cards lie open
			_show(h, find("open", 1400, 1, [7, 0, 0, 0], func(g) -> bool: return g.phase == "play" and g.turn == 0 and g.is_shown(2) and g.trick().size() > 0))
		"made":
			_show(h, find("made", 1500, 3, [3, 0, 0, 0], func(g) -> bool: return g.phase == "over" and g.decided() == 1), 4)
			h._count_up()
			h.render()
		"lost":
			_show(h, find("lost", 1600, 1, [3, 0, 0, 0], func(g) -> bool: return g.phase == "over" and g.decided() == -1), 5)
			h._count_up()
			h.render()
		"thrown":
			_show(h, find("thrown", 1700, 3, [0, 0, 0, 0], func(g) -> bool: return g.is_thrown_in()))
		"end":
			_show(h, find("end", 1800, 3, [3, 0, 0, 0], func(g) -> bool: return g.phase == "over" and g.decided() == 1), 7)
			h._count_up()
			h.render()
		"win":
			_state(h, "end")
			h.sheets.open_result()
		"score":
			_state(h, "mid")
			h.sheets.open_score()
		"menu":
			h.sheets.open_menu()
		"help":
			h.sheets.open_help()
		"languages":
			h.sheets.open_languages()
