extends SceneTree
## Every character on every screen comes from a bundled font. An iPhone has no fallback for the suit
## symbols, so: no script prints a suit symbol, tick or arrow (scripts/*.gd, outside Latin, general
## punctuation and the language names in i18n.gd); on every screen and sheet each character of the
## visible English text is in the bundled Lora or Nunito font, with no fallback; and in 40 hands of
## play the status line never shows a card as a letter pair such as "5 H" or "K S".
const QA = preload("res://scripts/qa_hooks.gd")
const SCREENS := ["deal", "throw", "mid", "show", "counted", "last", "win", "menu", "help", "language"]
const HANDS := 40
const SUIT_LETTERS := "\\b([2-9]|10|[AJQK]) [CDHS]\\b"
var checks := 0
var failures := 0
var fonts: Array = []


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(120.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: symbols watchdog")
		quit(1))
	call_deferred("_run")


func _bundled(code: int) -> bool:
	for f in fonts:
		if (f as Font).has_char(code):
			return true
	return false


func _scripts(dir: String, out: Array) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		_scripts(dir.path_join(d), out)


## Printed characters: anything outside Latin and general punctuation is a symbol or a foreign script.
## Comment lines are skipped, and i18n.gd's table of language names is allowed.
func _scan_source(path: String) -> void:
	var lines := FileAccess.get_file_as_string(path).split("\n")
	var in_names := false
	for n in lines.size():
		var line: String = lines[n]
		var s := line.strip_edges()
		if path.ends_with("i18n.gd"):
			if s.begins_with("const LANGS"):
				in_names = true
			if in_names:
				in_names = s != "]"
				continue
		if s.begins_with("#"):
			continue
		# A validator's ban list of emoji (scripts/foundry/nudge_scheduler.gd): searched for, never shown.
		if s.begins_with("const BANNED_EMOJI"):
			continue
		for i in line.length():
			var code := line.unicode_at(i)
			var allowed := code < 0x250 or (code >= 0x2000 and code <= 0x206F)
			expect(allowed, "%s:%d prints U+%04X (%s), outside Latin and punctuation" % [path, n + 1, code, String.chr(code)])


## Every character of the visible English text on the screen is in Lora or Nunito.
## The language picker shows each language in its own script, so its choices are not checked.
func _check_screen(scene: Node, label: String) -> void:
	var missing := {}
	var seen := 0
	for kind in ["Label", "BaseButton"]:
		for node in scene.find_children("*", kind, true, false):
			var c := node as Control
			if not c.is_visible_in_tree() or str(c.name).begins_with("Lang_"):
				continue
			var t := str(node.get("text")) if node.get("text") != null else ""
			for i in t.length():
				var code := t.unicode_at(i)
				if code <= 0x20:
					continue
				seen += 1
				if not _bundled(code):
					missing[String.chr(code)] = t.left(30)
	expect(seen > 10 and missing.is_empty(), "%s: Lora or Nunito has every character (missing: %s)" % [label, missing])


func _run() -> void:
	fonts = [load("res://fonts/Lora-Variable.ttf"), load("res://fonts/Nunito-Variable.ttf")]
	expect(fonts[0] != null and fonts[1] != null, "the bundled Lora and Nunito fonts load")
	expect(not _bundled(0x2660), "the check itself notices a missing suit symbol")
	var files: Array = []
	_scripts("res://scripts", files)
	expect(files.size() > 10, "the scripts are found (%d)" % files.size())
	for path in files:
		_scan_source(path)

	var root_size := Vector2i(390, 844)
	root.size = root_size
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.reduced_motion = true
	scene.motion.reduced_motion = true
	scene.instant = true
	root.add_child(scene)
	for i in 4:
		await process_frame
	for mode in SCREENS:
		scene.qa_mode(mode)
		for i in 3:
			await process_frame
		_check_screen(scene, mode)

	# Forty hands: the status line never prints a card as a letter pair.
	var pattern := RegEx.create_from_string(SUIT_LETTERS)
	scene.qa_reset(20261229)
	var played := 0
	var worst := ""
	for guard in 400:
		if played >= HANDS:
			break
		if scene.phase == "discard" or scene.phase == "peg":
			if scene.my_turn():
				QA.auto(scene)
			else:
				scene.advance()
		elif scene.phase == "counted":
			scene.sheets.close_sheets()
			scene.act()
			if scene.phase != "counted":
				played += 1
		else:
			scene.act()
		var status: String = scene.status_text()
		if pattern.search(status) != null:
			worst = status
		await process_frame
	expect(worst == "", "the status line never shows a card as a letter pair (%s)" % worst)
	expect(played == HANDS, "%d hands were played through to the count (%d)" % [HANDS, played])
	scene.queue_free()
	await process_frame
	print("test_symbols checks=%d failures=%d files=%d" % [checks, failures, files.size()])
	quit(1 if failures > 0 else 0)
