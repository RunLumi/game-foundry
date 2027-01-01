extends SceneTree
## Android Back on the real scene: the help sheet closes; the menu closes; the language list returns
## to the menu and then closes; the books closes. With no sheet open Back would leave the game, so it
## is never sent here.
const WRITTEN := ["user://nonogram_canvas_v1.json", "user://nonogram_canvas_v1.json.tmp", "user://hints.json",
	"user://daily.json", "user://days.json", "user://milestones.json", "user://display.json",
	"user://settings.json", "user://feedback.json", "user://foundry_review_gate.json"]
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
	for p in WRITTEN:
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
	scene.sheets.open_pictures()
	expect(scene.sheets.is_open() and scene.sheets.page == "pictures", "the books is open")
	scene._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	expect(not scene.sheets.is_open(), "Back closes the books")
	scene.sheets.open_shelf(2)
	scene._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	expect(scene.sheets.page == "pictures", "Back in a book returns to the books")
	scene.sheets.close_all()
	scene.open_tile("2026-12-24")
	scene._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	expect(not scene.on_tile(), "Back on today's board returns to the books' board")
	scene.sheets.open_menu()
	scene.sheets.open_pictures()
	scene._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	expect(not scene.sheets.is_open(), "Back from the books opened by the menu closes the sheet (no nested return)")
	# close_all() and back() leave no sheet open whatever is open.
	scene.sheets.open_menu()
	scene.sheets.open_help()
	scene.sheets.back()
	expect(not scene.sheets.is_open(), "back() from help closes the help sheet back to play")
	scene.sheets.open_menu()
	scene.sheets.close_all()
	expect(not scene.sheets.is_open(), "close_all() closes every sheet")
	scene.queue_free()
	await _settle(2)
	_clean()
	print("test_back_button: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
