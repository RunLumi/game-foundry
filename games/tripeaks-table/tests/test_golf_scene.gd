extends SceneTree
## Golf on the real scene (instant): chosen from the menu, deal 3 played to the end with the real
## card and stock buttons, covered and unfitting taps that change nothing and say why, undo back to
## the start, a stuck table with Go back, the fit marks and the cleared columns at every step, the
## hint, and the help sheet with its seven rows. Finally TriPeaks shows none of the Golf marks.
const G = preload("res://scripts/golf_rules.gd")
const QaHooks = preload("res://scripts/qa_hooks.gd")
const Solver = preload("res://scripts/golf_solver.gd")
const I18n = preload("res://scripts/i18n.gd")
const ALL := 1 << 40
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(55.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: golf scene watchdog")
		quit(1))
	call_deferred("_run")


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


func _spawn() -> Node:
	var s: Node = load("res://scenes/main.tscn").instantiate()
	s.instant = true
	root.add_child(s)
	await _settle(4)
	return s


func _tap(scene: Node, m: Dictionary) -> void:
	if m["t"] == "draw":
		scene.board.stock_btn.pressed.emit()
	else:
		scene.face(scene.st["tab"][m["i"]]).pressed.emit()


func _button(scene: Node, node_name: String) -> Button:
	return scene.sheet_layer.find_child(node_name, true, false) as Button


func _column_empty(tab: Array, c: int) -> bool:
	for r in 5:
		if tab[r * 7 + c] != -1:
			return false
	return true


## The marks that must match the position: the fit ranks on the pile, and a flag per cleared column.
func _marks_wrong(scene: Node) -> String:
	var board = scene.board
	var st: Dictionary = scene.st
	if scene.done:
		return "" if not board.fits.visible else "fit marks show on a cleared table"
	if not board.fits.visible:
		return "fit marks hidden during play"
	var want: Array = []
	for r in G.fitting_ranks(st):
		want.append(G.RANKS[r])
	var got: Array = []
	for pair in board.fits.ranks:
		got.append(pair[0])
	if got != want:
		return "fit marks %s, want %s" % [got, want]
	if board.green.flags.size() != 7:
		return "%d column flags" % board.green.flags.size()
	for c in 7:
		if board.green.flags[c] != _column_empty(st["tab"], c):
			return "column %d flag wrong" % c
	if board.pips.visible or board.back_btn.visible:
		return "pips or Go back shown during play"
	return ""


