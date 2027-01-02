extends RefCounted
## Puts the game into a known state for tests, tools/shots.gd and the store pictures. Every table here was dealt
## from a seed and played by the game's own players; the player's moves are the ones the hint would name.

const Deal = preload("res://scripts/deal.gd")
const Combo = preload("res://scripts/combo.gd")
const Brain = preload("res://scripts/brain.gd")
const Display = preload("res://scripts/kit/display.gd")
const Save = preload("res://scripts/save.gd")
const Words = preload("res://scripts/words.gd")

const TRIES := 8

static var _kept := {}  # hands that were found once: a test shows the same ones in 36 languages


static func reset(h, seed_value: int) -> void:
	_table(h)
	h._deal(seed_value)
	h._stand()
	h._others()


static func think(g, tries: int = TRIES) -> Array:
	var b := Brain.new()
	b.begin(Brain.look(g, g.turn), tries, hash([g.seed_value, g.plays.size()]))
	while not b.is_done():
		b.step()
	return b.best()[0]


static func move(g) -> void:
	var m := think(g)
	if m.is_empty():
		g.pass_by()
	else:
		g.play(m)


## The first hand from `seed_value` on that comes to a place for which `fits` says yes.
static func find(key: String, seed_value: int, fits: Callable, rules: String = "hk", chair: int = 0) -> Object:
	if _kept.has(key):
		return Deal.from_dict(_kept[key])
	for n in 600:
		var g = Deal.deal(seed_value + n, rules, false, chair)
		while not g.is_over() and not fits.call(g):
			move(g)
		if fits.call(g):
			_kept[key] = g.to_dict()
			return g
	push_error("no hand for " + key)
	return Deal.deal(seed_value, rules)


## What the score sheet shows was really dealt by the game, 103 times.
static func _dealt() -> Array:
	if not _kept.has("dealt"):
		var out := [0, 0, 0, 0, 0, 0, 0]
		for n in 103:
			out = Save.logged(out, Deal.deal(20270101 + n))
		_kept["dealt"] = out
	return _kept["dealt"].duplicate()


## Settings stay; everything else becomes a match under way.
static func _table(h, totals: Array = [9, 14, 6, 21]) -> void:
	h.sheets.close_sheets()
	h._run += 1
	var keep := {}
	for k in ["lang", "look", "four_colors", "reduced_motion"]:
		keep[k] = h.data[k]
	h.data = Save.defaults()
	h.data.merge(keep, true)
	h.data.merge({"totals": totals, "played": 12, "won": 5, "dealt": _dealt(), "first": [38, 103]}, true)
	h._forget()


static func _show(h, g, totals: Array = [9, 14, 6, 21]) -> void:
	_table(h, totals)
	h.game = g
	h.data["rules"] = g.rules
	h._guarded = 0
	h._stand()
	h.rebuild()


## `n` moves of the player, each what the hint says; the others answer.
static func play(h, n: int) -> void:
	for _k in n:
		if h.game.is_over():
			if h.is_match_over():
				return
			h.next_hand()
			continue
		if not h.is_mine():
			return
		h.on_hint()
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


static func _courts(cards: Array) -> int:
	return cards.filter(func(c: int) -> bool: return c >> 2 in [8, 9, 10]).size()


static func _mine(g) -> bool:
	return g.turn == 0 and not g.is_over()


