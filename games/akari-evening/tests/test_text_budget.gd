extends SceneTree
## The play screen speaks little (the play-first rule): with no sheet open, the visible words are
## counted in five states and printed with each count. Budgets: board 1 at first start 20 or fewer;
## board 60 half played 12 or fewer; solved 16 or fewer; the clash line 16 or fewer; a shown hint 26
## or fewer; today's board 12 or fewer. A word is a run of text with a letter or digit in it.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const WRITTEN := ["user://akari_evening_v1.json", "user://akari_evening_v1.json.tmp", "user://hints.json",
	"user://daily.json", "user://daily_board.json", "user://milestones.json", "user://display.json",
	"user://settings.json", "user://feedback.json", "user://foundry_review_gate.json"]
var checks := 0
var failures := 0
var _word := RegEx.create_from_string("[A-Za-z0-9]")


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(60.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: text budget watchdog")
		_clean()
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for path in WRITTEN:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _settle(frames: int = 4) -> void:
	for i in range(frames):
		await process_frame


## Visible words on the page (not in a sheet): labels and buttons with text that is shown.
func _visible(scene: Node) -> PackedStringArray:
	var out := PackedStringArray()
	for node in scene.find_children("*", "Control", true, false):
		if not (node is Label or node is Button):
			continue
		if scene.sheets.sheet_layer.is_ancestor_of(node) or not (node as Control).is_visible_in_tree():
			continue
		var text := str(node.get("text")).strip_edges()
		if text != "":
			out.append(text)
	return out


func _count(scene: Node, label: String, budget: int) -> void:
	var texts := _visible(scene)
	var words := 0
	for text in texts:
		for part in text.split(" ", false):
			if _word.search(part) != null:
				words += 1
	print("text budget %s: %d words (budget %d): %s" % [label, words, budget, " | ".join(texts)])
	expect(words <= budget, "%s: %d visible words, budget %d" % [label, words, budget])


## Solves the open board the way a player does: one tap per lamp, two per cross.
func _solve(scene: Node) -> void:
	var answer: Array = Factory.reference_solution(int(scene.state["level"]))
	for i in range(answer.size()):
		if int(answer[i]) == 3:
			continue
		for k in range(int(answer[i])):
			scene._tap(i)


func _pair(scene: Node) -> Array:
	var walls := Rules.wall_map(scene.level)
	var n := Rules.size_of(scene.level)
	for a in range(n * n):
		for b in range(a + 1, n * n):
			if not walls.has(a) and not walls.has(b) and Rules.visible(a, b, walls, n):
				return [a, b]
	return []


func _run() -> void:
	_clean()
	root.size = Vector2i(390, 844)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await _settle(6)
	_count(scene, "board 1 at first start", 20)

	scene._hint()
	await _settle(2)
	_count(scene, "hint shown", 26)
	scene._restart()
	await _settle(2)

	var clash := _pair(scene)
	expect(clash.size() == 2, "board 1 has two squares that shine on each other")
	if clash.size() == 2:
		scene._set_entry(clash[0], 1)
		scene._set_entry(clash[1], 1)
		await _settle(2)
		_count(scene, "clash", 16)
	scene._restart()
	_solve(scene)
	await _settle(4)
	expect(Rules.complete(scene.level, scene.state["entries"]), "board 1 is solved through the taps")
	_count(scene, "solved", 16)

	scene.sheets.close_all()
	scene.state["unlocked"] = Factory.COUNT
	scene.open_board(59)
	var answer: Array = Factory.reference_solution(59)
	var lamps: Array = Rules.lamps(answer)
	for index in range(lamps.size() / 2):
		scene._set_entry(lamps[index], 1)
	await _settle(4)
	_count(scene, "board 60 half played", 12)

	scene.open_daily()
	await _settle(4)
	_count(scene, "today's board", 12)

	scene.queue_free()
	await _settle(2)
	_clean()
	print("text budget checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