func _run() -> void:
	root.size = Vector2i(414, 896)
	var scene: Node = await _spawn()
	# Choose Golf from the menu, as the player does.
	scene.sheets.open_menu()
	var pick := _button(scene, "Game_golf")
	expect(pick != null, "the menu offers Golf")
	if pick == null:
		quit(1)
		return
	pick.pressed.emit()
	expect(scene.game_id == "golf" and not scene.sheets.is_open(), "Golf is on the table and the menu is closed")
	scene.new_deal(3)
	await _settle(2)
	var start_key := G.key(scene.st)
	var line: Array = Solver.solve(scene.start_st)
	expect(not line.is_empty(), "deal 3 has a winning line")
	# A covered card does nothing and says why.
	var covered := -1
	for i in 28:
		if scene.st["tab"][i] != -1 and scene.st["tab"][i + 7] != -1:
			covered = scene.st["tab"][i]
			break
	expect(covered >= 0, "the table has a covered card at the start")
	scene.face(covered).pressed.emit()
	expect(G.key(scene.st) == start_key and scene.moves == 0 and scene.undo_stack.is_empty(), "a tap on a covered card changes nothing")
	expect(scene.status.text == I18n.t("Clear the cards on top first."), "and the status line says why")
	# A card that is in front but does not fit changes nothing and says why.
	var unfit := -1
	for i in 35:
		if G.exposed(scene.st, i) and not G.can_play(scene.st, i):
			unfit = scene.st["tab"][i]
			break
	expect(unfit >= 0, "a front card that does not fit exists")
	scene.face(unfit).pressed.emit()
	expect(G.key(scene.st) == start_key and scene.moves == 0, "a tap on a card that does not fit changes nothing")
	expect(scene.status.text == I18n.t("It needs to be one higher or lower."), "and the status line says it needs one higher or lower")
	# In TriPeaks an Ace goes on a King. Here the refusal says that it does not.
	var refused := ""
	for n in range(1, 400):
		var deal: Dictionary = scene.deals.start(n)
		if G.rank(G.top(deal)) != 12:
			continue
		for i in range(28, 35):
			if G.rank(deal["tab"][i]) == 0:
				scene.new_deal(n)
				scene.face(deal["tab"][i]).pressed.emit()
				refused = scene.status.text
		if refused != "":
			break
	expect(refused == I18n.t("Ace and King are not neighbours."), "an Ace on a King is refused with the reason (%s)" % refused)
	scene.new_deal(3)
	# Ten moves, then undo back to the very first state, step by step.
	var keys := [start_key]
	for k in 10:
		_tap(scene, line[k])
		keys.append(G.key(scene.st))
	expect(scene.moves == 10 and scene.undo_stack.size() == 10, "ten moves are on the undo history")
	var undo_ok := true
	for k in 10:
		scene.undo()
		undo_ok = undo_ok and G.key(scene.st) == keys[9 - k]
	expect(undo_ok and G.key(scene.st) == start_key and scene.moves == 0 and scene.undo_stack.is_empty(), "undo back to the start restores every state exactly")
	# Play the whole line with the real buttons, checking the marks after every move.
	var marks_bad := ""
	var bad_step := -1
	var pips_clean := true
	for k in line.size():
		marks_bad = _marks_wrong(scene)
		if marks_bad != "" and bad_step < 0:
			bad_step = k
		_tap(scene, line[k])
		await process_frame
	marks_bad = _marks_wrong(scene)
	expect(marks_bad == "" and bad_step < 0, "fit marks and column flags match the position at every step (%s at %d)" % [marks_bad, bad_step])
	expect(scene.done and G.won(scene.st), "deal 3 is cleared by the real buttons")
	expect(scene.games_played == 1 and scene.games_won == 1, "the record counts one deal, won")
	await _settle(3)
	expect(scene.sheets.is_open() and scene.sheets.page == "win", "the deal-cleared sheet opens")
	scene.sheets.close_sheets()
	var cleared_marks: int = scene.board.green.flags.count(true)
	expect(cleared_marks == 7 and not scene.board.fits.visible, "all seven columns are flagged when cleared, and no fit marks show")
	# A stuck table offers Go back, which lands on the last position the solver says can be won.
	var hard := 2400
	while G.won(QaHooks.end_of(scene, hard)):
		hard += 1
	scene.new_deal(hard)
	var auto: Array = G.autoplay(scene.start_st)
	for m in auto:
		_tap(scene, m)
	expect(scene.stuck() and not scene.done, "deal %d played greedily gets stuck" % hard)
	var back: int = scene.back_moves()
	expect(back > 0 and scene.board.back_btn.visible and scene.board.back_btn.text.contains(str(back)), "a stuck table shows Go back with its count (%d)" % back)
	expect(not scene.board.fits.visible and not scene.board.pips.visible, "no fit marks or pips while Go back shows")
	var history: Array = scene.undo_stack.duplicate()
	var at := history.size() - back
	var judge := Solver.new(scene.start_st)
	expect(judge.search(history[at]["state"], ALL) == Solver.WON, "the position Go back lands on can be won")
	var later_lost := judge.search(scene.st, ALL) == Solver.LOST
	for k in range(at + 1, history.size()):
		later_lost = later_lost and judge.search(history[k]["state"], ALL) == Solver.LOST
	expect(later_lost, "every position after it is lost")
	scene.board.back_btn.pressed.emit()
	expect(G.key(scene.st) == G.key(history[at]["state"]) and scene.moves == at and scene.undo_stack.size() == at, "Go back restores that position")
	expect(scene.hint_move.size() > 0 and scene.hint_wins and scene.why_text.contains("way to win"), "the move that keeps the win is lit and explained")
	var guard := 0
	while not scene.done and guard < 60:
		guard += 1
		if scene.hint_move.is_empty():
			scene.hint()
		if scene.hint_move.is_empty() or not G.can_move(scene.st, scene.hint_move):
			break
		_tap(scene, scene.hint_move)
	expect(scene.done, "following the hints from there clears the deal")
	# Hint: the lit card is a legal move, the lifted card is that card, and the explanation is not empty.
	scene.new_deal(3)
	for k in 5:
		_tap(scene, line[k])
	scene.hint()
	var hint_ok: bool = not scene.hint_move.is_empty() and G.can_move(scene.st, scene.hint_move)
	expect(hint_ok, "a hint lights a legal move")
	expect(scene.why_text != "", "and says why")
	if hint_ok and scene.hint_move["t"] == "play":
		var lit = scene.face(scene.st["tab"][scene.hint_move["i"]])
		expect(lit.lifted, "the lit card is raised")
	# The help sheet in Golf: seven rows, none about face-down cards.
	scene.sheets.open_help()
	var rows := 0
	var face_down_rows := 0
	for n in scene.sheet_layer.find_children("*", "", true, false):
		if n.is_in_group("help_key"):
			rows += 1
			if (n as Control).accessibility_name.contains("Face-down"):
				face_down_rows += 1
	expect(rows == 7 and face_down_rows == 0, "Golf's help sheet has seven key rows, none about face-down cards (%d, %d)" % [rows, face_down_rows])
	var labels_face_down := 0
	for l in scene.sheet_layer.find_children("*", "Label", true, false):
		if (l as Label).text.contains("Face-down"):
			labels_face_down += 1
	expect(labels_face_down == 0, "no label on Golf's help sheet mentions face-down cards")
	scene.sheets.close_sheets()
	# TriPeaks: no Golf marks, and its own help sheet still has seven rows.
	scene.change_game("tripeaks")
	await _settle(2)
	expect(not scene.board.fits.visible and not scene.board.green.visible, "TriPeaks shows no fit marks and no column stripes")
	scene.sheets.open_help()
	var tri_rows := 0
	for n in scene.sheet_layer.find_children("*", "", true, false):
		if n.is_in_group("help_key"):
			tri_rows += 1
	expect(tri_rows == 7, "TriPeaks' help sheet still has seven key rows (%d)" % tri_rows)
	scene.sheets.close_sheets()
	scene.queue_free()
	await _settle(2)
	print("test_golf_scene: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
