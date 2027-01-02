extends SceneTree
## What the screen tests share: counting checks, a clean save folder, the real scene at a given
## window size, the list of screens to visit, and hands that drive the table the way a finger
## does (through the cards' and buttons' own signals, never through bout.gd directly).
## A test extends this file and writes run().
const Ledger = preload("res://scripts/ledger.gd")
const Display = preload("res://scripts/kit/display.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Rules = preload("res://scripts/rules.gd")

## Every screen of the game. Each name is a main.qa_mode() state; "wipe" is reached from home.
const SCREENS := ["coach", "mid", "marriage", "closed", "result", "home", "wipe", "settings", "languages", "pack", "tally", "help"]

var checks := 0
var failures := 0
var label := "test"
## Seconds a test may run. A test may set this at the start of run(): the watchdog reads it
## every second, so a value set there applies (it did not when the timer was made beforehand).
var watchdog_s := 120.0
## Errors the engine itself reported while the test ran (a freed node handed to a callback, a
## bad call, a script error). Failed expectations are not in this list. Every screen test fails
## when it is not empty.
var engine_errors: Array[String] = []
var _catch: Catch
var _started_ms := 0


class Catch extends Logger:
	var seen: Array[String] = []
	var lock := Mutex.new()

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array) -> void:
		# 0 an engine error, 2 a script error; warnings and shader messages are left out.
		if error_type != 0 and error_type != 2:
			return
		var text := rationale if rationale != "" else code
		if text.begins_with("FAIL:"):
			return
		lock.lock()
		seen.append("%s (%s:%d)" % [text, file.get_file(), line])
		lock.unlock()

	func take() -> Array[String]:
		lock.lock()
		var out := seen.duplicate()
		seen.clear()
		lock.unlock()
		return out


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	_catch = Catch.new()
	OS.add_logger(_catch)
	_started_ms = Time.get_ticks_msec()
	_watch()
	_start.call_deferred()


## Seconds the test may still run, by the watchdog_s that holds now.
func watchdog_left() -> float:
	return watchdog_s - (Time.get_ticks_msec() - _started_ms) / 1000.0


## Looks once a second whether the test has run longer than watchdog_s allows now.
func _watch() -> void:
	if watchdog_left() <= 0.0:
		push_error("FAIL: %s watchdog after %d s" % [label, int(watchdog_s)])
		print("%s checks=%d failures=%d" % [label, checks, failures + 1])
		quit(1)
		return
	create_timer(1.0).timeout.connect(_watch)


## The engine errors since the last call (and since the start of the test).
func errors_so_far() -> Array[String]:
	engine_errors.append_array(_catch.take())
	return engine_errors


func _start() -> void:
	@warning_ignore("redundant_await")
	await run()
	await process_frame
	var reported := errors_so_far()
	expect(reported.is_empty(), "the engine reported no error during the test (%d): %s" % [reported.size(), " | ".join(reported.slice(0, 4))])
	print("%s checks=%d failures=%d" % [label, checks, failures])
	quit(1 if failures > 0 else 0)


func run() -> void:
	pass


func settle(frames: int = 3) -> void:
	for i in frames:
		await process_frame


## Removes everything the game keeps between launches.
func fresh() -> void:
	Ledger.wipe()
	Display.clear_saved()
	Feedback.sound_on = true
	Feedback.haptics_on = true
	for path in ["user://feedback.json", "user://foundry_review_gate.json", "user://foundry_review_gate.json.tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	TranslationServer.set_locale("en")


## The real scene, as at a launch, with the table set to show results at once.
func launch(window: Vector2i = Vector2i(390, 844)) -> Node:
	root.size = window
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await settle(4)
	main.pace = 0.0
	main.table.flush()
	await settle(1)
	return main


func quit_scene(main: Node) -> void:
	main.queue_free()
	await settle(2)


func visit(main: Node, screen: String) -> void:
	if screen == "wipe":
		main.qa_mode("home")
		main.ask_new_bummerl()
	else:
		main.qa_mode(screen)
	await settle(3)


func canvas(main: Node) -> Vector2:
	return main.get_viewport().get_visible_rect().size


func shown(main: Node, type: String = "Control") -> Array:
	var out: Array = []
	for node in main.find_children("*", type, true, false):
		if (node as Control).is_visible_in_tree():
			out.append(node)
	return out


## Buttons a finger could press now.
func pressable(main: Node) -> Array:
	var out: Array = []
	for node in main.find_children("*", "BaseButton", true, false):
		var b := node as BaseButton
		if b.is_visible_in_tree() and not b.disabled and b.mouse_filter != Control.MOUSE_FILTER_IGNORE:
			out.append(b)
	return out


func describe(c: Control) -> String:
	var text := str(c.get("text")) if c.get("text") != null else ""
	return "%s %s \"%s\"" % [c.get_class(), c.name, text.left(24)]


func inside_scroll(c: Control) -> bool:
	var p := c.get_parent()
	while p != null:
		if p is ScrollContainer:
			return true
		p = p.get_parent()
	return false


# --- a finger at the table -----------------------------------------------------------------

func tap_card(main: Node, card: int) -> void:
	main.table.cards[card].pressed.emit()


## Plays `card` the way the player does: a tap to lift, a tap to play.
func play_card(main: Node, card: int) -> void:
	tap_card(main, card)
	if not main.settings["single_tap"]:
		tap_card(main, card)


## One move of the player, chosen by `pick` (a Callable taking main and returning an action),
## carried out with taps. Returns false when the tap did not change the hand.
func move(main: Node, action: Dictionary) -> bool:
	var t: Control = main.table
	var before: String = JSON.stringify(main.bout.hand)
	match str(action["type"]):
		"play":
			play_card(main, int(action["card"]))
		"marriage":
			(t.actions.get_node("Marriage%d" % int(action["suit"])) as Button).pressed.emit()
			if bool(action.get("claim", false)):
				(t.actions.get_node("ClaimButton") as Button).pressed.emit()
			if t.lifted != int(action["card"]):
				tap_card(main, int(action["card"]))
			tap_card(main, int(action["card"]))
		"exchange":
			(t.actions.get_node("SwapButton") as Button).pressed.emit()
		"close":
			(t.actions.get_node("CloseButton") as Button).pressed.emit()
			(t.actions.get_node("ConfirmYes") as Button).pressed.emit()
		"claim":
			(t.actions.get_node("ClaimButton") as Button).pressed.emit()
			(t.actions.get_node("ConfirmYes") as Button).pressed.emit()
	t.flush()
	return JSON.stringify(main.bout.hand) != before


## Plays the hand on the table to its end with the hint's moves. Returns the number of moves.
func play_hand_out(main: Node, limit: int = 60) -> int:
	var n := 0
	while main.bout.my_turn() and n < limit:
		var h: Dictionary = main.bout.hint()
		if not move(main, h["action"]):
			expect(false, "the hinted move %s changes the hand" % str(h["action"]))
			break
		n += 1
	return n
