extends Control
## Chalk Sixty-Six: Schnapsen for one person against the computer.
##
## Three things are on the screen, one over the other: the table (always there), the slate
## (set down over the table when the player goes home or a hand ends) and the rule card (the
## "?" sheet). This script holds what is saved, starts and ends hands, and carries the settings
## from the slate to the table. The first launch opens straight into a dealt hand.
const Chalk = preload("res://scripts/chalk.gd")
const I18n = preload("res://scripts/i18n.gd")
const Ledger = preload("res://scripts/ledger.gd")
const Bout = preload("res://scripts/bout.gd")
const Table = preload("res://scripts/table.gd")
const Slate = preload("res://scripts/slate.gd")
const RuleCard = preload("res://scripts/rule_card.gd")
const Reasons = preload("res://scripts/reasons.gd")
const Nudges = preload("res://scripts/nudges.gd")
const Display = preload("res://scripts/kit/display.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Tally = preload("res://scripts/tally.gd")
const Deal = preload("res://scripts/deal.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")

## The build number, as the stores and the review gate count it.
const RELEASE := 1

var data: Dictionary = Ledger.blank()
var settings: Dictionary:
	get:
		return data["settings"]
var bout := Bout.new()
var table: Table
var slate: Slate
var rule_card: RuleCard
var frame: Control
var nudges := Nudges.new()
var review := ReviewBridge.new()
## Tests replace this to see which address a button opens.
var open_url: Callable = func(url: String) -> void:
	if DisplayServer.get_name() != "headless":
		OS.shell_open(url)
var reduce_motion: bool:
	get:
		return bool(settings["reduce_motion"])
## 1.0 at the table's own speed, 0.0 at once (tests and captures).
var pace := 1.0:
	set(v):
		pace = v
		if table != null:
			table.pace = v
var _result_timer: Timer


func _ready() -> void:
	Display.load_settings()
	Feedback.load_settings()
	data = Ledger.read(Bout.accepts)
	bout.restore(data)
	# Who sits across in the hand that was left; a newly chosen player sits down with the next deal.
	bout.level = int(settings["playing"])
	bout.count_points = bool(settings["count_points"])
	_apply_language()
	_build()
	nudges.restore(data["nudge"])
	nudges.scheduler.set_in_session(true)
	nudges.scheduler.record_app_open()
	review.load_state()
	_begin()
	_watch_text()


## Larger text and high contrast reach every label and button that is added later. This is the
## kit's Display.watch, done here so that the callback keeps the node's id and not the node: a
## control that is made and freed within one frame (a chip row written twice, a slate wiped at
## once) would otherwise make the engine report "Lambda capture ... was freed".
func _watch_text() -> void:
	Display.load_settings()
	if not get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.connect(_on_node_added)
	Display.apply(self)


func _on_node_added(node: Node) -> void:
	if not (node is Control) or not Display._is_text(node) or not is_ancestor_of(node):
		return
	var id := node.get_instance_id()
	(func() -> void:
		var c := instance_from_id(id) as Control
		if c != null and not c.is_queued_for_deletion() and c.is_inside_tree():
			Display._apply_one(c)).call_deferred()


func _build() -> void:
	var wood := TextureRect.new()
	wood.name = "Wood"
	wood.texture = Chalk.wood_texture()
	wood.stretch_mode = TextureRect.STRETCH_TILE
	wood.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wood.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(wood)
	# Everything the player reads or touches stays inside the safe area; the wood runs to the edge.
	frame = Control.new()
	frame.name = "Frame"
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame)
	SafeArea.attach(frame)
	table = Table.new()
	table.name = "Table"
	table.bout = bout
	frame.add_child(table)
	table.home_pressed.connect(func() -> void: slate.open("home"))
	table.help_pressed.connect(open_help)
	table.moved.connect(save)
	table.hand_finished.connect(_on_hand_finished)
	table.hint_given.connect(_on_hint)
	table.coach_step.connect(_on_coach)
	slate = Slate.new()
	slate.name = "Slate"
	slate.app = self
	frame.add_child(slate)
	rule_card = RuleCard.new()
	rule_card.name = "HelpSheet"
	rule_card.app = self
	frame.add_child(rule_card)
	rule_card.closed.connect(_on_help_closed)
	_result_timer = Timer.new()
	_result_timer.one_shot = true
	_result_timer.timeout.connect(_show_result)
	add_child(_result_timer)
	_settings_to_table()


