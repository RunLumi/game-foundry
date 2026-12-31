extends SceneTree
## A round from the first launch to the end through main.gd's own moves: choosing, tapping, dragging, taking
## apart, undo, Done, hints, the warning before a missed play, the end, the same bag from another seat, leaving
## and coming back, and random fingers that must never lose a tile.

const Save = preload("res://scripts/save.gd")
const Tiles = preload("res://scripts/tiles.gd")
const Groups = preload("res://scripts/groups.gd")
const Round = preload("res://scripts/round.gd")
const Seat = preload("res://scripts/seat.gd")
const Lay = preload("res://scripts/lay.gd")
const QaStage = preload("res://scripts/qa_stage.gd")
const Display = preload("res://scripts/kit/display.gd")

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
	create_timer(100.0).timeout.connect(func() -> void:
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
	first_launch()
	taking_apart()
	refusals()
	await dragging()
	hints()
	warning()
	end_of_round()
	await coming_back()
	fair_play()
	await review_findings()
	fingers()
	await whole_rounds()
	await _close()
	Save.write(Save.defaults())
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _tile(col: int, num: int, copy: int = 0) -> int:
	return Tiles.make(col, num, copy)


## A round in which the player holds `hand` and `table` lies there; the rest is in the bag.
func _put(hand: Array, table: Array, opened: bool = true) -> void:
	QaStage.stage(app, ["hen"], 1, 0)
	var g = app.game
	var used := {}
	for id in hand:
		used[id] = true
	for group in table:
		for id in group:
			used[id] = true
	var rest: Array = range(Tiles.COUNT).filter(func(id: int) -> bool: return not used.has(id))
	g.hands = [hand.duplicate(), rest.slice(0, 14)]
	g.table = table.duplicate(true)
	g.taken = 14 + used.size()
	g.bag = used.keys() + rest
	g.opened = [opened, true]
	app._begin_turn()
	app.render()


## Every tile is once in the hand or on the table, and the table's own tiles are still on the table.
func _whole(what: String) -> void:
	var now: Array = app.mine.duplicate()
	for g in app.work:
		now.append_array(g)
	var then: Array = app.game.hands[0].duplicate()
	for g in app.game.table:
		then.append_array(g)
		for id in g:
			if id in app.mine:
				expect(false, what + ": a tile of the table went into the hand")
	now.sort()
	then.sort()
	expect(now == then, what + ": no tile lost or doubled")


func _group_with(id: int) -> int:
	for i in app.work.size():
		if id in app.work[i]:
			return i
	return -1


func first_launch() -> void:
	expect(app.who == ["hen"] and app.is_mine() and app.mine.size() == 14, "the first round is against the hen, and you begin")
	var twelves: Array = app.mine.filter(func(id: int) -> bool: return Tiles.number(id) == 12)
	expect(twelves.size() >= 3, "three 12s lie in the first hand")
	expect(app.sentence.text.begins_with("Choose three"), "it says how to begin")
	for id in twelves.slice(0, 3):
		app.on_pick(id)
	expect(app.chosen.size() == 3 and app.sentence.text.begins_with("Tap the table"), "three chosen, and it says where they go")
	app.on_table(-1, -1)
	expect(app.work.size() == 1 and app.mine.size() == 11 and app.go_btn.text == "Done", "they lie on the table")
	app.on_undo()
	expect(app.work.is_empty() and app.mine.size() == 14 and not app.has_changed(), "Undo brings them back")
	for id in twelves.slice(0, 3):
		app.on_pick(id)
	app.on_table(-1, -1)
	app.on_go()
	expect(app.game.opened[0] and app.is_mine() and app.game.hands[0].size() == 11, "Done, the hen plays, and it is your turn again")


func taking_apart() -> void:
	# A run opens by itself for a second 5.
	_put([_tile(0, 5, 1), _tile(1, 1)], [[_tile(0, 3), _tile(0, 4), _tile(0, 5), _tile(0, 6), _tile(0, 7)]])
	app.on_pick(_tile(0, 5, 1))
	app.on_table(_tile(0, 7), 0)
	expect(app.work.size() == 2 and app.work.all(Groups.is_good), "a run opens where the tile belongs")
	_whole("opened run")
	# Borrow the end of a run for a set.
	_put([_tile(1, 6), _tile(2, 6), _tile(3, 9)], [[_tile(0, 3), _tile(0, 4), _tile(0, 5), _tile(0, 6)]])
	app.on_table(_tile(0, 6), 0)
	expect(app.chosen == [_tile(0, 6)], "a tap takes a tile of the table")
	app.on_table(_tile(0, 6), 0)
	expect(app.chosen.is_empty(), "a second tap puts it down")
	app.on_table(_tile(0, 6), 0)
	app.on_pick(_tile(1, 6))
	app.on_pick(_tile(2, 6))
	app.on_table(-1, -1)
	expect(app.work.size() == 2 and app.work.all(Groups.is_good) and app.mine.size() == 1, "a tile of the table and two of the hand make a set")
	app.on_go()
	expect(app.game.hands[0].size() == 1 and app.said != "group", "and it counts")
	# Back into the hand: only what came from there.
	_put([_tile(1, 6), _tile(2, 6), _tile(3, 6), _tile(3, 9)], [[_tile(0, 3), _tile(0, 4), _tile(0, 5)]])
	for c in [1, 2, 3]:
		app.on_pick(_tile(c, 6))
	app.on_table(-1, -1)
	app.on_table(_tile(2, 6), _group_with(_tile(2, 6)))
	app.on_table(_tile(0, 3), 0)  # adds the 6 to the run: allowed for now
	_whole("odd group")
	expect(app.table_view.bad.size() == 2, "two groups are marked as unfinished")
	app.on_undo()
	for c in [1, 2, 3]:
		app.on_table(_tile(c, 6), _group_with(_tile(c, 6)))
	app.on_rack()
	expect(app.mine.size() == 4 and not app.has_changed() and app.undo_btn.disabled, "all three come back, and the turn is as new")
	app.on_table(_tile(0, 3), 0)
	app.on_rack()
	expect(app.mine.size() == 4 and app.work.size() == 1 and app.chosen.is_empty(), "a tile of the table never comes into the hand")


func refusals() -> void:
	var eights := [_tile(0, 8), _tile(1, 8), _tile(2, 8)]
	_put(eights + [_tile(1, 1), _tile(0, 6)], [[_tile(0, 3), _tile(0, 4), _tile(0, 5)]], false)
	app.on_table(_tile(0, 5), 0)
	expect(app.chosen.is_empty() and app.said == "locked", "before the first play the table stays as it is")
	app.on_pick(_tile(0, 6))
	app.on_table(_tile(0, 5), 0)
	expect(app.said == "locked" and app.mine.size() == 5, "and nothing is added to it")
	app.on_pick(_tile(0, 6))
	for id in eights:
		app.on_pick(id)
	app.on_table(-1, -1)
	expect(app.sentence.text.contains("30") and app.sentence.text.contains("24"), "it counts along: %s" % app.sentence.text)
	app.on_go()
	expect(app.said == "first" and app.is_mine() and app.go_btn.text == "Take it all back", "24 is refused, with the reason")
	app.on_go()
	expect(app.mine.size() == 5 and app.work.size() == 1 and app.go_btn.text == "Take a tile", "everything is back with one press")
	_put(eights + [_tile(1, 1)], [])
	app.on_pick(eights[0])
	app.on_pick(eights[1])
	app.on_table(-1, -1)
	app.on_go()
	expect(app.said == "group" and app.is_mine(), "two tiles are refused")
	app.on_pick(eights[2])
	app.on_table(eights[0], 0)
	expect(app.said == "" and app.go_btn.text == "Done", "and can be mended")
	_put([_tile(1, 1)], [[_tile(0, 3), _tile(0, 4), _tile(0, 5), _tile(0, 6), _tile(0, 7), _tile(0, 8)]])
	for n in [6, 7, 8]:
		app.on_table(_tile(0, n), 0)
	app.on_table(-1, -1)
	expect(app.work.size() == 2, "a long run can be parted")
	app.on_go()
	expect(app.said == "none", "but moving tiles about is no play")


func _touch(view: Control, kind: int, at: Vector2) -> void:
	var e: InputEventMouse
	if kind == 1:
		e = InputEventMouseMotion.new()
		e.button_mask = MOUSE_BUTTON_MASK_LEFT
	else:
		e = InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = kind == 0
	e.position = at - view.global_position
	e.global_position = at
	view._gui_input(e)


func dragging() -> void:
	_put([_tile(0, 6), _tile(1, 1), _tile(2, 9)], [[_tile(0, 3), _tile(0, 4), _tile(0, 5)], [_tile(1, 7), _tile(2, 7), _tile(3, 7)]])
	for _k in 4:
		await process_frame
	var from: Vector2 = app.rack.spot(_tile(0, 6)).get_center()
	_touch(app.rack, 0, from)
	_touch(app.rack, 1, from + Vector2(2, -20))
	expect(app.hand.visible and app.hand.ids == [_tile(0, 6)], "a stroke takes the tile out of the hand")
	var goal: Vector2 = app.table_view.frame(0).get_center() - app.hand.ABOVE
	_touch(app.rack, 1, goal)
	_touch(app.rack, 2, goal)
	expect(app.work[0].size() == 4 and not app.hand.visible, "dropped on a group it joins it")
	from = app.table_view.spot(_tile(0, 6)).get_center()
	_touch(app.table_view, 0, from)
	_touch(app.table_view, 1, from + Vector2(0, 40))
	_touch(app.table_view, 2, app.rack.get_global_rect().get_center())
	expect(app.mine.size() == 3 and not app.has_changed(), "and it can be dragged back into the hand")
	from = app.rack.spot(_tile(1, 1)).get_center()
	_touch(app.rack, 0, from)
	_touch(app.rack, 1, from + Vector2(0, -30))
	_touch(app.rack, 2, Vector2(-300, -300))
	expect(app.mine.size() == 3 and app.work.size() == 2 and app.chosen.is_empty(), "dropped nowhere it is back in the hand")
	_touch(app.rack, 0, from)
	_touch(app.rack, 1, from + Vector2(0, -30))
	app.sheets.open_menu()
	expect(not app.hand.visible and app.mine.size() == 3, "a sheet that opens puts it back")
	app.sheets.close_sheets()
	from = app.table_view.spot(_tile(1, 7)).get_center()
	_touch(app.table_view, 0, from)
	_touch(app.table_view, 2, from + Vector2(2, 1))
	expect(app.chosen == [_tile(1, 7)], "a tap on the table finds the tile under the finger")
	app.on_table(_tile(1, 7), 1)
	QaStage.enter(app, "crowded")
	for _k in 4:
		await process_frame
	expect(app.table_view.content > 0.0 and app.table_view.wide >= app.table_view.least(), "a crowded table keeps its tiles readable (%.0f)" % app.table_view.wide)
	app.rack.offset = 60.0
	app.render()
	expect(app.rack.offset == 0.0, "a hand that fits is not pushed aside")
	# Every tile can be reached: scroll to it, and the finger finds it.
	for i in app.work.size():
		app.table_view.bring_into_view(i)
		for id in app.work[i]:
			expect(app.table_view.tile_at(app.table_view.spot(id).get_center()) == id, "the finger finds tile %d" % id)
			expect(app.table_view.get_global_rect().grow(1.0).encloses(app.table_view.spot(id)), "tile %d can be brought into view" % id)
	QaStage.enter(app, "many")
	for _k in 4:
		await process_frame
	expect(app.mine.size() == 31 and app.rack.content() > app.rack.size.x, "31 tiles are more than fit")
	for id in app.mine:
		app.rack.bring_into_view(id)
		expect(app.rack.get_global_rect().grow(1.0).encloses(app.rack.spot(id)) and app.rack.tile_at(app.rack.spot(id).get_center()) == id, "tile %d of a full hand can be reached" % id)


func hints() -> void:
	QaStage.enter(app, "hint")
	var ringed: Array = app.hinted.duplicate()
	expect(ringed.size() >= 3 and app.work == app.game.table, "the first press only rings tiles")
	app.on_hint()
	expect(app.mine.size() == app.game.hands[0].size() - ringed.size() and app.game.problem(app.work) == "", "the second lays them, by the rules")
	_whole("hint")
	app.on_undo()
	expect(not app.has_changed(), "and it can be taken back")
	_put([_tile(0, 1), _tile(1, 5)], [[_tile(0, 3), _tile(0, 4), _tile(0, 5)]])
	app.on_hint()
	expect(app.said == "no_hint" and app.hinted.is_empty(), "no play, no hint")


func warning() -> void:
	_put([_tile(0, 6), _tile(1, 1)], [[_tile(0, 3), _tile(0, 4), _tile(0, 5)]])
	app.on_go()
	expect(app.said == "look" and app.game.hands[0].size() == 2 and app.is_mine(), "it says that a tile could go")
	app.on_go()
	expect(app.game.hands[0].size() == 3, "a second press takes a tile all the same")
	_put([_tile(0, 6), _tile(1, 1)], [[_tile(0, 3), _tile(0, 4), _tile(0, 5)]])
	app.data["look_twice"] = false
	app.on_go()
	expect(app.game.hands[0].size() == 3, "switched off, it says nothing")
	app.data["look_twice"] = true
	_put([_tile(1, 1), _tile(3, 9)], [[_tile(0, 3), _tile(0, 4), _tile(0, 5)]])
	app.on_go()
	expect(app.game.hands[0].size() == 3, "without a play the tile is taken at once")


func end_of_round() -> void:
	var won: int = app.data["won"]
	QaStage.enter(app, "win")
	expect(app.game.is_over() and app.game.winners == [0], "the last tile is laid")
	expect(app.data["won"] == 8 and app.data["played"] == 13 and app.data["points"] > 86, "counted once")
	expect(app.sheets.open_name == "RoundSheet" and app.sheet_layer.find_child("SameBagButton", true, false) != null, "the results open")
	var bag: Array = app.game.bag.duplicate()
	var shift: int = app.game.shift
	(app.sheet_layer.find_child("SameBagButton", true, false) as Button).pressed.emit()
	expect(app.game.bag == bag and app.game.shift != shift and not app.game.is_over(), "the same bag from another seat")
	# When somebody else won, the player gets the winner's hand.
	_put([_tile(0, 6), _tile(1, 1)], [])
	app.game.hands[1] = []
	app.game.winners = [1]
	var theirs: Array = app.game.bag.slice((1 + app.game.shift) % 2 * 14, (1 + app.game.shift) % 2 * 14 + 14)
	app.same_bag()
	var had: Array = app.game.hands[0] + Array(app.game.table.reduce(func(a: Array, g: Array) -> Array: return a + g, []))
	expect(theirs.all(func(id: int) -> bool: return id in had or id in app.game.hands[1]) and app.game.shift == 1, "the winner's hand is the player's now")
	app.new_round()
	expect(app.game.bag != bag and not app.sheets.back(), "Next round has a new bag, and no sheet stays open")
	expect(won >= 0, "")


func coming_back() -> void:
	QaStage.enter(app, "mid")
	app.on_pick(app.mine[0])
	app.on_pick(app.mine[1])
	app.place(-1)
	var work := str(app.work)
	var mine := str(app.mine)
	var before := str(app.game.to_dict())
	await _close()
	await _open()
	expect(str(app.work) == work and str(app.mine) == mine and str(app.game.to_dict()) == before, "after a restart the unfinished turn is still there")
	app.on_undo()
	expect(not app.has_changed() and Lay.same(app.work, app.game.table), "and can be taken back")
	var backup := Save.backup(app.data)
	QaStage.enter(app, "crowded")
	expect(app.adopt_backup(backup) and str(app.game.to_dict()) == before, "a backup brings it back")
	expect(not app.adopt_backup("not a backup"), "other text changes nothing")


## The others are given the table and their own hand. The same table and hand: the same play, whatever
## is in the bag or in the player's hand.
func fair_play() -> void:
	var source := FileAccess.get_file_as_string("res://scripts/seat.gd")
	expect(not source.contains("bag") or not source.contains("round.gd"), "seat.gd does not know the round")
	for who in Seat.WHO:
		QaStage.stage(app, [who], 60, 9)
		var g = app.game
		var a := str(Seat.choose(who, g.table, g.hands[1], g.opened[1], 30))
		g.hands[0].reverse()
		g.bag.reverse()
		expect(str(Seat.choose(who, g.table, g.hands[1], g.opened[1], 30)) == a, "%s plays the same whatever it cannot see" % who)


## What an independent review found on 2027-01-01, so that it stays fixed.
func review_findings() -> void:
	# Two quick taps on Done must not wipe the turn; taking everything back can be undone.
	_put([_tile(0, 8), _tile(1, 8), _tile(2, 2)], [])
	app.on_pick(_tile(0, 8))
	app.on_pick(_tile(1, 8))
	app.on_table(-1, -1)
	app.instant = false
	app._guarded = 0
	app.on_go()
	app.on_go()
	expect(app.said == "group" and app.work.size() == 1 and app.mine.size() == 1, "a second quick tap on Done does nothing")
	app._guarded = 0
	app.on_go()
	expect(app.mine.size() == 3 and app.work.is_empty() and not app.undo_btn.disabled, "a slow one takes everything back")
	app.instant = true
	app.on_undo()
	expect(app.work.size() == 1 and app.mine.size() == 1, "and Undo lays it again")
	_whole("take it all back")
	# After the winning play the results come first, and they can always be opened again.
	_put([_tile(0, 6)], [[_tile(0, 3), _tile(0, 4), _tile(0, 5)]])
	var bag: Array = app.game.bag
	app.instant = false
	app._guarded = 0
	app.on_pick(_tile(0, 6))
	app.on_table(_tile(0, 5), 0)
	app.on_go()
	app.on_go()
	expect(app.game.is_over() and app.game.bag == bag, "a second quick tap on the winning Done deals no new round")
	app._guarded = 0
	app.on_go()
	expect(app.sheets.open_name == "RoundSheet" and app.game.bag == bag, "a slow one opens the results")
	expect(app.sheet_layer.find_children("*", "Label", true, false).all(func(l: Label) -> bool: return not l.text.begins_with("You get the hand that won")), "the winner is not told to get the winner's hand")
	app.sheets.back()
	app.on_hint()
	expect(app.sheets.open_name == "RoundSheet", "closed, the results open again from the button")
	app.sheets.back()
	app.instant = true
	QaStage.enter(app, "win")
	app.sheets.close_sheets()
	app.persist()
	await _close()
	await _open()
	expect(app.game.is_over(), "also after a restart")
	app.on_hint()
	expect(app.sheet_layer.find_child("SameBagButton", true, false) != null, "with the same bag")
	app.sheets.close_sheets()
	# Nothing worth 30, although three 5s can be seen.
	_put([_tile(0, 5), _tile(1, 5), _tile(2, 5), _tile(3, 13)], [], false)
	app.on_hint()
	expect(app.said == "no_hint" and app.sentence.text.contains("30"), "a hint does not say that nothing fits when a small group does: %s" % app.sentence.text)
	# Choosing tiles while the others play keeps what they did.
	_put([_tile(0, 5), _tile(1, 5)], [])
	app.game.turn = 1
	app.said = "laid 1 3"
	app.on_pick(_tile(0, 5))
	expect(app.said == "laid 1 3" and app.chosen.size() == 1, "tiles can be chosen while the others play")
	# Yellow rings survive a new look and a restart.
	QaStage.enter(app, "mid")
	var last: int = app.game.table[0][0]
	app.table_view.fresh = {last: true}
	app.persist()
	app.rebuild()
	expect(app.table_view.fresh.has(last), "the rings stay after a new look")
	await _close()
	await _open()
	expect(app.table_view.fresh.has(last), "and after a restart")
	# Leaving while somebody thinks.
	for k in 6:
		QaStage.stage(app, ["cat"], 300 + k, 24)
		app.instant = false
		app._guarded = 0
		app.on_go()
		if k % 2 == 1:
			await process_frame
		await _close()
		await _open()
	expect(app.game != null, "closing the game while somebody thinks is safe")
	app.instant = true
	# Somebody who ties shares every point.
	var r = Round.deal(1, 4, 0, 30)
	r.hands = [[_tile(0, 1)], [_tile(1, 1)], [_tile(0, 4)], [_tile(1, 3)]]
	r.winners = [0, 1]
	expect(r.points().reduce(func(a: int, b: int) -> int: return a + b, 0) == 0, "shared points lose nothing: %s" % str(r.points()))


func fingers() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var laid := 0
	for k in 1500:
		if app.game.is_over() or k % 150 == 0:
			QaStage.stage(app, [Seat.WHO[k / 150 % 3]], 1000 + k, rng.randi_range(0, 30))
		var roll := rng.randf()
		if roll < 0.35 and not app.mine.is_empty():
			app.on_pick(app.mine[rng.randi_range(0, app.mine.size() - 1)])
		elif roll < 0.75 and not app.work.is_empty():
			var i := rng.randi_range(0, app.work.size() - 1)
			app.on_table(app.work[i][rng.randi_range(0, app.work[i].size() - 1)], i)
		elif roll < 0.83:
			app.on_table(-1, -1)
		elif roll < 0.87:
			app.on_rack()
		elif roll < 0.91:
			app.on_undo()
		elif roll < 0.94:
			app.on_hint()
		elif roll < 0.96:
			app.on_sort()
		elif roll < 0.97:
			app.on_go()
			laid += 1
		if not app.game.is_over():
			_whole("random finger %d" % k)
			expect(app.has_changed() or Lay.same(app.work, app.game.table), "nothing moved without a step to take back")
	expect(laid > 5, "some turns ended (%d)" % laid)


func whole_rounds() -> void:
	for company in [["hen"], ["goat", "cat"], ["hen", "goat", "cat"]]:
		QaStage.stage(app, company, 77, 0)
		var played: int = app.data["played"]
		var turns := 0
		while not app.game.is_over() and turns < 200:
			app.qa_play_moves(1)
			turns += 1
			if turns % 20 == 0:
				await process_frame
		expect(app.game.is_over() and app.data["played"] == played + 1, "a round with %s ends (%d turns)" % [str(company), turns])
		app.sheets.close_sheets()
