extends RefCounted
## QA hooks for the play screen: stages a named moment of a real game, for tests and
## tools/qa_shot.gd. Every staged game is played with legal moves (the computers' from ai.gd, and
## taps where a person would tap), so the captures show reachable states only.
## Modes: launch, lift, leg, screen, mid, late, check, mate, win, lose, two, position,
## position_answered, position_solved, shelf, menu, help, hint, why. Options follow "+": day, dusk,
## large, contrast, pictures, letters, chinese, or a language code, as in "mid+dusk+letters+de".

const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const E = preload("res://scripts/ai_eval.gd")
const Problems = preload("res://scripts/problems.gd")
const Words = preload("res://scripts/words.gd")
const I18n = preload("res://scripts/i18n.gd")
const Display = preload("res://scripts/kit/display.gd")

const ME := 0  # the player is always side 0 in staged games
const BUDGET := 60  # nodes per staged move: quick, and every move is still legal
const POSITION_QA := 12  # the crossing the staged position modes open
## Positions found by playing games out, kept so that a test may show each one many times.
static var _found := {}

const FACES := ["pictures", "letters", "chinese"]


## Sets up a fresh game with a seed: against a computer player (`level`), or two players, no
## head start.
static func reset(h, seed_no: int, level: String = "steady", two: bool = false) -> void:
	h.instant = true
	h.data["two"] = two
	h.data["level"] = level
	h.data["head"] = 0
	h.data["game_no"] = seed_no
	h.data["me"] = ME
	h.data["log"] = []
	h.data["mode"] = "game"
	h.new_game()


## Plays `count` moves for both sides as `level` would, for tests that need a game in progress.
static func play(h, count: int, level: String = "steady") -> void:
	var rng := _rng(int(h.data["game_no"]))
	var st: Dictionary = h.st
	for _i in count:
		if st["over"] != "":
			break
		var m := AI.choose(st, level, rng, AI.Search.new(), BUDGET)
		if m < 0:
			break
		st = R.play(st, m)
	_show(h, st)


static func enter(h, mode: String) -> void:
	var options := mode.split("+")
	mode = options[0]
	var redo := false
	for i in range(1, options.size()):
		var o := options[i]
		if o in ["day", "dusk"]:
			h.data["look"] = o
			redo = true
		elif o in FACES:
			h.face = o
			h.data["face"] = o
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
	if mode == "launch":
		return
	_stage(h, mode)
	h.instant = DisplayServer.get_name() == "headless"
	h.render()


static func _stage(h, mode: String) -> void:
	match mode:
		"lift":
			_lift(h)
		"leg":
			_leg(h)
		"screen":
			_screen(h)
		"mid":
			reset(h, 4)
			_show(h, _balanced(40))
		"late":
			reset(h, 4)
			_show(h, _balanced(90))
		"check":
			_check(h)
		"mate":
			_finish(h, true, true)
		"win", "lose":
			_finish(h, mode == "win", false)
		"two":
			reset(h, 8, "steady", true)
			_show(h, _plies(h.st, _rng(8), 14))
		"position", "position_answered", "position_solved":
			_position(h, mode)
		"shelf":
			h.data["solved"] = [0, 1, 2, 3, 4, 5, 6, 10, 11, 12, 20]  # some way in: solved tiles and open ones
			h.sheets.open_shelf()
		"menu":
			h.sheets.open_menu()
		"help":
			h.sheets.open_help()
		"hint", "why":
			reset(h, 4)
			_show(h, _until_mine(_plies(h.st, _rng(4), 9), _rng(4)))
			_hint(h)
			if mode == "why":
				h.sheets.open_help()
		_:
			reset(h, 1)


