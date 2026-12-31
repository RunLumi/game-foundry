extends "res://tests/base.gd"
## Reduced motion: read from the settings, saved by its switch, and with it every bridge, every green
## island and the walk at the end are shown at once. Without it they move and then come to rest.


func _moving(g: Node) -> bool:
	return not g.sea._at_rest()


func run() -> void:
	var file := FileAccess.open("user://settings.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"reduced_motion": true}))
	file.close()
	var g := await open_game()
	expect(g.motion.reduced_motion and g.sea.still, "the setting is read before the first board")
	expect(not _moving(g), "the pointer of board 1 stands still")
	var edge: int = g.solution.find(1)
	g._join(edge)
	expect(g.sea._planks[edge] == 1.0 and not _moving(g), "a bridge is there at once")
	solve_by_drawing(g)
	expect(g.is_solved() and not _moving(g), "so is the walk at the end")

	g.sheets.open_menu()
	var toggle := sheet_node(g, "ReduceMotionToggle") as BaseButton
	expect(toggle != null and toggle.button_pressed, "the switch shows the setting")
	toggle.button_pressed = false
	expect(not g.motion.reduced_motion and not g.sea.still, "the switch turns it off")
	expect(JSON.parse_string(FileAccess.get_file_as_string("user://settings.json"))["reduced_motion"] == false, "and that is saved")
	g.sheets.close_all()

	g.open_board(1)
	edge = g.solution.find(1)
	g._join(edge)
	expect(g.sea._planks[edge] < 1.0 and _moving(g), "now a bridge grows")
	var start := Time.get_ticks_msec()
	while _moving(g) and Time.get_ticks_msec() - start < 5000:
		await process_frame
	expect(g.sea._planks[edge] == 1.0 and not _moving(g), "and comes to rest")
	await close_game(g)