func _settings_to_table() -> void:
	table.single_tap = bool(settings["single_tap"])
	table.four_colour = bool(settings["four_colour"])
	table.reduce_motion = bool(settings["reduce_motion"])
	table.coach = int(settings["coach"])
	table.pace = pace
	# The switch "Count my points" and the player across are taken up by the next deal (bout.deal
	# reads them there); the hand on the table keeps what it was dealt with.
	bout.count_points = bool(settings["count_points"])


## What the player meets at launch: the hand they left, the result they had not looked at, or,
## the very first time, a freshly dealt hand.
func _begin() -> void:
	if not bout.has_hand():
		if bout.has_game() or bout.game.is_empty():
			_deal()
			return
		# A finished Bummerl and nothing on the table: the slate.
		table.sync()
		slate.open("home")
		return
	table.sync()
	if bout.hand_over():
		# A kill between the last card and the result: the hand is counted now, once.
		_account()
		slate.open("result")
	elif not bout.my_turn():
		# Saved between the player's move and the computer's (a kill at the wrong moment).
		table.play_steps(bout.answer())
		save()


func _deal() -> void:
	settings["playing"] = int(settings["level"])
	bout.level = int(settings["playing"])
	bout.count_points = bool(settings["count_points"])
	bout.deal()
	# Saved before a card is shown, with the fingerprint of the pack: the order cannot change
	# after this, and the fingerprint the table is about to show is already on disk.
	save()
	table.deal_out()
	_track("level_start", {"level": bout.level + 1})
	if not bout.my_turn():
		# The computer leads: its card is laid once the deal has been shown.
		var steps := bout.answer()
		save()
		table.after_deal(steps)


func save() -> void:
	bout.snapshot(data)
	nudges.snapshot(data["nudge"])
	Ledger.write(data)


# --- what the slate and the table ask for --------------------------------------------------

func back_to_table() -> void:
	slate.close()
	if bout.hand_over() or not bout.has_hand():
		slate.open("result" if bout.has_hand() else "home")
		return
	table.refresh()
	_focus_table()


func _focus_table() -> void:
	Chalk.focus_later(table.help_btn)


func next_hand() -> void:
	slate.close()
	_deal()
	_focus_table()


func new_bummerl() -> void:
	bout.new_game(Bout.THEM if bout.game.is_empty() or int(bout.game.get("winner", -1)) != Bout.ME else Bout.ME)
	slate.close()
	_deal()
	_focus_table()


## Starting again while a Bummerl is running wipes it: the slate asks first.
func ask_new_bummerl() -> void:
	slate.open("wipe")


func set_setting(key: String, value: Variant) -> void:
	settings[key] = value
	_settings_to_table()
	save()
	table.refresh()
	slate.rewrite()


func set_display(key: String, on: bool) -> void:
	if key == "large_text":
		Display.set_large_text(on)
	else:
		Display.set_high_contrast(on)
	Display.apply(self)
	table.refresh.call_deferred()


func set_language(code: String) -> void:
	settings["lang"] = code if I18n.is_known(code) else ""
	_apply_language()
	save()
	if table != null:
		table.reword()
		slate.rewrite()


## Sets the language; when this device cannot draw it, English is shown and the choice stays saved.
func _apply_language() -> void:
	I18n.apply(str(settings["lang"]))
	if not Chalk.relink():
		TranslationServer.set_locale("en")
		Chalk.relink()


func open_help() -> void:
	rule_card.open(data["hint"])
	if table.coach == 2:
		_on_coach(3)
		table.coach = 3
		table.refresh()


## "Open the pack" was opened for the last finished hand (the return notes ask about this).
func mark_pack_seen() -> void:
	if not bool(settings["pack_seen"]):
		settings["pack_seen"] = true
		save()


