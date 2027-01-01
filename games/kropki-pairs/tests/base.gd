extends SceneTree
## Shared by the tests: counting, clean files, opening the real scene, solving by pressing.

const Boards = preload("res://scripts/boards.gd")
const Rules = preload("res://scripts/rules.gd")
const Logic = preload("res://scripts/logic.gd")
const Hints = preload("res://scripts/hints.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Progress = preload("res://scripts/progress.gd")
const Milestones = preload("res://scripts/milestones.gd")
const Daily = preload("res://scripts/daily.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Display = preload("res://scripts/display.gd")
const FILES := ["kropki_pairs_v2", "kropki_pairs_v1", "hints", "daily", "daily_board", "milestones", "display", "settings", "feedback", "foundry_review_gate"]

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


## Solves the open board by tapping two beads for each swap, as a player does.
func solve_by_taps(g: Node) -> void:
	for cell in g.solution.size():
		if int(g.state["entries"][cell]) != int(g.solution[cell]):
			var n: int = g.level["size"]
			var row: int = cell - cell % n
			tap(g, row + g.state["entries"].slice(row, row + n).find(g.solution[cell]))
			tap(g, cell)


func tap(g: Node, cell: int) -> void:
	g.board.places[cell].pressed.emit()


## Two beads of one row that hang loose.
func loose_pair(g: Node, row: int = 0) -> Array:
	var n: int = g.level["size"]
	for r in range(row, n):
		var free := range(r * n, r * n + n).filter(func(c: int) -> bool: return not g.board.is_tied(c))
		if free.size() > 1:
			return free.slice(0, 2)
	return []


func say(g: Node) -> String:
	return g.status_label.text


func sheet_node(g: Node, name: String) -> Node:
	return g.sheets.sheet_layer.find_child(name, true, false)
