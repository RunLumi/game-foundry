extends SceneTree
const I18n = preload("res://scripts/i18n.gd")
## Android's Back: it closes a sheet (the language list returns to the menu), and with none open
## saves the board and asks to quit. Godot must not quit by itself. (Back on the map of a large
## board: test_board_moves.gd.)
const SAVE := "user://mine_sweep_v1.json"
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	I18n.forced_device = "en"
	TranslationServer.set_locale("en")
	create_timer(60.0).timeout.connect(quit.bind(1))
	call_deferred("_run")


func _back(scene: Node) -> void:
	scene.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)


func _wipe() -> void:
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))


func _run() -> void:
	_wipe()
	expect(not bool(ProjectSettings.get_setting("application/config/quit_on_go_back")), "Godot does not quit on Back by itself")
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	for i in 4:
		await process_frame
	scene.sheets.open_help()
	_back(scene)
	expect(not scene.sheets.is_open(), "Back closes the help sheet")
	scene.sheets.open_menu()
	scene.sheets.open_languages()
	_back(scene)
	expect(scene.sheets.is_open() and scene.sheet_layer.find_child("LanguageButton", true, false) != null, "Back returns from the languages to the menu")
	_back(scene)
	expect(not scene.sheets.is_open(), "Back closes the menu")
	scene.qa_mode("mid")
	_wipe()
	_back(scene)
	expect(scene.read_data().get("level") == 0 and scene.read_data().has("game"), "Back with no sheet saves the board")
	# No await from here on: the engine has been asked to quit; this quit() sets the exit code.
	_wipe()
	print("test_back_button checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
