extends SceneTree
## Play-first text budget at 414 x 896 with the sheets closed: the play screen shows the title, the
## board label, one status line of at most 10 words, the four words of the bank and the numbers on
## the keys. No other instruction text. Checked in the first-board coach, mid-puzzle, a grid, a
## saying and with a hint lit, in both games.

const STATUS_MAX := 10
const MODES := ["launch", "mid", "grid", "saying", "grid_hint"]
const CLEAN_FILES := ["user://playtest_v1.json", "user://playtest_v1.json.tmp", "user://display.json",
	"user://feedback.json", "user://foundry_review_gate.json"]

var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _clean() -> void:
	for path in CLEAN_FILES:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _initialize() -> void:
	var watchdog := create_timer(120.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: text budget watchdog")
		quit(1))
	call_deferred("_run")


func _words(t: String) -> int:
	var n := 0
	for w in t.split(" ", false):
		if w.strip_edges() != "":
			n += 1
	return n


## Visible label text that is not the title, the board label, the status line, a bank word or a
## number on a key.
func _audit(scene: Node, label: String) -> void:
	var extra: Array[String] = []
	for node in scene.find_children("*", "Label", true, false):
		var l := node as Label
		if not l.is_visible_in_tree() or l.text.strip_edges() == "" or scene.sheet_layer.is_ancestor_of(l):
			continue
		if l == scene.title or l == scene.title_sub or l == scene.status:
			continue
		if scene.bank.is_ancestor_of(l):
			continue
		if l.text.strip_edges().is_valid_int():
			continue
		extra.append(l.text)
	expect(extra.is_empty(), "%s: no instruction text beyond the status line: %s" % [label, str(extra)])
	var status_words := _words(scene.status.text)
	expect(status_words <= STATUS_MAX, "%s: status line within %d words (%d: %s)" % [label, STATUS_MAX, status_words, scene.status.text])
	print("%s: status %d words" % [label, status_words])


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	for i in 5:
		await process_frame
	# launch is the first board of the coach; each mode sets its own game (Codewords or Cryptograms).
	for mode in MODES:
		scene.sheets.close_sheets()
		scene.qa_mode(mode)
		for i in 2:
			await process_frame
		_audit(scene, "%s %s" % [scene.game_id, mode])
	scene.queue_free()
	await process_frame
	_clean()
	print("text budget checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)
