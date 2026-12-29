extends SceneTree
## Android Back on the real scene: with a sheet open, one step back (the language list returns to the
## menu, every other sheet closes). With no sheet open, Back saves the game to user://playtest_v1.json
## and asks the engine to quit. The quit request is made last, after the save is checked, and the
## exit code is set by this test's own quit(), so the test never ends early. The Privacy and Support
## buttons open their pages through sheets.open_url.
const PRIVACY_URL := "https://runlumi.app/games/privacy/"
const SUPPORT_URL := "https://runlumi.app/games/cribbage-table/"
const SAVE := "user://playtest_v1.json"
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
	for p in [SAVE, SAVE + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _back(scene: Node) -> void:
	scene.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)


func _press(scene: Node, node_name: String) -> void:
	var b: Node = scene.find_child(node_name, true, false)
	expect(b != null, "the menu has %s" % node_name)
	if b != null:
		b.pressed.emit()


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	expect(not bool(ProjectSettings.get_setting("application/config/quit_on_go_back")), "Godot does not quit on Back by itself")
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.reduced_motion = true
	scene.motion.reduced_motion = true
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

	# Last hand, and the end of a match.
	scene.qa_mode("last")
	expect(scene.sheets.page == "last", "the last hand sheet is open")
	_back(scene)
	expect(scene.sheets.page == "", "Back closes the last hand sheet")
	scene.qa_mode("win")
	expect(scene.sheets.page == "win", "the win sheet is open")
	_back(scene)
	expect(scene.sheets.page == "", "Back closes the win sheet")

	# Privacy and Support open their pages through the sheets' open_url.
	var opened: Array = []
	scene.sheets.open_url = func(u: String) -> void: opened.append(u)
	scene.sheets.open_menu()
	_press(scene, "PrivacyButton")
	_press(scene, "SupportButton")
	expect(opened == [PRIVACY_URL, SUPPORT_URL], "Privacy and Support open their pages (%s)" % str(opened))
	scene.sheets.close_sheets()

	# With no sheet open, Back saves the game and asks to quit. The save is checked here; the quit
	# request is the last thing this test does before its own quit().
	_clean()
	scene.scores = [37, 22]
	scene.before = [30, 22]
	scene.dealer = 1
	expect(not scene.sheets.is_open(), "no sheet is open for the save check")
	_back(scene)
	var saved: Dictionary = {}
	if FileAccess.file_exists(SAVE):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
		if parsed is Dictionary and parsed.get("state") is Dictionary:
			saved = parsed["state"]
	expect(FileAccess.file_exists(SAVE), "Back with no sheet saves the game")
	var sc: Array = saved.get("scores", [])  # JSON numbers come back as floats
	expect(sc.size() == 2 and int(sc[0]) == 37 and int(sc[1]) == 22, "the saved scores are the ones on the table (%s)" % str(sc))
	expect(int(saved.get("dealer", -1)) == 1, "the saved dealer is the one on the table")
	expect(scene.is_inside_tree(), "the scene is still in the tree until the engine quits")

	# No await from here on: the engine has been asked to quit, and this quit() sets the exit code.
	scene.queue_free()
	_clean()
	print("test_back_button checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
