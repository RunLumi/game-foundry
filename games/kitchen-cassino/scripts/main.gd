extends Control
## Kitchen Table Cassino. This node holds the oilcloth, the game (scripts/game.gd) and one
## place at a time: the table (home), a hand, the receipt, the opened pack or the score pad.
## The drawer (settings) and the recipe card (help) lie over whatever is there.

const Tokens = preload("res://scripts/theme.gd")
const I18n = preload("res://scripts/i18n.gd")
const Game = preload("res://scripts/game.gd")
const Cloth = preload("res://scripts/cloth.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")
const Telemetry = preload("res://scripts/telemetry/telemetry.gd")
const Home = preload("res://scripts/kitchen_home.gd")
const Play = preload("res://scripts/kitchen_play.gd")
const Receipt = preload("res://scripts/receipt.gd")
const OpenPack = preload("res://scripts/opened_pack.gd")
const ScorePad = preload("res://scripts/score_pad.gd")
const RecipeCard = preload("res://scripts/recipe_card.gd")
const Drawer = preload("res://scripts/drawer.gd")
const QaStates = preload("res://scripts/qa_states.gd")

## The release number a review request is tied to (the build number).
const RELEASE := 1
## How long presses are dropped after something new appears under the finger, and the most one
## frame may count towards it.
const HOLD_MS := 450.0
const FRAME_MS := 50.0

var game := Game.new()
## Tests and captures: no waiting and no motion.
var instant := false
## Captures and layout tests: the computer does not take its turn, so the picture holds still.
var frozen := false
var stage: Control
var screen: Control
var screen_name := ""
var overlay: Control
## {"reason", "action", "cards", "seed", "at"} of the last hint asked for, or {}.
var last_hint := {}
var review := ReviewBridge.new()
## {"area", "frames", "left"}: places where presses are dropped for a moment.
var _holds: Array = []
var quit_app: Callable  # replaced by tests, so no test really quits
var _back_frame := -9


func _ready() -> void:
	quit_app = get_tree().quit
	set_process(false)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(Cloth.new())
	stage = Control.new()
	stage.name = "Stage"
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stage)
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	SafeArea.attach(stage)
	game.load_saved()
	apply_settings()
	review.load_state()
	show_home()


func apply_settings() -> void:
	Tokens.large = bool(game.settings["large"])
	I18n.apply(String(game.settings["lang"]))
	# A script this phone cannot draw would leave blank buttons: fall back to English.
	if not I18n.attach_fallbacks(Tokens.fonts()):
		I18n.apply("en")
		I18n.attach_fallbacks(Tokens.fonts())
	# The table is laid out by hand and keeps its seats in every language; the pages of text
	# (receipt, score pad, recipe card) mirror themselves for right-to-left languages.
	layout_direction = Control.LAYOUT_DIRECTION_LTR


## True when nothing should move: the player's choice, a test or a capture.
func still() -> bool:
	return instant or bool(game.settings["calm"])


func sound(kind: String) -> void:
	Feedback.play(kind, self)


# ---- taps ---------------------------------------------------------------------------------------

## The second tap of a double tap must not land on whatever the first one brought up: after a
## screen changes, a sheet opens or shuts, or a move button appears, presses there are dropped
## for a moment. `area` is in canvas units; none means the whole screen. The moment is counted
## in frames' time, not by a tween, so it holds with "Less motion" too. It starts once what
## appeared has been drawn, and a slow frame counts for little, so a busy phone holds longer
## rather than letting a waiting tap through.
func hold(area: Rect2 = Rect2()) -> void:
	_holds.append({"area": area, "frames": 2, "left": HOLD_MS})
	set_process(true)


## True while a press at `at` would be dropped.
func held(at: Vector2) -> bool:
	return _holds.any(func(h: Dictionary) -> bool:
		return (h["area"] as Rect2).size == Vector2.ZERO or (h["area"] as Rect2).has_point(at))


func _process(delta: float) -> void:
	for h in _holds:
		if h["frames"] > 0:
			h["frames"] -= 1
		else:
			h["left"] -= minf(delta * 1000.0, FRAME_MS)
	_holds = _holds.filter(func(h: Dictionary) -> bool: return h["left"] > 0.0)
	if _holds.is_empty():
		set_process(false)


