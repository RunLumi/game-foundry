extends SceneTree
## Defects an independent review found on 2026-12-31, each kept as a test.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const Save = preload("res://scripts/save.gd")
const Nudges = preload("res://scripts/nudges.gd")
const Palette = preload("res://scripts/palette.gd")
const QaStage = preload("res://scripts/qa_stage.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(200.0).timeout.connect(func() -> void:
		push_error("regressions watchdog")
		quit(1))
	call_deferred("_run")


func _settle(frames: int = 3) -> void:
	for i in frames:
		await process_frame


func _wipe() -> void:
	for p in [Save.PATH, Save.PATH + ".tmp", "user://foundry_review_gate.json"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


## Exact: can a token of another side land on this square with one die, by the rules?
func _reachable(st: Dictionary, side: int, progress: int) -> bool:
	var square := R.square_of(side, progress)
	if square < 0 or R.is_safe(square):
		return false
	if st["blocks"] and R.count_on(st, side, square) >= 2:
		return false
	for other in 4:
		if other == side:
			continue
		for t in st["pos"][other].size():
			var p: int = st["pos"][other][t]
			for d in range(1, 7):
				if p >= 0 and p + d <= R.LAST and R.square_of(other, p + d) == square and R.can_move(st, other, t, d):
					return true
	return false


func _run() -> void:
	_wipe()
	_hint_reasons()
	_nudges_fit_their_trigger()
	root.size = Vector2i(390, 844)
	var s: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(s)
	await _settle(4)
	_backup_does_not_show_dice(s)
	_cards_can_be_told_apart(s)
	_badges_over_tokens()
	_die_tap_during_the_beat(s)
	s.queue_free()
	await _settle(2)
	_wipe()
	print("regressions checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


## Finding 4: "the only token", "risks least" and "out of reach" must be facts.
func _hint_reasons() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var seen := {}
	for g in 60:
		var st := R.new_game(2000 + g, [true, true, g % 2 == 0, true], 4 if g % 3 else 2, g % 2 == 1, g % 4 != 0, 0)
		var steps := 0
		while not R.is_over(st) and steps < 3000:
			steps += 1
			if st["die"] == 0:
				st = R.roll(st)
				continue
			var h := AI.hint(st)
			var side: int = st["turn"]
			var pv := R.preview(st, h["token"])
			seen[h["kind"]] = true
			match h["kind"]:
				"only":
					expect(R.legal(st).size() == 1, "only: one token can move, not %d" % R.legal(st).size())
				"escape":
					expect(_reachable(st, side, pv["from"]) and not _reachable(R.move(st, h["token"]), side, pv["to"]), "escape: really in reach before and out of reach after")
				"advance":
					var mine := 1 if _reachable(R.move(st, h["token"]), side, pv["to"]) else 0
					for t in R.choices(st):
						var o := R.preview(st, t)
						var theirs := 1 if _reachable(R.move(st, t), side, o["to"]) else 0
						expect(mine <= theirs, "advance: no other choice lands out of reach when the hint lands in reach")
				"safe":
					expect(not _reachable(R.move(st, h["token"]), side, pv["to"]), "safe: nobody can land there")
			if failures > 8:
				return
			var l := R.choices(st)
			st = R.move(st, l[rng.randi_range(0, l.size() - 1)])
	for kind in ["only", "escape", "advance", "safe", "capture", "home", "enter", "block"]:
		expect(seen.has(kind), "the batch shows a hint of kind %s" % kind)


## Finding 5: a line never says what its trigger has not checked.
func _nudges_fit_their_trigger() -> void:
	var seats := ["person", "steady", "steady", "off"]
	var st := R.new_game(5, [true, true, true, false], 2, false, true, 0)
	st = R.roll(st)
	var guard := 0
	while guard < 50 and not (st["turn"] != 0):
		guard += 1
		st = R.roll(st) if st["die"] == 0 else R.move(st, R.legal(st)[0])
	expect(st["turn"] != 0 and Nudges.earned(st, seats, Palette.NAMES).is_empty(), "an unfinished game earns a line only when it is your turn")
	while st["turn"] != 0:
		st = R.roll(st) if st["die"] == 0 else R.move(st, R.legal(st)[0])
	expect(Nudges.earned(st, seats, Palette.NAMES).get("type") == "open_gate", "on your turn it does")
	var lost := st.duplicate(true)
	lost["winner"] = 1
	lost["pos"] = [[56, 10], [56, 56], [3, -1], []]
	expect(Nudges.earned(lost, seats, Palette.NAMES).is_empty(), "a last token far from home is not a close game")
	lost["pos"][0] = [56, -1]
	expect(Nudges.earned(lost, seats, Palette.NAMES).is_empty(), "nor is one still in the yard")
	lost["pos"][0] = [56, Nudges.CLOSE_FROM]
	expect(Nudges.earned(lost, seats, Palette.NAMES).get("type") == "one_short", "a last token on the final stretch is")
	for line in Nudges.OPEN_GATE + Nudges.ONE_SHORT:
		var low: String = line.to_lower()
		for word in ["your roll", "set up again", "back in their yards", "yards are full", "twice", "four times", "lemon", "sparrow", "for a while", "costs"]:
			expect(not low.contains(word), "no unchecked claim (%s) in: %s" % [word, line])
		expect(not RegEx.create_from_string("\\d").search(line), "no number in: %s" % line)
	for bank in [Nudges.OPEN_GATE, Nudges.ONE_SHORT]:
		var name_first: int = bank.filter(func(l: String) -> bool: return l.begins_with("{context}")).size()
		expect(name_first <= 8, "at most 8 of 20 lines open with the name (%d)" % name_first)
		var openings := {}
		for l in bank:
			var key: String = " ".join(l.split(" ").slice(0, 3))
			openings[key] = int(openings.get(key, 0)) + 1
			expect(openings[key] <= 1, "no two lines open with the same three words: %s" % key)


## Finding 1: a restored game in play does not keep the dice it had to come.
func _backup_does_not_show_dice(s: Node) -> void:
	QaStage.reset(s, 301, ["person", "off", "person", "off"], false)
	for _i in 300:
		if s.can_choose() and R.choices(s.st).size() >= 2:
			break
		if s.can_roll():
			s.roll_die()
		elif s.can_choose():
			s.choose(R.choices(s.st)[0])
	var text := Save.backup(s.data)
	var at: Dictionary = s.st
	var seen: Array = []
	for i in 24:
		seen.append(R.die_at(at["seed"], int(at["rolls"]) + i))
	expect(s.adopt_backup(text), "the backup comes back")
	expect(s.st["pos"] == at["pos"] and s.st["die"] == at["die"] and s.st["turn"] == at["turn"] and s.st["counts"] == at["counts"], "with the same board, the same rolled die and the same record")
	var st: Dictionary = s.st
	var now: Array = []
	var rng := RandomNumberGenerator.new()
	while now.size() < 24 and not R.is_over(st):
		if st["die"] == 0:
			st = R.roll(st)
			now.append(st["last"]["die"])
		else:
			st = R.move(st, AI.choose(st, "easy", rng))
	expect(now != seen, "but not with the dice that were to come")
	var again := Save.game_of(Save.clean(JSON.parse_string(JSON.stringify(s.data))))
	s.persist()
	again = Save.game_of(Save.clean(JSON.parse_string(JSON.stringify(s.data))))
	expect(again["pos"] == s.st["pos"] and R.roll(again)["last"] == R.roll(s.st)["last"] or s.st["die"] > 0, "a restart after the restore keeps the new dice")
	if s.st["die"] > 0:
		var a := R.roll(R.move(again, R.legal(again)[0]))
		var b := R.roll(R.move(s.st, R.legal(s.st)[0]))
		expect(a["last"]["die"] == b["last"]["die"], "a restart after the restore keeps the new dice (next roll)")
	# A finished game restored is just shown; and hostile jump lists are refused.
	var cfg := R.config(at)
	for bad in [[[0]], [["x", 1]], [[-1, 5]], [[5, 1.5]], "no", [[1, 2], [1, 3], [0, 4]]]:
		cfg["jumps"] = bad
		expect(R.replay(cfg, at["log"]).is_empty(), "a damaged list of new dice is refused: %s" % [bad])


## Finding 3: two cards that do the same kind of thing can be told apart, on the card and on the board.
func _cards_can_be_told_apart(s: Node) -> void:
	s.qa_mode("choose")
	expect(s.cards.size() >= 3, "set-up: three choices")
	var tags: Array = s.cards.map(func(c: Node) -> int: return c.tag)
	expect(tags == range(1, s.cards.size() + 1), "the cards are numbered 1, 2, 3: %s" % [tags])
	expect(s.board.tags.size() == s.cards.size(), "and the board numbers the same tokens")
	for c in s.cards:
		expect(s.board.tags.get(c.token) == c.tag, "card %d and its token carry the same number" % c.tag)
		expect(c.accessibility_name.begins_with("%d. " % c.tag), "and the card says it: %s" % c.accessibility_name)
	s.data["auto"] = false
	QaStage.reset(s, 31, ["person", "steady", "off", "off"], false)
	s.data["auto"] = false
	for _i in 60:
		if s.can_choose() and R.choices(s.st).size() == 1:
			break
		if s.can_roll():
			s.roll_die()
		elif s.can_choose():
			s.choose(R.choices(s.st)[0])
	s.render()
	expect(s.cards.size() == 1 and s.cards[0].tag == 0 and s.board.tags.is_empty(), "one choice needs no number")


## Finding 2: a badge is never hidden by a token standing on the landing square.
func _badges_over_tokens() -> void:
	var src := FileAccess.get_file_as_string("res://scripts/board.gd")
	var draw := src.substr(src.find("func _draw() -> void:"), 900)
	expect(draw.find("_badges(") > draw.find("_tokens(") and draw.find("_tokens(") > 0, "the badges are drawn after the tokens")


## Finding 6: a tap on the die while your single choice waits plays it at once.
func _die_tap_during_the_beat(s: Node) -> void:
	for attempt in 40:
		QaStage.reset(s, 400 + attempt, ["person", "steady", "off", "off"], false)
		s.data["auto"] = true
		s.auto_steps = false
		s.roll_die()
		if s.busy == "wait" and s.is_person(s.st["turn"]) and s.st["die"] > 0:
			var size: int = s.st["log"].size()
			s.roll_die()
			expect(s.st["log"].size() == size + 1 and s.st["log"][-1] != R.ROLL, "the tap plays the waiting move")
			s.auto_steps = true
			while s.step():
				pass
			return
	s.auto_steps = true
	expect(false, "set-up: a single choice waiting for its beat")
