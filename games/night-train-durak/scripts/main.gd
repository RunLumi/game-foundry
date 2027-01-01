extends Control
## Night Train Durak: flow. The hand in `game` is always the true state. A computer player's
## move is chosen at once (Ai.choose on what that seat may know) and only then played back on
## the screen, one move at a time; nothing waits for an animation, and a tap during playback
## simply shows the end of it. Headless runs play back with no delay at all.
const Pal = preload("res://scripts/palette.gd")
const Rules = preload("res://scripts/rules.gd")
const Ai = preload("res://scripts/ai.gd")
const Save = preload("res://scripts/save.gd")
const Words = preload("res://scripts/words.gd")
const I18n = preload("res://scripts/i18n.gd")
const Fonts = preload("res://scripts/fonts.gd")
const Ui = preload("res://scripts/ui.gd")
const Stage = preload("res://scripts/stage.gd")
const Nudges = preload("res://scripts/nudges.gd")
const Qa = preload("res://scripts/qa.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")
const PAGES := {
	"ticket": preload("res://scripts/ticket_page.gd"), "help": preload("res://scripts/help_page.gd"),
	"punched": preload("res://scripts/punched_page.gd"), "arrival": preload("res://scripts/arrival_page.gd"),
}

## The store build number: rises with version/code and application/version in export_presets.cfg.
const RELEASE := 1
const COACH_ATTACK := 1
const COACH_DEFEND := 2
const COACH_SWEEP := 4

var data: Dictionary = {}
var game: Dictionary = {}
var scroll: ScrollContainer
var page: VBoxContainer
var stage: Control
var pages := {}
var motion := Motion.new()
var nudges := Nudges.new()
var review := ReviewBridge.new()
var open_url: Callable = Ui.open
var picked := -1
var hint_card := -1
var peek := false
var flash := ""              # a refusal or a hint's sentence, shown until the next move
var _frames: Array = []      # moments still to be played back
var _timer: Timer
var _arrival_due := true
var _headless := DisplayServer.get_name() == "headless"


func _ready() -> void:
	Feedback.load_settings()
	Display.load_settings()
	data = Save.read()
	_apply_language()
	_build()
	motion.owner = self
	motion.reduced_motion = data["reduce_motion"]
	nudges.restore(data["nudge"])
	nudges.scheduler.set_in_session(true)
	nudges.scheduler.record_app_open()
	review.load_state()
	if (data["game"] as Dictionary).is_empty():
		_deal()
	else:
		game = data["game"]
		_arrival_due = game["phase"] != "over"
		if game["phase"] != "over" and int(game["turn"]) != 0:
			_run_others()
			_after()
	_frames.clear()
	_show_now()
	Display.watch(self)


func _build() -> void:
	var back := ColorRect.new()
	back.color = Pal.LEATHER_DARK
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(back)
	scroll = ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	page = VBoxContainer.new()
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(page)
	stage = Stage.new()
	stage.custom_minimum_size = Vector2(0, 584)
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(stage)
	SafeArea.attach(scroll)
	stage.hand.card_tapped.connect(tap_card)
	stage.table.place_tapped.connect(tap_place)
	stage.table.transfer_tapped.connect(tap_transfer)
	stage.table.discard_tapped.connect(func() -> void: open_page("punched", stage.table.discard))
	stage.main_btn.pressed.connect(tap_main)
	stage.hint_btn.pressed.connect(tap_hint)
	stage.last_btn.pressed.connect(tap_last)
	stage.got_it.pressed.connect(func() -> void:
		_learn(Save.COACH_DONE)
		_show_now())
	stage.help_btn.pressed.connect(func() -> void: open_page("help", stage.help_btn))
	stage.menu_btn.pressed.connect(func() -> void: open_page("ticket", stage.menu_btn))
	for key in PAGES:
		var p: Control = PAGES[key].new()
		add_child(p)
		p.setup(self)
		SafeArea.attach(p.scroll)
		pages[key] = p
	_timer = Timer.new()
	_timer.one_shot = true
	_timer.timeout.connect(_step)
	add_child(_timer)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED:
			nudges.scheduler.set_in_session(false)
			nudges.offer(game, data.get("stats", {}), ReviewBridge.local_day_ordinal())
			_save()
		NOTIFICATION_APPLICATION_RESUMED:
			nudges.scheduler.set_in_session(true)
			nudges.scheduler.record_app_open()
		NOTIFICATION_WM_GO_BACK_REQUEST:
			for key in pages:
				if (pages[key] as Control).visible:
					pages[key].close()
					return