static func _state(h, mode: String) -> void:
	match mode:
		"first":
			h.sheets.close_sheets()
			var d := Save.defaults()
			d["lang"] = h.data["lang"]
			d["look"] = h.data["look"]
			h._adopt(d)
		"begin":
			_show(h, find("begin", 100, func(g) -> bool: return _mine(g) and g.is_first()))
		"manila":
			_show(h, find("manila", 150, func(g) -> bool: return _mine(g) and g.is_first(), "manila"))
		"mid":  # three storeys stand and the player can go higher
			_show(h, find("mid", 200, func(g) -> bool: return _mine(g) and g.storeys().size() >= 3 and g.hand(0).size() >= 9 and not g.top.is_empty() and g.top[1] == 1 and not g.options().is_empty()))
		"pair":
			_show(h, find("pair", 300, func(g) -> bool: return _mine(g) and g.storeys().size() >= 2 and g.hand(0).size() >= 8 and not g.top.is_empty() and g.top[1] == 2 and not g.options().is_empty()))
		"five":  # for the store: two plays of five, and an answer in the hand
			_show(h, find("five", 400, func(g) -> bool: return _mine(g) and g.storeys().size() >= 2 and not g.top.is_empty() and g.top[1] == 5 and not g.options().is_empty() and g.hand(0).size() >= 10 and _courts(g.storeys()[-1][1]) >= 1))
		"triple":
			_show(h, find("triple", 500, func(g) -> bool: return _mine(g) and not g.top.is_empty() and g.top[1] == 3))
		"stuck":
			_show(h, find("stuck", 600, func(g) -> bool: return _mine(g) and not g.top.is_empty() and g.options().is_empty() and g.hand(0).size() >= 6))
		"lead":
			_show(h, find("lead", 700, func(g) -> bool: return _mine(g) and g.top.is_empty() and g.plays.size() > 8 and g.hand(0).size() >= 6 and g.storeys().size() >= 2))
		"bell":  # a neighbour has one card left
			_show(h, find("bell", 800, func(g) -> bool: return _mine(g) and g.hand(0).size() >= 4 and g.can_pass() and [1, 2, 3].any(func(s: int) -> bool: return g.hand(s).size() == 1)))
		"wait":
			_show(h, find("wait", 900, func(g) -> bool: return not g.is_over() and g.turn == 2 and g.storeys().size() >= 2 and g.has_passed(1)))
		"hint":
			_state(h, "mid")
			h.on_hint()
		"hintfree":  # for the store: the advised play cannot be beaten
			_show(h, find("hintfree", 1500, func(g) -> bool: return _mine(g) and not g.top.is_empty() and g.top[1] == 5 and g.storeys().size() >= 2 and g.hand(0).size() >= 8 and think(g, 60).size() == 5 and Words.reason(g, think(g, 60), 60, 0.5) == "free"))
			h.on_hint()
		"hintfive":  # the advised play is five cards
			_show(h, find("hintfive", 1000, func(g) -> bool: return _mine(g) and g.top.is_empty() and not g.is_first() and g.hand(0).size() >= 9 and think(g, 60).size() == 5))
			h.on_hint()
		"ways":
			_state(h, "lead")
			h.on_ways()
			h.on_ways()
		"refused":
			_state(h, "pair")
			h.on_card(h.game.hand(0)[0])
		"picked":
			_state(h, "pair")
			for c in h.game.options()[-1]:
				h.on_card(c)
		"won":
			_show(h, find("won", 1100, func(g) -> bool: return g.winner == 0))
			h._count_up()
			h.render()
		"lost":
			_show(h, find("lost", 1200, func(g) -> bool: return g.winner > 0 and g.hand(0).size() >= 3))
			h._count_up()
			h.render()
		"hand":
			_state(h, "lost")
			h.sheets.open_hand()
		"chair":  # the same deal played again with Bo's cards
			_state(h, "lost")
			h.data["chairs"] = [h.data["chairs"][0], -1, 0, -1]
			var g = Deal.deal(h.game.seed_value, h.game.rules, false, 2)
			while not g.is_over():
				move(g)
			h.game = g
			h._count_up()
			h._stand()
			h.render()
			h.sheets.open_hand()
		"end":
			_show(h, find("end", 1300, func(g) -> bool: return g.winner == 0 and g.points().max() >= 9), [9, 24, 26, 27])
			h._count_up()
			h.render()
		"win":
			_state(h, "end")
			h.sheets.open_hand()
		"score":
			_state(h, "mid")
			h.sheets.open_score()
		"menu":
			h.sheets.open_menu()
		"help":
			h.sheets.open_help()
		"helphouse":  # for the store: the sheet at the house rules
			_state(h, "lead")
			h.sheets.open_help()
			_scroll_to_house(h)
		"languages":
			h.sheets.open_languages()


static func _scroll_to_house(h) -> void:
	var sheet: Control = h.sheets.help_sheet()
	for _k in 5:
		await h.get_tree().process_frame
	if not is_instance_valid(sheet) or not sheet.is_inside_tree():
		return
	var at: Node = sheet.get_parent()
	while not at is ScrollContainer:
		at = at.get_parent()
	var first: Control = sheet.get_tree().get_nodes_in_group("help_five")[0]
	(at as ScrollContainer).scroll_vertical = int(first.position.y) - 48
