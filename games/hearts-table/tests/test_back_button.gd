extends SceneTree
## Android Back on the real scene: with a sheet open, one step back (the language list returns to
## the menu, the review to the hand, every other sheet closes). Back with no sheet open would quit
## the game, so the test never sends it then.
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(90.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: back button watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in ["user://hearts_v1.json", "user://hearts_v1.json.tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _back(scene: Node) -> void:
	scene.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	expect(not bool(ProjectSettings.get_setting("application/config/quit_on_go_back")), "Godot does not quit on Back by itself")
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	for i in 3:
		await process_frame

	# Help: one step back closes it.
	scene.sheets.open_help()
	expect(scene.sheets.page == "help", "the help sheet is open")
	_back(scene)
	expect(scene.sheets.page == "" and not scene.sheets.is_open(), "Back closes the help sheet")

	# Menu: one step back closes it.
	scene.sheets.open_menu()
	expect(scene.sheets.page == "menu", "the menu is open")
	_back(scene)
	expect(scene.sheets.page == "", "Back closes the menu")

	# Language: one step back returns to the menu, then closes it.
	scene.sheets.open_menu()
	scene.sheets.open_languages()
	expect(scene.sheets.page == "language", "the language list is open")
	_back(scene)
	expect(scene.sheets.page == "menu", "Back on the language list returns to the menu")
	_back(scene)
	expect(scene.sheets.page == "", "Back on the menu then closes it")

	# Last trick.
	scene.qa_mode("last")
	expect(scene.sheets.page == "last", "the last trick sheet is open")
	_back(scene)
	expect(scene.sheets.page == "", "Back closes the last trick sheet")

	# Hand: the score of a finished hand.
	scene.qa_mode("hand")
	expect(scene.sheets.page == "hand", "the hand sheet is open")
	_back(scene)
	expect(scene.sheets.page == "", "Back closes the hand sheet")

	# Review: back to the hand, then closed.
	scene.qa_mode("review")
	expect(scene.sheets.page == "review", "the review is open")
	_back(scene)
	expect(scene.sheets.page == "hand", "Back on the review returns to the hand sheet")
	_back(scene)
	expect(scene.sheets.page == "", "Back on the hand sheet then closes it")

	# Win.
	scene.qa_mode("win")
	expect(scene.sheets.page == "win", "the win sheet is open")
	_back(scene)
	expect(scene.sheets.page == "", "Back closes the win sheet")

	expect(scene.is_inside_tree() and scene.sheet_layer.get_child_count() == 0, "the game is still running with no sheet drawn")
	scene.queue_free()
	await process_frame
	_clean()
	print("back button checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