# ---- dealing ------------------------------------------------------------------------------

## The first hand ever is a fixed two-player deal in which the player leads and the first
## card can be beaten, so all three coach steps can happen.
static func first_seed() -> int:
	var opts := {"transfer": false, "neighbours_only": false, "first_five": true}
	for candidate in range(1, 400):
		var s: Dictionary = Rules.new_hand(2, candidate, opts)
		if int(s["turn"]) != 0:
			continue
		var mine: Array = Rules.sort_hand(s["hands"][0], s["trump"])
		var low: int = mine[0]
		if Rules.suit_of(low) == int(s["trump"]):
			continue
		for theirs: int in s["hands"][1]:
			if Rules.suit_of(theirs) == Rules.suit_of(low) and Rules.beats(theirs, low, s["trump"]):
				return candidate
	return 1


func _hand_seed() -> int:
	if int(data["journey"]) == 0 and int(data["hand_no"]) == 1:
		return first_seed()
	return absi(hash([int(data["journey"]), int(data["hand_no"])])) % 2147483647


func _deal() -> void:
	data["hand_no"] = int(data["hand_no"]) + 1
	var n: int = data["players"]
	var fool: int = data["last_fool"]
	if int(data["journey"]) == 0 and int(data["hand_no"]) == 1:
		n = 2
		data["players"] = 2
	game = Rules.new_hand(n, _hand_seed(), data["opts"], -1, fool if fool >= 0 and fool < n else -1)
	data["scored"] = false
	data["hint"] = {}
	picked = -1
	hint_card = -1
	peek = false
	flash = ""
	_frames.clear()
	_track("level_start", {})
	_run_others()
	_after()


## Every computer player who must act does so now; each move becomes a moment to play back.
func _run_others() -> void:
	var guard := 0
	while game["phase"] != "over" and int(game["turn"]) != 0 and guard < 600:
		guard += 1
		var seat: int = game["turn"]
		var rng_seed := absi(hash([int(game["seed"]), guard, (game["discard"] as Array).size(), (game["table"] as Array).size(), seat]))
		var move: Dictionary = Ai.choose(Rules.view(game, seat), int(data["level"]), rng_seed)
		if not Rules.is_legal(game, move):
			move = Rules.legal(game)[0]
		_apply(seat, move)


func _apply(seat: int, move: Dictionary) -> void:
	var before := game
	game = Rules.play(game, move)
	var swept: bool = not (before["table"] as Array).is_empty() and (game["table"] as Array).is_empty()
	var moment := {"s": game, "note": Words.note(before, game, seat, move), "by": seat, "swept": swept}
	# A computer player that adds nothing changes nothing on the screen: no moment of its own to wait through.
	moment["silent"] = seat != 0 and str(move.get("t", "")) == "pass" and not swept and game["phase"] != "over"
	if swept:
		moment["swept_to"] = int(before["defender"]) if bool(before["taking"]) else -1
	_frames.append(moment)


func _after() -> void:
	data["game"] = game
	if game["phase"] == "over" and not bool(data.get("scored", false)):
		_score()
	_save()


func _score() -> void:
	data["scored"] = true
	var st: Dictionary = data["stats"]
	var fool: int = game["fool"]
	st["hands"] = int(st["hands"]) + 1
	if fool == 0:
		st["fool"] = int(st["fool"]) + 1
		st["teas"] = int(st["teas"]) + 1
	else:
		st["stations"] = int(st["stations"]) + 1
		if fool == -2:
			st["draws"] = int(st["draws"]) + 1
	if bool(game.get("epaulettes", false)):
		st["epaulettes"] = int(st["epaulettes"]) + 1
	data["last_fool"] = fool if fool >= 0 else -1
	review.record_completion(maxi(int(st["hands"]), review.completions() + 1))
	_track("level_complete", {"result": "fool" if fool == 0 else ("draw" if fool == -2 else "safe")})


func _save() -> void:
	nudges.snapshot(data["nudge"])
	Save.write(data)