static func _rng(seed_no: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3 + seed_no
	return rng


## The state is shown as it stands: the river, marks and the check line come from the rules.
static func _show(h, st: Dictionary) -> void:
	h.st = st
	h.clear_marks()
	h.persist()


## One computer move for the side to move: Nora's, with a small budget.
static func _ai(st: Dictionary, rng: RandomNumberGenerator, level: String) -> int:
	return AI.choose(st, level, rng, AI.Search.new(), BUDGET)


## Plays `count` plies for both sides, stopping early at the end of the game.
static func _plies(st: Dictionary, rng: RandomNumberGenerator, count: int) -> Dictionary:
	for _i in count:
		if st["over"] != "":
			break
		var m := _ai(st, rng, "steady")
		if m < 0:
			break
		st = R.play(st, m)
	return st


## Plays on until it is the player's move (the computer answers first when it is not).
static func _until_mine(st: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	while st["over"] == "" and int(st["turn"]) != ME:
		var m := _ai(st, rng, "steady")
		if m < 0:
			break
		st = R.play(st, m)
	return st


## Both sides play until the game ends, the player as `you` and the computer as `them`.
static func _run_out(st: Dictionary, rng: RandomNumberGenerator, you: String, them: String, limit: int) -> Dictionary:
	for _i in limit:
		if st["over"] != "":
			break
		var m := AI.choose(st, you if int(st["turn"]) == ME else them, rng, AI.Search.new(), 120)
		if m < 0:
			break
		st = R.play(st, m)
	return st


## The point of a player's piece that has the most moves, for a lifted piece with its targets shown.
static func _busiest_from(st: Dictionary) -> int:
	var many := {}
	var best := -1
	for m in R.legal_moves(st):
		var f := R.from_of(m)
		many[f] = int(many.get(f, 0)) + 1
		if best < 0 or many[f] > many[best]:
			best = f
	return best


## A game about `plies` moves in, in which both sides hold much the same.
static func _balanced(plies: int) -> Dictionary:
	var key := "mid %d" % plies
	if _found.has(key):
		return _found[key]
	var best := {}
	var gap := 1 << 30
	for s in range(4, 14):
		var st := _until_mine(_plies(R.new_game(), _rng(s), plies), _rng(s))
		var apart := absi(E.evaluate(st["board"], ME))
		if st["over"] == "" and apart < gap and R.checkers(st).is_empty():
			gap = apart
			best = st
	_found[key] = best
	return best


static func _lift(h) -> void:
	reset(h, 6)
	if not _found.has("lift"):
		_found["lift"] = _until_mine(_plies(h.st, _rng(6), 16), _rng(6))
	var st: Dictionary = _found["lift"]
	_show(h, st)
	var from := _busiest_from(st)
	if from >= 0:
		h.tap_point(from)


## A horse with a blocked leg, lifted by a tap.
static func _leg(h) -> void:
	if not _found.has("leg"):
		_found["leg"] = _find_leg()
	reset(h, 4)
	if (_found["leg"] as Array).is_empty():
		return
	_show(h, _found["leg"][0])
	h.tap_point(_found["leg"][1])


static func _find_leg() -> Array:
	for s in range(4, 40):
		var st := _until_mine(_plies(R.new_game(), _rng(s), 26 + s), _rng(s))
		if st["over"] != "" or not R.checkers(st).is_empty():
			continue
		for p in R.POINTS:
			var v := int(st["board"][p])
			if v != R.HORSE or R.targets(st, p).size() < 3:
				continue
			for x in R.blocks(st["board"], p):
				if (x["to"] as Array).size() >= 2:
					return [st, p]
	return []


## The oldest opening of all: a cannon in the middle, both sides bring out a horse, and the cannon
## can jump its own soldier to take the one opposite.
static func _screen(h) -> void:
	reset(h, 4)
	var st: Dictionary = h.st
	for m in [[70, 67], [7, 24], [88, 69], [1, 20]]:
		st = R.play(st, R.move(m[0], m[1]))
	_show(h, st)
	h.tap_point(67)


## A position where the player is in check.
static func _check(h) -> void:
	for s in range(4, 60):
		reset(h, s)
		var rng := _rng(s)
		var st: Dictionary = h.st
		for _i in 80:
			if st["over"] != "":
				break
			if int(st["turn"]) == ME and not R.checkers(st).is_empty():
				_show(h, st)
				return
			var m := _ai(st, rng, "steady")
			if m < 0:
				break
			st = R.play(st, m)


## A game run out to its end, won or lost by the player. A mate ends with the reasons drawn and no
## result sheet yet: the result comes when the board is closed.
static func _finish(h, you_win: bool, mate_only: bool) -> void:
	var key := "end %s %s" % [you_win, mate_only]
	if _found.has(key):
		reset(h, 2)
		_end(h, _found[key], mate_only)
		return
	for s in range(2, 120):
		reset(h, s)
		var rng := _rng(s)
		var st := _run_out(h.st, rng, "sharp" if you_win else "gentle", "gentle" if you_win else "sharp", 200)
		if st["over"] == "" or (int(st["winner"]) == ME) != you_win:
			continue
		if mate_only and st["over"] != "mate":
			continue
		_found[key] = st
		_end(h, st, mate_only)
		return


## Counted, lines drawn, result sheet: as at the end of a played game.
static func _end(h, st: Dictionary, mate_only: bool) -> void:
	_show(h, st)
	h.data["recorded"] = false
	h.data["records"] = {}
	h.ending.finish_game()
	if mate_only:
		h.sheets.close_sheets()


## A hint for the player's move, with its one-sentence reason for "Why?".
static func _hint(h) -> void:
	var hint: Dictionary = AI.hint(h.st, AI.Search.new(), BUDGET)
	h.hint_m = int(hint.get("m", -1))
	h.hint_h = hint
	h.hint_why = Words.hint_why(str(hint.get("kind", "safe")))


## Plays one move the way a person does: a lift and a tap.
static func _commit(h, m: int) -> void:
	h.tap_point(R.from_of(m))
	h.tap_point(R.to_of(m))


## A crossing as a person meets it: the move answered by the computer where it is the computer's turn.
static func _answer(h, i: int) -> void:
	if h.computers_turn():
		h.new_epoch()
		h.computer_answered(h.epoch, Problems.answer(i, h.st))


static func _position(h, mode: String) -> void:
	if Problems.count() == 0:
		return
	var i: int = mini(POSITION_QA, int(Problems.count()) - 1)
	h.open_position(i)
	if mode == "position_answered":
		for k in range(i, Problems.count()):
			h.open_position(k)
			for m in R.legal_moves(h.st):
				var after: Dictionary = R.play(h.st, m)
				if R.in_check(after["board"], 1) and not Problems.works(k, h.st, m):
					_commit(h, m)
					_answer(h, k)
					return
	elif mode == "position_solved":
		var guard := 0
		while Problems.status(i, h.st) == "play" and guard < 6:
			var m: int = Problems.hint(i, h.st)
			if m < 0:
				return
			_commit(h, m)
			_answer(h, i)
			guard += 1
