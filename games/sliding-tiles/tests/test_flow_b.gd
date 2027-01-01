extends "res://tests/base.gd"
## Hints on the real scene: pressed until solved on five boards (each press makes at most one push);
## a push by the player forgets the hint; a solve without hints records the best, a solve with hints
## does not.

const I18n = preload("res://scripts/i18n.gd")
const BOARDS := [0, 200, 345, 430, 505]


func run() -> void:
	var g := await open_game()
	for index in BOARDS:
		await _solve_by_hint(g, index)
	await _forgets(g)
	await _best_rules(g)
	await close_game(g)


func _open(g: Node, index: int) -> void:
	g.open_board(index)  # a finished board is played again
	await settle(4)


func _solve_by_hint(g: Node, index: int) -> void:
	await _open(g, index)
	var bad := 0
	var presses := 0
	while not g.is_solved() and presses < 3000:
		var before: int = g.part["back"].size()
		g.hint_button.pressed.emit()
		presses += 1
		var added: int = g.part["back"].size() - before
		if added < 0 or added > 1:
			bad += 1
	expect(bad == 0, "board %d: every hint press makes at most one push (%d bad)" % [index, bad])
	expect(g.is_solved(), "board %d is solved by pressing the hint (%d presses)" % [index, presses])
	expect(g.next_button.visible, "board %d: Next is on the page once solved" % index)
	expect(g.state["done"].has(str(index)), "board %d is done" % index)
	expect(g.status_label.accessibility_name.contains(I18n.t("In order.")), "board %d: the solved line appears" % index)


func _forgets(g: Node) -> void:
	await _open(g, 0)
	g.hint_button.pressed.emit()
	var hinted: int = g.board.hint_push
	expect(hinted >= 0 and say(g).contains(" ") and g.why_text() != "", "the first press shows the next push and its reason")
	var other := -1
	for cell in legal_cells(g):
		if cell != hinted:
			other = cell
			break
	await tap(g, other)
	expect(g.board.hint_push == -1 and g.board.hint_cells.is_empty() and g.board.hint_tiles.is_empty(),
		"a push of the player forgets the hint")
	expect(not say(g).contains("Pushes left"), "the hint line goes once the hint is forgotten")


func _best_rules(g: Node) -> void:
	await _open(g, 1)
	var guard := 0
	while not g.is_solved() and guard < 200:
		guard += 1
		var route: Dictionary = Guide.route(g.tray["n"], g.part["entries"], g.tray["goal"])
		for cell in route["pushes"]:
			await tap(g, cell)
	expect(g.is_solved(), "board 2 is solved by taps alone")
	var best := int(g.state["best"].get("1", 0))
	expect(best == int(g.part["moves"]) and best >= int(g.tray["minimum"]), "a solve without hints records the best (%d)" % best)
	await _solve_by_hint(g, 2)
	expect(not g.state["best"].has("2"), "a solve with hints does not record a best")
