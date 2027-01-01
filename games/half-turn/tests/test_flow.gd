extends SceneTree
## Playing through main.gd's own moves: the first board, choosing a pin, laying a square and its twin, what is refused,
## taking away, a finger pulled across squares, a piece that has come away, undo, a bare board, the hint, the end, the
## way through the boards, leaving and coming back, a finger on the real buttons, the half turn at the end, random
## moves that must never break a rule, and every one of the 180 boards through the hint alone. Boards are taken from
## data/boards.json as they are: nothing here knows what a board looks like.

const Save = preload("res://scripts/save.gd")
const Board = preload("res://scripts/board.gd")
const Boards = preload("res://scripts/boards.gd")
const Words = preload("res://scripts/words.gd")
const QaStage = preload("res://scripts/qa_stage.gd")
const Display = preload("res://scripts/kit/display.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")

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
	create_timer(120.0).timeout.connect(func() -> void:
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
	if FileAccess.file_exists(Save.PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.PATH))
	root.size = Vector2i(390, 844)
	await _open()
	await first_launch()
	choosing()
	laying()
	refusals()
	strokes()
	a_loose_piece()
	undo_and_clear()
	undo_keeps_the_mark_of_the_hint()
	hints()
	the_end()
	through_the_boards()
	await coming_back()
	await a_real_finger()
	await the_half_turn()
	random_moves()
	every_board_with_the_hint()
	await _close()
	Save.write(Save.defaults())
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


# ── helpers ─────────────────────────────────────────────────────────────────
func _bare() -> Dictionary:
	return Board.bare(app.board)


func _home_of(pin: int) -> Vector2i:
	return Board.under(app.board["pins"][pin])[0]


## Chooses a pin the way a player does: a tap on its paper.
func _choose(pin: int) -> void:
	if app.chosen != pin:
		app.on_square(_home_of(pin))


## Every paper is the same after a half turn round its pin, and the squares under the pins are where they were.
func _sound(own: Dictionary) -> bool:
	for sq in own:
		if own.get(Board.twin(app.board, own[sq], sq), -1) != own[sq]:
			return false
	for sq in app.board["home"]:
		if own.get(sq, -1) != app.board["home"][sq]:
			return false
	return true


## A bare square and its pin in the answer. With `beside`, one that touches a square under that pin.
func _right_square(beside: bool = false, skip: int = 0) -> Vector2i:
	for y in app.board["h"]:
		for x in app.board["w"]:
			var sq := Vector2i(x, y)
			if app.own.has(sq) or app.own.has(Board.twin(app.board, app.board["answer"][sq], sq)):
				continue
			if beside and not Board.STEP.any(func(d: Vector2i) -> bool: return app.board["home"].get(sq + d, -1) == app.board["answer"][sq]):
				continue
			if skip > 0:
				skip -= 1
				continue
			return sq
	return Vector2i(-1, -1)


## [pin, square]: a bare square that this pin has room for although it belongs to another, its twin bare as well.
func _wrong_square() -> Array:
	for y in app.board["h"]:
		for x in app.board["w"]:
			var sq := Vector2i(x, y)
			if app.own.has(sq):
				continue
			for pin in app.board["pins"].size():
				if pin != app.board["answer"][sq] and Board.refusal(app.board, pin, sq) == "" and not app.own.has(Board.twin(app.board, pin, sq)):
					return [pin, sq]
	return []


## [pin, square]: a bare square that this pin is refused for this reason.
func _refused(why: String) -> Array:
	for pin in app.board["pins"].size():
		for y in app.board["h"]:
			for x in app.board["w"]:
				if not app.own.has(Vector2i(x, y)) and Board.refusal(app.board, pin, Vector2i(x, y)) == why:
					return [pin, Vector2i(x, y)]
	return []


## Opens the first board from `i` on for which `found` gives something, and returns what it gave.
func _stage_where(i: int, found: Callable) -> Variant:
	for k in Boards.count():
		QaStage.stage(app, (i + k) % Boards.count(), 0)
		var got: Variant = found.call()
		if got:
			return got
	return null


## Lays the whole answer with taps: a pin, then its squares.
func _lay_answer() -> void:
	var right: Dictionary = app.board["answer"]
	for pin in app.board["pins"].size():
		for sq in right:
			if right[sq] == pin and not app.own.has(sq) and not app.solved:
				_choose(pin)
				app.on_square(sq)


# ── the tests ───────────────────────────────────────────────────────────────
func first_launch() -> void:
	expect(app.index == 0 and app.own == _bare() and not app.solved and app.chosen == -1, "the first board, with nothing on it but its pins")
	expect(app.sentence.text == Boards.FIRST[0] and app.sentence.text.begins_with("Tap a pin"), "it says what to do: %s" % app.sentence.text)
	expect(app.place.text == "Tickets · 1" and app.title.text == "Half Turn", "and where we are: %s" % app.place.text)
	expect(not app.next_btn.visible and app.tray.visible and app.undo_btn.disabled and app.clear_btn.disabled and not app.hint_btn.disabled, "the tools of a bare board")
	expect(app.board_view.buttons.size() == app.board["w"] * app.board["h"], "every square is a button")
	await the_coach_ring()
	var right: Dictionary = app.board["answer"]
	var taps := 0
	for pin in app.board["pins"].size():
		app.board_view.buttons[_home_of(pin)].pressed.emit()
		taps += 1
		expect(app.chosen == pin, "a tap on a pin chooses it")
		for sq in right:
			if right[sq] == pin and not app.own.has(sq):
				app.board_view.buttons[sq].pressed.emit()
				taps += 1
				expect(app.own.get(sq, -1) == pin and app.own.get(Board.twin(app.board, pin, sq), -1) == pin, "a tap lays the square and its twin")
	expect(app.solved and app.own == right and app.next_btn.visible and not app.tray.visible, "board 1 is covered by taps alone (%d)" % taps)
	expect(app.sentence.text in Words.DONE and app.chosen == -1 and app.hint_btn.disabled, "and says so: %s" % app.sentence.text)
	expect(app.next_btn.text == "Next board", "Next board is offered")
	app.on_next()
	await process_frame
	expect(app.index == 1 and app.data["done"] == {"0": 2} and app.data["finished"] >= 1, "the next board opens, the first is done without the hint")
	expect(app.sentence.text == Boards.FIRST[1] and app.own == _bare(), "and the second says its own first sentence")
	app.open_board(2)
	expect(app.sentence.text == Boards.FIRST[2], "so does the third")
	app.open_board(3)
	expect(app.sentence.text == Words.SAID["nopin"], "from the fourth on: tap a pin first (%s)" % app.sentence.text)


