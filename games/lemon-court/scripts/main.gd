extends Control
## Lemon Court: the game's state and flow. The rules are round.gd and groups.gd, the best play solver.gd, the
## others at the table seat.gd; table_view.gd, rack_view.gd and hand.gd draw; screen.gd builds the screen, fit.gd
## sizes it, every sentence is in words.gd and the sheets in sheets.gd. See ../DESIGN.md.

const Tiles = preload("res://scripts/tiles.gd")
const Groups = preload("res://scripts/groups.gd")
const Lay = preload("res://scripts/lay.gd")
const Round = preload("res://scripts/round.gd")
const Seat = preload("res://scripts/seat.gd")
const Palette = preload("res://scripts/palette.gd")
const Save = preload("res://scripts/save.gd")
const Words = preload("res://scripts/words.gd")
const Sheets = preload("res://scripts/sheets.gd")
const Nudges = preload("res://scripts/nudges.gd")
const Screen = preload("res://scripts/screen.gd")
const Fit = preload("res://scripts/fit.gd")
const QaStage = preload("res://scripts/qa_stage.gd")
const I18n = preload("res://scripts/i18n.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const Look = preload("res://scripts/kit/skin.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")

const RELEASE := 1  # the store build number; raise with every store release (review request limit)
const FIRST_SEED := 1109  # the very first round is always this bag: three 12s lie in the hand
const PAUSE := 0.75  # seconds between two plays of the others
const GUARD := 0.6  # seconds in which a second tap on the main button does nothing, when its meaning has just changed

var data: Dictionary = {}  # see save.gd
var game  # round.gd
var who: Array = []  # who sits in seats 1, 2 and 3 of this round
var work: Array = []  # the table as the player has it now
var mine: Array = []  # the tiles still in the player's hand
var chosen: Array = []
var hinted: Array = []
var said := ""  # what just happened, a word for words.gd
var stuck := false  # Done was refused: the button offers to take everything back
var sure := false  # the player has been told about a play and takes a tile anyway
var instant := false  # no waiting for animation (headless tests and captures)
var using_keys := false
var pal: Dictionary = {}
var f_title: Font
var f_num: Font
var f_ui: Font
var f_ui_bold: Font
var motion := Motion.new()
var review := ReviewBridge.new()
var nudges := Nudges.new()
var table_view
var rack
var hand
var stone: TextureRect
var chips: Array = []
var sentence: Label
var header_row: Control
var sentence_row: Control
var rack_row: Control
var action_row: Control
var scroll: ScrollContainer
var margin: MarginContainer
var page: VBoxContainer
var fx_layer: Control
var sheet_layer: Control
var help_btn: Button
var menu_btn: Button
var sort_btn: Button
var undo_btn: Button
var hint_btn: Button
var go_btn: Button
var sheets: Sheets
var quit_app: Callable  # replaced by tests, so no test really quits
var _steps: Array = []  # earlier [work, mine] of this turn
var _best: Dictionary = {}  # the best play of this turn, once looked for
var _looked := false
var _task := -1  # the worker that looks for it
var _found: Array = []
var _run := 0  # raised with every new round: what waits for an older one stops
var _fitted := 0  # what the page was last laid out for, see _fit_page()
var _guarded := 0  # until when the main button is deaf, in ms
var _thinking := -1  # the worker in which one of the others thinks
var _settling := 0  # frames in which it is laid out once more


func _ready() -> void:
	instant = DisplayServer.get_name() == "headless"
	motion.owner = self
	review.load_state()
	Display.watch(self)
	get_viewport().size_changed.connect(_resized)
	get_tree().quit_on_go_back = false  # Back closes a sheet first, see _notification
	quit_app = get_tree().quit
	_adopt(Save.read())


func _exit_tree() -> void:
	_run += 1
	_stop_looking()
	_stop_thinking()


## A worker must be over before the game goes: it still reads the scripts.
func _stop_thinking() -> void:
	if _thinking >= 0:
		WorkerThreadPool.wait_for_task_completion(_thinking)
		_thinking = -1


func _process(_delta: float) -> void:
	_fit_page()  # the window can settle to its real size after the page was built


# ── data ────────────────────────────────────────────────────────────────────
## Takes over saved data (at launch, or from a restored backup) and shows its round.
func _adopt(d: Dictionary) -> void:
	_run += 1
	_stop_looking()
	data = d
	motion.reduced_motion = bool(data["reduced_motion"])
	game = Round.from_dict(data["round"])
	who = data["who"].duplicate()
	if game != null and data["seats"].size() == game.seats - 1:
		who = data["seats"].duplicate()
		_begin_turn()
		var saved: Dictionary = Save.unfinished(data["work"], game)
		if not saved.is_empty():
			work = saved["work"]
			mine = saved["mine"]
			_steps = [[game.table, game.hands[0]]]
	else:
		_deal(Round.deal(FIRST_SEED if int(data["played"]) == 0 else _chance(), who.size() + 1, 0 if int(data["played"]) == 0 else int(data["dealt"]), data["first"]))
	rebuild()
	_others()


func persist() -> void:
	data["round"] = game.to_dict()
	data["seats"] = who
	data["work"] = work if has_changed() else []
	data["fresh"] = table_view.fresh.keys() if table_view != null else data["fresh"]
	data["reduced_motion"] = motion.reduced_motion
	Save.write(data)


## Replaces the saved data with a backup's, and shows its round.
func adopt_backup(text: String) -> bool:
	var d := Save.restore(text)
	if d.is_empty():
		return false
	Save.apply_display(text)
	_adopt(d)
	persist()
	return true


static func _chance() -> int:
	return randi() ^ int(Time.get_ticks_usec()) ^ (int(Time.get_unix_time_from_system()) << 20)


# ── build ───────────────────────────────────────────────────────────────────
## Builds the whole screen again, for a new language, look or company. The round stays as it is.
func rebuild() -> void:
	I18n.apply(str(data["lang"]))
	pal = Palette.tokens(str(data["look"]))
	Screen.clear(self)
	_fonts()
	sheets = Sheets.new(self)
	Screen.build(self)
	for v in [table_view, rack, hand]:
		v.font = f_num
	table_view.small = f_ui
	for id in data["fresh"]:
		table_view.fresh[int(id)] = true
	_fitted = 0
	SafeArea.attach(scroll)
	Display.apply(self)
	render()
	_fit_page()


func _fonts() -> void:
	# A word must come from one font: Yeseva One has no Greek letters, so Greek titles are Sofia Sans too.
	var greek := TranslationServer.get_locale().begins_with("el")
	f_num = Look.font("res://fonts/SofiaSans-Variable.ttf", 800)
	f_title = Look.font("res://fonts/SofiaSans-Variable.ttf", 800) if greek else Look.font("res://fonts/YesevaOne-Regular.ttf", 400)
	f_ui = Look.font("res://fonts/SofiaSans-Variable.ttf", 500)
	f_ui_bold = Look.font("res://fonts/SofiaSans-Variable.ttf", 750)
	if not I18n.attach_fallbacks([f_ui, f_ui_bold, f_title]):
		push_warning("No readable font for %s; showing English" % TranslationServer.get_locale())
		TranslationServer.set_locale("en")


func _resized() -> void:
	_fit_page.call_deferred()
	render()


## Called every frame, because the window and the fonts settle late; works only when something changed.
func _fit_page() -> void:
	if scroll == null or margin == null or go_btn == null:
		return
	var now := hash([get_viewport_rect().size, scroll.offset_top, scroll.offset_bottom, scroll.offset_left, scroll.offset_right,
		Display.large_text, sentence.text, go_btn.text, rack.ids.size(), work.size(), chips.map(func(c: Button) -> int: return c.px), f_ui.fallbacks])
	if now != _fitted:
		_fitted = now
		_settling = 3
	if _settling > 0:
		_settling -= 1
		Fit.apply(self)


# ── a round ─────────────────────────────────────────────────────────────────
func _deal(r) -> void:
	_run += 1
	_stop_looking()
	game = r
	data["seen"] = false
	data["fresh"] = []
	said = ""
	_begin_turn()


## A new bag, with whoever is chosen in the menu. The seat that begins moves on.
func new_round() -> void:
	at_rest()
	who = data["who"].duplicate()
	data["dealt"] = int(data["dealt"]) + 1
	_deal(Round.deal(_chance(), who.size() + 1, int(data["dealt"]), data["first"]))
	_start()


## The same bag again, but the player gets the hand of whoever won (or of the next seat).
func same_bag() -> void:
	at_rest()
	var seat: int = 1 if game.winners.is_empty() or game.winners[0] == 0 else game.winners[0]
	_deal(Round.deal_bag(game.bag, game.seats, game.shift + seat, game.first))
	_start()


func _start() -> void:
	persist()
	Feedback.play("page", self)
	rebuild()
	_others()


## Everything of the player's turn from the start: nothing laid, nothing chosen.
func _begin_turn() -> void:
	work = game.table.duplicate(true)
	mine = game.hands[0].duplicate()
	_steps = []
	_clear_marks()
	stuck = false
	sure = false
	_looked = false
	_best = {}
	if game.turn == 0 and not game.is_over():
		_look()


func _clear_marks() -> void:
	chosen = []
	hinted = []


func is_mine() -> bool:
	return game.turn == 0 and not game.is_over()


func has_changed() -> bool:
	return mine.size() != game.hands[0].size() or not Lay.same(work, game.table)


## What the player's new groups add up to, before the first play.
func laid_sum() -> int:
	var sum := 0
	for g in work:
		if g.any(func(id: int) -> bool: return id in game.hands[0]):
			sum += int(Groups.read(g).get("sum", 0))
	return sum


# ── the best play, looked for in a worker while the player thinks ───────────
func _look() -> void:
	_stop_looking()
	var box: Array = []
	_found = box
	var table: Array = game.table.duplicate(true)
	var tiles: Array = game.hands[0].duplicate()
	var open: bool = game.opened[0]
	var first: int = game.first
	_task = WorkerThreadPool.add_task(func() -> void: box.append(Seat.best(table, tiles, open, first)))


func _stop_looking() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func best() -> Dictionary:
	if not _looked:
		if _task < 0:
			_look()
		_stop_looking()
		_best = _found[0]
		_looked = true
	return _best


# ── the others ──────────────────────────────────────────────────────────────
## Lets the others play until it is the player's turn or the round is over.
func _others() -> void:
	var run := _run
	if not is_inside_tree() or is_mine() or game.is_over():
		return
	table_view.fresh = {}
	data["fresh"] = []
	while not is_mine() and not game.is_over():
		var seat: int = game.turn
		var after: Array = []
		if instant:
			after = Seat.choose(who[seat - 1], game.table, game.hands[seat], game.opened[seat], game.first, game.left() == 0)
		else:
			render()
			var from := Time.get_ticks_msec()
			var box: Array = []
			var name_: String = who[seat - 1]
			var table: Array = game.table.duplicate(true)
			var tiles: Array = game.hands[seat].duplicate()
			var open: bool = game.opened[seat]
			var first: int = game.first
			var bag_empty: bool = game.left() == 0
			_stop_thinking()
			_thinking = WorkerThreadPool.add_task(func() -> void: box.append(Seat.choose(name_, table, tiles, open, first, bag_empty)))
			while box.is_empty():
				await get_tree().process_frame
				if run != _run or not is_inside_tree():
					return  # whoever began the new round, or _exit_tree, waits for the worker
			_stop_thinking()
			while run == _run and is_inside_tree() and (Time.get_ticks_msec() - from < PAUSE * 1000.0 or sheet_layer.get_child_count() > 0):
				await get_tree().process_frame  # nobody plays behind an open sheet
			if run != _run or not is_inside_tree():
				return
			after = box[0]
		_other_plays(seat, after)
	_begin_turn()
	persist()
	if game.is_over():
		_finish()
	render()


func _other_plays(seat: int, after: Array) -> void:
	if after.is_empty() or not game.problem(after) == "":
		said = ("took %d" if game.left() > 0 else "pass %d") % seat
		game.take()
		Feedback.play("tap", self)
	else:
		var had := {}
		for g in game.table:
			for id in g:
				had[id] = true
		after = Lay.in_old_places(after, game.table)
		game.play(after)
		var n := 0
		var from: Vector2 = chips[seat - 1].get_global_rect().get_center()
		for g in game.table:
			for id in g:
				if not had.has(id):
					n += 1
					table_view.fresh[id] = true
					data["fresh"] = table_view.fresh.keys()
					table_view.arrive(id, from)
		said = "laid %d %d" % [seat, n]
		Feedback.play("place", self)
	work = game.table.duplicate(true)
	render()


# ── play ────────────────────────────────────────────────────────────────────
## A tile of the player's own: chosen, or put down again.
func on_pick(id: int) -> void:
	if is_mine():
		_quiet()
	if id in chosen:
		chosen.erase(id)
	else:
		chosen.append(id)
	Feedback.play("tap", self)
	render()


## What was said is old once the player does something else.
func _quiet() -> void:
	said = ""
	stuck = false
	sure = false
	hinted = []


## A tap on the table: the chosen tiles go there; with nothing chosen, the tile itself is chosen.
func on_table(id: int, group: int) -> void:
	if not is_mine():
		return
	_quiet()
	var here: bool = group >= 0 and chosen.size() > 0 and chosen.all(func(c: int) -> bool: return c in work[group])
	if chosen.is_empty() or here:
		if id < 0:
			chosen = []
		elif id in chosen:
			chosen.erase(id)
		elif _may_take(id):
			chosen.append(id)
			Feedback.play("tap", self)
		render()
		return
	place(group)


## Before the first play the groups of the others stay as they are.
func _may_take(id: int) -> bool:
	if game.opened[0] or id in game.hands[0]:
		return true
	said = "locked"
	Feedback.play("error", self)
	return false


## Puts the chosen tiles into a group, or on the bare table (-1) as a group of their own.
func place(group: int) -> void:
	if chosen.is_empty() or not is_mine():
		return
	if group >= 0 and not game.opened[0] and not work[group].any(func(id: int) -> bool: return id in game.hands[0]):
		said = "locked"
		Feedback.play("error", self)
		render()
		return
	_remember()
	for id in chosen:
		if id in mine:
			table_view.arrive(id, rack.spot(id).position)
	var moved := chosen.duplicate()
	mine = mine.filter(func(id: int) -> bool: return not id in moved)
	var next: Array = []
	for i in work.size():
		var g: Array = work[i].filter(func(id: int) -> bool: return not id in moved)
		if i == group:
			g.append_array(moved)
		if not g.is_empty():
			next.append_array(Lay.tidy(g))
	if group < 0:
		next.append_array(Lay.tidy(moved))
	work = next
	chosen = []
	var good: bool = work.all(Groups.is_good)
	Feedback.play("place" if good else "tap", self)
	persist()
	render()
	for i in work.size():
		if moved[0] in work[i]:
			table_view.bring_into_view(i)


## Tiles laid this turn come back into the hand; tiles of the table do not.
func on_rack() -> void:
	if not is_mine():
		return
	var back := chosen.filter(func(id: int) -> bool: return not id in mine and id in game.hands[0])
	_quiet()
	if back.is_empty():
		chosen = []
		render()
		return
	_remember()
	var next: Array = []
	for g in work:
		var rest: Array = g.filter(func(id: int) -> bool: return not id in back)
		if not rest.is_empty():
			next.append_array(Lay.tidy(rest) if rest.size() < g.size() else [g])
	work = next
	mine = mine + back
	chosen = []
	_forget_nothing()
	persist()
	Feedback.play("tap", self)
	render()


func _remember() -> void:
	_steps.append([work.duplicate(true), mine.duplicate()])


## Everything is back where it was at the start of the turn: then there is nothing to take back.
func _forget_nothing() -> void:
	if mine.size() == game.hands[0].size() and Lay.same(work, game.table):
		_steps = []
		work = game.table.duplicate(true)


func on_lift(id: int, at: Vector2) -> void:
	var on_table_: bool = not id in mine
	if on_table_ and (not is_mine() or not _may_take(id)):
		table_view.let_go()
		render()
		return
	if is_mine():
		_quiet()
	if not id in chosen:
		if not chosen.is_empty() and (chosen[0] in mine) == on_table_:
			chosen = []
		chosen.append(id)
	hand.take(Tiles.sorted(chosen, data["by_number"]), at)
	table_view.held = chosen
	rack.held = chosen
	Feedback.play("tap", self)
	render()


func on_drop(at: Vector2) -> void:
	if not hand.visible:
		return
	var carried_ones := chosen
	let_go()
	chosen = carried_ones
	var over: Vector2 = at + hand.ABOVE
	if table_view.get_global_rect().has_point(over):
		var group: int = table_view.group_at(over)
		if group >= 0 and chosen.all(func(c: int) -> bool: return c in work[group]):
			chosen = []  # back where it came from
			render()
		else:
			place(group)
	elif rack.get_global_rect().grow(20.0).has_point(at):
		on_rack()
	else:
		chosen = []
		render()


## Nothing in the air any more.
func let_go() -> void:
	if hand.visible:
		chosen = []
	hand.leave()
	table_view.held = []
	rack.held = []
	table_view.let_go()
	rack.let_go()


# ── buttons ─────────────────────────────────────────────────────────────────
func on_sort() -> void:
	data["by_number"] = not data["by_number"]
	Feedback.play("tap", self)
	persist()
	render()


func on_undo() -> void:
	if _steps.is_empty() or not is_mine():
		return
	_quiet()
	var step: Array = _steps.pop_back()
	work = step[0]
	mine = step[1]
	chosen = []
	Feedback.play("tap", self)
	persist()
	render()


## The first press rings the tiles that can go, the second lays them.
func on_hint() -> void:
	if game.is_over():
		sheets.open_round()  # the results, and the same bag from another seat
		return
	if not is_mine():
		return
	var b := best()
	chosen = []
	if not hinted.is_empty() and not b.is_empty():
		_quiet()
		_remember()
		for id in b["used"]:
			if id in mine:
				table_view.arrive(id, rack.spot(id).position)
		work = Lay.in_old_places(b["table"].map(func(g: Array) -> Array: return Groups.read(g)["tiles"]), game.table)
		mine = game.hands[0].filter(func(id: int) -> bool: return not id in b["used"])
		said = "laid"
		Feedback.play("place", self)
		persist()
		render()
		return
	_quiet()
	if b.is_empty():
		said = "no_hint"
	else:
		if has_changed():
			_remember()
			work = game.table.duplicate(true)
			mine = game.hands[0].duplicate()
		hinted = b["used"]
		said = "hint"
	Feedback.play("tap", self)
	render()
	if not hinted.is_empty():
		rack.bring_into_view(hinted[0])


## The main button: Done, Take a tile, Pass, Take it all back or Next round.
func on_go() -> void:
	if not instant and Time.get_ticks_msec() < _guarded:
		return
	var meant := go_btn.text
	_go()
	if go_btn.text != meant:
		_guarded = Time.get_ticks_msec() + int(GUARD * 1000.0)


func _go() -> void:
	if game.is_over() and not bool(data["seen"]):
		sheets.open_round()
		return
	if game.is_over():
		new_round()
		return
	if not is_mine():
		return
	chosen = []
	if has_changed():
		if stuck:
			_quiet()
			_begin_again()
			return
		var wrong: String = game.problem(work)
		if wrong != "":
			_quiet()
			said = wrong
			stuck = true
			Feedback.play("error", self)
			render()
			return
		game.play(work)
		rack.newest = -1
		_after_mine("place")
		return
	if data["look_twice"] and not sure and not best().is_empty():
		_quiet()
		said = "look"
		sure = true
		Feedback.play("tap", self)
		render()
		return
	rack.newest = game.take()
	_after_mine("tap")


## The whole turn back at once. It is one more step, so Undo brings the tiles back to the table.
func _begin_again() -> void:
	_remember()
	work = game.table.duplicate(true)
	mine = game.hands[0].duplicate()
	Feedback.play("tap", self)
	persist()
	render()


func _after_mine(sound: String) -> void:
	_stop_looking()
	said = ""
	_begin_turn()
	Feedback.play(sound, self)
	persist()
	if game.is_over():
		_finish()
	render()
	_others()


func _finish() -> void:
	data["played"] = int(data["played"]) + 1
	if 0 in game.winners:
		data["won"] = int(data["won"]) + 1
	data["points"] = int(data["points"]) + int(game.points()[0])
	review.record_completion(int(data["played"]))
	persist()
	rack.newest = -1
	Feedback.play("solve" if 0 in game.winners else "page", self)
	if 0 in game.winners:
		motion.celebrate(fx_layer, table_view.get_global_rect().get_center(), [pal["lemon"], pal["main"], pal["mark"], Palette.INKS[2]])
	var run := _run
	if not instant:
		await get_tree().create_timer(1.6).timeout
		if run != _run or not is_inside_tree() or sheet_layer.get_child_count() > 0:
			return
	sheets.open_round()


## The results have been looked at: from now on the main button deals.
func seen_results() -> void:
	data["seen"] = true
	Save.write(data)


## A setting changed: it counts at once.
func settings_changed() -> void:
	persist()
	render()


## A round is over and the player goes on: the one pause where the system review request may appear.
func at_rest() -> void:
	review.maybe_request_review(RELEASE, game.is_over())


# ── render ──────────────────────────────────────────────────────────────────
func render() -> void:
	if table_view == null or not is_inside_tree():
		return
	var over: bool = game.is_over()
	table_view.still = instant or motion.reduced_motion
	table_view.chosen = chosen
	table_view.invite = I18n.t("The table is empty.") if not over else ""
	table_view.show_groups(work)
	table_view.accessibility_name = I18n.t("Table")
	rack.fill(Tiles.sorted(mine, data["by_number"]))
	rack.chosen = chosen
	rack.hinted = hinted
	rack.active = is_mine()
	rack.accessibility_name = I18n.t("Your tiles")
	rack.queue_redraw()
	sentence.text = Words.sentence(self)
	sentence.accessibility_name = sentence.text
	for i in chips.size():
		var c: Button = chips[i]
		c.show_as(game.hands[i + 1].size(), game.turn == i + 1 and not over, f_num, Fit.shown(20))
		c.accessibility_name = "%s: %d" % [Words.name_of(self, i + 1), game.hands[i + 1].size()]
	sort_btn.by_number = not data["by_number"]
	sort_btn.accessibility_name = I18n.t("Sort by number") if not data["by_number"] else I18n.t("Sort by color")
	undo_btn.disabled = _steps.is_empty() or not is_mine()
	hint_btn.disabled = not is_mine() and not over
	hint_btn.on = not hinted.is_empty()
	hint_btn.kind = "results" if over else "hint"
	hint_btn.accessibility_name = I18n.t("Points") if over else I18n.t("Hint")
	for b in [sort_btn, undo_btn, hint_btn]:
		b.queue_redraw()
	go_btn.text = Words.action(self)
	go_btn.accessibility_name = go_btn.text
	go_btn.disabled = not over and not is_mine()
	Screen.dress(self, go_btn, over or has_changed() or (is_mine() and _looked and _best.is_empty()))
	_fit_page()


func _input(e: InputEvent) -> void:
	if e is InputEventKey:
		using_keys = true
	elif e is InputEventMouseButton or e is InputEventScreenTouch:
		using_keys = false


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN:
			nudges.scheduler.set_in_session(true)
			if is_node_ready() and data.get("look") == "auto" and pal != Palette.tokens("auto") and sheet_layer.get_child_count() == 0:
				rebuild()
		NOTIFICATION_WM_GO_BACK_REQUEST:
			# Android's Back closes the sheet on top first, then saves and leaves.
			if is_node_ready() and not sheets.back():
				persist()
				quit_app.call()
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED:
			nudges.scheduler.set_in_session(false)
			if is_node_ready() and rack != null:
				let_go()
				persist()
				if what == NOTIFICATION_APPLICATION_PAUSED and Nudges.available():
					nudges.offer(not game.is_over() and game.opened[0], Words.name_of(self, 1), int(data["played"]), ReviewBridge.local_day_ordinal() + 2)


# ── QA hooks (tests, tools/qa_shot.gd, store capture): see qa_stage.gd ──────
func qa_reset(seed_value: int) -> void:
	QaStage.reset(self, seed_value)


func qa_play_moves(n: int) -> void:
	QaStage.play(self, n)


func qa_mode(mode: String) -> void:
	QaStage.enter(self, mode)
