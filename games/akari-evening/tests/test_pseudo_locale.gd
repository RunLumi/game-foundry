extends SceneTree
## In-game text is localizable (QA checklist Z4): every UI string comes from the string
## table `res://i18n/ui/en.json`, and the layout survives text 30%
## longer. The test builds a pseudo-locale "zz" from the table — each word grows by 30%
## and each message is wrapped in ‹ › — then loads the real scene at 390×844, with and
## without Larger text, and checks:
##   1. every visible label or button text was translated (carries ‹), unless the game
##      lists it as board content in `localization_exempt()` (names, puzzle words);
##   2. nothing runs past the visible width, and buttons stay at least 44 pt tall;
##   3. no horizontal scroll bar appears.
const Display = preload("res://scripts/display.gd")
const MIN_BUTTON := 44.0
var checks: int = 0
var failures: int = 0
var keys: Dictionary = {}


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(60.0)
	watchdog.timeout.connect(func() -> void:
		push_error("pseudo locale watchdog")
		quit(1))
	call_deferred("_run")


static func expand(text: String) -> String:
	var words := text.split(" ")
	var out: PackedStringArray = []
	for word in words:
		if word.contains("%") or word.length() < 2:
			out.append(word)
		else:
			out.append(word + "m".repeat(ceili(word.length() * 0.3)))
	return "‹" + " ".join(out) + "›"


func _load_table() -> Translation:
	# The UI strings live in i18n/ui/en.json (the English master of every shipped table).
	var table: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://i18n/ui/en.json"))
	expect(table is Dictionary, "the English table res://i18n/ui/en.json parses")
	if not (table is Dictionary):
		return null
	var pseudo := Translation.new()
	pseudo.locale = "zz"
	for key in table:
		keys[key] = true
		pseudo.add_message(key, expand(str(table[key])))
	expect(keys.size() >= 10, "table lists the UI strings (%d)" % keys.size())
	return pseudo


func _shown(control: Control) -> String:
	var raw: Variant = control.get("text")
	if raw == null:
		return ""
	var text := str(raw)
	if control.can_auto_translate():
		text = control.atr(text)
	return text


func _wordy(text: String) -> bool:
	var regex := RegEx.create_from_string("[A-Za-z]{3,}")
	return regex.search(text) != null


func _check_scene(label: String) -> void:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	for i in range(6):
		await process_frame
	# The game sets the device language when it starts; the pseudo-locale is put on afterwards.
	TranslationServer.set_locale("zz")
	scene.relocalize()
	for i in range(6):
		await process_frame
	var exempt: Array = []
	if scene.has_method("localization_exempt"):
		exempt = scene.call("localization_exempt")
	var width := root.get_visible_rect().size.x
	var untranslated: PackedStringArray = []
	var wide: PackedStringArray = []
	var short: PackedStringArray = []
	for node in scene.find_children("*", "Control", true, false):
		var control := node as Control
		if not control.is_visible_in_tree() or not (control is Label or control is BaseButton):
			continue
		var text := _shown(control)
		if text == "":
			continue
		var rest := text
		for item in exempt:
			rest = rest.replace(str(item), "")
		if not text.contains("‹") and _wordy(rest):
			untranslated.append("\"%s\"" % text.left(48))
		var rect := control.get_global_rect()
		if rect.end.x > width + 1.0 or rect.position.x < -1.0:
			wide.append("%s \"%s\" ends at %d" % [control.get_class(), text.left(30), int(rect.end.x)])
		if control is Button and rect.size.y < MIN_BUTTON:
			short.append("\"%s\" %d pt" % [text.left(30), int(rect.size.y)])
	expect(untranslated.is_empty(), "%s: every UI text comes from the table; not: %s" % [label, ", ".join(untranslated)])
	expect(wide.is_empty(), "%s: 30%% longer text fits %d pt; past the edge: %s" % [label, int(width), ", ".join(wide)])
	expect(short.is_empty(), "%s: buttons stay %d pt tall: %s" % [label, int(MIN_BUTTON), ", ".join(short)])
	for node in scene.find_children("*", "ScrollContainer", true, false):
		expect(not (node as ScrollContainer).get_h_scroll_bar().visible, "%s: no horizontal scrolling (%s)" % [label, node.name])
	scene.queue_free()
	await process_frame


func _run() -> void:
	var pseudo := _load_table()
	if pseudo == null:
		quit(1)
		return
	TranslationServer.add_translation(pseudo)
	TranslationServer.set_locale("zz")
	root.size = Vector2i(390, 844)
	Display.clear_saved()
	await _check_scene("normal text")
	Display.set_large_text(true)
	await _check_scene("Larger text")
	Display.clear_saved()
	TranslationServer.remove_translation(pseudo)
	TranslationServer.set_locale("en")
	print("pseudo locale checks=%d failures=%d keys=%d" % [checks, failures, keys.size()])
	quit(1 if failures > 0 else 0)