## On the first three boards a ring shows one pin and one square that go together, until something is laid.
func the_coach_ring() -> void:
	for i in Boards.FIRST.size():
		if app.index != i:
			app.open_board(i)
		var start := Board.advice(app.board, app.own)
		var bare: Dictionary = app.own
		expect(start["do"] == "put" and start["pin"] == app.board["answer"][start["at"]], "board %d: the hint knows a first square" % i)
		expect(app.hint.is_empty() and app._ring() == {"at": start["at"], "pin": start["pin"]}, "board %d: a ring round one pin and one square that go together (%s)" % [i, str(app._ring())])
		expect(app.board_view.ring == app._ring() and not app.hint_btn.on and app.data["helped"].is_empty(), "board %d: the board draws it, and it is not a hint" % i)
		_choose(start["pin"])
		expect(app._ring() == {"at": start["at"]} and app.board_view.ring == {"at": start["at"]}, "board %d: the pin chosen, only the square keeps its ring (%s)" % [i, str(app._ring())])
		app.on_square(_home_of(start["pin"]))
		expect(app.said == "home" and app._ring().is_empty(), "board %d: no ring while the game says something else" % i)
		if app.board["pins"].size() > 1:
			var other: int = (start["pin"] + 1) % int(app.board["pins"].size())
			_choose(other)
			expect(app.chosen == other and app._ring().is_empty() and app.board_view.ring.is_empty(), "board %d: another pin chosen, no ring" % i)
		_choose(start["pin"])
		expect(app._ring() == {"at": start["at"]}, "board %d: back on its pin, the ring is back" % i)
		app.on_hint()
		expect(app._ring() == {"at": start["at"]} and app.said == "look" and app.hint_btn.on, "board %d: the hint has its own ring" % i)
		app.on_square(start["at"])
		expect(app.own.get(start["at"], -1) == start["pin"] and app._ring().is_empty() and app.board_view.ring.is_empty(), "board %d: once paper is laid the ring is gone" % i)
		app.on_undo()
		expect(app.own == bare and app._ring() == {"at": start["at"]}, "board %d: and back on a bare board" % i)
		app.on_square(start["at"])
		app.on_clear()
		app.past.clear()
		app.render(false)
	app.open_board(Boards.FIRST.size())
	expect(app.own == _bare() and app._ring().is_empty() and app.board_view.ring.is_empty(), "the fourth board has no such ring")
	QaStage.enter(app, "first")
	await process_frame
	expect(app.index == 0 and app.chosen == -1 and app.own == _bare() and not app._ring().is_empty(), "a fresh start shows the ring again")


func choosing() -> void:
	QaStage.stage(app, 40, 0)
	expect(app.chosen == -1 and app.tray.paper.a == 0.0 and app.tray.accessibility_name == "No pin chosen.", "no pin is chosen at first")
	var bare := _right_square()
	app.on_square(bare)
	expect(app.own == _bare() and app.said == "nopin" and app.sentence.text == Words.SAID["nopin"] and app.past.is_empty(), "a tap on bare cork without a pin lays nothing and says why")
	var last: int = app.board["pins"].size() - 1
	expect(last >= 1, "the board has more than one pin")
	var home := _home_of(last)
	app.on_square(home)
	expect(app.chosen == last and app.said == "" and app.own == _bare(), "a tap on a pin's square chooses the pin")
	expect(app.tray.paper == app.pal["papers"][app.board["tint"][last]] and app.tray.accessibility_name == "Chosen: pin %d." % (last + 1), "the tray shows its paper")
	expect(app.board_view.chosen == last, "and the board shows it")
	expect(app.board_view.buttons[home].accessibility_name == "Row %d, column %d, pin %d, chosen" % [home.y + 1, home.x + 1, last + 1], "a screen reader hears it: %s" % app.board_view.buttons[home].accessibility_name)
	expect(app.board_view.buttons[bare].accessibility_name == "Row %d, column %d, empty" % [bare.y + 1, bare.x + 1], "and an empty square: %s" % app.board_view.buttons[bare].accessibility_name)
	app.on_square(home)
	expect(app.chosen == last and app.said == "home" and app.sentence.text == Words.SAID["home"] and app.own == _bare(), "the square under the chosen pin stays, and says so")
	app.on_square(_home_of(0))
	expect(app.chosen == 0 and app.said == "", "a tap on another pin chooses that one")
	expect(app.past.is_empty() and app.undo_btn.disabled, "choosing is not a move")
	app.on_square(Vector2i(-1, 0))
	app.on_square(Vector2i(app.board["w"], 0))
	expect(app.chosen == 0 and app.own == _bare(), "a tap off the board does nothing")


