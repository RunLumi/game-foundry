extends SceneTree
## Playing through main.gd's own moves on the real scene: the first board and the ring that shows where to begin,
## standing a screen and taking it away, a screen beside a screen (refused, and said), the mark tool, a finger
## pulled across squares, floor that is shut in, a room over its number, undo, an empty house, the three steps of
## the hint (also a step ahead, with its "Why?"), a wrong screen and a wrong mark, what undo does to help that was
## counted, what a screen reader is told about every square, the end and what counts as done alone, the way through the boards,
## leaving and coming back, a finger on the real buttons, the feather at the end, random moves that must never
## break a rule, and every one of the 180 boards through the hint alone. The sentence is never empty and never
## longer than 14 words. Boards are taken from data/boards.json as they are.

const Save = preload("res://scripts/save.gd")
const Board = preload("res://scripts/board.gd")
const Boards = preload("res://scripts/boards.gd")
const Words = preload("res://scripts/words.gd")
const QaStage = preload("res://scripts/qa_stage.gd")
const Display = preload("res://scripts/kit/display.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const I18n = preload("res://scripts/i18n.gd")
const HelpSheet = preload("res://scripts/help_sheet.gd")

const S := Board.SCREEN
const M := Board.MARK
const MAX_SENTENCE := 14

var checks := 0
var failures := 0
var app = null


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures < 30:
			print("FAIL: ", what)


func _initialize() -> void:
	create_timer(420.0).timeout.connect(func() -> void:
		push_error("flow test watchdog")
		quit(1))
	_run.call_deferred()


func _open() -> void:
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	for _k in 5:
		await process_frame


func _close() -> void:
	app.queue_free()
	await process_frame


func _run() -> void:
	Display.clear_saved()
	I18n.apply("en")
	var d := Save.defaults()
	d["lang"] = "en"  # the sentences are read in English here, whatever the machine speaks
	Save.write(d)
	root.size = Vector2i(390, 844)
	await _open()
	await first_launch()
	tapping()
	refusals()
	marks()
	strokes()
	shut_and_over()
	undo_and_clear()
	hints()
	a_step_ahead()
	help_and_undo()
	spoken()
	the_end()
	through_the_boards()
	await coming_back()
	await a_real_finger()
	await the_still_house()
	random_moves()
	every_board_with_the_hint()
	await _close()
	Save.write(Save.defaults())
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


# ── helpers ─────────────────────────────────────────────────────────────────
func _sq(x: int, y: int) -> Vector2i:
	return Vector2i(x, y)


## The answer of the open board as the player would have it.
func _right() -> Dictionary:
	var own := {}
	for sq in app.board["answer"]:
		own[sq] = S
	return own


func _squares() -> Array:
	var out: Array = []
	for y in app.board["h"]:
		for x in app.board["w"]:
			out.append(_sq(x, y))
	return out


## A square of the answer with no screen on it yet, in reading order.
func _right_square(skip: int = 0) -> Vector2i:
	for sq in _squares():
		if app.board["answer"].has(sq) and app.own.get(sq, 0) != S:
			if skip > 0:
				skip -= 1
				continue
			return sq
	return _sq(-1, -1)


## An empty square where a screen can be stood although the answer has none there.
func _wrong_square() -> Vector2i:
	for sq in _squares():
		if not app.board["answer"].has(sq) and not app.own.has(sq) and Board.refusal(app.own, sq) == "":
			return sq
	return _sq(-1, -1)


## An empty square that stays open in the answer.
func _floor_square(skip: int = 0) -> Vector2i:
	for sq in _squares():
		if not app.board["answer"].has(sq) and not app.own.has(sq):
			if skip > 0:
				skip -= 1
				continue
			return sq
	return _sq(-1, -1)


## Opens the first board from `i` on for which `found` gives something, and returns what it gave.
func _stage_where(i: int, found: Callable) -> Variant:
	for k in Boards.count():
		QaStage.stage(app, (i + k) % Boards.count(), 0)
		var got: Variant = found.call()
		if got:
			return got
	return null


## Stands the whole answer with taps.
func _stand_answer() -> void:
	if app.marking:
		app.on_tool()
	for sq in _squares():
		if app.board["answer"].has(sq) and app.own.get(sq, 0) != S and not app.solved:
			app.on_square(sq)


func _words(text: String) -> int:
	return text.split(" ", false).size()


## The sentence on the screen: there is one, and it is short.
func _said_well(where: String) -> void:
	var text: String = app.sentence.text
	expect(not text.is_empty() and _words(text) <= MAX_SENTENCE, "%s: a sentence of at most 14 words (%d): %s" % [where, _words(text), text])


## What a screen reader is told about a square.
func _name_of(at: Vector2i) -> String:
	var r: int = app.board["room"][at]
	var n: int = app.board["rooms"][r]["n"]
	var out: Array = ["Row %d, column %d" % [at.y + 1, at.x + 1], ("room %d, needs %d" % [r + 1, n]) if n >= 0 else ("room %d, no number" % (r + 1))]
	out.append({S: "screen", M: "marked open"}.get(app.own.get(at, 0), "empty"))
	if n >= 0 and app.board["rooms"][r]["at"].position == at:
		var has := Board.screens_in(app.board, app.own, r)
		if has >= n:
			out.append("room full" if has == n else "too many in room")
	if not app.own.has(at) and Board.plain_floor(app.board, app.own).has(at):
		out.append("stays open")
	var ring: Dictionary = app.board_view.ring
	if ring.get("at") == at or at in ring.get("line", []) or ring.get("room", -1) == r:
		out.append("hint")
	if app.windy.has(at):
		out.append("in the wind")
	if app.shut_in.has(at):
		out.append("shut in")
	return ", ".join(out)


## What main.gd knows about the board agrees with the rules.
func _agrees(where: String) -> void:
	var b: Dictionary = app.board
	var own: Dictionary = app.own
	expect(own.keys().all(func(sq: Vector2i) -> bool: return Board.inside(b, sq) and own[sq] in [S, M]), "%s: only screens and marks, on the board" % where)
	expect(own.keys().all(func(sq: Vector2i) -> bool: return own[sq] != S or Board.refusal(own, sq) == ""), "%s: no two screens side by side" % where)
	expect(Board.clean(b, own) == own, "%s: only what may stand there" % where)
	expect(app.solved == Board.is_done(b, own) and app.solved == app.next_btn.visible and app.solved != app.tray.visible, "%s: the screen knows whether the board is done" % where)
	expect(app.winds == Board.winds(b, own) and app.shut_in == Board.shut(b, own) and app.too_many == Board.over(b, own) and app.plain == Board.plain_floor(b, own), "%s: winds, shut-in floor, rooms over and open squares agree with the rules" % where)
	var windy := {}
	for line in app.winds:
		for sq in line:
			windy[sq] = true
	expect(app.windy == windy, "%s: the squares in the wind are those of the winds" % where)
	expect(app.board_view.own == own and app.board_view.winds == app.winds and app.board_view.shut == app.shut_in and app.board_view.over == app.too_many and app.board_view.plain == app.plain, "%s: the board shows what is there" % where)
	expect(app.board_view.buttons.size() == b["w"] * b["h"], "%s: every square is a button" % where)
	expect(app.ringed == app._ring() and app.board_view.ring == app.ringed, "%s: the board rings what the game means it to" % where)
	for at in app.board_view.buttons:
		if app.board_view.buttons[at].accessibility_name != _name_of(at):
			expect(false, "%s: a screen reader hears %s as it is: \"%s\", not \"%s\"" % [where, str(at), _name_of(at), app.board_view.buttons[at].accessibility_name])
	checks += 1
	_said_well(where)


# ── the tests ───────────────────────────────────────────────────────────────
func first_launch() -> void:
	expect(app.index == 0 and app.own.is_empty() and not app.solved and not app.marking, "the first board, with nothing on it and the screen tool")
	expect(app.sentence.text == Boards.FIRST[0] and app.sentence.text.begins_with("Tap a square"), "it says what to do: %s" % app.sentence.text)
	expect(app.place.text == "Cottages · 1" and app.title.text == "Still House", "and where we are: %s" % app.place.text)
	expect(not app.next_btn.visible and app.tray.visible and app.undo_btn.disabled and app.clear_btn.disabled and not app.hint_btn.disabled, "the tools of an empty board")
	expect(app.tray.name == "ToolSwitch" and app.tray.accessibility_name == "Tool: screens. Tap to change.", "the tool switch says what a tap puts down: %s" % app.tray.accessibility_name)
	expect(app.board_view.buttons.size() == app.board["w"] * app.board["h"], "every square is a button")
	expect(not app.winds.is_empty() and app.board_view.winds == app.winds, "there is wind, and the board shows it")
	_agrees("first launch")
	await the_coach_ring()
	var taps := 0
	for sq in _squares():
		if app.board["answer"].has(sq):
			app.board_view.buttons[sq].pressed.emit()
			taps += 1
			expect(app.own.get(sq, 0) == S and app.own.size() == taps, "a tap stands a screen")
			_said_well("board 1 after %d taps" % taps)
	expect(app.solved and app.own == _right() and app.next_btn.visible and not app.tray.visible, "board 1 is done by taps alone (%d)" % taps)
	expect(app.sentence.text in Words.DONE and app.hint_btn.disabled and app.winds.is_empty(), "and says so: %s" % app.sentence.text)
	expect(app.next_btn.text == "Next board", "Next board is offered")
	app.on_next()
	await process_frame
	expect(app.index == 1 and app.data["done"] == {"0": 2} and app.data["finished"] >= 1, "the next board opens, the first is done without the hint")
	expect(app.sentence.text == Boards.FIRST[1] and app.own.is_empty(), "and the second says its own first sentence")
	app.open_board(2)
	expect(app.sentence.text == Boards.FIRST[2], "so does the third")
	for i in Boards.FIRST.size():
		expect(_words(Boards.FIRST[i]) <= MAX_SENTENCE, "the first sentence of board %d is short" % (i + 1))
	app.open_board(3)
	expect(app.sentence.text == "Winds left: %d." % app.winds.size() and app.winds.size() > 0, "from the fourth on it counts the winds: %s" % app.sentence.text)


## On the first three boards a ring shows one square where a screen belongs, until something is put down.
func the_coach_ring() -> void:
	for i in Boards.FIRST.size():
		if app.index != i:
			app.open_board(i)
		var start := Board.advice(app.board, app.own)
		expect(start["do"] == "put" and app.board["answer"].has(start["at"]), "board %d: the hint knows a first screen" % i)
		expect(app.hint.is_empty() and app._ring() == {"at": start["at"]}, "board %d: a ring round one square where a screen belongs (%s)" % [i, str(app._ring())])
		expect(app.board_view.ring == app._ring() and not app.hint_btn.on and app.data["helped"].is_empty(), "board %d: the board draws it, and it is not a hint" % i)
		app.on_hint()
		expect(not app._ring().is_empty() and app.said.begins_with("look") and app.hint_btn.on and app.board_view.ring == app._ring(), "board %d: the hint has its own ring" % i)
		app.on_square(start["at"])
		expect(app.own.get(start["at"], 0) == S and app._ring().is_empty() and app.board_view.ring.is_empty(), "board %d: once a screen stands the ring is gone" % i)
		app.on_square(start["at"] + (Vector2i(1, 0) if start["at"].x == 0 else Vector2i(-1, 0)))
		expect(app.said == "beside" and app._ring().is_empty(), "board %d: no ring while the game says something else" % i)
		app.on_undo()
		expect(app.own.is_empty() and app._ring() == {"at": start["at"]}, "board %d: and back on an empty board" % i)
		app.on_tool()
		app.on_square(start["at"])
		expect(app.own == {start["at"]: M} and app._ring().is_empty(), "board %d: a mark ends it as well" % i)
		app.on_tool()
		app.on_clear()
		app.past.clear()
		app.render(false)
		expect(app.own.is_empty() and app._ring() == {"at": start["at"]}, "board %d: cleared, the ring is back" % i)
	app.open_board(Boards.FIRST.size())
	expect(app.own.is_empty() and app._ring().is_empty() and app.board_view.ring.is_empty(), "the fourth board has no such ring")
	QaStage.enter(app, "first")
	await process_frame
	expect(app.index == 0 and app.own.is_empty() and not app._ring().is_empty() and app.data["done"].is_empty(), "a fresh start shows the ring again")


func tapping() -> void:
	QaStage.stage(app, 40, 0)
	expect(app.own.is_empty() and not app.marking and app.past.is_empty(), "an empty board with the screen tool")
	var sq := _right_square()
	expect(app.board_view.buttons[sq].accessibility_name == _name_of(sq) and _name_of(sq).contains("empty"), "a screen reader hears an empty square: %s" % app.board_view.buttons[sq].accessibility_name)
	var winds: int = app.winds.size()
	app.on_square(sq)
	expect(app.own == {sq: S}, "a tap stands a screen")
	expect(app.past.size() == 1 and not app.undo_btn.disabled and not app.clear_btn.disabled, "that is one move")
	expect(app.board_view.buttons[sq].accessibility_name == _name_of(sq) and _name_of(sq).contains(", screen"), "a screen reader hears it: %s" % app.board_view.buttons[sq].accessibility_name)
	expect(app.winds.size() <= winds and app.sentence.text == "Winds left: %d." % app.winds.size(), "the sentence counts the winds that are left: %s" % app.sentence.text)
	expect(app.data["boards"]["40"] == [[sq.x, sq.y, S]] and Save.read()["boards"].get("40") == [[sq.x, sq.y, S]], "and it is saved at once")
	for d in Board.STEP:
		if Board.inside(app.board, sq + d):
			expect(app.plain.has(sq + d) and app.board_view.plain.has(sq + d), "the square beside it is shown as open %s" % str(sq + d))
	var windy: Vector2i = app.windy.keys()[0]
	expect(app.board_view.buttons[windy].accessibility_name == _name_of(windy) and _name_of(windy).ends_with("in the wind"), "a screen reader hears the wind: %s" % app.board_view.buttons[windy].accessibility_name)
	app.on_square(sq)
	expect(app.own.is_empty() and app.past.size() == 2, "a tap on a screen takes it away")
	expect(not app.data["boards"].has("40") and not Save.read()["boards"].has("40"), "an empty board is not kept in the save")
	app.on_square(_sq(-1, 0))
	app.on_square(_sq(app.board["w"], 0))
	app.on_square(_sq(0, app.board["h"]))
	expect(app.own.is_empty() and app.past.size() == 2, "a tap off the board does nothing")
	# A screen may be stood where the answer has none: the rules only refuse a screen beside a screen.
	var wrong := _wrong_square()
	app.on_square(wrong)
	expect(app.own == {wrong: S} and not app.solved and app.said == "", "a screen may stand where it does not belong")
	# When no wind is left, the sentence counts the rooms that are short.
	var found: Variant = _stage_where(40, func() -> Variant:
		for sq2 in app.board["answer"]:
			var own := _right()
			own.erase(sq2)
			if Board.winds(app.board, own).is_empty() and Board.shut(app.board, own).is_empty():
				return sq2
		return null)
	expect(found != null, "a board has a screen whose room alone misses it")
	if found != null:
		for sq2 in app.board["answer"]:
			if sq2 != found:
				app.on_square(sq2)
		expect(not app.solved and app.winds.is_empty() and app.sentence.text == "Rooms still short of their number: 1.", "no wind left, a room short: %s" % app.sentence.text)
		app.on_square(found)
		expect(app.solved and app.sentence.text in Words.DONE, "the last screen ends it")


func refusals() -> void:
	QaStage.stage(app, 40, 0)
	var sq := _right_square()
	app.on_square(sq)
	var held: Dictionary = app.own
	for d in Board.STEP:
		var at: Vector2i = sq + d
		if not Board.inside(app.board, at):
			continue
		Feedback._last_ms.erase("error")
		app.on_square(at)
		expect(app.own == held and app.said == "beside" and app.past.size() == 1, "%s: no screen beside a screen" % str(d))
		expect(app.sentence.text == Words.SAID["beside"] and app.sentence.text.contains("side by side"), "%s: and the sentence says why: %s" % [str(d), app.sentence.text])
		expect(Feedback._last_ms.has("error"), "%s: it sounds like a refusal" % str(d))
		expect(app.hint.is_empty() and not app.solved, "%s: nothing else changes" % str(d))
	var beside: Vector2i = sq + (Vector2i(1, 0) if sq.x == 0 else Vector2i(-1, 0))
	app.on_stroke_began(beside)
	expect(app.own == held and app.said == "beside", "nor by a finger that goes down there")
	app.on_stroke(beside)
	expect(app.own == held and app.said == "beside" and app.past.size() == 1, "or is pulled there")
	_said_well("refused")
	var good := _right_square()
	app.on_square(good)
	expect(app.said == "" and app.own.get(good, 0) == S and app.sentence.text != Words.SAID["beside"], "the next good move ends the excuse")
	app.on_square(beside)
	app.on_hint()
	expect(app.said != "beside" and not app.hint.is_empty(), "so does the hint")
	app.on_square(beside)
	expect(app.said == "beside" and app.hint.is_empty(), "a refusal ends the hint")
	app.on_undo()
	expect(app.said == "" and not app.own.has(good), "and undo the excuse")
	# Corner to corner is allowed.
	var corner := _sq(-1, -1)
	for d in [Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
		if Board.inside(app.board, sq + d) and not app.own.has(sq + d) and Board.refusal(app.own, sq + d) == "":
			corner = sq + d
	app.on_square(corner)
	expect(app.own.get(corner, 0) == S and app.said == "", "corner to corner a screen stands")
	QaStage.enter(app, "refused")
	expect(app.said == "beside" and Board.screens(app.own) == 2 and app.sentence.text == Words.SAID["beside"], "qa mode refused shows a refusal (%s)" % app.said)


func marks() -> void:
	QaStage.stage(app, 40, 0)
	var at := _floor_square()
	app.on_tool()
	expect(app.marking and app.tray.marking and app.past.is_empty() and app.own.is_empty(), "the switch changes the tool, and that is not a move")
	expect(app.tray.accessibility_name == "Tool: marks for open floor. Tap to change.", "it says so: %s" % app.tray.accessibility_name)
	var winds: Array = app.winds
	app.on_square(at)
	expect(app.own == {at: M} and app.past.size() == 1, "with the mark tool a tap puts a mark")
	expect(app.winds == winds and app.plain == Board.plain_floor(app.board, {}) and app.shut_in.is_empty(), "a mark is open floor: the wind goes on through it")
	expect(app.board_view.buttons[at].accessibility_name == _name_of(at) and _name_of(at).contains("marked open"), "a screen reader hears it: %s" % app.board_view.buttons[at].accessibility_name)
	expect(app.data["boards"]["40"] == [[at.x, at.y, M]], "and it is saved")
	app.on_square(at)
	expect(app.own.is_empty() and app.past.size() == 2, "a tap on a mark takes it away")
	app.on_square(at)
	app.on_tool()
	expect(not app.marking and app.tray.accessibility_name == "Tool: screens. Tap to change.", "back to the screen tool")
	# Marks never stand in the way of a screen beside them, and the screen tool can take a mark's place.
	QaStage.stage(app, 40, 0)
	var sq := _right_square()
	app.on_tool()
	for d in Board.STEP:
		if Board.inside(app.board, sq + d):
			app.on_square(sq + d)
	app.on_tool()
	app.on_square(sq)
	expect(app.own.get(sq, 0) == S and app.said == "", "a screen stands between marks")
	var marked: Vector2i = sq + (Vector2i(1, 0) if sq.x == 0 else Vector2i(-1, 0))
	expect(app.own.get(marked, 0) == M, "a mark beside it")
	var held: Dictionary = app.own
	app.on_square(marked)
	expect(app.own == held and app.said == "beside", "the screen tool on a mark beside a screen: refused, and the mark stays")
	app.on_tool()
	app.on_square(sq)
	expect(app.own.get(sq, 0) == M, "the mark tool on a screen: a mark takes its place")
	app.on_tool()
	app.on_square(sq)
	expect(app.own.get(sq, 0) == S, "and the screen tool on that mark: the screen is back")
	# Marks on open floor do not keep a board from being done; a mark on a screen's square does.
	QaStage.stage(app, 40, 0)
	app.on_tool()
	app.on_square(_floor_square())
	app.on_square(_floor_square(3))
	var wrong := _right_square()
	app.on_square(wrong)
	app.on_tool()
	for s in app.board["answer"]:
		if s != wrong:
			app.on_square(s)
	expect(not app.solved and app.own.get(wrong, 0) == M, "a mark where a screen belongs: not done")
	app.on_square(wrong)
	expect(app.solved and app.own.values().count(M) == 2 and app.data["done"]["40"] == 2, "with marks on open floor the board is done")
	QaStage.enter(app, "marks")
	expect(app.marking and app.own.values().count(M) == 2 and app.tray.marking, "qa mode marks shows marks and the mark tool")
	for s in app.own:
		expect(app.own[s] != M or not app.board["answer"].has(s), "and marks only floor that stays open")
	QaStage.stage(app, 40, 0)
	expect(not app.marking, "a staged board begins with the screen tool")


func strokes() -> void:
	QaStage.stage(app, 40, 0)
	var row: Array = [_sq(0, 0), _sq(1, 0), _sq(2, 0), _sq(3, 0)]
	app.on_stroke(row[1])
	expect(app.own.is_empty(), "no finger is down: nothing is put")
	# The screen tool: a screen on the first square, and on every square after it where one can stand.
	Feedback._last_ms.erase("error")
	app.on_stroke_began(row[0])
	expect(app.own == {row[0]: S} and app.past.size() == 1, "a finger that goes down and moves on stands a screen on its first square")
	app.on_stroke(row[1])
	expect(app.own == {row[0]: S} and app.said == "beside", "the square beside it is passed over, and the game says why")
	app.on_stroke(row[2])
	expect(app.own == {row[0]: S, row[2]: S} and app.said == "" and app.past.size() == 2, "the next one gets its screen")
	app.on_stroke(row[2])
	app.on_stroke(row[0])
	expect(app.own == {row[0]: S, row[2]: S} and app.past.size() == 2, "back over its own screens nothing happens")
	app.on_stroke(_sq(-1, 0))
	app.on_stroke(_sq(0, 99))
	expect(app.own.size() == 2, "off the board nothing happens")
	app.on_undo()
	expect(app.own == {row[0]: S}, "undo takes back one square of the stroke")
	app.on_undo()
	expect(app.own.is_empty(), "and then the other")
	# Down on a screen: the stroke takes screens away, and only screens.
	app.on_square(row[0])
	app.on_square(row[2])
	app.on_tool()
	app.on_square(row[1])
	app.on_tool()
	app.on_stroke_began(row[0])
	expect(not app.own.has(row[0]), "a finger that goes down on a screen takes it away")
	app.on_stroke(row[1])
	expect(app.own.get(row[1], 0) == M, "and passes over a mark")
	app.on_stroke(row[2])
	app.on_stroke(row[3])
	expect(app.own == {row[1]: M}, "and takes the next screen, and puts nothing on an empty square")
	# The mark tool: marks on empty squares, never in place of a screen.
	QaStage.stage(app, 40, 0)
	app.on_square(row[1])
	app.on_tool()
	app.on_stroke_began(row[0])
	for sq in [row[1], row[2], row[3]]:
		app.on_stroke(sq)
	expect(app.own == {row[0]: M, row[1]: S, row[2]: M, row[3]: M}, "a stroke of marks goes round a screen (%s)" % str(app.own))
	expect(app.said == "" and Board.screens(app.own) == 1, "and refuses nothing")
	var held: Dictionary = app.own
	app.on_stroke(row[0])
	app.on_stroke(row[2])
	expect(app.own == held, "back over its own marks nothing happens")
	app.on_stroke_began(row[0])
	expect(not app.own.has(row[0]), "down on a mark with the mark tool: it goes")
	for sq in [row[1], row[2], row[3]]:
		app.on_stroke(sq)
	expect(app.own == {row[1]: S}, "and so do the marks after it, but never a screen")
	app.on_tool()
	# A whole answer in one stroke.
	QaStage.stage(app, 40, 0)
	var first := _right_square()
	app.on_stroke_began(first)
	for sq in _squares():
		if app.board["answer"].has(sq) and sq != first:
			app.on_stroke(sq)
	expect(app.solved and app.own == _right() and app.data["done"]["40"] == 2, "one stroke can stand every screen")
	var past: int = app.past.size()
	app.on_stroke(_floor_square())
	app.on_stroke_began(_floor_square())
	expect(app.own == _right() and app.past.size() == past, "and a finished board takes no more")


func shut_and_over() -> void:
	QaStage.stage(app, 52, 0)
	Feedback._last_ms.erase("error")
	QaStage.shut(app)
	expect(app.own == {_sq(1, 0): S, _sq(0, 1): S} and app.shut_in == {_sq(0, 0): true} and not app.solved, "two screens shut in a corner")
	expect(app.shut_in == Board.shut(app.board, app.own) and app.board_view.shut == app.shut_in, "the board draws it")
	expect(not Feedback._last_ms.has("error"), "floor that is shut in does not sound like a mistake: it is allowed while working")
	expect(app.sentence.text == "Part of the floor is shut in. Open a way to it.", "the sentence says so: %s" % app.sentence.text)
	expect(app.board_view.buttons[_sq(0, 0)].accessibility_name == _name_of(_sq(0, 0)) and _name_of(_sq(0, 0)).ends_with("shut in"), "a screen reader hears it: %s" % app.board_view.buttons[_sq(0, 0)].accessibility_name)
	_agrees("shut")
	app.on_undo()
	expect(app.shut_in.is_empty() and not app.sentence.text.contains("shut in"), "one screen taken back, all is well again")
	app.on_square(_sq(0, 1))
	expect(app.shut_in.size() == 1, "and shut in again")
	app.on_square(_sq(1, 0))
	expect(app.shut_in.is_empty(), "tapped away, the way is open")
	QaStage.enter(app, "shut")
	expect(not app.shut_in.is_empty() and app.sentence.text.contains("shut in"), "qa mode shut shows floor that is shut in")
	# A room over its number.
	Feedback._last_ms.erase("error")
	QaStage.enter(app, "over")
	expect(app.too_many.size() == 1 and app.too_many == Board.over(app.board, app.own) and app.board_view.over == app.too_many, "qa mode over fills a room past its number (%s)" % str(app.too_many))
	expect(app.sentence.text == "A room holds more screens than its number." and not app.solved, "the sentence says so: %s" % app.sentence.text)
	expect(not Feedback._last_ms.has("error"), "nor does that sound like a mistake")
	_agrees("over")
	var r: int = app.too_many[0] if not app.too_many.is_empty() else 0
	expect(Board.screens_in(app.board, app.own, r) == app.board["rooms"][r]["n"] + 1, "one screen too many")
	app.on_undo()
	expect(app.too_many.is_empty() and not app.sentence.text.contains("more screens"), "one step back and the room is right")
	# Shut-in floor is said before a room that is over.
	QaStage.enter(app, "over")
	var before: Dictionary = app.own
	for sq in _squares():
		if app.shut_in.is_empty() and not app.own.has(sq) and Board.refusal(app.own, sq) == "":
			app.on_square(sq)
			if app.shut_in.is_empty() or app.too_many.is_empty():
				app.on_undo()
	expect(app.own != before and not app.shut_in.is_empty() and not app.too_many.is_empty(), "a board with both at once")
	expect(app.sentence.text.contains("shut in"), "says the floor first: %s" % app.sentence.text)


func undo_and_clear() -> void:
	QaStage.stage(app, 40, 0)
	expect(app.undo_btn.disabled and app.clear_btn.disabled and app.past.is_empty(), "nothing to undo yet")
	app.on_undo()
	app.on_clear()
	expect(app.own.is_empty() and app.past.is_empty(), "and nothing happens")
	var a := _right_square()
	app.on_square(a)
	var one: Dictionary = app.own
	app.on_tool()
	var m := _floor_square()
	app.on_square(m)
	app.on_tool()
	var two: Dictionary = app.own
	var b := _right_square()
	app.on_square(b)
	var three: Dictionary = app.own
	expect(three == {a: S, m: M, b: S} and app.past.size() == 3, "three moves: a screen, a mark, a screen")
	app.on_clear()
	expect(app.own.is_empty() and not app.undo_btn.disabled and app.clear_btn.disabled and app.past.size() == 4, "the house is empty, and that is a move")
	expect(not app.data["boards"].has("40"), "and the save knows")
	app.on_clear()
	expect(app.past.size() == 4, "clearing an empty house is nothing")
	app.on_undo()
	expect(app.own == three and not app.clear_btn.disabled, "also that can be undone")
	expect(Save.unpack(app.board, app.data["boards"]["40"]) == three, "and the save has it again")
	app.on_undo()
	expect(app.own == two, "one step back")
	app.on_undo()
	expect(app.own == one, "and another")
	app.on_undo()
	expect(app.own.is_empty() and app.undo_btn.disabled, "back to the beginning")
	app.on_undo()
	expect(app.own.is_empty(), "and no further")
	expect(not app.marking, "undo does not change the tool")
	for k in app.PAST + 30:
		app.on_square(a)
	expect(app.past.size() == app.PAST, "undo remembers %d steps and no more (%d)" % [app.PAST, app.past.size()])
	for k in app.PAST + 30:
		app.on_undo()
	expect(app.past.is_empty() and app.own.size() <= 1, "and walks them all back")
	# A finished board: Clear begins afresh, and that cannot be undone.
	QaStage.stage(app, 40, 0)
	_stand_answer()
	expect(app.solved and app.undo_btn.disabled and not app.clear_btn.disabled, "on a finished board only Clear is left")
	app.on_undo()
	expect(app.solved and app.own == _right(), "undo does nothing there")
	app.on_clear()
	expect(app.own.is_empty() and not app.solved and app.past.is_empty() and app.undo_btn.disabled, "Clear empties it, with nothing to undo")
	app.on_undo()
	expect(app.own.is_empty() and app.data["done"]["40"] == 2, "the finished board does not come back, and stays done")


func hints() -> void:
	QaStage.stage(app, 52, 0)
	var first := Board.advice(app.board, app.own)
	var look: String = "look_room" if first.has("room") else "look_line" if first.has("line") else "look"
	expect(not app.hint_btn.on and app.hint.is_empty(), "no hint yet")
	app.on_hint()
	expect(app.said == look and app.sentence.text == Words.SAID[look] and app.hint["level"] == 0, "first only where to look: %s" % app.sentence.text)
	var where: Dictionary = {"room": first["room"]} if first.has("room") else {"line": first["line"]} if first.has("line") else {"at": first["at"]}
	expect(app._ring() == where and app.board_view.ring == where and app.hint_btn.on, "a frame round the room or the line, not yet a ring round the square (%s)" % str(app._ring()))
	expect(app.own.is_empty() and app.data["helped"].is_empty() and app.past.is_empty(), "nothing is stood and nothing counted")
	app.on_hint()
	expect(app.said == first["why"] and app.sentence.text == Words.SAID[first["why"]] and app.hint["level"] == 1, "then the square and why: %s" % app.sentence.text)
	expect(app._ring().get("at") == first["at"] and app.board["answer"].has(first["at"]) and app._ring().get("line") == first.get("line"), "a ring round the right square (%s)" % str(app._ring()))
	expect(app.own.is_empty() and app.data["helped"].is_empty(), "still nothing is stood")
	app.on_hint()
	expect(app.own == {first["at"]: S} and app.past.size() == 1, "then the screen stands there")
	expect(app.data["helped"].has("52") and app.hint.is_empty() and app.said == "" and not app.hint_btn.on and app._ring().is_empty(), "and the board counts as helped")
	app.on_undo()
	expect(app.own.is_empty(), "which can be undone")
	expect(not app.data["helped"].has("52"), "a board that is empty again is a fresh start: no help is counted")
	# With a screen of the player's own on the board, help stays help.
	var mine := _right_square(2)
	app.on_square(mine)
	for _k in 3:
		app.on_hint()
	expect(app.own.size() == 2 and app.data["helped"].has("52"), "the hint stands a second screen")
	app.on_undo()
	expect(app.own == {mine: S} and not app.data["helped"].has("52"), "undone, the hint's screen is gone and its help with it, though a screen of the player's still stands")
	# Every kind of first hint says where to look in its own words.
	var looks := {}
	for i in range(0, Boards.count(), 7):
		QaStage.stage(app, i, 0)
		for _n in 6:
			var a := Board.advice(app.board, app.own)
			app.on_hint()
			var want: String = "look_room" if a.has("room") else "look_line" if a.has("line") else "look"
			looks[want] = true
			expect((want == "look") == (a["why"] == "answer"), "board %d: only a screen without a reason has neither room nor line" % i)
			expect(app.said == want and app.hint["level"] == 0, "board %d: the first asking for a '%s' screen says %s" % [i, a["why"], want])
			expect(app.ringed == ({"room": a["room"]} if a.has("room") else {"line": a["line"]} if a.has("line") else {"at": a["at"]}), "board %d: and rings the room, the line or the square" % i)
			_said_well("first asking")
			app.on_hint()
			expect(app.said == a["why"] and app.hint["level"] == 1 and app.hint["at"] == a["at"], "board %d: the second names the square" % i)
			_said_well("second asking")
			app.on_hint()
			expect(app.own.get(a["at"], 0) == S, "board %d: the third stands the screen" % i)
	expect(looks.size() == 3, "room, line and square were all looked at (%s)" % str(looks.keys()))
	# The hint starts again after a move.
	QaStage.stage(app, 52, 0)
	app.on_hint()
	app.on_hint()
	app.on_tool()
	expect(not app.hint.is_empty() and app.hint["level"] == 1, "changing the tool leaves the hint where it is")
	app.on_tool()
	var good := _right_square(1)
	app.on_square(good)
	expect(app.hint.is_empty() and app.said == "" and app._ring().is_empty() and not app.hint_btn.on, "a move ends the hint")
	app.on_hint()
	expect(app.hint["level"] == 0 and app.said.begins_with("look"), "and the next one begins with where to look again")
	# A screen in the wrong place is named first, and taken away at the second asking.
	QaStage.stage(app, 52, 0)
	var wrong := _wrong_square()
	app.on_square(wrong)
	app.on_hint()
	expect(app.said == "take" and app.sentence.text == Words.SAID["take"] and app._ring() == {"at": wrong}, "a screen in the wrong place is named first: %s" % app.sentence.text)
	expect(app.own == {wrong: S} and app.data["helped"].is_empty() and app.hint["level"] == 0, "it still stands there")
	app.on_hint()
	expect(app.own.is_empty() and not app.data["helped"].has("52"), "and is taken away when asked again; the board is empty, so nothing is counted")
	var right_sq := _right_square()
	app.on_square(right_sq)
	var kept: Dictionary = app.own
	wrong = _wrong_square()
	app.on_square(wrong)
	app.on_hint()
	app.on_hint()
	expect(app.own == kept and app.data["helped"].has("52"), "with another screen on the board, a screen taken away by the hint is help")
	# A mark where a screen belongs.
	QaStage.stage(app, 52, 0)
	var spot := _right_square(1)
	app.on_tool()
	app.on_square(spot)
	app.on_square(_floor_square())
	app.on_tool()
	app.on_hint()
	expect(app.said == "unmark" and app.sentence.text == Words.SAID["unmark"] and app._ring() == {"at": spot} and app.own.get(spot, 0) == M, "a mark where a screen belongs is named: %s" % app.sentence.text)
	app.on_hint()
	expect(not app.own.has(spot) and app.own.size() == 1 and app.own.values() == [M], "and taken away when asked again; the mark on open floor stays")
	app.on_hint()
	expect(app.said.begins_with("look") and app.hint["do"] == "put", "then the hint goes on to the screens")
	QaStage.enter(app, "take")
	expect(app.said == "take" and Board.screens(app.own) == 1 and not app.board["answer"].has(app.hint["at"]), "qa mode take shows it")
	QaStage.enter(app, "look")
	expect(app.said.begins_with("look") and app.hint["level"] == 0, "qa mode look shows the first hint")
	QaStage.enter(app, "why")
	expect(app.said in ["room", "wind", "ahead", "answer"] and app.hint["level"] == 1, "qa mode why shows the second")
	QaStage.enter(app, "mid")
	expect(app.index == 65 and Board.screens(app.own) == 4 and not app.solved, "qa mode mid: a board half way")
	QaStage.enter(app, "big")
	expect(app.index == 178 and Vector2i(app.board["w"], app.board["h"]) == Vector2i(7, 9) and Board.screens(app.own) == 8, "qa mode big: the largest size")
	QaStage.enter(app, "board84m2")
	expect(app.index == 84 and Board.screens(app.own) == 2 and not app.solved, "qa mode board84m2: board 84 with two screens")
	QaStage.enter(app, "board84done")
	expect(app.index == 84 and app.solved, "qa mode board84done")
	QaStage.enter(app, "dusk+board84")
	expect(app.index == 84 and app.own.is_empty() and app.data["look"] == "dusk", "qa mode dusk+board84")
	QaStage.enter(app, "day+first")
	expect(app.index == 0 and app.data["look"] == "day", "and back to day")


## Where what can be seen gives no screen, the hint looks a step ahead, says so, and "Why?" explains it.
func a_step_ahead() -> void:
	var found := false
	for i in Boards.count():
		if found:
			break
		QaStage.stage(app, i, 0)
		for _n in 40:
			var a := Board.advice(app.board, app.own)
			if a.is_empty():
				break
			if a["why"] == "ahead":
				found = true
				app.on_hint()
				expect(app.said == ("look_room" if a.has("room") else "look_line") and app.hint["level"] == 0, "a step ahead begins like any hint, with where to look (%s)" % app.said)
				_said_well("ahead, first asking")
				app.sheets.open_help()
				expect(app.sheet_layer.find_child("WhyLine", true, false) == null, "no Why? yet")
				app.sheets.close_and_return()
				app.on_hint()
				expect(app.said == "ahead" and app.hint["level"] == 1 and app.hint["why"] == "ahead", "the second asking says it is a step ahead")
				expect(app.sentence.text == Words.SAID["ahead"] and app.sentence.text == "Looking a step ahead, a screen belongs on this square.", "in its own sentence: %s" % app.sentence.text)
				expect(app.ringed.get("at") == a["at"] and app.ringed.get("line") == a.get("line"), "with a ring round the square")
				_said_well("ahead, second asking")
				app.sheets.open_help()
				var why := app.sheet_layer.find_child("WhyLine", true, false) as Label
				expect(why != null and why.text == HelpSheet.WHY["ahead"] and HelpSheet.WHY.has("ahead"), "Why? explains the step ahead: %s" % (why.text if why != null else "nothing"))
				app.sheets.close_and_return()
				expect(app.said == "ahead" and app.hint["level"] == 1, "and the hint is still there when the sheet closes")
				app.on_hint()
				expect(app.own.get(a["at"], 0) == S and app.board["answer"].has(a["at"]) and app.hint.is_empty(), "the third asking stands the screen, which belongs to the answer")
				break
			app.on_square(a["at"])
	expect(found, "some board needs a step ahead")
	expect(Words.SAID.has("ahead") and _words(Words.SAID["ahead"]) <= MAX_SENTENCE, "the sentence for it is short")


## Undo takes back the help of the step it goes back from, and brings back the help of the step it goes back to.
func help_and_undo() -> void:
	# One screen by hand, one from the hint, undo, the rest by hand: done alone.
	QaStage.stage(app, 60, 0)
	var mine := _right_square(1)
	app.on_square(mine)
	expect(not app.data["helped"].has("60"), "a screen by hand is no help")
	for _k in 3:
		app.on_hint()
	expect(Board.screens(app.own) == 2 and app.data["helped"].has("60"), "the hint stands a second screen: helped")
	expect(Save.read()["helped"].has("60"), "and the save knows")
	app.on_undo()
	expect(app.own == {mine: S} and not app.data["helped"].has("60"), "undone: only the player's screen stands, and the board is not helped")
	expect(not Save.read()["helped"].has("60"), "nor in the save")
	_stand_answer()
	expect(app.solved and app.data["done"]["60"] == 2, "finished by hand from there: done alone")
	# Help that was counted before a step stays when that step is undone.
	QaStage.stage(app, 61, 0)
	for _k in 3:
		app.on_hint()
	var hinted: Dictionary = app.own
	app.on_square(_right_square())
	expect(app.data["helped"].has("61") and Board.screens(app.own) == 2, "a screen from the hint, then one by hand")
	app.on_undo()
	expect(app.own == hinted and app.data["helped"].has("61"), "the hand's step undone: the hint's screen still stands, still helped")
	for _k in 3:
		app.on_hint()
	expect(Board.screens(app.own) == 2 and app.data["helped"].has("61"), "a second screen from the hint")
	app.on_undo()
	expect(app.own == hinted and app.data["helped"].has("61"), "undone: the first help was counted before it, and stays")
	app.on_undo()
	expect(app.own.is_empty() and not app.data["helped"].has("61"), "the first undone as well: an empty board, no help")
	_stand_answer()
	expect(app.solved and app.data["done"]["61"] == 2, "and done alone from there")
	# Clear, then Undo: the help comes back with the screens.
	QaStage.stage(app, 62, 0)
	app.on_square(_right_square(2))
	for _k in 3:
		app.on_hint()
	var two: Dictionary = app.own
	app.on_clear()
	expect(app.own.is_empty() and not app.data["helped"].has("62"), "an empty board forgets the help")
	app.on_undo()
	expect(app.own == two and app.data["helped"].has("62"), "Undo brings the screens back, and the help with them")
	app.on_undo()
	expect(Board.screens(app.own) == 1 and not app.data["helped"].has("62"), "one more step back, before the hint: no help")
	for _k in 3:
		app.on_hint()
	_stand_answer()
	expect(app.solved and app.data["done"]["62"] == 1, "helped again and finished: done, not done alone")
	# A screen taken away by the hint: undo puts it back and takes the help away.
	QaStage.stage(app, 63, 0)
	var good := _right_square()
	app.on_square(good)
	var wrong := _wrong_square()
	app.on_square(wrong)
	app.on_hint()
	app.on_hint()
	expect(app.own == {good: S} and app.data["helped"].has("63"), "the hint takes a wrong screen away: helped")
	app.on_undo()
	expect(app.own == {good: S, wrong: S} and not app.data["helped"].has("63"), "undone: the wrong screen is back, the help is gone")
	app.on_square(wrong)
	_stand_answer()
	expect(app.solved and app.data["done"]["63"] == 2, "taken away by hand and finished: done alone")
	# Asking without letting the hint act never counts, whatever is undone.
	QaStage.stage(app, 64, 0)
	app.on_hint()
	app.on_hint()
	app.on_square(app.hint["at"])
	app.on_undo()
	expect(app.own.is_empty() and not app.data["helped"].has("64"), "a hint that only pointed leaves nothing to undo but the player's own step")
	# Undo on a long run of steps: the flag of each step is the one that was true before it.
	QaStage.stage(app, 65, 0)
	var flags: Array = []
	var owns: Array = []
	for n in 6:
		flags.append(app.data["helped"].has("65"))
		owns.append(app.own)
		if n % 2 == 1:
			for _k in 3:
				app.on_hint()
		else:
			app.on_square(_right_square(1))
	for n in range(5, -1, -1):
		app.on_undo()
		expect(app.own == owns[n] and app.data["helped"].has("65") == flags[n], "step %d undone: the board and its help as they were before it" % n)


## What a screen reader is told about a square (words.gd square()): its row and column, its room and number, what
## stands on it, then whether the room is full or over (on the square that shows the number), whether the game
## shows it as open, whether the hint rings it, the wind, and floor that is shut in.
func spoken() -> void:
	var name := func(at: Vector2i) -> String: return app.board_view.buttons[at].accessibility_name
	# A room of 0 is full from the start: its number square says so, and every square of it stays open.
	var zero: Variant = _stage_where(30, func() -> Variant:
		for r in app.board["rooms"].size():
			if app.board["rooms"][r]["n"] == 0:
				return r + 1
		return null)
	expect(zero != null, "a board has a room of 0")
	if zero != null:
		var r: int = zero - 1
		var first: Vector2i = app.board["rooms"][r]["at"].position
		expect(name.call(first).begins_with("Row %d, column %d, room %d, needs 0, empty, room full, stays open" % [first.y + 1, first.x + 1, r + 1]), "a room of 0 on an empty board: %s" % name.call(first))
		for sq in Board.squares_of(app.board, r):
			expect(name.call(sq).contains(", empty, ") and name.call(sq).contains("stays open") and (sq == first) == name.call(sq).contains("room full"), "every square of it stays open, only the first says the room is full: %s" % name.call(sq))
	# A room that is filled: "room full" on its number square; before that, nothing of the kind.
	QaStage.stage(app, 40, 0)
	var room := -1
	for r in app.board["rooms"].size():
		if room < 0 and app.board["rooms"][r]["n"] >= 1 and app.board["rooms"][r]["at"].get_area() >= 2:
			room = r
	expect(room >= 0, "board 41 has a numbered room of more than one square")
	var at: Vector2i = app.board["rooms"][room]["at"].position
	var n: int = app.board["rooms"][room]["n"]
	var head := "Row %d, column %d, room %d, needs %d" % [at.y + 1, at.x + 1, room + 1, n]
	expect(name.call(at).begins_with(head + ", empty") and not name.call(at).contains("room full") and not name.call(at).contains("too many") and not name.call(at).contains("hint"), "a room that is short says nothing about being full: %s" % name.call(at))
	var stood: Array = []
	for sq in Board.squares_of(app.board, room):
		if app.board["answer"].has(sq):
			app.on_square(sq)
			stood.append(sq)
	expect(stood.size() == n and Board.met(app.board, app.own, room), "its screens stand")
	expect(name.call(at).begins_with(head + (", screen, room full" if app.own.has(at) else ", empty, room full, stays open")), "a full room says so on its number square: %s" % name.call(at))
	for sq in Board.squares_of(app.board, room):
		if sq != at:
			expect(not name.call(sq).contains("room full") and name.call(sq).contains(", screen" if app.own.has(sq) else ", empty, stays open"), "the other squares of it: a screen, or empty and staying open: %s" % name.call(sq))
	for sq in stood:
		expect(not name.call(sq).contains("stays open") and not name.call(sq).contains("in the wind"), "a screen is not open floor: %s" % name.call(sq))
		for d in Board.STEP:
			if Board.inside(app.board, sq + d):
				expect(name.call(sq + d).contains(", empty, ") and name.call(sq + d).contains("stays open"), "the square beside a screen stays open: %s" % name.call(sq + d))
	# A mark is the player's own: "marked open", and not the game's "stays open".
	var dotted := _sq(-1, -1)
	var bare := _sq(-1, -1)
	for sq in _squares():
		if not app.own.has(sq):
			if app.plain.has(sq):
				dotted = sq
			elif not (app.board["rooms"][app.board["room"][sq]]["at"].position == sq and app.board["rooms"][app.board["room"][sq]]["n"] >= 0):
				bare = sq
	app.on_tool()
	app.on_square(dotted)
	app.on_tool()
	expect(name.call(dotted).contains(", marked open") and not name.call(dotted).contains("stays open") and not name.call(dotted).contains("empty"), "a mark on a dotted square is the player's own: %s" % name.call(dotted))
	expect(bare.x >= 0 and name.call(bare).contains(", empty") and not name.call(bare).contains("stays open") and not name.call(bare).contains("room full"), "an empty square without a dot is only empty: %s" % name.call(bare))
	_agrees("spoken, a full room")
	# One screen too many.
	QaStage.enter(app, "over")
	var over: int = app.too_many[0]
	var num: Vector2i = app.board["rooms"][over]["at"].position
	expect(name.call(num).contains("too many in room") and not name.call(num).contains("room full"), "a room over its number says so on its number square: %s" % name.call(num))
	expect(name.call(num) == _name_of(num), "as this test reads it: %s" % _name_of(num))
	_agrees("spoken, over")
	# The hint: the room, the line or the square it rings says "hint", and nothing else does.
	var rung := {"room": 0, "line": 0, "at": 0}
	for i in range(0, Boards.count(), 9):
		QaStage.stage(app, i, 0)
		for _n in 4:
			var a := Board.advice(app.board, app.own)
			for level in 2:
				app.on_hint()
				var want := {}
				if level == 1 or not (a.has("room") or a.has("line")):
					want[a["at"]] = true
					rung["at"] += 1
				if a.has("line"):
					for sq in a["line"]:
						want[sq] = true
					rung["line"] += int(level == 0)
				elif a.has("room") and level == 0:
					for sq in Board.squares_of(app.board, a["room"]):
						want[sq] = true
					rung["room"] += 1
				for sq in _squares():
					var words: PackedStringArray = name.call(sq).split(", ")
					if words.has("hint") != want.has(sq):
						expect(false, "board %d, asking %d: %s %s ringed by the hint: %s" % [i, level + 1, str(sq), "is" if want.has(sq) else "is not", name.call(sq)])
				checks += 1
				_agrees("spoken, board %d asking %d" % [i, level + 1])
			app.on_hint()
			for sq in _squares():
				expect(not name.call(sq).split(", ").has("hint"), "board %d: once the screen stands nothing says hint: %s" % [i, name.call(sq)])
	expect(rung["room"] > 0 and rung["line"] > 0 and rung["at"] > 0, "rooms, lines and squares were ringed (%s)" % str(rung))
	# On the first boards the ring that shows where to begin is spoken as well.
	QaStage.enter(app, "first")
	var begin: Vector2i = app.ringed["at"]
	expect(name.call(begin).split(", ").has("hint") and _squares().filter(func(sq: Vector2i) -> bool: return name.call(sq).split(", ").has("hint")) == [begin], "the first board's ring is heard on its one square: %s" % name.call(begin))
	# Wind and shut-in floor come last, in that order.
	QaStage.enter(app, "shut")
	var corner: String = name.call(_sq(0, 0))
	expect(corner.ends_with("shut in") and corner == _name_of(_sq(0, 0)), "shut-in floor is said last: %s" % corner)
	var windy: Vector2i = app.windy.keys()[0]
	expect(name.call(windy).contains("in the wind") and name.call(windy) == _name_of(windy), "a square in the wind: %s" % name.call(windy))
	# The order of everything that can be said, on squares that say much.
	var order := ["room full", "too many in room", "stays open", "hint", "in the wind", "shut in"]
	var most := 0
	for i in range(0, Boards.count(), 15):
		QaStage.stage(app, i, 3)
		app.on_hint()
		for sq in _squares():
			var words: Array = Array(name.call(sq).split(", "))
			var tail: Array = words.slice(5)  # after row, column, room, its number or "no number", and what stands there
			expect(words[4] in ["screen", "marked open", "empty"], "board %d: then what stands there: %s" % [i, name.call(sq)])
			var places: Array = tail.map(func(w: String) -> int: return order.find(w))
			var sorted := places.duplicate()
			sorted.sort()
			most = maxi(most, tail.size())
			expect(not places.has(-1) and places == sorted, "board %d: what is said after the square's own state comes in its order: %s" % [i, name.call(sq)])
			expect(words[0] == "Row %d" % (sq.y + 1) and words[1] == "column %d" % (sq.x + 1) and words[2] == "room %d" % (app.board["room"][sq] + 1), "board %d: row, column and room come first: %s" % [i, name.call(sq)])
	expect(most >= 2, "some squares say several things (%d)" % most)


func the_end() -> void:
	QaStage.stage(app, 52, 99)
	expect(app.solved and app.next_btn.visible and app.hint_btn.disabled and app.undo_btn.disabled and not app.tray.visible, "done")
	expect(app.sentence.text in Words.DONE and app.own == _right(), "and it says so: %s" % app.sentence.text)
	for line in Words.DONE:
		expect(_words(line) <= MAX_SENTENCE, "a short last sentence: %s" % line)
	var now: Dictionary = app.own
	app.on_square(_sq(0, 0))
	app.on_square(_right_square())
	app.on_stroke_began(_sq(0, 0))
	app.on_stroke(_sq(app.board["w"] - 1, app.board["h"] - 1))
	app.on_hint()
	app.on_undo()
	expect(app.own == now and app.solved and app.hint.is_empty() and app.said == "", "a finished board holds still")
	app.on_clear()
	expect(app.own.is_empty() and not app.solved and app.tray.visible and app.past.is_empty(), "and can be played again, from an empty house")
	# Alone: 2. With a screen from the hint: 1. The better one stays.
	QaStage.stage(app, 52, 0)
	# The count goes on from the larger of the save's and the review request's own, which outlives a lost save.
	var finished: int = maxi(app.data["finished"], app.review.completions())
	_stand_answer()
	expect(app.solved and app.data["done"]["52"] == 2 and app.data["finished"] == finished + 1 and app.review.completions() == finished + 1, "done alone, counted once (%d after %d)" % [app.data["finished"], finished])
	app.on_clear()
	var asked := 0
	while not app.solved and asked < 400:
		app.on_hint()
		asked += 1
	expect(app.solved and app.data["done"]["52"] == 2 and app.data["finished"] == finished + 2 and app.data["helped"].is_empty(), "with the hint later: what was done alone stays done alone")
	QaStage.stage(app, 53, 0)
	for _k in 3:
		app.on_hint()
	expect(app.data["helped"].has("53") and Board.screens(app.own) == 1, "one screen from the hint")
	_stand_answer()
	expect(app.solved and app.data["done"]["53"] == 1 and not app.data["helped"].has("53"), "the rest alone: done, but not done alone")
	app.on_clear()
	_stand_answer()
	expect(app.solved and app.data["done"]["53"] == 2, "played again without the hint: done alone")
	QaStage.stage(app, 54, 0)
	var good := _right_square()
	app.on_square(good)
	var wrong := _wrong_square()
	app.on_square(wrong)
	app.on_hint()
	app.on_hint()
	expect(not app.own.has(wrong) and app.own.has(good), "the hint took the wrong screen away")
	_stand_answer()
	expect(app.solved and app.data["done"]["54"] == 1, "a screen taken away by the hint is help as well")
	# Asking without letting the hint act is not help.
	QaStage.stage(app, 56, 0)
	app.on_hint()
	app.on_hint()
	var at: Vector2i = app.hint["at"]
	app.on_square(at)
	expect(app.own == {at: S} and not app.data["helped"].has("56"), "a screen stood by hand where the hint pointed")
	_stand_answer()
	expect(app.solved and app.data["done"]["56"] == 2, "is the player's own: done alone")
	# Help on a board that was then emptied is forgotten: a fresh start.
	QaStage.stage(app, 55, 0)
	for _k in 3:
		app.on_hint()
	expect(app.data["helped"].has("55"), "a screen from the hint")
	app.on_clear()
	expect(app.own.is_empty() and not app.data["helped"].has("55"), "the house emptied: the help is forgotten")
	app.on_undo()
	expect(not app.own.is_empty() and app.data["helped"].has("55"), "Undo brings the hint's screen back, and its help with it")
	app.on_clear()
	expect(app.own.is_empty() and not app.data["helped"].has("55"), "emptied again: forgotten again")
	_stand_answer()
	expect(app.solved and app.data["done"]["55"] == 2, "what is stood alone from there on counts as done alone")
	QaStage.stage(app, 57, 0)
	for _k in 3:
		app.on_hint()
	app.on_clear()
	app.on_undo()
	expect(Board.screens(app.own) == 1 and app.data["helped"].has("57"), "Clear and then Undo: the hint's screen is back, and its help with it")
	_stand_answer()
	expect(app.solved and app.data["done"]["57"] == 1, "so the board is done, but not done alone")
	QaStage.enter(app, "done")
	expect(app.solved and app.index == 52, "qa mode done shows a finished board")
	QaStage.enter(app, "done1")
	expect(app.solved and app.index == 5, "and done1 another")


func through_the_boards() -> void:
	QaStage.stage(app, 5, 99)
	app.data["done"] = {"5": 2}
	expect(app.next_board() == 6 and app.next_btn.text == "Next board", "the next board is the one after")
	app.data["done"]["6"] = 2
	app.data["done"]["7"] = 1
	expect(app.next_board() == 8, "boards that are done are passed over")
	app.on_next()
	expect(app.index == 8 and not app.solved and app.own.is_empty(), "Next board goes to the next one that is not done")
	QaStage.stage(app, 5, 99)
	app.data["done"] = {}
	for i in Boards.count():
		app.data["done"][str(i)] = 2
	app.data["done"].erase("3")
	app.render()
	expect(app.next_board() == 3 and app.next_btn.text == "Next board", "after the last one, the one that was left out")
	app.on_next()
	expect(app.index == 3 and not app.solved and app.own.is_empty() and app.sheets.open_name == "", "Next board opens it")
	app.on_next()
	expect(app.index == 3, "Next board does nothing on a board that is not done")
	QaStage.stage(app, 5, 99)
	for i in Boards.count():
		app.data["done"][str(i)] = 1
	app.render()
	expect(app.next_board() == -1 and app.next_btn.text == "All boards", "when everything is done, all boards")
	app.on_next()
	expect(app.sheets.open_name == "BoardsSheet" and app.index == 5, "opens")
	app.sheets.close_sheets()
	QaStage.stage(app, 179, 99)
	app.data["done"] = {"179": 2, "0": 2}
	expect(app.next_board() == 1, "after the last board the first that is left")
	expect(app.place.text == "Halls · 30", "the last board by name: %s" % app.place.text)
	for part in Boards.PARTS.size():
		app.open_board(part * Boards.EACH + 11)
		expect(app.place.text == "%s · 12" % Boards.PARTS[part], "board 12 of %s by name: %s" % [Boards.PARTS[part], app.place.text])
		_said_well(app.place.text)


func coming_back() -> void:
	QaStage.stage(app, 40, 0)
	app.on_square(_right_square())
	app.on_tool()
	app.on_square(_floor_square())
	app.on_tool()
	var here: Dictionary = app.own
	expect(here.size() == 2 and here.values().has(S) and here.values().has(M), "a screen and a mark stand on board 41")
	app.open_board(100)
	expect(app.index == 100 and app.own.is_empty() and app.past.is_empty() and app.hint.is_empty(), "another board opens empty, with nothing to undo")
	app.on_square(_wrong_square())
	app.on_square(_right_square(3))
	var there: Dictionary = app.own
	expect(Board.screens(there) == 2, "two screens stand on board 101")
	app.open_board(40)
	expect(app.own == here and app.past.is_empty(), "back on the first board, everything stands as it was left")
	app.open_board(100)
	expect(app.own == there, "and on the other")
	await _close()
	await _open()
	expect(app.index == 100 and app.own == there, "after a restart the same board with its screens")
	expect(app.past.is_empty() and not app.solved and not app.marking, "nothing can be undone, and the tool is the screen")
	expect(FileAccess.file_exists("user://still_house_v1.json") and Save.PATH == "user://still_house_v1.json", "it is kept in the game's own file")
	app.open_board(40)
	expect(app.own == here, "and the other board as it was left, mark and all")
	var backup := Save.backup(app.data)
	QaStage.enter(app, "first")
	app.persist()
	expect(app.index == 0 and app.data["boards"].is_empty(), "a fresh start")
	expect(app.adopt_backup(backup) and app.index == 40 and app.own == here, "a backup brings it back")
	app.open_board(100)
	expect(app.own == there, "with every board that had something on it")
	expect(not app.adopt_backup("not a backup") and app.index == 100 and app.own == there, "other text changes nothing")
	# A finished board comes back finished, and is not counted twice.
	QaStage.stage(app, 52, 0)
	_stand_answer()
	var finished: int = app.data["finished"]
	await _close()
	await _open()
	expect(app.index == 52 and app.solved and app.next_btn.visible and app.data["finished"] == finished and app.data["done"]["52"] == 2, "a finished board comes back finished")
	# A save that holds what cannot stand there opens as what can.
	var d: Dictionary = app.data.duplicate(true)
	d["board"] = 41
	d["boards"]["41"] = [[0, 0, 0], [99, 0, 1], [1, 1, 77], "x", [2, 2, 1], [3, 2, 1], [2, 3, 1], [4, 4, 2]]
	Save.write(d)
	await _close()
	await _open()
	expect(app.index == 41 and app.own == {_sq(2, 2): S, _sq(4, 4): M}, "a damaged save opens with what may stand there (%s)" % str(app.own))
	_agrees("damaged save")


func _mouse(at: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = at
	e.global_position = at
	root.push_input(e)


func _move(at: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.button_mask = MOUSE_BUTTON_MASK_LEFT
	move.position = at
	move.global_position = at
	root.push_input(move)


func _on_screen(at: Vector2i) -> Vector2:
	return app.board_view.get_global_transform_with_canvas() * app.board_view.middle(at)


func a_real_finger() -> void:
	QaStage.stage(app, 40, 0)
	for _k in 3:
		await process_frame
	var sq := _right_square()
	var b := app.board_view.find_child("Square_%d_%d" % [sq.x, sq.y], false, false) as Button
	expect(b != null and b == app.board_view.buttons[sq] and b.get_global_rect().has_point(_on_screen(sq)), "a square is a real button where it is drawn")
	expect(b.size.x >= 44.0 and is_equal_approx(b.size.x, app.board_view.side()), "as large as its square (%.0f)" % b.size.x)
	_mouse(_on_screen(sq), true)
	_mouse(_on_screen(sq), false)
	expect(app.own == {sq: S}, "a finger on a square stands a screen (%s)" % str(app.own))
	await process_frame
	var beside: Vector2i = sq + (Vector2i(1, 0) if sq.x == 0 else Vector2i(-1, 0))
	_mouse(_on_screen(beside), true)
	_mouse(_on_screen(beside), false)
	expect(app.own == {sq: S} and app.said == "beside", "a finger beside it is refused")
	await process_frame
	b.pressed.emit()
	expect(app.own.is_empty(), "pressed again, the screen is taken away")
	await process_frame
	# Pulled along the top row: a screen, a square passed over, a screen; and letting go is not a tap.
	var row: Array = [_sq(0, 0), _sq(1, 0), _sq(2, 0)]
	_mouse(_on_screen(row[0]), true)
	expect(app.own.is_empty(), "a finger that is only down has done nothing yet")
	_move(_on_screen(row[1]))
	expect(app.own == {row[0]: S} and app.said == "beside" and app.board_view._moved, "moved on: the first square has its screen, the one beside it is passed over")
	_move(_on_screen(row[2]))
	_mouse(_on_screen(row[2]), false)
	expect(app.own == {row[0]: S, row[2]: S} and app.past.size() == 4, "and the third has one; letting go takes nothing away (%s)" % str(app.own))
	await process_frame
	# After a stroke the buttons answer again: to a key, a switch or a screen reader, which only say "pressed".
	expect(not app.board_view._moved and not app.board_view._down, "the stroke is over")
	var stood: Dictionary = app.own
	(app.board_view.find_child("Square_2_0", false, false) as Button).pressed.emit()
	expect(app.own == {row[0]: S}, "after a stroke, pressing a square's button works again (%s)" % str(app.own))
	(app.board_view.find_child("Square_2_0", false, false) as Button).pressed.emit()
	expect(app.own == stood, "and again")
	var key_square: Button = app.board_view.buttons[row[2]]
	key_square.grab_focus()
	for down in [true, false]:
		var key := InputEventKey.new()
		key.keycode = KEY_ENTER
		key.physical_keycode = KEY_ENTER
		key.pressed = down
		root.push_input(key)
	expect(app.own == {row[0]: S} and app.using_keys, "the Enter key on a square takes its screen away (%s)" % str(app.own))
	app.on_undo()
	expect(app.own == stood, "and undo brings it back")
	# A stroke that comes back to where it began and is let go there is still not a tap.
	app.on_clear()
	await process_frame
	_mouse(_on_screen(row[0]), true)
	_move(_on_screen(row[1]))
	_move(_on_screen(row[0]))
	_mouse(_on_screen(row[0]), false)
	expect(app.own == {row[0]: S}, "let go on the first square of a stroke: its screen stays (%s)" % str(app.own))
	await process_frame
	# A stroke that is cut short by another board leaves nothing behind.
	app.on_clear()
	_mouse(_on_screen(row[0]), true)
	_move(_on_screen(row[1]))
	expect(app.board_view._moved and app._stroke == S and app.own == {row[0]: S}, "a finger is down and has moved")
	app.open_board(app.index)
	expect(not app.board_view._moved and not app.board_view._down and app._stroke == -1, "opening a board ends the stroke")
	_mouse(_on_screen(row[1]), false)
	await process_frame
	app.board_view.buttons[row[2]].pressed.emit()
	expect(app.own == {row[0]: S, row[2]: S}, "and its buttons answer (%s)" % str(app.own))
	var now: Dictionary = app.own
	var low := _sq(0, 3)
	_mouse(_on_screen(low), true)
	_move(Vector2(200, 5))
	_mouse(Vector2(200, 5), false)
	expect(app.own == now, "pulled off the board, nothing happens (%d)" % app.own.size())
	await process_frame
	_mouse(Vector2(3, 3), true)
	_mouse(Vector2(3, 3), false)
	expect(app.own == now and app.sheets.open_name == "", "a tap beside the board does nothing")
	# The mark tool under a real finger: marks along the row, and the screens stay.
	app.tray.pressed.emit()
	expect(app.marking, "the switch itself changes the tool")
	var second: Array = [_sq(1, 0), _sq(2, 0), _sq(3, 0)]
	_mouse(_on_screen(second[0]), true)
	for to in [second[1], second[2]]:
		_move(_on_screen(to))
	_mouse(_on_screen(second[2]), false)
	expect(app.own == {row[0]: S, row[2]: S, second[0]: M, second[2]: M}, "a stroke of marks never takes the place of a screen (%s)" % str(app.own))
	await process_frame
	app.tray.pressed.emit()
	expect(not app.marking, "and back")
	# The real tool buttons.
	app.undo_btn.pressed.emit()
	expect(app.own.size() == 3, "the undo button takes one mark back")
	app.hint_btn.pressed.emit()
	expect(not app.hint.is_empty() and app.hint_btn.on, "the hint button asks")
	app.clear_btn.pressed.emit()
	expect(app.own.is_empty() and app.clear_btn.disabled and app.hint.is_empty(), "the third button empties the house")


## With animation: a new screen grows in, a finished board lets its feather fall, and everything comes to rest.
func the_still_house() -> void:
	app.instant = false
	QaStage.stage(app, 52, 0)
	var v = app.board_view
	expect(v.breeze and v.is_processing() and not app.winds.is_empty(), "while there is wind, it drifts")
	_stand_answer()
	expect(app.solved and app.data["done"].has("52"), "the rules do not wait for the picture")
	expect(v.is_processing() and (v.fall > 0.0 or not v.grown.is_empty()), "the board has begun to move")
	var fell := false
	for _k in 900:
		await process_frame
		fell = fell or (v.fall > 0.0 and v.fall < 1.0)
		if not v.is_processing():
			break
	expect(fell, "the feather fell")
	expect(not v.is_processing() and v.fall == 1.0 and v.grown.is_empty(), "and the board has come to rest (%s, %.2f)" % [str(v.is_processing()), v.fall])
	var rest: Vector2i = v.rest_square()
	expect(Board.inside(app.board, rest) and not app.own.has(rest), "the feather lies on open floor %s" % str(rest))
	expect(v.own == _right(), "showing the answer")
	app._guarded = Time.get_ticks_msec() + 10000
	app.on_next()
	expect(app.index == 52, "a second quick tap does not skip the finished board")
	app._guarded = 0
	app.on_next()
	expect(app.index != 52, "a slow one goes on")
	var sq := _right_square()
	app.on_square(sq)
	expect(app.board_view.is_processing() and app.board_view.grown.has(sq), "a new screen grows in")
	await _close()
	await _open()
	app.instant = true
	expect(app.board_view.buttons.size() > 0 and app.own.has(sq), "closing while a screen moves is safe")


func random_moves() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	QaStage.stage(app, 100, 0)
	app.persist()  # staging a board does not save it
	var seen := {"ends": 0, "refused": 0, "shut": 0, "over": 0, "marks": 0, "marking": 0}
	for k in 3000:
		var at := _sq(rng.randi_range(0, app.board["w"] - 1), rng.randi_range(0, app.board["h"] - 1))
		var roll := rng.randf()
		var was_solved: bool = app.solved
		if app.solved and k % 4 == 0:
			app.on_next()
			app.sheets.close_sheets()
		elif roll < 0.40:
			app.on_square(at)
		elif roll < 0.55:
			app.on_stroke_began(at)
			var d: Vector2i = Board.STEP[rng.randi_range(0, 3)]
			for step in rng.randi_range(1, 4):
				app.on_stroke(at + d * (step + 1 if rng.randf() < 0.7 else step))
		elif roll < 0.62:
			app.on_tool()
		elif roll < 0.72:
			app.on_undo()
		elif roll < 0.86:
			app.on_hint()
		elif roll < 0.89:
			app.qa_play_moves(rng.randi_range(1, 40))  # a run of screens from the hint, so that boards get done
		elif roll < 0.91:
			app.on_clear()
		elif roll < 0.92:
			app.open_board(rng.randi_range(0, Boards.count() - 1))
		seen["ends"] += int(app.solved and not was_solved)
		seen["refused"] += int(app.said == "beside")
		seen["shut"] += int(not app.shut_in.is_empty())
		seen["over"] += int(not app.too_many.is_empty())
		seen["marks"] += int(app.own.values().has(M))
		seen["marking"] += int(app.marking)
		_agrees("move %d" % k)
		expect(app.said in ["", "beside", "take", "unmark", "look", "look_room", "look_line", "room", "wind", "ahead", "answer"], "move %d: what the game says is something it can say (%s)" % [k, app.said])
		expect(app.said == "" or app.said == "beside" or not app.hint.is_empty(), "move %d: the words of a hint come with a hint" % k)
		expect(app.hint.is_empty() or (not app.solved and Board.inside(app.board, app.hint["at"]) and app.hint["level"] in [0, 1]), "move %d: a hint points at a square of this board" % k)
		expect(app.past.size() <= app.PAST and app.index >= 0 and app.index < Boards.count(), "move %d: undo and the board stay in bounds" % k)
		expect(app.hint_btn.disabled == app.solved and app.undo_btn.disabled == (app.solved or app.past.is_empty()) and app.clear_btn.disabled == app.own.is_empty(), "move %d: the tools are offered when they can do something" % k)
		if k % 25 == 0:
			var saved: Dictionary = Save.read()
			expect(saved["board"] == app.index and Board.clean(app.board, Save.unpack(app.board, saved["boards"].get(str(app.index)))) == app.own, "what is saved is what stands there (move %d)" % k)
	print("random moves saw: %s" % str(seen))
	expect(seen["ends"] > 2, "boards were done on the way (%d)" % seen["ends"])
	expect(seen["refused"] > 0 and seen["shut"] > 0 and seen["over"] > 0 and seen["marks"] > 0 and seen["marking"] > 0, "screens were refused, floor shut in, rooms filled too far and marks put on the way")
	if app.marking:
		app.on_tool()


## Every board can be finished by asking and nothing else: three askings for each screen.
func every_board_with_the_hint() -> void:
	var most := 0
	for i in Boards.count():
		QaStage.stage(app, i, 0)
		var screens: int = app.board["answer"].size()
		var n := 0
		var amiss := 0
		var taken := 0
		while not app.solved and n < 400:
			app.on_hint()
			n += 1
			amiss += app.shut_in.size() + app.too_many.size()
			taken += int(app.said in ["take", "unmark", "beside"])
			if n % 3 != 0 or i % 20 == 0:
				_said_well("board %d, asking %d" % [i, n])
		most = maxi(most, n)
		expect(amiss == 0, "board %d: by the hint alone no floor is ever shut in and no room over its number" % i)
		expect(taken == 0, "board %d: and nothing is ever taken away or refused" % i)
		expect(app.solved and app.own == _right(), "board %d is done by asking %d times" % [i, n])
		expect(app.data["done"].get(str(i)) == 1 and not app.data["helped"].has(str(i)), "board %d: done with the hint is not done alone" % i)
		expect(n == screens * 3, "board %d: three askings for each screen (%d for %d)" % [i, n, screens])
		expect(app.sentence.text in Words.DONE and app.next_btn.visible, "board %d: and the screen says it is done" % i)
	print("every board through the hint; at most %d askings" % most)
