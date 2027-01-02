extends SceneTree
## Android's Back. Android 16 reports a Back key twice within a frame (a swipe or the button on
## the screen only once), and one press must never go back two steps or leave from an open sheet.
## Prints checks=N failures=M; exits 1 on any failure.

const Save = preload("res://scripts/save.gd")
const Display = preload("res://scripts/kit/display.gd")
var checks := 0
var failures := 0
var left := 0
var app


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(60.0).timeout.connect(func() -> void:
		push_error("back key test watchdog")
		quit(1))
	call_deferred("_run")


func _settle(frames: int = 4) -> void:
	for i in frames:
		await process_frame


func _clear() -> void:
	for f in ["user://notebook.json", "user://notebook.json.tmp", "user://foundry_review_gate.json"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	Display.clear_saved()


func _back_key(reports: int) -> void:
	for i in reports:
		app.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await _settle()


func _run() -> void:
	_clear()
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await _settle(6)
	app.quit_app = func() -> void: left += 1
	app.sheets.open_help()
	await _settle()
	await _back_key(2)
	expect(not app.sheets.is_open() and left == 0, "a Back key reported twice closes the help sheet and stays")
	app.sheets.open_settings()
	await _settle()
	await _back_key(1)
	expect(not app.sheets.is_open() and left == 0, "a Back reported once closes the settings")
	app.sheets.open_help()
	await _settle()
	app.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await process_frame
	await _back_key(1)
	expect(not app.sheets.is_open() and left == 0, "the second report may come one frame later")
	app.sheets.open_language()
	await _settle()
	await _back_key(2)
	expect(app.sheets.kind == "settings" and left == 0, "a Back key reported twice goes one step, languages to settings")
	await _back_key(2)
	expect(not app.sheets.is_open() and left == 0, "then one step to the grid")
	var board: Dictionary = app.corner.to_dict()
	await _back_key(2)
	expect(left == 1, "with no sheet open it leaves, once")
	expect(JSON.stringify(Save.read()["board"]) == JSON.stringify(JSON.parse_string(JSON.stringify(board))), "and the corner is saved first")
	app.queue_free()
	await _settle(3)
	_clear()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)