func laying() -> void:
	QaStage.stage(app, 40, 0)
	var sq := _right_square(true)
	var pin: int = app.board["answer"][sq]
	var other := Board.twin(app.board, pin, sq)
	var left := Board.left(app.board, app.own)
	_choose(pin)
	app.on_square(sq)
	expect(app.own.size() == _bare().size() + 2 and app.own[sq] == pin and app.own[other] == pin, "a tap lays the square and its twin")
	expect(app.past.size() == 1 and not app.undo_btn.disabled and not app.clear_btn.disabled, "that is one move")
	expect(app.astray.is_empty() and app.sentence.text == "Squares left: %d." % (left - 2), "the sentence counts what is left: %s" % app.sentence.text)
	expect(app.board_view.buttons[sq].accessibility_name == "Row %d, column %d, paper of pin %d, chosen" % [sq.y + 1, sq.x + 1, pin + 1], "a screen reader hears it: %s" % app.board_view.buttons[sq].accessibility_name)
	expect(app.data["boards"]["40"].size() == 2 and Board.clean(app.board, Save.unpack(app.board, app.data["boards"]["40"])) == app.own, "and it is saved at once")
	app.on_square(other)
	expect(app.own == _bare() and app.past.size() == 2, "a tap on the chosen paper takes the square and its twin away")
	expect(not app.data["boards"].has("40"), "a bare board is not kept in the save")
	app.on_square(sq)
	app.on_square(_home_of((pin + 1) % app.board["pins"].size()))
	var held: Dictionary = app.own
	app.on_square(sq)
	expect(app.chosen == pin and app.own == held, "a tap on paper of a pin that is not chosen chooses it, and takes nothing")
	app.on_square(sq)
	expect(app.own == _bare(), "the next one takes it away")
	# A square on the wrong paper can be laid: the rules only ask for the twin.
	var wrong := _wrong_square()
	_choose(wrong[0])
	app.on_square(wrong[1])
	expect(app.own.get(wrong[1], -1) == wrong[0] and not app.solved and _sound(app.own), "a square may be laid on a paper it does not belong to")


func refusals() -> void:
	for why in ["off", "pinned"]:
		var got: Variant = _stage_where(40, _refused.bind(why))
		expect(got != null, "a board has a square that is refused as %s" % why)
		if got == null:
			continue
		var r: Array = got
		_choose(r[0])
		var before: Dictionary = app.own
		app.on_square(r[1])
		expect(app.own == before and app.said == why and app.past.is_empty(), "%s: nothing is laid" % why)
		expect(app.sentence.text == Words.SAID[why] and app.chosen == r[0], "%s: and the sentence says why: %s" % [why, app.sentence.text])
		app.on_stroke(r[0], r[1])
		expect(app.own == before and app.said == why, "%s: nor by a finger pulled there" % why)
	expect(Words.SAID["off"] != Words.SAID["pinned"] and Words.SAID["off"].contains("off the board") and Words.SAID["pinned"].contains("another pin"), "the two reasons read differently")
	var good := _right_square()
	_choose(app.board["answer"][good])
	app.on_square(good)
	expect(app.said == "" and app.own.has(good), "the next good move ends the excuse")
	QaStage.enter(app, "refused")
	expect(app.said in ["off", "pinned"] and app.own == _bare(), "qa mode refused shows a refusal (%s)" % app.said)
	QaStage.enter(app, "nopin")
	expect(app.said == "nopin" and app.chosen == -1 and app.own == _bare(), "qa mode nopin shows the tap without a pin")


func strokes() -> void:
	QaStage.stage(app, 40, 0)
	var sq := _right_square(true)
	var pin: int = app.board["answer"][sq]
	var home := _home_of(pin)
	# The finger goes down on the pin's paper and moves on.
	app.on_stroke_began(home)
	expect(app.chosen == pin and app.own == _bare(), "a finger that goes down on paper chooses its pin")
	app.on_stroke(pin, sq)
	expect(app.own.get(sq, -1) == pin and app.own.get(Board.twin(app.board, pin, sq), -1) == pin and app.past.size() == 1, "and lays paper on the square it comes to, with the twin")
	var held: Dictionary = app.own
	app.on_stroke(pin, sq)
	app.on_stroke(pin, home)
	expect(app.own == held and app.past.size() == 1, "back over its own paper nothing happens: a stroke never takes away")
	app.on_stroke(-1, _right_square())
	expect(app.own == held, "a finger that went down on bare cork with no pin chosen lays nothing")
	QaStage.stage(app, 40, 0)
	app.on_stroke_began(_right_square())
	expect(app.chosen == -1 and app.said == "nopin" and app.sentence.text == Words.SAID["nopin"] and app.own == _bare() and app.past.is_empty(), "and the game says why: tap a pin first (%s)" % app.said)
	app.on_stroke(-1, _right_square(false, 1))
	expect(app.said == "nopin" and app.own == _bare(), "all the way along")
	app.on_stroke_began(_home_of(pin))
	app.on_stroke(pin, sq)
	expect(app.chosen == pin and app.said == "" and app.own.get(sq, -1) == pin, "a stroke from a pin ends the excuse")
	held = app.own
	var next := _right_square(false)
	app.on_stroke_began(next)
	expect(app.chosen == pin, "going down on bare cork keeps the chosen pin")
	# A stroke takes squares from another paper, and that paper stays the same after a half turn.
	QaStage.stage(app, 40, 0)
	var wrong := _wrong_square()
	var thief: int = wrong[0]
	var at: Vector2i = wrong[1]
	var owner: int = app.board["answer"][at]
	_choose(owner)
	app.on_square(at)
	var lost := Board.twin(app.board, owner, at)
	expect(app.own[at] == owner and app.own[lost] == owner, "a square lies on its own paper")
	app.on_stroke_began(_home_of(thief))
	app.on_stroke(thief, at)
	expect(app.chosen == thief and app.own[at] == thief and app.own[Board.twin(app.board, thief, at)] == thief, "a finger pulled over it takes it for the other pin")
	expect(app.own.get(lost, -1) != owner and _sound(app.own), "and its old twin goes, so both papers are the same after a half turn")
	app.on_undo()
	expect(app.own[at] == owner and app.own[lost] == owner and app.chosen == thief, "undo gives both back")
	# A whole paper in one stroke.
	QaStage.stage(app, 40, 0)
	var right: Dictionary = app.board["answer"]
	var most := 0
	for p in app.board["pins"].size():
		if right.values().count(p) > right.values().count(most):
			most = p
	app.on_stroke_began(_home_of(most))
	for s in right:
		if right[s] == most:
			app.on_stroke(most, s)
	expect(right.keys().all(func(s: Vector2i) -> bool: return (right[s] == most) == (app.own.get(s, -1) == most) or app.board["home"].has(s)), "one stroke lays a whole paper")