func read_data() -> Dictionary:
	var raw := Save.read_raw()
	return raw.get("state", {}) if typeof(raw.get("state")) == TYPE_DICTIONARY else {}


func _track(event: String, props: Dictionary) -> void:
	var t := get_node_or_null("/root/FoundryTelemetry")
	if t != null and t.has_method("track"):
		t.track(event, props)


# ---- the player's taps ---------------------------------------------------------------------

func my_turn() -> bool:
	return game["phase"] != "over" and int(game["turn"]) == 0


func _moves_with(card: int) -> Array:
	var out: Array = []
	if my_turn():
		for m: Dictionary in Rules.legal(game):
			if int(m.get("c", -1)) == card:
				out.append(m)
	return out


func playable() -> Array:
	var out: Array = []
	if my_turn():
		for m: Dictionary in Rules.legal(game):
			var c := int(m.get("c", -1))
			if c >= 0 and not out.has(c):
				out.append(c)
	return out


func tap_card(card: int) -> void:
	if _skip_playback() or not my_turn():
		return
	var moves := _moves_with(card)
	var node: Control = stage.hand.node_of(card)
	if moves.is_empty():
		flash = Words.refusal(game, card)
		if node != null:
			motion.shake(node)
		_show_now()
		return
	if node != null:
		motion.press(node)
	if game["phase"] == "defend" and moves.size() > 1:
		# More than one thing this card can do: pick it up, then tap where it goes.
		picked = -1 if picked == card else card
		flash = tr("Tap the card it should beat.") if picked >= 0 else ""
		_show_now()
		return
	play_move(moves[0])


func tap_place(index: int) -> void:
	if _skip_playback() or not my_turn() or picked < 0:
		return
	for m: Dictionary in _moves_with(picked):
		if m["t"] == "defend" and int(m["on"]) == index:
			play_move(m)
			return
	motion.shake(stage.table.attack[index])


func tap_transfer() -> void:
	if _skip_playback() or not my_turn() or picked < 0:
		return
	for m: Dictionary in _moves_with(picked):
		if m["t"] == "transfer":
			play_move(m)
			return


func tap_main() -> void:
	if game["phase"] == "over":
		next_hand()
		return
	if _skip_playback() or not my_turn():
		return
	motion.press(stage.main_btn)
	if game["phase"] == "defend":
		play_move({"t": "take"})
	elif game["phase"] == "offer":
		play_move({"t": "pass"})


## One move of the player's, then everything the others do in answer.
func play_move(move: Dictionary) -> bool:
	if not my_turn() or not Rules.is_legal(game, move):
		return false
	var kind := str(move["t"])
	if kind == "attack" and game["phase"] == "attack":
		_learn(COACH_ATTACK)
	elif kind == "defend":
		_learn(COACH_DEFEND)
	elif kind == "pass" and not bool(game["taking"]):
		_learn(COACH_SWEEP)
	picked = -1
	hint_card = -1
	peek = false
	flash = ""
	_frames.clear()
	_apply(0, move)
	Feedback.play("place" if move.has("c") else "tap", self)
	_run_others()
	_after()
	_play_back()
	return true


func _learn(bits: int) -> void:
	var before: int = data["coach"]
	data["coach"] = before | bits
	if before != Save.COACH_DONE and int(data["coach"]) == Save.COACH_DONE:
		_track("tutorial_complete", {})


func tap_hint() -> void:
	if _skip_playback() or not my_turn():
		return
	var h: Dictionary = Ai.hint(Rules.view(game, 0))
	var move: Dictionary = h.get("move", {})
	if move.is_empty():
		return
	hint_card = int(move.get("c", -1))
	picked = -1
	var cards: Array = []
	if hint_card >= 0:
		cards.append(hint_card)
	if move.has("on"):
		cards.append(int(game["table"][int(move["on"])][0]))
	data["hint"] = {"why": str(h.get("why", "")), "cards": cards}
	flash = Words.why(data["hint"])
	if hint_card < 0:
		motion.pulse(stage.main_btn)
	_track("hint_used", {})
	_save()
	_show_now()


func tap_last() -> void:
	if _skip_playback():
		return
	if (game.get("last_bout", {}) as Dictionary).is_empty():
		return
	peek = not peek
	_show_now()


