extends RefCounted
## QA hooks for the play screen: stages a named moment of a real game by playing it, for
## tests, tools/qa_shot.gd and the store pictures. Every staged game is played through the
## same calls a tap makes, with fixed dice (a fixed seed). A stage is found once and then
## replayed from its set-up and log.

const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const Palette = preload("res://scripts/palette.gd")
const I18n = preload("res://scripts/i18n.gd")
const Display = preload("res://scripts/kit/display.gd")
const Words = preload("res://scripts/words.gd")

static var _made := {}


static func reset(h, seed_no: int, seats: Array, quick: bool, blocks: bool = false, head: bool = true) -> void:
	h.instant = true
	h.data["coach"] = Palette.COACH_DONE
	h.data["seats"] = seats.duplicate()
	h.data["quick"] = quick
	h.data["blocks"] = blocks
	h.data["head"] = head
	h.data["auto"] = false
	h.data["game_no"] = 0
	h.qa_seed = seed_no
	h.new_game()
	h.qa_seed = -1


## Plays the person's rolls and moves as `level` would until `done` holds or `turns` run out.
static func play_until(h, done: Callable, level: String = "steady", turns: int = 900) -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for _i in turns:
		if done.call():
			return true
		if R.is_over(h.st) or not h.my_turn():
			return false
		if h.st["die"] == 0:
			h.roll_die()
		else:
			h.choose(AI.choose(h.st, level, rng))
	return done.call()


## Tries seeds until `done` holds on a person's turn.
static func find(h, done: Callable, seats: Array, quick: bool, level: String = "steady", first_seed: int = 1, blocks: bool = false) -> void:
	for s in 80:
		reset(h, first_seed + s, seats, quick, blocks)
		if play_until(h, done, level):
			return
	push_warning("QA stage not found")


## `mode` may carry options after "+": day, dusk, large, contrast, or a language code, as in
## "choose+dusk+large" or "help+de".
static func enter(h, mode: String) -> void:
	var options := mode.split("+")
	mode = options[0]
	var redo := false
	for i in range(1, options.size()):
		var o := options[i]
		if o in ["day", "dusk"]:
			h.data["look"] = o
			redo = true
		elif o == "large":
			Display.set_large_text(true)
		elif o == "contrast":
			Display.set_high_contrast(true)
		elif I18n.is_known(o):
			h.data["lang"] = o
			redo = true
	if redo:
		h.rebuild()
	Display.apply(h)
	h.instant = true
	h.sheets.close_sheets()
	if _made.has(mode):
		var made: Dictionary = _made[mode]
		for k in ["seats", "quick", "blocks", "head", "auto", "game_no"]:
			h.data[k] = made[k].duplicate() if made[k] is Array else made[k]
		h._new_epoch()
		h.st = R.replay(made["cfg"], made["log"])
		h._clear_marks()
		h.note = Words.note(h, h.st["last"]) if made["note"] != "" else ""
		h.trails = made["trails"].duplicate(true)
		h.data["coach"] = 0 if mode == "launch" else Palette.COACH_DONE
		h.data["counted"] = false
		h.rebuild()
		if R.is_over(h.st):
			h._finish()
		else:
			h.persist()
	else:
		_stage(h, mode)
		_made[mode] = {"seats": h.data["seats"].duplicate(), "quick": h.data["quick"], "blocks": h.data["blocks"], "head": h.data["head"],
			"auto": h.data["auto"], "game_no": h.data["game_no"], "cfg": R.config(h.st), "log": h.st["log"].duplicate(),
			"note": h.note, "trails": h.trails.duplicate(true)}
	match mode:
		"hint", "why", "whycapture":
			h.hint()
			if mode != "hint":
				h.sheets.open_help()
		"menu":
			h.sheets.open_menu()
		"players":
			h.sheets.open_players()
		"help":
			h.sheets.open_help()
		"dice":
			h.sheets.open_help()
			_scroll_to_record.call_deferred(h)
	h.instant = DisplayServer.get_name() == "headless"
	h.render()


## The help sheet at the dice record, for a picture.
static func _scroll_to_record(h) -> void:
	for _i in 4:
		await h.get_tree().process_frame
	var title: Control = h.sheets.help_root.get_node("DiceRecord")
	title = title.get_parent().get_child(title.get_index() - 2)
	var sc: Node = title.get_parent()
	while not sc is ScrollContainer:
		sc = sc.get_parent()
	sc.scroll_vertical = int(title.position.y)


static func _kinds(h) -> Array:
	return R.choices(h.st).map(func(t: int) -> String: return R.preview(h.st, t)["kind"])


static func _stage(h, mode: String) -> void:
	var four := ["person", "steady", "steady", "steady"]
	match mode:
		"launch":
			reset(h, 11, four, true)
			h.data["coach"] = 0
		"roll", "menu", "help", "players", "dice":
			# Mid-game, your roll, with the computers' moves still drawn.
			find(h, func() -> bool: return h.can_roll() and h.st["rolls"] >= 40 and h.trails.size() >= 2, four, false, "steady", 3)
		"choose", "hint", "why":
			# A roll with three or more choices that do different things.
			find(h, func() -> bool:
				var k := _kinds(h)
				return h.can_choose() and k.size() >= 3 and h.st["rolls"] >= 30 and ("safe" in k or "enter" in k) and "move" in k, four, false, "steady", 3)
		"capture", "whycapture":
			# A capture is on offer among the choices.
			find(h, func() -> bool:
				var k := _kinds(h)
				return h.can_choose() and k.size() >= 2 and "capture" in k, four, false, "steady", 5)
		"captured":
			# Just after you captured: the note says so and it is your turn or the next side's.
			find(h, func() -> bool:
				var last: Dictionary = h.st["last"]
				return h.can_roll() and h.note != "" and last.get("kind") == "move" and not last["captured"].is_empty() and h.is_person(last["side"]), four, false, "steady", 5)
		"six":
			find(h, func() -> bool: return h.can_choose() and h.st["die"] == 6 and "enter" in _kinds(h) and h.st["rolls"] >= 12, four, false, "steady", 2)
		"blocks":
			find(h, func() -> bool: return h.can_choose() and "block" in _kinds(h), ["person", "sharp", "off", "off"], false, "steady", 2, true)
		"two":
			find(h, func() -> bool: return h.can_choose() and _kinds(h).size() >= 2 and h.st["rolls"] >= 16, ["person", "off", "person", "off"], false, "steady", 8)
		"win":
			find(h, func() -> bool: return R.is_over(h.st) and R.winner(h.st) == 0, ["person", "easy", "off", "off"], true, "sharp", 3)
		"lose":
			find(h, func() -> bool: return R.is_over(h.st) and R.winner(h.st) != 0, ["person", "sharp", "sharp", "sharp"], true, "easy", 3)