func a_loose_piece() -> void:
	Feedback._last_ms.erase("error")
	var found: Variant = _stage_where(52, func() -> bool:
		QaStage.away(app)
		return not app.astray.is_empty())
	expect(found != null, "a board has room for a piece away from its pin")
	expect(not Feedback._last_ms.has("error"), "a piece that comes away does not sound like a mistake")
	expect(app.astray.size() == 2 and app.astray == Board.all_loose(app.board, app.own) and not app.solved, "a pair that does not touch its pin's paper has come away (%d)" % app.astray.size())
	expect(app.sentence.text == "A piece has come away from its pin. Join it up or remove it.", "the sentence says so: %s" % app.sentence.text)
	expect(app.board_view.astray == app.astray, "the board draws it")
	var sq: Vector2i = app.astray.keys()[0]
	expect(app.board_view.buttons[sq].accessibility_name.ends_with("chosen, away from its pin"), "a screen reader hears it: %s" % app.board_view.buttons[sq].accessibility_name)
	expect(app.chosen == app.own[sq], "its pin is the chosen one")
	app.on_square(sq)
	expect(app.astray.is_empty() and app.own == _bare() and not app.sentence.text.contains("come away"), "tapped away, all is well again")
	app.on_undo()
	expect(app.astray.size() == 2, "undo brings the loose piece back")
	# Joined up through squares of its own paper, it is loose no longer.
	var pin: int = app.own[sq]
	var tries := 0
	while not app.astray.is_empty() and tries < 60:
		tries += 1
		var grown := false
		for y in app.board["h"]:
			for x in app.board["w"]:
				var at := Vector2i(x, y)
				if not grown and not app.own.has(at) and Board.refusal(app.board, pin, at) == "" and not app.own.has(Board.twin(app.board, pin, at)) \
						and Board.STEP.any(func(d: Vector2i) -> bool: return app.own.get(at + d, -1) == pin and not app.astray.has(at + d)):
					app.on_square(at)
					grown = true
		if not grown:
			break
	expect(app.astray.is_empty() and app.own.values().count(pin) > 3, "joined up with its pin, nothing is loose (%d taps)" % tries)
	QaStage.enter(app, "away")
	expect(not app.astray.is_empty() and app.sentence.text.contains("come away"), "qa mode away shows a loose piece")


func undo_and_clear() -> void:
	QaStage.stage(app, 40, 0)
	expect(app.undo_btn.disabled and app.clear_btn.disabled and app.past.is_empty(), "nothing to undo yet")
	app.on_undo()
	app.on_clear()
	expect(app.own == _bare() and app.past.is_empty(), "and nothing happens")
	var a := _right_square()
	var pin_a: int = app.board["answer"][a]
	_choose(pin_a)
	app.on_square(a)
	var one: Dictionary = app.own
	var b := _right_square()
	var pin_b: int = app.board["answer"][b]
	_choose(pin_b)
	app.on_square(b)
	var two: Dictionary = app.own
	expect(two.size() == _bare().size() + 4 and app.past.size() == 2, "two moves")
	app.on_clear()
	expect(app.own == _bare() and not app.undo_btn.disabled and app.clear_btn.disabled, "all paper down, only the pins stay")
	expect(not app.data["boards"].has("40"), "and the save knows")
	app.on_undo()
	expect(app.own == two and app.chosen == pin_b, "also that can be undone")
	app.on_undo()
	expect(app.own == one and app.chosen == pin_b, "one step back, with the pin that was chosen for that move")
	app.on_undo()
	expect(app.own == _bare() and app.chosen == pin_a and app.undo_btn.disabled, "back to the beginning")
	app.on_undo()
	expect(app.own == _bare(), "and no further")
	for k in app.PAST + 30:
		app.on_square(a)
	expect(app.past.size() == app.PAST, "undo remembers %d steps and no more (%d)" % [app.PAST, app.past.size()])
	for k in app.PAST + 30:
		app.on_undo()
	expect(app.past.is_empty() and _sound(app.own), "and walks them all back")


