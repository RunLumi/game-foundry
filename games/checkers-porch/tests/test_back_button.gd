extends SceneTree
## Android's Back and the menu's links: Back closes a sheet (the language list returns to the
## menu), and with none open saves the game and asks to quit.
const Save = preload("res://scripts/save.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(120.0).timeout.connect(quit.bind(1))  # watchdog
	call_deferred("_run")


func _settle(frames: int = 4) -> void:
	for i in frames:
		await process_frame


func _back(scene: Node) -> void:
	scene.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)


func _run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.PATH))
	root.size = Vector2i(375, 667)
	expect(not bool(ProjectSettings.get_setting("application/config/quit_on_go_back")), "Godot does not quit on Back by itself")
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await _settle()
	scene.open_help()
	expect(scene.sheets.page == "help", "the help sheet is open")
	_back(scene)
	expect(scene.sheets.page == "", "Back closes the help sheet")
	scene.open_menu(false)
	scene.sheets.open_languages()
	expect(scene.sheets.page == "language", "the language list is open")
	_back(scene)
	expect(scene.sheets.page == "menu", "Back returns to the menu")
	_back(scene)
	expect(scene.sheets.page == "", "Back closes the menu")
	scene.qa_mode("loss")
	expect(scene.sheets.page == "result", "the result card is open")
	_back(scene)
	expect(scene.sheets.page == "" and scene.over, "Back closes the result card, the game stays over")
	var opened: Array = []
	scene.sheets.open_url = func(u: String) -> void: opened.append(u)
	scene.open_menu(false)
	for n in ["PrivacyButton", "SupportButton"]:
		(scene.sheet_layer.find_child(n, true, false) as Button).pressed.emit()
	expect(opened == ["https://runlumi.app/games/privacy/", "https://runlumi.app/games/checkers-porch/"], "the links open their pages (%s)" % str(opened))
	scene.sheets.close_all()
	scene.qa_reset(3)
	scene.qa_play_moves(6)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.PATH))
	_back(scene)
	expect(Save.read().get("history", []).size() == scene.history.size(), "Back with no sheet saves the game")
	# No await from here on: the engine has been asked to quit; this quit() sets the exit code.
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.PATH))
	print("test_back_button checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