func open_link(url: String) -> void:
	open_url.call(url)


func _on_hint(hint: Dictionary) -> void:
	data["hint"] = Reasons.keep(hint)
	save()
	_track("hint_used", {})


func _on_coach(step: int) -> void:
	settings["coach"] = step
	if step >= 3:
		_track("tutorial_complete", {})
	save()


func _on_hand_finished() -> void:
	if not _account():
		return
	if pace <= 0.0:
		_show_result()
	else:
		_result_timer.start(maxf(0.05, (0.9 if not reduce_motion else 0.4) * pace))


## The "?" sheet was closed. If the hand ended while it lay on the table (it can be opened in
## the moment between the last card and the result), the result is shown now.
func _on_help_closed() -> void:
	if bout.hand_over() and not slate.is_open() and _result_timer.is_stopped():
		_show_result()


## Counts a finished hand exactly once: the hands played, the chalk dots, the review gate.
func _account() -> bool:
	if bout.hand.get("counted", false):
		return false
	bout.hand["counted"] = true
	bout.last_hand = bout.hand
	settings["pack_seen"] = false
	settings["hands_played"] = int(settings["hands_played"]) + 1
	var g := bout.game
	if bool(g.get("over", false)):
		var lost_by_me := int(g["winner"]) != Bout.ME
		settings["dots_me" if lost_by_me else "dots_them"] = int(settings["dots_me" if lost_by_me else "dots_them"]) + int(g["dots"])
	if int(settings["coach"]) < 3:
		settings["coach"] = 3
		table.coach = 3
	save()
	var r := bout.result()
	_track("level_complete", {"level": bout.level + 1, "result": "win" if int(r.get("winner", -1)) == Bout.ME else "loss"})
	review.record_completion(maxi(int(settings["hands_played"]), review.completions() + 1))
	return true


func _show_result() -> void:
	# With the "?" sheet open the result waits; _on_help_closed shows it.
	if not bout.hand_over() or rule_card.is_open() or (slate.is_open() and slate.kind == "result"):
		return
	slate.open("result")
	# The store's own review request: only here, with the hand saved and nobody mid-move.
	review.maybe_request_review(RELEASE, true)


## The kit keeps the frame inset for as long as the window lives; when this scene goes, so does
## that link (a freed frame must not be called when the window changes size).
func _exit_tree() -> void:
	if get_tree() != null and get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.disconnect(_on_node_added)
	var viewport := get_viewport()
	if viewport == null:
		return
	for link: Dictionary in viewport.size_changed.get_connections():
		var cb: Callable = link["callable"]
		if cb.get_bound_arguments().has(frame):
			viewport.size_changed.disconnect(cb)


func _track(event: String, props: Dictionary) -> void:
	var t := get_node_or_null("/root/FoundryTelemetry")
	if t != null and t.has_method("track"):
		t.track(event, props)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_FOCUS_OUT:
			if table != null:
				nudges.scheduler.set_in_session(false)
				nudges.offer(bout.hand, bout.game, settings, ReviewBridge.local_day_ordinal())
				save()
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN:
			nudges.scheduler.set_in_session(true)
			nudges.scheduler.record_app_open()
		NOTIFICATION_WM_GO_BACK_REQUEST:
			_go_back()


## Android's back button: close what is open; on the table it opens the slate, it never quits
## in the middle of a hand.
func _go_back() -> void:
	if rule_card.is_open():
		rule_card.close()
	elif slate.is_open() and slate.kind not in ["home", "result"]:
		slate.open("home")
	elif slate.is_open() and slate.kind == "home" and bout.has_hand() and not bout.hand_over():
		back_to_table()
	elif not slate.is_open():
		slate.open("home")


# --- captures and tests --------------------------------------------------------------------

