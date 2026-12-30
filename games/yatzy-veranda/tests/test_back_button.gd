extends SceneTree
## Android Back on the real scene: the help sheet closes, the menu closes, the language list returns
## to the menu and then closes, the zero-score confirmation and the result sheet close. With no sheet
## open Back would leave the game, so it is never sent here.
const SAVE := "user://playtest_v1.json"
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(90.0).timeout.connect(func() -> void:
		push_error("FAIL: back watchdog")
		_clean()
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in [SAVE, SAVE + ".tmp", "user://foundry_review_gate.json"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await _settle(4)
	expect(not scene.sheets.is_open(), "no sheet at the start")
	scene.sheets.open_help()
	expect(scene.sheets.is_open() and scene.sheets.page == "help", "the help sheet is open")
	scene._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	expect(not scene.sheets.is_open(), "Back closes the help sheet")
	scene.sheets.open_menu()
	scene.sheets.open_language()
	expect(scene.sheets.page == "language", "the language list is open")
	scene._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	expect(scene.sheets.is_open() and scene.sheets.page == "menu", "Back on the language list returns to the menu")
	scene._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	expect(not scene.sheets.is_open(), "Back from the menu closes it")
	# The zero-score confirmation: Back closes it and the box stays unscored.
	scene.sheets.confirm_zero("ones")
	expect(scene.sheets.is_open() and scene.sheets.page == "zero", "the zero confirmation is open")
	scene._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	expect(not scene.sheets.is_open(), "Back closes the zero confirmation")
	# The result sheet: Back closes it.
	scene.qa_mode("win")
	await _settle(4)
	expect(scene.sheets.is_open() and scene.sheets.page == "result", "the result sheet is open")
	scene._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	expect(not scene.sheets.is_open(), "Back closes the result sheet")
	scene.queue_free()
	await _settle(2)
	_clean()
	print("test_back_button: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