# ---- playback ------------------------------------------------------------------------------

func busy() -> bool:
	return not _frames.is_empty()


## A tap while the others' moves are still being shown ends the showing; the tap itself is spent.
func _skip_playback() -> bool:
	if not busy():
		return false
	finish_playback()
	return true


func finish_playback() -> void:
	_timer.stop()
	_frames.clear()
	_show_now()
	_arrive_if_over()


## The moments worth showing: every one but a computer player's silent pass; the last one always, because it
## carries the state the player goes on from.
static func shown_frames(frames: Array) -> Array:
	var out: Array = []
	for i in frames.size():
		if i == frames.size() - 1 or not bool(frames[i].get("silent", false)):
			out.append(frames[i])
	return out


func _play_back() -> void:
	_frames = shown_frames(_frames)
	if _headless or _frames.is_empty():
		finish_playback()
		return
	_step()


func _step() -> void:
	if _frames.is_empty():
		return
	var moment: Dictionary = _frames.pop_front()
	var last := _frames.is_empty()
	_show(moment, last, false)
	if bool(moment["swept"]) and not moment.has("swept_to") and bool(data["punch"]):
		Feedback.play("tap", self)   # the punch: a soft double click
		get_tree().create_timer(0.09).timeout.connect(func() -> void: Feedback.play("tap", self))
	elif int(moment["by"]) != 0:
		Feedback.play("place", self)
	if last:
		# Let the last sweep be seen before the Arrival page covers the table.
		if game["phase"] == "over":
			get_tree().create_timer(0.9).timeout.connect(_arrive_if_over)
	else:
		_timer.start(Pal.STEP_MS / 1000.0 * (0.5 if int(moment["by"]) == 0 else 1.0))


func _arrive_if_over() -> void:
	if game["phase"] != "over" or (pages["arrival"] as Control).visible or not _arrival_due:
		return
	_arrival_due = false
	if int(game["fool"]) != 0:
		Feedback.play("solve", self)
	open_page("arrival", stage.main_btn)
	# The store's own review request: only here, with the hand saved and nobody mid-move.
	review.maybe_request_review(RELEASE, true)


func _show_now() -> void:
	_show({"s": game, "note": "", "by": -1, "swept": false}, true, true)


func _show(moment: Dictionary, last: bool, quiet: bool) -> void:
	var s: Dictionary = moment["s"]
	var over: bool = s["phase"] == "over"
	var live: bool = last and not over and int(s["turn"]) == 0
	var line := ""
	var coaching := false
	var main := ""
	if over and last:
		line = Words.ending(s)
		main = I18n.k("Next hand")
	elif live:
		var lesson := _lesson(s)
		coaching = lesson >= 0
		line = flash if flash != "" else (tr(Words.COACH[lesson]) if coaching else (str(moment["note"]) + " " + Words.prompt(s)).strip_edges())
		if s["phase"] == "defend":
			main = I18n.k("Take")
		elif s["phase"] == "offer":
			main = I18n.k("Pass") if bool(s["taking"]) else I18n.k("Beaten")
	else:
		line = str(moment["note"])
	var last_bout: Dictionary = s.get("last_bout", {})
	var showing_last: bool = peek and last and not last_bout.is_empty()
	if showing_last:
		line = tr("The last bout: taken.") if bool(last_bout["taken"]) else tr("The last bout: beaten.")
	var can_pass_on := false
	if live and picked >= 0:
		for m: Dictionary in _moves_with(picked):
			can_pass_on = can_pass_on or m["t"] == "transfer"
	var vm := {
		"s": s, "cards": Rules.sort_hand(s["hands"][0], s["trump"]),
		"playable": playable() if live else [], "picked": picked if live else -1, "hint": hint_card if live else -1,
		"status": line, "coach": coaching and flash == "" and not showing_last, "main": main, "main_on": last,
		"hint_on": live, "last_on": last and not last_bout.is_empty(), "last": last_bout["table"] if showing_last else [],
		"pass_on": can_pass_on, "stations": int(data["stats"]["stations"]), "teas": int(data["stats"]["teas"]),
		"four": bool(data["four_colour"]), "still": bool(data["reduce_motion"]), "quiet": quiet, "by": int(moment["by"]),
		"live": live, "lead_place": live and s["phase"] == "attack", "tap_table": live and picked >= 0,
	}
	if moment.has("swept_to"):
		vm["swept_to"] = moment["swept_to"]
	elif bool(moment["swept"]):
		vm["swept_to"] = -1
	stage.table.discard.disabled = not bool(data["punch"])
	stage.show_moment(vm)


