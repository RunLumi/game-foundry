extends SceneTree
## Play-first text budget on the real scene with no sheet open: at the deal, mid-hand and the count,
## the visible words of the play screen (labels and buttons; digits and symbols do not count) stay at
## or under 30, and no visible text is longer than 90 characters. Rule paragraphs, legends and
## "tap X then Y" steps do not sit on the play screen; the "?" sheet holds them.
const MAX_WORDS := 30
const MAX_CHARS := 90
const STATES := ["deal", "mid", "show"]
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(60.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: text budget watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in ["user://playtest_v1.json", "user://playtest_v1.json.tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


## A word has at least one letter; "?", "/", "–" and digits alone are not words.
func _words(t: String) -> int:
	var n := 0
	for w in t.split(" ", false):
		for i in w.length():
			var c := w.unicode_at(i)
			var latin := (c >= 65 and c <= 90) or (c >= 97 and c <= 122)
			var other := c > 0xBF and not (c >= 0x2000 and c <= 0x206F)  # not a symbol, dash or dot
			if latin or other:
				n += 1
				break
	return n


## Visible text on the play screen: every label and button outside the sheet layer.
func _visible_texts(scene: Node) -> Array[String]:
	var out: Array[String] = []
	for kind in ["Label", "BaseButton"]:
		for node in scene.find_children("*", kind, true, false):
			var c := node as Control
			if not c.is_visible_in_tree() or scene.sheet_layer.is_ancestor_of(c):
				continue
			var t := str(node.get("text")) if node.get("text") != null else ""
			if t.strip_edges() != "":
				out.append(t)
	return out


func _audit(scene: Node, label: String) -> void:
	var words := 0
	var longest := 0
	var long_text := ""
	for t in _visible_texts(scene):
		words += _words(t)
		if t.length() > longest:
			longest = t.length()
			long_text = t
	print("%s: %d words, longest %d characters" % [label, words, longest])
	expect(words <= MAX_WORDS, "%s: at most %d words on the play screen (%d)" % [label, MAX_WORDS, words])
	expect(longest <= MAX_CHARS, "%s: no text longer than %d characters (%d: %s)" % [label, MAX_CHARS, longest, long_text.left(60)])


func _run() -> void:
	_clean()
	root.size = Vector2i(390, 844)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.reduced_motion = true
	scene.motion.reduced_motion = true
	scene.instant = true
	root.add_child(scene)
	for i in 5:
		await process_frame
	scene.sheets.close_sheets()
	for state in STATES:
		scene.qa_mode(state)
		for i in 3:
			await process_frame
		expect(not scene.sheets.is_open(), "%s: no sheet is open" % state)
		_audit(scene, state)
	scene.queue_free()
	await process_frame
	_clean()
	print("test_text_budget checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