func _input(event: InputEvent) -> void:
	if _holds.is_empty() or not (event is InputEventMouseButton or event is InputEventScreenTouch) or not event.is_pressed():
		return
	if held(event.position):
		get_viewport().set_input_as_handled()


# ---- where we are -------------------------------------------------------------------------------

func _show(node: Control, place_name: String) -> void:
	close_overlay()
	if screen != null:
		stage.remove_child(screen)
		screen.queue_free()
	screen = node
	screen_name = place_name
	screen.name = place_name.capitalize()
	stage.add_child(screen)
	hold()


func show_home() -> void:
	_show(Home.new(self), "home")


func show_play() -> void:
	if game.hand.is_empty():
		show_home()
		return
	_show(Play.new(self), "play")


func show_receipt(print_slowly: bool = false) -> void:
	if not game.hand_over():
		show_play()
		return
	_show(Receipt.new(self, print_slowly and not still()), "receipt")
	if not game.seen:
		game.seen = true
		game.save()


func show_pack() -> void:
	if not game.hand_over():
		return
	track("feature_used", {"feature": "opened_pack"})
	_show(OpenPack.new(self), "pack")


func show_pad() -> void:
	_show(ScorePad.new(self), "pad")


func _lay_over(node: Control) -> void:
	close_overlay()
	overlay = node
	stage.add_child(node)
	hold()


func open_recipe(face: int = 0) -> void:
	var card := RecipeCard.new(self, face)
	card.name = "RecipeCard"
	_lay_over(card)


func open_drawer() -> void:
	var drawer := Drawer.new(self)
	drawer.name = "Drawer"
	_lay_over(drawer)


func close_overlay() -> void:
	if overlay == null:
		return
	var was := overlay
	overlay = null
	stage.remove_child(was)
	was.queue_free()
	hold()
	if screen != null and screen.has_method("resumed"):
		screen.resumed()


# ---- the game ----------------------------------------------------------------------------------

## Deals a hand: the first of a new game, or the next one.
func deal(new_game: bool, hand_seed: int = -1) -> void:
	last_hint = {}
	if new_game:
		game.new_game(hand_seed)
	else:
		game.deal_hand(hand_seed)
	track("level_start", {"level": game.level() + 1})
	show_play()


## The deck on the home table: carry on, show the receipt still owed, or deal.
func pick_up() -> void:
	if game.in_hand():
		show_play()
	elif game.hand_over() and not game.seen:
		show_receipt()
	elif game.game_open():
		deal(false)
	else:
		deal(true)


## Called once when the last card of a hand has been played.
func hand_finished() -> void:
	if game.finish():
		var total: Array = game.score()["total"]
		var result := "win" if total[0] > total[1] else ("loss" if total[0] < total[1] else "tie")
		var seconds := clampi(int(Time.get_unix_time_from_system()) - game.started, 0, 86400)
		track("level_complete", {"level": game.level() + 1, "result": result, "duration_seconds": seconds})
		review.record_completion(game.completed)


## Only from the receipt, once it has finished printing and the player is looking at it.
func maybe_review() -> void:
	if screen_name == "receipt" and overlay == null and not instant:
		review.maybe_request_review(RELEASE, true)


func track(event: String, props: Dictionary = {}) -> void:
	var telemetry := Telemetry.instance()
	if telemetry != null:
		telemetry.track(event, props)


# ---- back --------------------------------------------------------------------------------------

func go_back() -> void:
	if overlay != null:
		close_overlay()
	elif screen_name == "pack":
		show_receipt()
	elif screen_name != "home":
		show_home()
	elif screen.has_method("dismiss") and screen.dismiss():
		pass
	else:
		quit_app.call()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		# Android 16 reports a Back key twice within a frame (a swipe or the button on the screen
		# only once): the second report is the same press.
		var again := Engine.get_process_frames() - _back_frame <= 1
		_back_frame = Engine.get_process_frames()
		if not again:
			go_back()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and (overlay != null or screen_name != "home"):
		go_back()
		get_viewport().set_input_as_handled()


## Screen captures (tools/qa_shot.gd).
func qa_mode(mode: String) -> void:
	QaStates.show(self, mode)