## A bare board forgets that the hint helped, but taking all paper down and back again must not wash it off.
func undo_keeps_the_mark_of_the_hint() -> void:
	QaStage.stage(app, 41, 0)
	for _tap in 3:
		app.on_hint()
	expect(app.data["helped"].has("41"), "the hint has laid a pair")
	app.on_clear()
	expect(not app.data["helped"].has("41"), "a bare board is a fresh start")
	app.on_undo()
	expect(app.own.size() > app.board["home"].size() and app.data["helped"].has("41"), "the paper is back, and so is the mark")
	expect(Save.read()["helped"].has("41"), "also in the save")
	_lay_answer()
	expect(app.solved and app.data["done"]["41"] == 1, "done with a hint, not alone")


func hints() -> void:
	QaStage.stage(app, 52, 0)
	var first := Board.advice(app.board, app.own)
	expect(not app.hint_btn.on and app.hint.is_empty(), "no hint yet")
	app.on_hint()
	expect(app.said == "look" and app.sentence.text == Words.SAID["look"] and app.hint["level"] == 0, "first only where to look: %s" % app.sentence.text)
	expect(app._ring() == {"at": first["at"]} and app.board_view.ring == {"at": first["at"]} and app.hint_btn.on, "a ring round the square, not yet round a pin")
	expect(app.own == _bare() and app.data["helped"].is_empty() and app.past.is_empty(), "nothing is laid and nothing counted")
	app.on_hint()
	expect(app.said == ("only" if first["only"] else "pin") and app.sentence.text == Words.SAID[app.said] and app.hint["level"] == 1, "then its pin and why: %s" % app.sentence.text)
	expect(app._ring() == {"at": first["at"], "pin": first["pin"]} and first["pin"] == app.board["answer"][first["at"]], "a ring round the right pin as well")
	expect(app.own == _bare() and app.data["helped"].is_empty(), "still nothing is laid")
	app.on_hint()
	expect(app.own.get(first["at"], -1) == first["pin"] and app.own.size() == _bare().size() + 2 and app.chosen == first["pin"], "then the paper lies there, with its twin")
	expect(app.data["helped"].has("52") and app.hint.is_empty() and app.said == "" and not app.hint_btn.on, "and the board counts as helped")
	app.on_undo()
	expect(app.own == _bare() and app.chosen == -1, "which can be undone, and no pin is chosen, as before the hint")
	expect(not app.data["helped"].has("52"), "a board that is bare again is a fresh start: no help is counted")
	# With another pin chosen and paper on the board: undo gives that pin back, and help stays help.
	var mine := _right_square()
	var my_pin: int = app.board["answer"][mine]
	_choose(my_pin)
	app.on_square(mine)
	var other_pin := -1
	var asked := 0
	while asked < 200 and (other_pin < 0 or other_pin == my_pin):
		var before: Dictionary = app.own
		_choose(my_pin)
		for _k in 3:
			app.on_hint()
		asked += 1
		other_pin = app.chosen
		if other_pin == my_pin:
			continue
		expect(app.own.size() == before.size() + 2 and app.data["helped"].has("52"), "the hint lays paper for another pin (%d)" % other_pin)
		app.on_undo()
		expect(app.own == before and app.chosen == my_pin, "undo after a hint gives back the pin that was chosen before it (%d, was %d)" % [app.chosen, my_pin])
		expect(app.data["helped"].has("52"), "and with paper still on the board, help stays help")
	expect(other_pin >= 0 and other_pin != my_pin, "the hint came to another pin's paper")
	QaStage.stage(app, 52, 0)
	# The hint starts again after a move.
	app.on_hint()
	app.on_hint()
	var good := _right_square()
	_choose(app.board["answer"][good])
	expect(app.hint.is_empty() and app.said == "", "choosing a pin ends the hint")
	app.on_hint()
	app.on_square(good)
	expect(app.hint.is_empty() and app.said == "" and app._ring().is_empty(), "a move ends the hint")
	app.on_hint()
	expect(app.hint["level"] == 0 and app.said == "look", "and the next one begins with the square again")
	# A square on the wrong paper is named first, and taken away at the second asking.
	QaStage.stage(app, 52, 0)
	var wrong := _wrong_square()
	_choose(wrong[0])
	app.on_square(wrong[1])
	var pair := [wrong[1], Board.twin(app.board, wrong[0], wrong[1])]
	app.on_hint()
	expect(app.said == "take" and app.sentence.text == Words.SAID["take"] and app._ring().get("at") in pair and not app._ring().has("pin"), "a square on the wrong paper is named first: %s" % app.sentence.text)
	expect(app.own.has(wrong[1]) and app.data["helped"].is_empty(), "it still lies there")
	app.on_hint()
	expect(app.own == _bare() and not app.data["helped"].has("52"), "and is taken away when asked again; the board is bare, so nothing is counted")
	var right_sq := _right_square()
	_choose(app.board["answer"][right_sq])
	app.on_square(right_sq)
	var kept: Dictionary = app.own
	wrong = _wrong_square()
	_choose(wrong[0])
	app.on_square(wrong[1])
	app.on_hint()
	app.on_hint()
	expect(app.own == kept and app.data["helped"].has("52"), "with other paper on the board, a square taken away by the hint is help")
	QaStage.enter(app, "take")
	expect(app.said == "take" and app.own.size() == _bare().size() + 2, "qa mode take shows it")
	QaStage.enter(app, "look")
	expect(app.said == "look" and app.hint["level"] == 0, "qa mode look shows the first hint")
	QaStage.enter(app, "why")
	expect(app.said in ["only", "pin"] and app.hint["level"] == 1, "qa mode why shows the second")


