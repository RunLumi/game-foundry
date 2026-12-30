extends SceneTree
## Android Back on the real scene: help, menu and result close; the dice count and the language
## list return to the menu. With no sheet open Back would leave the game, so it is not sent then.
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
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in ["user://backgammon_v1.json", "user://backgammon_v1.json.tmp", "user://foundry_review_gate.json"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var g: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	await _settle(4)
	expect(ProjectSettings.get_setting("application/config/quit_on_go_back") == false, "the system does not close the game by itself")
	expect(not g.sheets.is_open(), "no sheet at the start")
	g.sheets.open_help()
	expect(g.sheets.page == "help", "help is open")
	g._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	expect(not g.sheets.is_open(), "Back closes help")
	for list in ["open_dice", "open_language"]:
		g.sheets.open_menu()
		g.sheets.call(list)
		await _settle()
		g._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		expect(g.sheets.page == "menu", "Back returns from %s to the menu" % list)
		g._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		expect(not g.sheets.is_open(), "and closes the menu")
	g.qa_mode("lost")
	await _settle(4)
	expect(g.sheets.page == "result", "the result is open")
	g._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	expect(not g.sheets.is_open() and g.st["phase"] == "over", "Back closes the result, the finished board stays")
	g.sheets.open_menu()
	expect(g.sheets.is_open(), "from the finished board the menu opens")
	g.queue_free()
	await _settle(2)
	_clean()
	print("test_back_button: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