## Puts the game in a named state for a capture (tools/qa_shot.gd) or a test. Deals are fixed
## by seed here only; the game itself always takes its seed from the operating system.
func qa_mode(mode: String) -> void:
	pace = 0.0
	rule_card.close()
	slate.close()
	settings["coach"] = 3
	match mode:
		"coach":
			settings["coach"] = 0
			_qa_deal(11)
		"first", "mid":
			_qa_deal(11)
			if mode == "mid":
				_qa_play(4)
		"marriage":
			_qa_find(func() -> bool: return not bout.marriage_suits().is_empty() and bout.my_turn())
		"marriage40":
			# King and queen of trumps in hand and the player on lead: the 40 is on offer.
			_qa_find(func() -> bool: return bout.my_turn() and bout.marriage_suits().has(int(bout.hand["trump_suit"])) and int(bout.hand["trick_no"]) >= 1)
		"closed":
			_qa_find(func() -> bool: return bout.can("close"))
			table.flush()
			table._do({"type": "close"})
		"result", "pack", "tally":
			_qa_deal(11)
			_qa_play(40)
			if mode != "result":
				slate.open(mode, "result")
		"home", "settings", "languages":
			_qa_deal(11)
			_qa_play(3)
			slate.open(mode, "home")
		"home_mid", "tally_many", "pack_mid", "large_home":
			# The slate in the middle of a Bummerl: hands played out with the hint's own moves,
			# a score that has moved, and the next hand begun. For "tally_many" the tally of the
			# 1,000 deals with the seeds 1 to 1000 is added (real shuffles, counted by the real tally;
			# whatever they give is what the capture shows).
			_qa_bummerl()
			if mode == "tally_many":
				for seed_value in range(1, 1001):
					bout.tally = Tally.add_hand(bout.tally, Deal.shuffle(seed_value), seed_value % 2)
			if mode == "large_home":
				Display.set_large_text(true)
				Display.apply(self)
			slate.open({"home_mid": "home", "large_home": "home", "tally_many": "tally", "pack_mid": "pack"}[mode], "home")
		"help":
			_qa_deal(11)
			_qa_play(2)
			table._on_hint()
			open_help()
		"large":
			_qa_deal(11)
			_qa_play(4)
			set_display("large_text", true)
		"contrast":
			_qa_deal(11)
			_qa_play(4)
			set_display("high_contrast", true)
		"four":
			settings["four_colour"] = true
			_qa_deal(11)
			_qa_play(2)
	_settings_to_table()
	table.refresh()


## Captures only: chalk dots from earlier Bummerls on the slate, then hands of a new one, played
## with the hint's own moves, until both numbers have moved and differ (six hands at most), then
## a new hand with three moves played.
func _qa_bummerl() -> void:
	settings["dots_me"] = 1
	settings["dots_them"] = 2
	_qa_deal(21)
	var seed_value := 21
	for n in 6:
		_qa_play(40)
		if not bout.hand_over() or not bout.has_game():
			break
		var scores: Array = bout.game["scores"]
		if int(scores[0]) < 7 and int(scores[1]) < 7 and int(scores[0]) != int(scores[1]):
			break
		seed_value += 1
		bout.deal(seed_value)
		table.sync()
		if not bout.my_turn():
			table.play_steps(bout.answer())
	if bout.has_game():
		bout.deal(seed_value + 10)
		table.sync()
		if not bout.my_turn():
			table.play_steps(bout.answer())
		_qa_play(3)


func _qa_deal(seed_value: int) -> void:
	bout.new_game(Bout.THEM)
	settings["playing"] = int(settings["level"])
	bout.level = int(settings["level"])
	bout.count_points = bool(settings["count_points"])
	bout.deal(seed_value)
	_settings_to_table()
	table.sync()
	if not bout.my_turn():
		table.play_steps(bout.answer())


## Plays `moves` of the player's turns with the hint's own move.
func _qa_play(moves: int) -> void:
	for i in moves:
		if not bout.my_turn():
			break
		var h := bout.hint()
		var action: Dictionary = h.get("action", {})
		if action.is_empty() or str(action.get("type", "")) == "close":
			action = bout.legal()[-1]
		table._do(action)
	table.flush()


func _qa_find(wanted: Callable) -> void:
	for seed_value in range(1, 400):
		_qa_deal(seed_value)
		for step in 6:
			if wanted.call():
				return
			if not bout.my_turn():
				break
			_qa_play(1)