func the_end() -> void:
	QaStage.stage(app, 52, 99)
	expect(app.solved and app.next_btn.visible and app.hint_btn.disabled and app.undo_btn.disabled and not app.tray.visible, "done")
	expect(app.sentence.text in Words.DONE and app.own == app.board["answer"], "and it says so: %s" % app.sentence.text)
	var now: Dictionary = app.own
	app.on_square(Vector2i(0, 0))
	app.on_stroke_began(Vector2i(0, 0))
	app.on_stroke(0, Vector2i(app.board["w"] - 1, app.board["h"] - 1))
	app.on_hint()
	app.on_undo()
	expect(app.own == now and app.solved and app.chosen == -1, "a finished board holds still")
	app.on_clear()
	expect(app.own == _bare() and not app.solved and app.tray.visible and app.past.is_empty(), "and can be played again, from a bare board")
	# Alone: the pin. With a square from the hint: the check mark only. The better one stays.
	QaStage.stage(app, 52, 0)
	var finished: int = app.data["finished"]
	_lay_answer()
	expect(app.solved and app.data["done"]["52"] == 2 and app.data["finished"] == finished + 1, "done alone, counted once")
	app.on_clear()
	var asked := 0
	while not app.solved and asked < 400:
		app.on_hint()
		asked += 1
	expect(app.solved and app.data["done"]["52"] == 2 and app.data["finished"] == finished + 2 and app.data["helped"].is_empty(), "with the hint later: what was done alone stays done alone")
	QaStage.stage(app, 53, 0)
	for _k in 3:
		app.on_hint()
	expect(app.data["helped"].has("53") and app.own.size() == _bare().size() + 2, "one square from the hint")
	_lay_answer()
	expect(app.solved and app.data["done"]["53"] == 1 and not app.data["helped"].has("53"), "the rest alone: done, but not done alone")
	app.on_clear()
	_lay_answer()
	expect(app.solved and app.data["done"]["53"] == 2, "played again without the hint: done alone")
	QaStage.stage(app, 54, 0)
	var good := _right_square()
	_choose(app.board["answer"][good])
	app.on_square(good)
	var wrong := _wrong_square()
	_choose(wrong[0])
	app.on_square(wrong[1])
	app.on_hint()
	app.on_hint()
	expect(not app.own.has(wrong[1]) and app.own.has(good), "the hint took the wrong square away")
	_lay_answer()
	expect(app.solved and app.data["done"]["54"] == 1, "a square taken away by the hint is help as well")
	# Help on a board that was then made bare again is forgotten: a fresh start.
	QaStage.stage(app, 55, 0)
	for _k in 3:
		app.on_hint()
	expect(app.data["helped"].has("55"), "a square from the hint")
	app.on_clear()
	expect(app.own == _bare() and not app.data["helped"].has("55"), "all paper down: the help is forgotten")
	_lay_answer()
	expect(app.solved and app.data["done"]["55"] == 2, "what is laid alone from there on counts as done alone")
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
	app.data["done"] = {}
	for i in Boards.count():
		app.data["done"][str(i)] = 2
	app.data["done"].erase("3")
	app.render()
	expect(app.next_board() == 3 and app.next_btn.text == "Next board", "after the last one, the one that was left out")
	app.on_next()
	expect(app.index == 3 and not app.solved and app.own == _bare() and app.sheets.open_name == "", "Next board opens it")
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


