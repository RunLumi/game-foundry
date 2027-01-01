extends SceneTree
## Shared by the scene tests: counting, clean files, opening the real scene, real touches.

const Trays = preload("res://scripts/trays.gd")
const Rules = preload("res://scripts/rules.gd")
const Guide = preload("res://scripts/guide.gd")
const Save = preload("res://scripts/save.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Daily = preload("res://scripts/daily.gd")
const Milestones = preload("res://scripts/milestones.gd")
const Display = preload("res://scripts/display.gd")
const FILES := ["sliding_tiles_v2", "sliding_tiles_v1", "hints", "daily", "milestones", "best_moves", "daily_board", "display", "settings", "feedback", "foundry_review_gate"]

var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(120.0).timeout.connect(func() -> void:
		push_error("FAIL: watchdog")
		quit(1))
	_all.call_deferred()


func _all() -> void:
	clean()
	await run()
	clean()
	print("%s checks=%d failures=%d" % [get_script().resource_path.get_file(), checks, failures])
	quit(1 if failures else 0)


func run() -> void:
	pass


func clean() -> void:
	for name in FILES:
		for end in [".json", ".json.tmp"]:
			if FileAccess.file_exists("user://" + name + end):
				DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + name + end))
	Milestones.clear_all()
	Daily.clear_all()
	HintLog.clear_all()
	Display.clear_saved()


func settle(frames: int = 4) -> void:
	for i in frames:
		await process_frame


func open_game(size: Vector2i = Vector2i(375, 667)) -> Node:
	root.size = size
	var g: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	await settle(6)
	return g


func close_game(g: Node) -> void:
	g.queue_free()
	await settle(2)


func say(g: Node) -> String:
	return g.status_label.text


func sheet_node(g: Node, node_name: String) -> Node:
	return g.sheets.sheet_layer.find_child(node_name, true, false)


## The middle of a cell of the open tray, in viewport pixels.
func center(g: Node, cell: int) -> Vector2:
	return g.board.get_global_transform_with_canvas() * g.board.cell_rect(cell).get_center()


## A finger or mouse: press at `from`, `steps` moves in a straight line to `to`, release there.
## Sent through the root viewport as real mouse events, so the board's own input code runs.
func touch(g: Node, from: Vector2, to: Vector2, steps: int = 4) -> void:
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = from
	press.global_position = from
	root.push_input(press)
	for i in range(1, steps + 1):
		var at := from.lerp(to, float(i) / steps)
		var move := InputEventMouseMotion.new()
		move.position = at
		move.global_position = at
		move.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(move)
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	release.position = to
	release.global_position = to
	root.push_input(release)
	await settle(2)


## Presses a cell's own button, as a keyboard or a screen reader does.
func tap(g: Node, cell: int) -> void:
	g.board.places[cell].pressed.emit()


## Puts a position on the open board, for the set-up of a test; nothing is counted as slides.
func place(g: Node, entries: Array, moves: int = 0, back: Array = []) -> void:
	g.part = {"entries": entries.duplicate(), "moves": moves, "back": back.duplicate()}
	g._forget_hint()
	g.board.open(g.tray["n"], g.part["entries"], g.tray["goal"])
	g._refresh()
	await settle(2)


## Every cell of the open board with a tile in line with the gap.
func legal_cells(g: Node) -> Array:
	var out: Array = []
	for cell in g.tray["n"] * g.tray["n"]:
		if not Rules.line(g.tray["n"], g.part["entries"], cell).is_empty():
			out.append(cell)
	return out


## The gap of the open board and the cell next to it that a tap moves.
func gap_and_neighbor(g: Node) -> Array:
	var n: int = g.tray["n"]
	var gap: int = g.part["entries"].find(0)
	for cell in [gap - 1, gap + 1, gap - n, gap + n]:
		if cell >= 0 and cell < n * n and not Rules.line(n, g.part["entries"], cell).is_empty():
			return [gap, cell]
	return []


## Solves the open board with the guide's pushes, tapped one by one as a player would.
func solve_by_route(g: Node) -> void:
	var guard := 0
	while not g.is_solved() and guard < 300:
		guard += 1
		var route: Dictionary = Guide.route(g.tray["n"], g.part["entries"], g.tray["goal"])
		for cell in route["pushes"]:
			tap(g, cell)


## `count` slides to random legal cells, none of them undoing the slide before.
func random_pushes(g: Node, count: int, rng: RandomNumberGenerator) -> void:
	for i in count:
		var options := legal_cells(g)
		if not g.part["back"].is_empty():
			options.erase(g.part["back"][-1])
		if options.is_empty() or g.is_solved():
			return
		tap(g, options[rng.randi_range(0, options.size() - 1)])
