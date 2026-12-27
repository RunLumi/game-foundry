extends SceneTree
## Android Back on the real scene: the help sheet and the menu close, the shelf and the language list
## return to the menu, and the win sheet closes while the puzzle stays printed. With no sheet open
## Back would leave the game, so it is never sent here.

const Games = preload("res://scripts/games.gd")
const CLEAN_FILES := ["user://playtest_v1.json", "user://playtest_v1.json.tmp", "user://display.json",
	"user://feedback.json", "user://foundry_review_gate.json"]

var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _clean() -> void:
	for path in CLEAN_FILES:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _initialize() -> void:
	var watchdog := create_timer(90.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: back watchdog")
		quit(1))
	call_deferred("_run")


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


func _back(scene: Node) -> void:
	scene.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)


func _run() -> void:
	_clean()
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	await _settle(4)
	expect(not scene.sheets.is_open(), "no sheet at the start")

	# Help closes.
	scene.sheets.open_help()
	expect(scene.sheets.is_open() and scene.sheets.page == "help", "the help sheet is open")
	_back(scene)
	expect(not scene.sheets.is_open(), "Back closes the help sheet")

	# Menu closes.
	scene.sheets.open_menu()
	expect(scene.sheets.page == "menu", "the menu is open")
	_back(scene)
	expect(not scene.sheets.is_open(), "Back from the menu closes it")

	# The shelf returns to the menu, then closes.
	scene.sheets.open_menu()
	scene.sheets.open_shelf()
	expect(scene.sheets.page == "shelf", "the shelf is open")
	_back(scene)
	expect(scene.sheets.is_open() and scene.sheets.page == "menu", "Back on the shelf returns to the menu")
	_back(scene)
	expect(not scene.sheets.is_open(), "Back from the menu after the shelf closes it")

	# The language list returns to the menu, then closes.
	scene.sheets.open_menu()
	scene.sheets.open_languages()
	expect(scene.sheets.page == "language", "the language list is open")
	_back(scene)
	expect(scene.sheets.is_open() and scene.sheets.page == "menu", "Back on the language list returns to the menu")
	_back(scene)
	expect(not scene.sheets.is_open(), "Back from the menu after the languages closes it")

	# The shelf opened directly from the page also returns to the menu.
	scene.sheets.open_shelf()
	_back(scene)
	expect(scene.sheets.page == "menu", "Back on a shelf opened from the page returns to the menu")
	_back(scene)

	# The win sheet closes and the puzzle stays printed.
	scene.qa_mode("win")
	await _settle(4)
	expect(scene.done() and scene.sheets.is_open() and scene.sheets.page == "win", "a finished puzzle opens its win sheet")
	_back(scene)
	expect(not scene.sheets.is_open() and scene.done(), "Back closes the win sheet and keeps the puzzle printed")

	# Cryptograms: the same sheets.
	scene.change_game(Games.CRYPTOGRAM)
	scene.sheets.open_help()
	_back(scene)
	expect(not scene.sheets.is_open(), "in Cryptograms too, Back closes the help sheet")
	scene.sheets.open_menu()
	scene.sheets.open_languages()
	_back(scene)
	expect(scene.sheets.page == "menu", "in Cryptograms, Back on the language list returns to the menu")
	_back(scene)
	expect(not scene.sheets.is_open(), "in Cryptograms, Back from the menu closes it")

	scene.queue_free()
	await _settle(2)
	_clean()
	print("back button checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)