func coming_back() -> void:
	QaStage.stage(app, 40, 0)
	var sq := _right_square()
	var pin: int = app.board["answer"][sq]
	_choose(pin)
	app.on_square(sq)
	var here: Dictionary = app.own
	app.open_board(100)
	expect(app.index == 100 and app.own == _bare() and app.chosen == -1 and app.past.is_empty(), "another board opens bare, with no pin chosen and nothing to undo")
	var wrong := _wrong_square()
	_choose(wrong[0])
	app.on_square(wrong[1])
	var there: Dictionary = app.own
	expect(there.size() == _bare().size() + 2, "a pair lies on board 101")
	await _close()
	await _open()
	expect(app.index == 100 and app.own == there, "after a restart the same board with its paper")
	expect(app.chosen == -1 and app.past.is_empty() and not app.solved, "no pin is chosen and nothing can be undone")
	expect(FileAccess.file_exists("user://half_turn_v1.json") and Save.PATH == "user://half_turn_v1.json", "it is kept in the game's own file")
	app.open_board(40)
	expect(app.own == here and here[sq] == pin, "and the other board as it was left")
	var backup := Save.backup(app.data)
	QaStage.enter(app, "first")
	app.persist()
	expect(app.index == 0 and app.data["boards"].is_empty(), "a fresh start")
	expect(app.adopt_backup(backup) and app.index == 40 and app.own == here, "a backup brings it back")
	app.open_board(100)
	expect(app.own == there, "with every board that had paper on it")
	expect(not app.adopt_backup("not a backup") and app.index == 100 and app.own == there, "other text changes nothing")
	# A finished board comes back finished, and is not counted twice.
	QaStage.stage(app, 52, 0)
	_lay_answer()
	var finished: int = app.data["finished"]
	await _close()
	await _open()
	expect(app.index == 52 and app.solved and app.next_btn.visible and app.data["finished"] == finished and app.data["done"]["52"] == 2, "a finished board comes back finished")
	# A save that holds what cannot lie there opens as what can.
	var d: Dictionary = app.data.duplicate(true)
	d["board"] = 41
	d["boards"]["41"] = [[0, 0, 0], [99, 0, 1], [1, 1, 77], "x", [2, 2, 1]]
	Save.write(d)
	await _close()
	await _open()
	expect(app.index == 41 and _sound(app.own) and Board.clean(app.board, app.own) == app.own, "a damaged save opens with every paper the same after a half turn")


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
	var sq := _right_square(true)
	var pin: int = app.board["answer"][sq]
	var home := _home_of(pin)
	var b := app.board_view.find_child("Square_%d_%d" % [home.x, home.y], false, false) as Button
	expect(b != null and b == app.board_view.buttons[home] and b.get_global_rect().has_point(_on_screen(home)), "the square under a pin is a real button where it is drawn")
	expect(b.size.x >= 44.0 and is_equal_approx(b.size.x, app.board_view.side()), "as large as its square (%.0f)" % b.size.x)
	_mouse(_on_screen(home), true)
	_mouse(_on_screen(home), false)
	expect(app.chosen == pin and app.own == _bare(), "a finger on a pin chooses it (%d)" % app.chosen)
	await process_frame
	_mouse(_on_screen(sq), true)
	_mouse(_on_screen(sq), false)
	expect(app.own.get(sq, -1) == pin and app.own.get(Board.twin(app.board, pin, sq), -1) == pin and app.own.size() == _bare().size() + 2, "a finger on a bare square lays it and its twin (%s)" % str(app.own.get(sq, -1)))
	await process_frame
	(app.board_view.find_child("Square_%d_%d" % [sq.x, sq.y], false, false) as Button).pressed.emit()
	expect(app.own == _bare(), "pressed again, the pair is taken away")
	await process_frame
	# Pulled from the pin across bare squares: paper all the way, and letting go is not a tap.
	var other := (pin + 1) % int(app.board["pins"].size())
	app.on_square(_home_of(other))
	var second := _right_square(true, 1)
	var path: Array = [sq]
	if second != Vector2i(-1, -1) and app.board["answer"][second] == pin and second != Board.twin(app.board, pin, sq):
		path.append(second)
	_mouse(_on_screen(home), true)
	for to in path:
		_move(_on_screen(to))
	expect(app.chosen == pin, "a finger that goes down on a pin and moves on chooses it")
	_mouse(_on_screen(path[-1]), false)
	expect(path.all(func(to: Vector2i) -> bool: return app.own.get(to, -1) == pin and app.own.get(Board.twin(app.board, pin, to), -1) == pin), "and lays paper where it goes (%s)" % str(path))
	expect(app.own.size() == _bare().size() + 2 * path.size(), "letting go takes nothing away (%d squares)" % app.own.size())
	await process_frame
	# After a stroke the buttons answer again: to a key, a switch or a screen reader, which only say "pressed".
	expect(not app.board_view._moved and app.board_view._stroke == -2, "the stroke is over")
	var laid: Dictionary = app.own
	(app.board_view.find_child("Square_%d_%d" % [path[-1].x, path[-1].y], false, false) as Button).pressed.emit()
	expect(app.own.size() == laid.size() - 2 and not app.own.has(path[-1]), "after a stroke, pressing a square's button works again (%d squares)" % app.own.size())
	(app.board_view.find_child("Square_%d_%d" % [path[-1].x, path[-1].y], false, false) as Button).pressed.emit()
	expect(app.own == laid, "and again")
	var key_square: Button = app.board_view.buttons[path[-1]]
	key_square.grab_focus()
	for down in [true, false]:
		var key := InputEventKey.new()
		key.keycode = KEY_ENTER
		key.physical_keycode = KEY_ENTER
		key.pressed = down
		root.push_input(key)
	expect(app.own.size() == laid.size() - 2, "the Enter key on a square takes its pair away (%d squares)" % app.own.size())
	app.on_undo()
	# A stroke that is cut short by another board leaves nothing behind.
	_mouse(_on_screen(home), true)
	_move(_on_screen(sq))
	expect(app.board_view._moved and app.board_view._stroke == pin, "a finger is down and has moved")
	app.open_board(app.index)
	expect(not app.board_view._moved and app.board_view._stroke == -2, "opening a board ends the stroke")
	_mouse(_on_screen(sq), false)
	await process_frame
	app.board_view.buttons[home].pressed.emit()
	app.board_view.buttons[sq].pressed.emit()
	expect(app.chosen == pin and not app.own.has(sq), "and its buttons answer (%d)" % app.own.size())
	app.on_undo()
	expect(app.own == laid, "as before")
	# Down on bare cork with a pin chosen: the first square is laid as well.
	app.on_clear()
	await process_frame
	_mouse(_on_screen(sq), true)
	_move(_on_screen(home))
	_mouse(_on_screen(home), false)
	expect(app.own.get(sq, -1) == pin and app.own.size() == _bare().size() + 2, "a stroke that begins on bare cork lays that square for the chosen pin")
	await process_frame
	var now: Dictionary = app.own
	_mouse(_on_screen(sq), true)
	_move(Vector2(200, 5))
	_mouse(Vector2(200, 5), false)
	expect(app.own == now, "pulled off the board, nothing happens (%d)" % app.own.size())
	_mouse(Vector2(3, 3), true)
	_mouse(Vector2(3, 3), false)
	expect(app.own == now and app.sheets.open_name == "", "a tap beside the board does nothing")
	# The real tool buttons.
	app.undo_btn.pressed.emit()
	expect(app.own == _bare(), "the undo button takes the stroke back")
	app.hint_btn.pressed.emit()
	expect(app.said == "look" and app.hint_btn.on, "the hint button asks")
	app.on_square(sq)
	app.clear_btn.pressed.emit()
	expect(app.own == _bare() and app.clear_btn.disabled, "the third button takes all paper down")


