extends SceneTree
## What the screen tests share: counting checks, a clean save folder, the real scene, and a
## listener for engine errors (a bad polygon or a freed node would otherwise pass unnoticed).

const Keeper = preload("res://scripts/keeper.gd")
const Display = preload("res://scripts/kit/display.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const I18n = preload("res://scripts/i18n.gd")
const Tokens = preload("res://scripts/theme.gd")
const Rules = preload("res://scripts/rules.gd")
const QaStates = preload("res://scripts/qa_states.gd")

const PHONE := Vector2i(375, 667)
const LARGE_PHONE := Vector2i(414, 896)
const SMALL_PHONE := Vector2i(320, 568)


class Listener extends Logger:
	var errors: Array[String] = []

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor: bool,
			_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
		var said := rationale if rationale != "" else code
		if not said.begins_with("FAIL"):
			errors.append("%s (%s:%d %s)" % [said, file, line, function])


var checks := 0
var failures := 0
var app: Control
var listener := Listener.new()


func expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + label)


func _initialize() -> void:
	var watchdog := create_timer(watchdog_seconds())
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: watchdog")
		quit(1))
	OS.add_logger(listener)
	call_deferred("_main")


func watchdog_seconds() -> float:
	return 240.0


func _main() -> void:
	await run()
	expect(listener.errors.is_empty(), "the engine reported no errors: %s" % "; ".join(listener.errors.slice(0, 4)))
	OS.remove_logger(listener)
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


## Override with the test itself.
func run() -> void:
	pass


func settle(frames: int = 3) -> void:
	for i in frames:
		await process_frame


## Removes everything the game keeps, as on a first install.
func fresh_save() -> void:
	Keeper.clear()
	for path in ["user://display.json", "user://feedback.json", "user://foundry_review_gate.json", "user://foundry_telemetry.json"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## The real scene at a canvas of exactly `size` (the window's own stretch is switched off).
func boot(size: Vector2i = PHONE, instant: bool = true) -> Control:
	if app != null and is_instance_valid(app):
		# The shared safe-area helper stays wired to the window; a test that throws a scene away
		# takes the wire off first (the game itself never does).
		for wire in root.size_changed.get_connections():
			if (wire["callable"] as Callable).get_bound_arguments().has(app.stage):
				root.size_changed.disconnect(wire["callable"])
		app.free()
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = size
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	app.instant = instant
	await settle(4)
	return app


func find(name: String) -> Node:
	return app.find_child(name, true, false)


## Presses the button called `name`, the way a tap does. False when there is none.
func press(name: String) -> bool:
	var node := find(name) as BaseButton
	if node == null or not node.is_visible_in_tree() or node.disabled:
		expect(false, "there is a button to press called %s (on %s)" % [name, app.screen_name])
		return false
	# A switch is flipped; anything else is pressed.
	if node.toggle_mode:
		node.button_pressed = not node.button_pressed
	else:
		node.pressed.emit()
	await settle(3)
	return true


func visible_buttons() -> Array:
	var out: Array = []
	for node in app.find_children("*", "BaseButton", true, false):
		var b := node as BaseButton
		if b.is_visible_in_tree() and not b.disabled and b.mouse_filter != Control.MOUSE_FILTER_IGNORE:
			out.append(b)
	return out


## Every control that shows words, with the words.
func worded() -> Array:
	var out: Array = []
	for node in app.find_children("*", "Control", true, false):
		var c := node as Control
		if not c.is_visible_in_tree() or not (c is Label or c is Button):
			continue
		var text := str(c.get("text"))
		if not text.strip_edges().is_empty():
			out.append([c, text])
	return out


## The first hand card whose selection offers a move, with that selection made on screen.
## Returns false when the turn has no such card.
func take_a_turn(choose: int = 0) -> bool:
	var hand: Array = app.game.hand["hands"][0]
	for i in hand.size():
		var card := int(hand[(i + choose) % hand.size()])
		await press("Hand_%d" % card)
		if not app.screen.actions().is_empty():
			return await press("Act0")
		await press("Hand_%d" % card)
	# Every card alone does nothing only for a builder: play any legal move through its cards.
	var action: Dictionary = Rules.legal_actions(app.game.hand)[0]
	await press("Hand_%d" % action["card"])
	for c in app.screen.sel_loose.duplicate():
		await press("Table_%d" % c)
	for id in app.screen.sel_builds.duplicate():
		await press("Build_%d" % id)
	for c in action.get("loose", []):
		await press("Table_%d" % c)
	for id in action.get("builds", []):
		await press("Build_%d" % id)
	if action["type"] == "build" and int(action["onto"]) >= 0:
		await press("Build_%d" % action["onto"])
	var offered: Array = app.screen.actions()
	for i in offered.size():
		if offered[i] == action:
			return await press("Act%d" % i)
	return false


## Walks the screens every test looks at, calling `look` with a name on each.
func tour(look: Callable) -> void:
	var picture: Dictionary = app.game.settings.duplicate()
	app.frozen = false
	app.show_home()
	await settle(4)
	await look.call("home, first run")
	app.open_drawer()
	await settle(4)
	await look.call("drawer")
	app.close_overlay()
	app.show_pad()
	await settle(4)
	await look.call("pad, no game")
	app.deal(true, 20270102)
	app.game.settings["coach"] = 0
	app.screen.rebuild()
	await settle(4)
	await look.call("a new deal with the coach")
	app.frozen = true
	var hand: Array = app.game.hand["hands"][0]
	app.screen.pick(int(hand[0]))
	await settle(3)
	await look.call("a card picked up")
	app.screen.message = I18n.t("Tap one of your cards first.")
	app.screen.refresh()
	await settle(3)
	await look.call("a line on the slip")
	app.game.settings["coach"] = 3
	app.screen.sel = -1
	app.screen.message = ""
	app.screen.hint()
	await settle(3)
	await look.call("a hint")
	for face in 6:
		app.open_recipe(face)
		await settle(4)
		await look.call("recipe face %d" % face)
	app.close_overlay()
	app.screen.move = {}
	app.show_home()
	await settle(4)
	await look.call("home with a hand in progress")
	var other := (int(app.game.level()) + 1) % 3
	app.screen.ask_new_game(other)
	await settle(3)
	await look.call("the new game note")
	app.screen.dismiss()
	QaStates._finished_hand(app.game, 1)
	app.game.settings = picture.duplicate()
	app.show_receipt()
	await settle(5)
	await look.call("receipt")
	app.screen.toggle_line(0)
	await settle(3)
	await look.call("receipt with a line open")
	app.show_pack()
	await settle(5)
	await look.call("opened pack")
	app.show_pad()
	await settle(4)
	await look.call("pad")
	app.show_home()
	await settle(4)
	await look.call("home after a hand")
