extends Control
## Cribbage Table: state and flow. The rules are rules.gd, the computer's play thinking.gd, the
## places of the cards table.gd, everything around them hud.gd. Honey-maple board on a cabin
## table, cream cards. See ../DESIGN.md.

const R = preload("res://scripts/rules.gd")
const Thinking = preload("res://scripts/thinking.gd")
const CountLines = preload("res://scripts/count_lines.gd")
const LastHand = preload("res://scripts/last_hand.gd")
const I18n = preload("res://scripts/i18n.gd")
const Saves = preload("res://scripts/saves.gd")
const Language = preload("res://scripts/language.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Look = preload("res://scripts/kit/skin.gd")
const CardFace = preload("res://scripts/card.gd")
const PegBoard = preload("res://scripts/board.gd")
const TableLayout = preload("res://scripts/table.gd")
const Hud = preload("res://scripts/hud.gd")
const Sheets = preload("res://scripts/sheets.gd")
const Talk = preload("res://scripts/talk.gd")
const QA = preload("res://scripts/qa_hooks.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")

## Raise with every store release (the build number): the system review request is made at
## most once per release.
const RELEASE := 10

# ── tokens (DESIGN.md §Visual system) ───────────────────────────────────────
const TABLE := Color("#3B2A20")
const ON_TABLE := Color("#F3E6D3")
const CREAM := Color("#FFFBF2")
const INK := Color("#2A1E17")
const COBALT := Color("#2D5DA8")
const CRANBERRY := Color("#A12F3F")
const GOLD := Color("#E8B04A")
const CARD_RED := Color("#B3261E")
const CARD_BLUE := Color("#1F5AA6")
const CARD_GREEN := Color("#2E6B3A")
const CARD_BACK := Color("#6B4A33")

const SAVE := "user://playtest_v1.json"
const GOAL := 121
const COUNT_STEP_S := 1.4
const CPU_REVEAL_S := 0.6
const WIN_SHEET_S := 0.75
const REST_S := 2.0
const PAGE_TOP := 8
const PAGE_BOTTOM := 10
const COACH_STEPS := 3

# ── state ───────────────────────────────────────────────────────────────────
var scores: Array = [0, 0]
var before: Array = [0, 0]  # the back pegs: each score before its last change
var dealer := 0
var hands: Array = [[], []]
var kept: Array = [[], []]
var crib: Array = []  # your two cards first, then the computer's
var starter := -1
var stock: Array = []
var selected: Array = []
var seq: Array = []
var done: Array = []  # cards of counts that ended since your last card; they stay in sight, faded
var total := 0
var turn := 0
var last := -1
var passed: Array = [false, false]
var phase := "discard"  # discard, peg, counted, finished
var news: Array = []  # what happened since your last move; the status line shows the end of it
var why_text := ""
var hinted := false
var coach_step := 0
var reduced_motion := false
var instant := false  # tests only: no waiting, and a count is over at once
var four_colour := false
var teach := false  # a hint at every turn
var lang := ""
var best_hand := 0
var new_best := false
var next_seed := -1
var rng := RandomNumberGenerator.new()
# The count: steps are {stage, owner, label, pts, cards}. Only hands that count are in it.
var count_steps: Array = []
var count_index := 0
var count_dealer := 0
var count_base: Array = [0, 0]
# Computer cards played but shown face down until the reveal delay ends.
var held: Array = []
var last_hand: Dictionary = {}
var undo_stack: Array = []
# Table record (saved). A match counts once, when it ends in play.
var matches_played := 0
var matches_won := 0
var match_recorded := false
var record_before: Dictionary = {}  # what the menu shows while a count is still being revealed
var pending_round: Variant = null
var review := ReviewBridge.new()

var motion := Motion.new()
var margin: MarginContainer
var page: VBoxContainer
var scroll: ScrollContainer
var table: Control
var board: PegBoard
var fx_layer: Control
var sheet_layer: Control
var count_timer: Timer
var faces: Dictionary = {}
var look: Dictionary = {}
var f_title: Font
var f_num: Font
var f_ui: Font
var f_ui_bold: Font
var disc: Panel
var disc_top: Label
var disc_num: Label
var starter_tag: Label
var crib_tag: Label
var crib_peg: Control
var crib_spot: Panel
var tally: VBoxContainer
var hud
var layout
var layout_due := false
var sheets


func _ready() -> void:
	motion.owner = self
	# Every string is translated explicitly (I18n.t), so the scene must not translate it again.
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_load()
	review.load_state()
	I18n.apply(lang)
	_fonts()
	motion.reduced_motion = reduced_motion
	layout = TableLayout.new(self)
	sheets = Sheets.new(self)
	hud = Hud.new(self)
	_build()
	Display.watch(self)
	get_viewport().size_changed.connect(_layout)
	var restored := _restore_round(pending_round)
	pending_round = null
	if not restored:
		deal()
	elif phase == "peg":
		advance()
		persist()
	_layout()
	Language.relayout_soon(self)  # the page has its real width from the next frame on


## Android's Back: a sheet closes first (the language list returns to the menu); with no sheet
## open the game saves and leaves. Godot's own quit is off in project.godot.
func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_GO_BACK_REQUEST or sheets == null:
		return
	if sheets.is_open():
		sheets.back()
	else:
		persist()
		get_tree().quit()


func _fonts() -> void:
	f_title = Look.font("res://fonts/Lora-Variable.ttf", 700)
	f_num = Look.font("res://fonts/Lora-Variable.ttf", 700)  # digits only: no fallbacks
	f_ui = Look.font("res://fonts/Nunito-Variable.ttf", 600)
	f_ui_bold = Look.font("res://fonts/Nunito-Variable.ttf", 800)
	if not I18n.attach_fallbacks([f_ui, f_ui_bold, f_title]):
		TranslationServer.set_locale("en")
	look = {
		"paper": CREAM, "ink": INK, "red": CARD_RED, "blue": CARD_BLUE, "green": CARD_GREEN,
		"back": CARD_BACK, "back_ink": ON_TABLE, "edge": Color(0, 0, 0, 0.3), "select": GOLD,
		"font": Look.font("res://fonts/Nunito-Variable.ttf", 800), "radius": 8, "four_color": four_colour,
	}


# ── persistence ─────────────────────────────────────────────────────────────
func _load() -> void:
	var s := read_data()
	var v: Variant = s.get("scores")
	dealer = Saves.count_of(s, "dealer", 0, 1)
	if v is Array and v.size() == 2:
		var a: Variant = Saves.int_in(v[0], 0, GOAL)
		var b: Variant = Saves.int_in(v[1], 0, GOAL)
		if a != null and b != null:
			scores = [a, b]
	before = scores.duplicate()
	var bk: Variant = s.get("before")
	if bk is Array and bk.size() == 2:
		for p in 2:
			var n: Variant = Saves.int_in(bk[p], 0, scores[p])
			before[p] = n if n != null else scores[p]
	coach_step = Saves.count_of(s, "coach", 0 if s.is_empty() else COACH_STEPS, COACH_STEPS)
	reduced_motion = s.get("reduced_motion", false) == true
	four_colour = s.get("four_colour", false) == true
	teach = s.get("teach", false) == true
	best_hand = Saves.count_of(s, "best_hand", 0, 29)
	matches_played = Saves.count_of(s, "matches_played", 0, 100000)
	matches_won = Saves.count_of(s, "matches_won", 0, matches_played)
	lang = str(s.get("lang", ""))
	last_hand = LastHand.valid(s.get("last_hand"))
	pending_round = s.get("round")


## Snapshot of the hand in progress, or {} outside discard and peg.
func round_snapshot() -> Dictionary:
	if phase != "discard" and phase != "peg":
		return {}
	return {
		"hands": hands.duplicate(true), "kept": kept.duplicate(true), "crib": crib.duplicate(true),
		"starter": starter, "stock": stock.duplicate(true), "seq": seq.duplicate(true),
		"total": total, "turn": turn, "last": last, "passed": passed.duplicate(true),
		"phase": phase, "dealer": dealer,
	}


## Puts back a hand saved by round_snapshot(). Any doubt returns false and the caller deals fresh.
func _restore_round(saved: Variant) -> bool:
	var r := Saves.valid_round(saved, dealer) if winner() < 0 else {}
	if r.is_empty():
		return false
	for key in r:
		set(key, r[key])
	selected = []
	held = []
	count_steps = []
	count_index = 0
	hinted = false
	news = [I18n.t("Welcome back. Your hand is as you left it.")]
	_sync_board(true)
	return true


func persist() -> void:
	Saves.write(SAVE, {"scores": scores, "before": before, "dealer": dealer, "coach": coach_step, "reduced_motion": reduced_motion,
		"four_colour": four_colour, "teach": teach, "best_hand": best_hand, "lang": lang, "last_hand": last_hand,
		"round": round_snapshot(), "matches_played": matches_played, "matches_won": matches_won})


func read_data() -> Dictionary:
	return Saves.read(SAVE)


# ── build ───────────────────────────────────────────────────────────────────
func _build() -> void:
	hud.build_page()
	SafeArea.attach(scroll)
	scroll.resized.connect(func() -> void: Language.relayout_soon(self))
	page.minimum_size_changed.connect(func() -> void: Language.relayout_soon(self))
	table.resized.connect(layout.snap_place)
	fx_layer = _layer()
	sheet_layer = _layer()
	sheet_layer.layout_direction = I18n.direction()
	count_timer = Timer.new()
	count_timer.one_shot = true
	count_timer.wait_time = COUNT_STEP_S
	count_timer.timeout.connect(_on_count_timer)
	add_child(count_timer)


func _layer() -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	return c


## The page fills the visible height, so the table grows into spare room. On a wide window the
## page keeps the width of a table that hands can reach. Runs at most once a frame (relayout_soon).
func _layout() -> void:
	if scroll == null or scroll.size.x <= 1.0:
		return
	var side := int(maxf(14.0, (page_width() - 560.0) * 0.5))
	margin.add_theme_constant_override("margin_left", side)
	margin.add_theme_constant_override("margin_right", side)
	margin.custom_minimum_size.y = scroll.size.y
	layout.fit()
	render()


## The width there is. The scroll area itself grows when something in it is too wide.
func page_width() -> float:
	return minf(scroll.size.x, get_viewport_rect().size.x)


# ── flow: deal, throw, peg, count ───────────────────────────────────────────
func winner() -> int:
	for p in 2:
		if scores[p] >= GOAL:
			return p
	return -1


func who(p: int) -> String:
	return I18n.t("You") if p == 0 else I18n.t("Computer")


## Whose crib lies on the table: the dealer of the hand being played or counted.
func crib_owner() -> int:
	return count_dealer if not count_steps.is_empty() else dealer


## {cards, why} for the choice in front of you, from what you can see.
func advice() -> Dictionary:
	return Talk.advice(self)


## True while you choose cards.
func my_turn() -> bool:
	return phase == "discard" or (phase == "peg" and turn == 0)


func deal() -> void:
	count_timer.stop()
	count_steps = []
	count_index = 0
	new_best = false
	why_text = ""
	hinted = false
	undo_stack = []
	if winner() >= 0:
		phase = "finished"
		news = []
		render()
		return
	stock = R.shuffled(rng, next_seed)
	next_seed = -1
	hands = [[], []]
	kept = [[], []]
	crib = []
	selected = []
	seq = []
	done = []
	held = []
	total = 0
	starter = -1
	last = -1
	passed = [false, false]
	phase = "discard"
	for i in 6:
		hands[0].append(stock.pop_back())
		hands[1].append(stock.pop_back())
	hands[0].sort_custom(func(a: int, b: int) -> bool: return a % 13 < b % 13 if a % 13 != b % 13 else a < b)
	turn = 1 - dealer
	news = []
	_sync_board(true)
	# Save the fresh hand at once, so relaunching resumes it instead of redealing.
	persist()
	render()
	motion.stagger_in(hands[0].map(func(c: int) -> CardFace: return face(c)))


## A new match. The loser of the last one deals first; otherwise the first deal goes back and forth.
func restart() -> void:
	var w := winner()
	dealer = 1 - w if w >= 0 else matches_played % 2
	scores = [0, 0]
	before = [0, 0]
	match_recorded = false
	deal()


## A tap on one of your cards. In the pegging a second tap plays it.
func pick(c: int) -> void:
	if not my_turn() or not c in hands[0]:
		return
	hinted = false
	if phase == "discard":
		if c in selected:
			selected.erase(c)
		elif selected.size() < 2:
			selected.append(c)
		else:
			_say_no(c, I18n.t("Two cards are chosen. Tap one to take it back."))
			return
	elif total + R.value(c) > 31:
		_say_no(c, I18n.t("That would make %d. The limit is 31.") % (total + R.value(c)))
		return
	elif selected == [c]:
		human_play(c)
		return
	else:
		selected = [c]
	Feedback.play("tap", self)
	render()


func _say_no(c: int, text: String) -> void:
	motion.shake(face(c), 6.0)
	Feedback.play("error", self)
	news = [text]
	render()


func discard() -> void:
	if phase != "discard" or selected.size() != 2:
		return
	hinted = false
	for c in selected:
		hands[0].erase(c)
		crib.append(c)
	selected = []
	for c in Thinking.discards(hands[1], dealer == 1):
		hands[1].erase(c)
		crib.append(c)
	kept = hands.duplicate(true)
	starter = stock.pop_back()
	phase = "peg"
	news = []
	if coach_step == 0:
		coach_step = 1
	if R.rank(starter) == 11:
		_score(dealer, 2, I18n.t("Jack cut"))
	if not _check_finish():
		advance()
	persist()
	render()
	Feedback.play("place", self)


## Moves a player's pegs: the back one jumps over the front one, as on a real board.
func award(p: int, n: int) -> void:
	if n <= 0:
		return
	before[p] = scores[p]
	scores[p] = mini(GOAL, scores[p] + n)


## Points outside a play: "Go · You +1".
func _score(p: int, n: int, what: String) -> void:
	award(p, n)
	news.append("%s · %s +%d" % [what, who(p), n])
	board.flash_chip(p, "+%d" % n)


## Ends the match if someone reached 121 during the pegging.
func _check_finish() -> bool:
	if winner() < 0 or phase != "peg":
		return false
	phase = "finished"
	undo_stack = []
	_record_match()
	_win_soon()
	return true


func _win_soon() -> void:
	if not is_inside_tree():
		return
	get_tree().create_timer(0.0 if instant else WIN_SHEET_S).timeout.connect(_show_win)
	get_tree().create_timer(REST_S).timeout.connect(at_rest)


## A sheet that is open when the match ends is left alone; the result comes once it is closed.
func _show_win() -> void:
	if phase != "finished":
		return
	if sheets.is_open():
		if sheets.page != "win":
			get_tree().create_timer(0.4).timeout.connect(_show_win)
		return
	sheets.show_win()


## The one place for the system review request: a finished match, saved, nothing moving.
func at_rest() -> void:
	review.maybe_request_review(RELEASE, phase == "finished")


func reset_count() -> void:
	var lead := 1 - last if last >= 0 else turn
	done = done + seq
	seq = []
	total = 0
	passed = [false, false]
	last = -1
	turn = lead if not hands[lead].is_empty() else 1 - lead


func play_card(p: int, c: int) -> void:
	if phase != "peg" or p != turn or not c in R.legal(hands[p], total):
		return
	var pts := R.peg_points(seq, c, total)
	hands[p].erase(c)
	total += R.value(c)
	seq = seq + [c]
	if p == 1 and not reduced_motion and not instant and is_inside_tree():
		held.append(c)
		get_tree().create_timer(CPU_REVEAL_S).timeout.connect(_reveal.bind(c))
	last = p
	selected = []
	var line := "%s: %s" % [who(p), R.name_card(c)]
	if pts > 0:
		line += " +%d" % pts
		award(p, pts)
		board.flash_chip(p, "+%d" % pts)
	news.append(line)
	if _check_finish():
		return
	turn = 1 - p
	if total == 31:
		reset_count()
	elif hands[0].is_empty() and hands[1].is_empty():
		_score(p, 1, I18n.t("Last card"))
		if not _check_finish():
			reset_count()


## Turns a computer card face up once its reveal delay has passed.
func _reveal(c: int) -> void:
	held.erase(c)
	render()


## Runs forced passes and the computer's plays; stops where you have a choice.
func advance() -> void:
	for step in range(40):
		if phase != "peg":
			return
		if hands[0].is_empty() and hands[1].is_empty():
			count_round()
			return
		if passed[turn] or R.legal(hands[turn], total).is_empty():
			passed[turn] = true
			if not passed[1 - turn]:
				if turn == 0 and not hands[0].is_empty():
					news.append(I18n.t("No card of yours fits."))
				turn = 1 - turn
				continue
			if last >= 0:
				_score(last, 1, I18n.t("Go"))
				if _check_finish():
					return
			reset_count()
			continue
		if turn == 0:
			return
		play_card(1, computer_choice())


## The computer sees its own cards, the starter and what has been played. Nothing else.
func computer_choice() -> int:
	return Thinking.choose(hands[1], seq, total, seen_by(1), hands[0].size())["card"]


func seen_by(p: int) -> Array:
	var own: Array = crib.slice(0, 2) if p == 0 else crib.slice(2, 4)
	var played: Array = kept[1 - p].filter(func(c: int) -> bool: return not c in hands[1 - p])
	return kept[p] + own + played + [starter]


func human_play(c: int) -> void:
	if phase != "peg" or turn != 0 or not c in R.legal(hands[0], total):
		return
	undo_stack.append({"round": round_snapshot(), "scores": scores.duplicate(), "before": before.duplicate()})
	hinted = false
	news = []
	done = []
	play_card(0, c)
	if coach_step == 1:
		coach_step = 2
	Feedback.play("place", self)
	advance()
	persist()
	render()


# ── the count ───────────────────────────────────────────────────────────────
## Counts the hands in order: the other player's, the dealer's, the crib. The first to 121 has
## won, and what would come after is not counted.
func count_round() -> void:
	if phase != "peg":
		return
	undo_stack = []
	record_before = {"played": matches_played, "won": matches_won, "best": best_hand}
	count_base = scores.duplicate()
	count_dealer = dealer
	count_steps = []
	var stages := [[kept[1 - dealer], 1 - dealer], [kept[dealer], dealer], [crib, dealer]]
	var counted := 0
	for stage in 3:
		var p: int = stages[stage][1]
		for ln in CountLines.lines(stages[stage][0], starter, stage == 2):
			count_steps.append({"stage": stage, "owner": p, "label": ln["label"], "pts": ln["pts"], "cards": ln["cards"]})
		award(p, int(R.hand_points(stages[stage][0], starter, stage == 2)["total"]))
		counted += 1
		if winner() >= 0:
			break
	last_hand = LastHand.make(kept, crib, starter, dealer, counted)
	if dealer == 1 or counted > 1:  # only a hand that was counted can be your best
		var mine := int(R.hand_points(kept[0], starter)["total"])
		new_best = mine >= 8 and mine > best_hand
		best_hand = maxi(best_hand, mine)
	phase = "counted"
	count_index = 0
	dealer = 1 - dealer
	if winner() >= 0:
		# Recorded now so a relaunch in the middle of the count cannot lose the finished match.
		_record_match()
	persist()
	if instant:
		count_index = count_steps.size()
		_finish_count()
	elif not reduced_motion:  # with Reduce motion nothing moves by itself: the key shows each line
		count_timer.start(COUNT_STEP_S)


## The step on the table: the one last revealed, or the first hand with nothing lit yet.
func count_step() -> Dictionary:
	if count_index == 0:
		return {"stage": 0, "owner": 1 - count_dealer, "label": "", "pts": 0, "cards": []}
	return count_steps[count_index - 1]


## The count waits while a sheet is open.
func _on_count_timer() -> void:
	if sheets.is_open():
		count_timer.start(COUNT_STEP_S)
	else:
		_reveal_next()


## Games, wins and best hand for the menu, without giving away a count that is still running.
func record() -> Dictionary:
	if phase == "counted" and count_index < count_steps.size():
		return record_before
	return {"played": matches_played, "won": matches_won, "best": best_hand}


func _reveal_next() -> void:
	count_timer.stop()
	if phase != "counted" or count_index >= count_steps.size():
		return
	if coach_step == 2:
		coach_step = COACH_STEPS
		persist()
	count_index += 1
	news = []
	var st := count_step()
	if int(st["pts"]) > 0:
		board.flash_chip(int(st["owner"]), "+%d" % int(st["pts"]))
		Feedback.play("chime", self)
	else:
		Feedback.play("tap", self)
	if count_index < count_steps.size():
		if not reduced_motion:
			count_timer.start(COUNT_STEP_S)
	else:
		_finish_count()
	render()


func _finish_count() -> void:
	count_timer.stop()
	news = []
	if new_best:
		news.append(I18n.t("New best hand: %d.") % best_hand)
		motion.pulse(hud.plaques[0]["box"], 0.06)
	if winner() >= 0:
		phase = "finished"
		_win_soon()
	else:
		news.append(I18n.t("You deal next.") if dealer == 0 else I18n.t("Computer deals next."))
	render()


## Counts the match once, however often the end is reached.
func _record_match() -> void:
	if match_recorded:
		return
	match_recorded = true
	matches_played = mini(matches_played + 1, 100000)
	if winner() == 0:
		matches_won = mini(matches_won + 1, matches_played)
	review.record_completion(maxi(matches_played, review.completions() + 1))


## The main button.
func act() -> void:
	match phase:
		"discard":
			discard()
		"peg":
			if turn == 0 and selected.size() == 1:
				human_play(selected[0])
		"counted":
			if count_index < count_steps.size():
				_reveal_next()
			else:
				deal()
		"finished":
			restart()


# ── hint and undo ───────────────────────────────────────────────────────────
## Shows what the computer would do in your place: it lifts the cards and says why behind "?".
func hint() -> void:
	if not my_turn():
		return
	var h := advice()
	selected = h["cards"]
	why_text = h["why"]
	hinted = true
	Feedback.play("chime", self)
	render()


## You can take back a card in the pegging. A throw stays: the starter has been seen.
func can_undo() -> bool:
	return phase == "peg" and not undo_stack.is_empty()


func undo() -> void:
	if not can_undo():
		return
	var snap: Dictionary = undo_stack.pop_back()
	scores = snap["scores"]
	before = snap["before"]
	_restore_round(snap["round"])
	news = [I18n.t("Undone.")]
	done = []
	persist()
	Feedback.play("page", self)
	render()


## Switches the game's language ("" follows the device), saves it and rebuilds the screen.
func set_language(code: String) -> void:
	Language.switch(self, code)


# ── render ──────────────────────────────────────────────────────────────────
func _sync_board(instant: bool = false) -> void:
	for p in 2:
		board.set_goal(p, shown_score(p), before[p] if count_steps.is_empty() else _count_back(p), instant)


## The score to show: the true one, except while a count is being revealed.
func shown_score(p: int) -> int:
	if count_steps.is_empty():
		return scores[p]
	return mini(GOAL, count_base[p] + _count_sum(p, -1))


## The back peg during the count: where the front peg stood when this hand's count began.
func _count_back(p: int) -> int:
	var stage: int = count_step()["stage"]
	var here := 0
	if int(count_step()["owner"]) == p:
		here = _count_sum(p, stage)
	var at := shown_score(p) - here
	return at if here > 0 else mini(before[p], shown_score(p))


## Points revealed so far for player p, in one stage or (-1) in all.
func _count_sum(p: int, stage: int) -> int:
	var sum := 0
	for k in count_index:
		var st: Dictionary = count_steps[k]
		if int(st["owner"]) == p and (stage < 0 or int(st["stage"]) == stage):
			sum += int(st["pts"])
	return sum


func status_text() -> String:
	return Talk.status(self)


func render() -> void:
	if not is_inside_tree() or hud == null or not hud.built:
		return
	hud.render()
	_sync_board()
	layout.place_all()


func face(c: int) -> CardFace:
	if faces.has(c):
		return faces[c]
	var f := CardFace.new()
	f.show_card(c, look)
	f.pressed.connect(pick.bind(c))
	table.add_child(f)
	faces[c] = f
	return f


# ── QA hooks (qa_hooks.gd; tools/qa_shot.gd, store capture and tests) ────────
func qa_reset(seed_value: int, first_dealer: int = 0) -> void:
	QA.reset(self, seed_value, first_dealer)


func qa_mode(mode: String) -> void:
	QA.mode(self, mode)
