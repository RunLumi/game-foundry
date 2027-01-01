extends "res://tests/base.gd"
## Backup on the real scene: the menu has the Backup keys; a good backup asks first, then Restore
## replaces the boards, the language and the board; a foreign text changes nothing and says so.

const I18n = preload("res://scripts/i18n.gd")
const NO_BACKUP := "No Sliding Tiles backup on the clipboard."


func run() -> void:
	var g := await open_game()
	g.sheets.open_menu()
	await settle(2)
	expect(sheet_node(g, "BackupCopy") != null and sheet_node(g, "BackupRestore") != null, "the menu has Copy and Restore keys")
	expect(sheet_node(g, "BackupLine") != null, "the menu says what Backup does")
	g.sheets.close_all()
	await _good(g)
	await _foreign(g)
	await close_game(g)


## A state with other settings and a board begun on 8 and a board done on 3.
func _other_state() -> Dictionary:
	var state := Save.defaults()
	var start: Array = Trays.make(7)["start"]
	var n: int = Trays.make(7)["n"]
	var gap: int = start.find(0)
	var cell := -1
	for option in range(n * n):
		if not Rules.line(n, start, option).is_empty():
			cell = option
			break
	var walk: Array = Rules.push(n, start, cell)
	state["level"] = 7
	state["boards"] = {"7": {"entries": walk, "moves": 1, "back": [gap]}}
	state["done"] = {"2": true}
	state["lang"] = "de"
	state["face"] = "numbers"
	state["reduced_motion"] = true
	return state


func _good(g: Node) -> void:
	var text := Save.backup(_other_state())
	g.sheets.confirm_restore(text)
	expect(g.sheets.page == "confirm", "a good backup asks before it replaces anything")
	expect(g.state["level"] == 0 and g.state["lang"] == "", "nothing is replaced before the player says yes")
	var yes := sheet_node(g, "RestoreYes") as Button
	expect(yes != null, "the question has a Restore key")
	if yes == null:
		return
	yes.pressed.emit()
	await settle(6)
	expect(g.state["level"] == 7 and g.index() == 7, "Restore brings back the board (now %d)" % g.index())
	expect(g.state["lang"] == "de" and I18n.is_known("de"), "Restore brings back the language")
	expect(g.state["done"].has("2") and g.state["boards"].has("7"), "Restore brings back the progress")
	expect(g.state["reduced_motion"] == true, "Restore brings back the settings")
	expect(not g.sheets.is_open(), "the sheets close after Restore")


func _foreign(g: Node) -> void:
	var before: Dictionary = g.state.duplicate(true)
	g.sheets.open_menu()
	await settle(2)
	g.sheets.confirm_restore("{\"game\": \"Kropki Pairs\", \"version\": 2, \"state\": {}}")
	expect(g.sheets.page == "menu", "a foreign text does not open the question")
	expect(g.state == before, "a foreign text changes nothing")
	var line := sheet_node(g, "BackupLine") as Label
	expect(line != null and line.text == I18n.t(NO_BACKUP), "a foreign text says so on the Backup line")
	g.sheets.confirm_restore("not json at all")
	expect(g.state == before, "text that is not JSON changes nothing either")
	g.sheets.close_all()