## Which coach line fits this moment: 0 attack, 1 defend, 2 sweep; -1 when that is learned.
func _lesson(s: Dictionary) -> int:
	var known: int = data["coach"]
	if s["phase"] == "attack" and known & COACH_ATTACK == 0:
		return 0
	if s["phase"] == "defend" and known & COACH_DEFEND == 0:
		return 1
	if s["phase"] == "offer" and not bool(s["taking"]) and known & COACH_SWEEP == 0:
		return 2
	return -1


# ---- pages and settings -------------------------------------------------------------------

func open_page(key: String, opener: Control = null) -> void:
	if not pages.has(key):
		return
	for other in pages:
		if other != key and (pages[other] as Control).visible:
			pages[other].close()
	Feedback.play("page", self)
	pages[key].open(opener)


func open_link(url: String) -> void:
	open_url.call(url)


func next_hand() -> void:
	if game["phase"] != "over":
		return
	pages["arrival"].close()
	_arrival_due = true
	_deal()
	_play_back()


func deal_new() -> void:
	pages["ticket"].close()
	_arrival_due = true
	_deal()
	_play_back()


func new_journey() -> void:
	var lang: String = data["lang"]
	var keep := {}
	for key in ["players", "level", "opts", "coach", "reduce_motion", "four_colour", "punch", "nudge"]:
		keep[key] = data[key]
	data = Save.fresh()
	for key in keep:
		data[key] = keep[key]
	data["lang"] = lang
	data["journey"] = 1 + absi(hash([Time.get_ticks_usec(), Time.get_unix_time_from_system()])) % 2000000000
	deal_new()
	pages["ticket"].refresh()


func set_opt(key: String, on: bool) -> void:
	data["opts"][key] = on
	_save()


func set_players(n: int) -> void:
	data["players"] = clampi(n, 2, 4)
	_save()
	pages["ticket"].refresh()


func set_level(n: int) -> void:
	data["level"] = clampi(n, 0, 2)
	_save()
	pages["ticket"].refresh()


func set_flag(key: String, on: bool) -> void:
	data[key] = on
	if key == "reduce_motion":
		motion.reduced_motion = on
	_save()
	_show_now()
	pages["ticket"].refresh()


## Notes are only offered in a build that can send one (the native LocalNotifications bridge).
func notes_available() -> bool:
	return nudges.available()


func set_nudge(kind: String, on: bool) -> void:
	nudges.scheduler.set_type_enabled(Nudges.OPEN if kind == "open" else Nudges.STATION, on)
	_save()


## A device without a font for the language's script gets English, not empty boxes.
## The choice stays saved, so the language comes back where a font exists.
func _apply_language() -> void:
	I18n.apply(data["lang"])
	if not Fonts.relink():
		TranslationServer.set_locale("en")
		Fonts.relink()


func set_language(code: String) -> void:
	data["lang"] = code if I18n.is_known(code) else ""
	_apply_language()
	_save()
	for node in stage.find_children("*", "Button", true, false):
		if node.has_method("rename"):
			node.rename()
	_show_now()
	for key in pages:
		pages[key].close_btn.accessibility_name = tr("Close")
		if (pages[key] as Control).visible:
			pages[key].refresh()


## Asked once, at the first hand that was not lost, and only in a build that can send a note.
func may_ask_nudge() -> bool:
	return nudges.available() and game["phase"] == "over" and int(game["fool"]) != 0 \
		and nudges.scheduler.can_request_consent(int(data["stats"]["hands"]))


func answer_nudge(allow: bool) -> void:
	nudges.scheduler.set_consent(allow)
	_save()
	pages["arrival"].refresh()


# ---- QA hooks (tests and captures) ---------------------------------------------------------

func qa_reset(seed_value: int) -> void:
	Qa.reset(self, seed_value)


func qa_play_moves(n: int) -> void:
	Qa.play_moves(self, n)


func qa_mode(mode: String) -> void:
	Qa.mode(self, mode)
