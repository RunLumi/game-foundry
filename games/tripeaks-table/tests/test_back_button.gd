extends SceneTree
## Android Back on the real scene: the help sheet, the language list, the menu and the deal-cleared
## sheet each close the way the player expects. With no sheet open Back would leave the game, so
## it is never sent here.
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(45.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: back watchdog")
		quit(1))
	call_deferred("_run")


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	await _settle(4)
	expect(not scene.sheets.is_open(), "no sheet at the start")
	scene.sheets.open_help()
	expect(scene.sheets.is_open() and scene.sheets.page == "help", "the help sheet is open")
	scene._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	expect(not scene.sheets.is_open(), "Back closes the help sheet")
	scene.sheets.open_menu()
	scene.sheets.open_languages()
	expect(scene.sheets.page == "language", "the language list is open")
	scene._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	expect(scene.sheets.is_open() and scene.sheets.page == "menu", "Back on the language list returns to the menu")
	scene._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	expect(not scene.sheets.is_open(), "Back from the menu closes it")
	# The deal-cleared sheet: Back closes it and the cleared table stays cleared.
	scene.qa_mode("win")
	await _settle(4)
	expect(scene.done and scene.sheets.is_open() and scene.sheets.page == "win", "a cleared deal opens its sheet")
	scene._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	expect(not scene.sheets.is_open() and scene.done, "Back closes the win sheet and keeps the deal cleared")
	# Golf: the same sheets.
	scene.change_game("golf")
	scene.sheets.open_help()
	scene._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	expect(not scene.sheets.is_open(), "in Golf too, Back closes the help sheet")
	scene.sheets.open_menu()
	scene.sheets.open_languages()
	scene._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	expect(scene.sheets.page == "menu", "in Golf, Back on the language list returns to the menu")
	scene._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	expect(not scene.sheets.is_open(), "in Golf, Back from the menu closes it")
	scene.queue_free()
	await _settle(2)
	print("test_back_button: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
