extends SceneTree
## The "?" sheet: three steps, a key of every mark, all eight pieces with their lining rows, "Why?"
## after a hint, no paragraph over 25 words, one tap to close and focus back on the "?" button. The
## play screen keeps its sentence within 14 words. Prints checks=N failures=M.

const Save = preload("res://scripts/save.gd")
const HelpSheet = preload("res://scripts/help_sheet.gd")
const HelpArt = preload("res://scripts/help_art.gd")
const Display = preload("res://scripts/kit/display.gd")
const MAX_PARAGRAPH := 25
const MAX_SENTENCE := 14
const TURNABLE := 6

var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	call_deferred("_run")


func _arts(node: Node) -> int:
	var n := 0
	for c in node.find_children("*", "Control", true, false):
		if c.get_script() == HelpArt:
			n += 1
	return n


## Every label in the sheet is a short paragraph; the Japanese list is one line.
func _long_labels(sheet: Node) -> Array[String]:
	var out: Array[String] = []
	for node in sheet.find_children("*", "Label", true, false):
		var words := String((node as Label).text).split(" ", false)
		if words.size() > MAX_PARAGRAPH and not (node as Label).name == "JapaneseNames":
			out.append((node as Label).text.left(40))
	return out


func _run() -> void:
	Save.write(Save.defaults())
	Display.clear_saved()
	root.size = Vector2i(390, 844)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	for i in 6:
		await process_frame
	scene.instant = true
	scene.sheets.open_help()
	for i in 4:
		await process_frame
	var sheet: Node = scene.sheets.help_sheet()
	expect(sheet != null and sheet.name == "HelpSheet", "the ? button opens the help sheet")
	expect(_arts(sheet) >= 3 + HelpSheet.KEY.size() + HelpSheet.PIECES.size(), "three steps, every key mark and every piece have a drawing")
	expect(sheet.get_tree().get_nodes_in_group("help_key").size() == HelpSheet.KEY.size(), "the key lists every mark on the board")
	expect(sheet.get_tree().get_nodes_in_group("help_piece").size() == HelpSheet.PIECES.size(), "all eight pieces are listed")
	expect(sheet.get_tree().get_nodes_in_group("help_lining").size() == TURNABLE, "the six turning pieces show their lining")
	expect(_long_labels(sheet).is_empty(), "no paragraph is over 25 words: %s" % str(_long_labels(sheet)))
	expect(sheet.find_child("WhyLabel", true, false) == null, "no Why? before a hint")
	scene.sheets.close_sheets()
	scene.hint_why = "Why: test sentence."
	scene.sheets.open_help()
	for i in 3:
		await process_frame
	expect(scene.sheets.help_sheet().find_child("WhyLabel", true, false) != null, "Why? shows after a hint")
	var close := scene.sheets.help_sheet().find_child("CloseButton", true, false) as Button
	expect(close != null, "the sheet has a Close button")
	close.pressed.emit()
	for i in 3:
		await process_frame
	expect(scene.sheet_layer.get_child_count() == 0, "one tap closes the sheet")
	expect(scene.help_btn.has_focus(), "focus goes back to the ? button")
	var sentence := scene.sentence as Label
	if sentence != null:
		var words := sentence.text.split(" ", false).size()
		expect(words <= MAX_SENTENCE, "the play sentence is at most 14 words (%d)" % words)
	scene.queue_free()
	Save.write(Save.defaults())
	print("help checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