## With animation: new paper grows in, a finished board makes its half turn, and everything comes to rest.
func the_half_turn() -> void:
	app.instant = false
	QaStage.stage(app, 52, 0)
	_lay_answer()
	expect(app.solved and app.data["done"].has("52"), "the rules do not wait for the picture")
	var v = app.board_view
	expect(v.is_processing() and (v.angle > 0.0 or not v.grown.is_empty()), "the board has begun to move")
	var turned := false
	for _k in 900:
		await process_frame
		turned = turned or v.angle > 1.0
		if not v.is_processing():
			break
	expect(turned, "the papers made their half turn")
	expect(not v.is_processing() and v.angle == 0.0 and v.grown.is_empty() and v.link.is_empty(), "and the board has come to rest (%s, %.2f)" % [str(v.is_processing()), v.angle])
	expect(v.own == app.board["answer"], "showing the answer")
	app._guarded = Time.get_ticks_msec() + 10000
	app.on_next()
	expect(app.index == 52, "a second quick tap does not skip the finished board")
	app._guarded = 0
	app.on_next()
	expect(app.index != 52, "a slow one goes on")
	var sq := _right_square()
	_choose(app.board["answer"][sq])
	app.on_square(sq)
	expect(app.board_view.is_processing(), "new paper grows in")
	await _close()
	await _open()
	app.instant = true
	expect(app.board_view.buttons.size() > 0 and app.own.has(sq), "closing while paper moves is safe")


func random_moves() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	QaStage.stage(app, 100, 0)
	app.persist()  # staging a board does not save it
	var ends := 0
	var most_loose := 0
	var refused := 0
	for k in 3000:
		var at := Vector2i(rng.randi_range(0, app.board["w"] - 1), rng.randi_range(0, app.board["h"] - 1))
		var to := Vector2i(rng.randi_range(0, app.board["w"] - 1), rng.randi_range(0, app.board["h"] - 1))
		var roll := rng.randf()
		var was_solved: bool = app.solved
		if app.solved and k % 4 == 0:
			app.on_next()
			app.sheets.close_sheets()
		elif roll < 0.45:
			app.on_square(at)
		elif roll < 0.65:
			# As board_view does: the paper under the finger, or the chosen pin on bare cork.
			var pin: int = app.own.get(at, app.chosen)
			app.on_stroke_began(at)
			if pin >= 0 and not app.own.has(at):
				app.on_stroke(pin, at)
			for step in rng.randi_range(1, 3):
				app.on_stroke(pin, to + Vector2i(step - 1, 0))
		elif roll < 0.75:
			app.on_undo()
		elif roll < 0.89:
			app.on_hint()
		elif roll < 0.92:
			app.qa_play_moves(rng.randi_range(1, 40))  # a run of squares from the hint, so that boards get done
		elif roll < 0.94:
			app.on_clear()
		elif roll < 0.95:
			app.open_board(rng.randi_range(0, Boards.count() - 1))
		ends += int(app.solved and not was_solved)
		var b: Dictionary = app.board
		var own: Dictionary = app.own
		refused += int(app.said in ["off", "pinned"])
		most_loose = maxi(most_loose, app.astray.size())
		expect(own.keys().all(func(sq: Vector2i) -> bool: return Board.inside(b, sq) and own[sq] is int and own[sq] >= 0 and own[sq] < b["pins"].size()), "paper lies on the board and belongs to a pin that is there")
		expect(own.keys().all(func(sq: Vector2i) -> bool: return own.get(Board.twin(b, own[sq], sq), -1) == own[sq]), "every paper is the same after a half turn (move %d)" % k)
		expect(b["home"].keys().all(func(sq: Vector2i) -> bool: return own.get(sq, -1) == b["home"][sq]), "the squares under the pins never change (move %d)" % k)
		expect(Board.clean(b, own) == own, "only what may lie there (move %d)" % k)
		expect(app.solved == Board.is_done(b, own) and app.solved == app.next_btn.visible and app.solved != app.tray.visible, "the screen knows when it is done")
		expect(app.astray == Board.all_loose(b, own), "and which pieces have come away")
		expect(app.chosen >= -1 and app.chosen < b["pins"].size() and (not app.solved or app.chosen == -1), "the chosen pin is one of the board's")
		expect(not app.sentence.text.is_empty() and app.past.size() <= app.PAST, "there is always a sentence")
		expect(app.hint.is_empty() or (not app.solved and Board.inside(b, app.hint["at"])), "a hint points at a square of this board")
		expect(app.board_view.own == own and app.board_view.buttons.size() == b["w"] * b["h"], "the board shows what lies there")
		if k % 25 == 0:
			var saved: Dictionary = Save.read()
			expect(saved["board"] == app.index and Board.clean(b, Save.unpack(b, saved["boards"].get(str(app.index)))) == own, "what is saved is what lies there (move %d)" % k)
	expect(ends > 2, "boards were done on the way (%d)" % ends)
	expect(most_loose > 0 and refused > 0, "pieces came away and squares were refused on the way (%d, %d)" % [most_loose, refused])


## Every board can be finished by asking and nothing else.
func every_board_with_the_hint() -> void:
	var most := 0
	for i in Boards.count():
		QaStage.stage(app, i, 0)
		var pairs := Board.left(app.board, app.own) / 2
		var n := 0
		var away := 0
		while not app.solved and n < 400:
			app.on_hint()
			n += 1
			away += app.astray.size()
		most = maxi(most, n)
		expect(away == 0, "board %d: by the hint alone no piece ever comes away" % i)
		expect(app.solved and app.own == app.board["answer"], "board %d is done by asking %d times" % [i, n])
		expect(app.data["done"].get(str(i)) == 1, "board %d: done with the hint is not done alone" % i)
		expect(n == pairs * 3, "board %d: three askings for each pair of squares (%d for %d)" % [i, n, pairs])
	print("every board through the hint; at most %d askings" % most)
