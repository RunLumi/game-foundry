extends Control
## Checkers Porch: presentation and flow. Rules: rules.gd. Computer neighbours: ai.gd.
## Board view: board.gd. Sheets (Menu, result, confirm): sheets.gd. Tokens and copy:
## palette.gd. Identity and motion: ../DESIGN.md.

const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const P = preload("res://scripts/palette.gd")
const BoardView = preload("res://scripts/board.gd")
const SheetsView = preload("res://scripts/sheets.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Save = preload("res://scripts/save.gd")
const PlaqueView = preload("res://scripts/plaque.gd")
const HintReason = preload("res://scripts/hint_reason.gd")
const Ledger = preload("res://scripts/ledger.gd")
const I18n = preload("res://scripts/i18n.gd")
const Language = preload("res://scripts/language.gd")
const Fit = preload("res://scripts/fit.gd")
const LookBack = preload("res://scripts/look_back.gd")
const Thinker = preload("res://scripts/thinker.gd")
const Page = preload("res://scripts/page.gd")
const Talk = preload("res://scripts/talk.gd")
const QA = preload("res://scripts/qa_hooks.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")

## Raise with every store release (the build number): the system review request is made at
## most once per release.
const RELEASE := 11
const REST_S := 1.5
const AI_DELAY := 0.5

# ── state (persisted; the game itself lives in `history`'s last entry) ──────
var board: Array = R.start()
var to_move: int = R.DARK
var history: Array = []
var opponent := 0
var next_opponent := 0
var two_player := false
var next_two_player := false
var jumps_required := true
var show_risk := false
var over := false
var result := ""
var moves_made := 0
var kings_made := 0
var taken_by_you := 0
var taken_by_them := 0
var wins: Array = [0, 0, 0]
var losses: Array = [0, 0, 0]
var draws: Array = [0, 0, 0]
var fewest: Array = [0, 0, 0]
var finished := 0
var lost_run := 0
## Played on from an earlier turn after a loss: no records.
var practice := false
var lang := ""
var best_kings := 0
var coach_step := 0
var reduced_motion := false
var last_path: Array = []
# ── not persisted ───────────────────────────────────────────────────────────
var rng := RandomNumberGenerator.new()
var selected := -1
var prefix: Array = []
var legal: Array = []
var ai_wait := false
var ai_token := 0
var hint_path: Array = []
## The last hint's one-sentence reason, shown under "Why?" in the help sheet.
var last_hint_why := ""
var taken_marks: Array = []
var note := ""
var qa_hold := false
var result_waits := false
var waiting_result: Array = []
var found: Dictionary = {}  # the look back's answer for the finished game
var thinker := Thinker.new()
var review := ReviewBridge.new()
var layout_due := false
var motion := Motion.new()
var f_display: Font
var f_ui: Font
var f_ui_bold: Font
var scroll: ScrollContainer
var margin_box: MarginContainer
var page: VBoxContainer
var board_view: BoardView
var sheets: SheetsView
var fx_layer: Control
var sheet_layer: Control
var opp_plaque: PlaqueView
var you_plaque: PlaqueView
var coach_box: PanelContainer
var spacer_a: Control
var spacer_b: Control
var compact := false
var tight := false
var laid_out_for: Array = []
var coach_label: Label
var status_label: Label
var title_label: Label
var title_room := 0.0
var page_wide := 359.0
var undo_btn: Button
var hint_btn: Button
var new_btn: Button


func _ready() -> void:
	motion.owner = self
	# Every string is translated explicitly (I18n.t), so the scene must not translate it again.
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	thinker.threaded = DisplayServer.get_name() != "headless"
	add_child(thinker)
	R.neighbours()  # filled before a thread reads it
	rng.randomize()
	_load()
	review.load_state()
	I18n.apply(lang)
	_fonts()
	motion.reduced_motion = reduced_motion
	build_page()
	render()
	Display.watch(self)
	get_viewport().size_changed.connect(_layout)
	_layout()
	Language.relayout_soon(self)
	if over:
		_show_result.call_deferred()
	elif to_move == R.LIGHT and not two_player:
		_schedule_ai()


## Android's Back: a sheet closes first; with none open the game saves and leaves.
func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_GO_BACK_REQUEST or sheets == null:
		return
	if sheets.page != "":
		sheets.back()
	else:
		persist()
		get_tree().quit()


func _fonts() -> void:
	f_display = Look.font(P.FONT_DISPLAY, 700, {}, {"lnum": 1})
	f_ui = Look.font(P.FONT_UI, 500)
	f_ui_bold = Look.font(P.FONT_UI, 600)
	if not I18n.attach_fallbacks([f_ui, f_ui_bold, f_display]):
		TranslationServer.set_locale("en")  # no font draws this language here: English, not blanks


# ── persistence ─────────────────────────────────────────────────────────────
## Loads settings, records and the game. Any field that fails validation falls back to
## its default, and a game that fails validation starts fresh; nothing here can crash.
func _load() -> void:
	var s := Save.read()
	if s.is_empty():
		history = Save.fresh_history(board, to_move)
		return
	opponent = Save.int_in(s.get("opponent"), 0, P.NEIGHBOURS.size() - 1, 0)
	next_opponent = Save.int_in(s.get("next_opponent"), 0, P.NEIGHBOURS.size() - 1, 0)
	if s.get("two") is bool:
		two_player = s["two"]
	if s.get("next_two") is bool:
		next_two_player = s["next_two"]
	if s.get("jumps") is bool:
		jumps_required = s["jumps"]
	if s.get("show_risk") is bool:
		show_risk = s["show_risk"]
	coach_step = Save.int_in(s.get("coach"), 0, P.COACH.size(), 0)
	reduced_motion = s.get("reduced_motion") == true
	wins = Save.counts(s.get("wins"), P.NEIGHBOURS.size())
	losses = Save.counts(s.get("losses"), P.NEIGHBOURS.size())
	draws = Save.counts(s.get("draws"), P.NEIGHBOURS.size())
	fewest = Save.counts(s.get("fewest"), P.NEIGHBOURS.size())
	best_kings = Save.int_in(s.get("best_kings"), 0, 12, 0)
	finished = Save.int_in(s.get("finished"), 0, 1000000, 0)
	lost_run = Save.int_in(s.get("lost_run"), 0, 1000, 0)
	practice = s.get("practice") == true
	lang = s["lang"] if s.get("lang") is String and I18n.is_known(s["lang"]) else ""
	last_path = Save.valid_path(s.get("last_path"))
	history = Save.valid_history(s.get("history"))
	if history.is_empty():
		history = Save.fresh_history(board, to_move)
		return
	var last: Dictionary = history[history.size() - 1]
	board = last["board"]
	to_move = last["side"]
	var st: Array = last["stats"]
	moves_made = st[0]
	kings_made = st[1]
	taken_by_you = st[2]
	taken_by_them = st[3]
	_refresh_over()


func _refresh_over() -> void:
	over = false
	result = ""
	var w := R.winner(board, to_move, jumps_required)
	if w != 0:
		over = true
		result = _outcome(w)
	elif R.is_draw(history):
		over = true
		result = "draw"


func persist() -> void:
	var trimmed: Array = history.slice(maxi(0, history.size() - Save.SAVE_HISTORY))
	if trimmed.size() < history.size() and trimmed.size() > 1 and int(trimmed[0]["side"]) == R.LIGHT:
		trimmed = trimmed.slice(1)  # undo ends on your turn
	Save.write({"history": trimmed, "opponent": opponent, "next_opponent": next_opponent,
		"two": two_player, "next_two": next_two_player, "jumps": jumps_required, "show_risk": show_risk, "last_path": last_path, "coach": coach_step,
		"reduced_motion": reduced_motion, "wins": wins, "losses": losses, "draws": draws,
		"fewest": fewest, "best_kings": best_kings, "finished": finished, "lost_run": lost_run,
		"practice": practice, "lang": lang})


## The saved state (validated by _load when a game starts).
func read_data() -> Dictionary:
	return Save.read()


# ── layout ──────────────────────────────────────────────────────────────────
func build_page() -> void:
	Page.build(self)
	SafeArea.attach(scroll)


func _layout() -> void:
	if is_inside_tree() and board_view != null:
		Page.layout(self)


# ── rules state helpers ─────────────────────────────────────────────────────
func _can_play() -> bool:
	return not over and not ai_wait and (to_move == R.DARK or two_player)


func _can_undo() -> bool:
	if two_player:
		return not over and history.size() >= 2
	return _can_play() and history.size() >= 2


func _refresh_legal() -> void:
	legal = R.legal_moves(board, to_move, jumps_required) if (not over and (to_move == R.DARK or two_player)) else []


func side_name(side: int) -> String:
	return I18n.t("Dark") if side == R.DARK else I18n.t("Light")


## The result key for side `w` winning: "dark"/"light" in two-player mode, else "win"/"loss".
func _outcome(w: int) -> String:
	if two_player:
		return "dark" if w == R.DARK else "light"
	return "win" if w == R.DARK else "loss"


func _clear_selection() -> void:
	selected = -1
	prefix = []


static func _starts_with(path: Array, pre: Array) -> bool:
	for k in pre.size():
		if path[k] != pre[k]:
			return false
	return true


## Squares the selected piece can move to next (continuing its current path).
func _dests() -> Array:
	var out: Array = []
	if selected < 0:
		return out
	for m in legal:
		var p: Array = m["path"]
		if p.size() > prefix.size() and _starts_with(p, prefix) and not out.has(p[prefix.size()]):
			out.append(p[prefix.size()])
	return out


func _exact(p: Array) -> Dictionary:
	for m in legal:
		if m["path"] == p:
			return m
	return {}


func _jumps_available() -> bool:
	return jumps_required and not R.jumper_squares(legal).is_empty()


# ── taps ────────────────────────────────────────────────────────────────────
## One dark square tapped: select a piece, move the selected piece, or refuse with a reason.
func tap_square(i: int) -> void:
	taken_marks = []
	note = ""
	hint_path = []
	if over:
		render()
		return
	if not _can_play():
		note = I18n.t(P.THINKING) % P.name_of(opponent) if ai_wait else I18n.t(P.YOUR_MOVE)
		render()
		return
	motion.press(board_view.button(i))
	_refresh_legal()
	if selected >= 0 and _dests().has(i):
		_step(i)
		return
	var v: int = board[i]
	if v * to_move > 0:
		if i == selected:
			_clear_selection()
			render()
		else:
			_select(i)
		return
	if selected >= 0:
		_clear_selection()
		render()
		return
	if v * to_move < 0:
		if two_player:
			_refuse(I18n.t("It is Dark's turn.") if to_move == R.DARK else I18n.t("It is Light's turn."), i)
		else:
			_refuse(I18n.t("That piece belongs to %s.") % P.name_of(opponent), i)
	elif two_player:
		_refuse(I18n.t("Tap a dark piece.") if to_move == R.DARK else I18n.t("Tap a light piece."), i)
	else:
		_refuse(I18n.t("Tap one of your dark pieces."), i)


func _select(i: int) -> void:
	if not R.from_squares(legal).has(i):
		_refuse(I18n.t(P.JUMP_REQUIRED) if _jumps_available() else I18n.t(P.NO_MOVE), i)
		return
	selected = i
	prefix = [i]
	if coach_step == 0 and to_move == R.DARK:
		coach_step = 1
		persist()
	render()


## Moves the selected piece to `d`. A complete move plays at once; a multi-jump with one
## way on continues by itself until the sequence is complete.
func _step(d: int) -> void:
	var nxt: Array = prefix + [d]
	var exact := _exact(nxt)
	if not exact.is_empty():
		_play(exact, true)
		return
	prefix = nxt
	var ds := _dests()
	while ds.size() == 1:
		prefix = prefix + [ds[0]]
		exact = _exact(prefix)
		if not exact.is_empty():
			_play(exact, true)
			return
		ds = _dests()
	render()


func _refuse(text: String, i: int) -> void:
	note = text
	motion.shake(board_view.button(i))
	if text == I18n.t(P.JUMP_REQUIRED):
		for j in R.jumper_squares(legal):
			motion.pulse(board_view.button(j))
		if coach_step == 2 and to_move == R.DARK:
			coach_step = 3
			persist()
	render()


# ── turns ───────────────────────────────────────────────────────────────────
func _play(mv: Dictionary, by_player: bool) -> void:
	var prev: Array = board
	var path: Array = mv["path"]
	var caps: Array = mv["captures"]
	var mover := to_move
	history = R.record(history, board, mv)
	board = R.apply(board, mv)
	to_move = -mover
	last_path = path
	if by_player or two_player:
		taken_marks = []
	else:
		taken_marks = caps.duplicate()
	_clear_selection()
	# Stats follow the mover: Dark's moves and captures are yours, Light's are theirs.
	if mover == R.DARK:
		moves_made += 1
		taken_by_you += caps.size()
		if mv["crowns"]:
			kings_made += 1
		if coach_step == 1:
			coach_step = 2
		if not caps.is_empty() and coach_step == 2:
			coach_step = 3
	else:
		taken_by_them += caps.size()
	history[history.size() - 1]["stats"] = [moves_made, kings_made, taken_by_you, taken_by_them]
	note = Talk.move_note(self, mover, by_player, caps.size(), mv["crowns"])
	if _check_end():
		return
	render()
	if not (motion.reduced_motion or DisplayServer.get_name() == "headless"):
		board_view.slide(path, prev, caps)
	if (by_player or two_player) and mv["crowns"]:
		_crown_moment(path[path.size() - 1])
	else:
		motion.pop(board_view.button(path[path.size() - 1]))
	persist()
	_schedule_ai()


## Ends the game if the side to move has no legal move or the position is drawn.
func _check_end() -> bool:
	var w := R.winner(board, to_move, jumps_required)
	if w != 0:
		_finish(_outcome(w))
		return true
	if R.is_draw(history):
		_finish("draw")
		return true
	return false


func _finish(res: String) -> void:
	over = true
	result = res
	ai_wait = false
	ai_token += 1
	finished += 1
	_clear_selection()
	var i := opponent
	var before: Array = Ledger.earned(wins, best_kings)
	# Two players on one phone, and games played on from an earlier turn, keep no records.
	if not two_player and not practice:
		lost_run = lost_run + 1 if res == "loss" else 0
		if res == "win":
			wins = Save.with(wins, i, Save.at(wins, i) + 1)
			if Save.at(fewest, i) == 0 or moves_made < Save.at(fewest, i):
				fewest = Save.with(fewest, i, moves_made)
			best_kings = maxi(best_kings, kings_made)
		elif res == "loss":
			losses = Save.with(losses, i, Save.at(losses, i) + 1)
		else:
			draws = Save.with(draws, i, Save.at(draws, i) + 1)
	persist()
	render()
	review.record_completion(maxi(finished, review.completions() + 1))
	get_tree().create_timer(REST_S).timeout.connect(_at_rest)
	if res in ["win", "dark", "light"]:
		_ceremony()
	var fresh := Ledger.newly(before, Ledger.earned(wins, best_kings))
	if sheets.page in ["", "result"]:
		_show_result(fresh)
	else:
		waiting_result = fresh  # never under a finger that is aiming at another sheet
		result_waits = true


## The one place for the system review request: a finished game, saved, nothing moving.
func _at_rest() -> void:
	review.maybe_request_review(RELEASE, over)


func _show_result(fresh: Array = []) -> void:
	if two_player:
		sheets.show_two_result(result, history.size() - 1, R.draw_reason(history))
		return
	sheets.show_result({"res": result, "moves": moves_made, "kings": kings_made, "level": opponent, "fresh": fresh,
		"next": Ledger.next_neighbour(result, opponent, lost_run), "why": R.draw_reason(history), "practice": practice})
	if result == "loss" and not found.is_empty():
		sheets.show_look_back(found)
	elif result == "loss":
		thinker.run(LookBack.find.bind(history.duplicate(), R.DARK, jumps_required), _on_looked_back)


## Called when the last sheet has closed.
func on_sheets_closed() -> void:
	if result_waits and over:
		result_waits = false
		_show_result(waiting_result)


func _on_looked_back(answer: Dictionary) -> void:
	if over and result == "loss":
		found = answer
		sheets.show_look_back(answer)


## Back to the last turn that was still level, with the better move shown. What follows is
## practice: the lost game stays in the records and this one is not counted.
func go_back() -> void:
	if found.is_empty() or not over:
		return
	var better: Dictionary = found["move"]
	history = history.slice(0, int(found["at"]) + 1)
	found = {}
	practice = true
	_take_position()
	over = false
	result = ""
	sheets.close_all()
	hint_path = better["path"]
	last_hint_why = HintReason.reason(board, better, R.DARK, jumps_required)
	note = I18n.t("You were level here. This move keeps it so.")
	persist()
	render()


## The board, the turn and the counts of the last entry in `history`.
func _take_position() -> void:
	var e: Dictionary = history[history.size() - 1]
	board = e["board"]
	to_move = e["side"]
	var st: Array = e.get("stats", [0, 0, 0, 0])
	moves_made = st[0]
	kings_made = st[1]
	taken_by_you = st[2]
	taken_by_them = st[3]
	last_path = []
	hint_path = []
	taken_marks = []
	_clear_selection()


func _schedule_ai() -> void:
	if qa_hold or over or two_player or to_move != R.LIGHT:
		render()
		return
	ai_wait = true
	ai_token += 1
	var tok := ai_token
	render()
	var delay := 0.0 if DisplayServer.get_name() == "headless" else AI_DELAY
	get_tree().create_timer(delay).timeout.connect(_on_ai_timer.bind(tok))


func _on_ai_timer(tok: int) -> void:
	if tok != ai_token or over:
		return
	_ai_reply()


## The computer thinks away from the board (thinker.gd); in tests it answers at once.
func _ai_reply() -> void:
	if over or to_move != R.LIGHT:
		ai_wait = false
		render()
		return
	var tok := ai_token
	thinker.run(AI.choose.bind(board, R.LIGHT, jumps_required, opponent, rng, history.duplicate()), func(pick: Dictionary) -> void:
		if tok == ai_token and not over and to_move == R.LIGHT:
			_ai_play(pick["move"]))


func _ai_play(mv: Dictionary) -> void:
	ai_wait = false
	if mv.is_empty():
		_finish("win")
		return
	_play(mv, false)


func _crown_moment(i: int) -> void:
	Feedback.play("chime", fx_layer)
	motion.celebrate(fx_layer, board_view.centre_global(i), [P.LANTERN, P.BRASS, P.IVORY])


func _ceremony() -> void:
	motion.sweep(board_view.buttons, P.LANTERN)
	motion.celebrate(fx_layer, board_view.get_global_rect().get_center(), [P.LANTERN, P.BRASS, P.IVORY])


# ── buttons ─────────────────────────────────────────────────────────────────
func undo() -> void:
	taken_marks = []
	note = ""
	if not _can_undo():
		render()
		return
	history.pop_back()
	# Two players: one move goes back, so the turn returns to whoever made it.
	while not two_player and history.size() > 1 and history[history.size() - 1]["side"] != R.DARK:
		history.pop_back()
	_take_position()
	persist()
	_schedule_ai()  # the oldest entry kept may be the computer's turn; otherwise this only draws


## Shows a move; once the game is over the same key opens the result again ("Why?").
func hint() -> void:
	if over:
		_show_result()
		return
	note = ""
	hint_path = []
	if not _can_play():
		render()
		return
	_clear_selection()
	var asked := board
	thinker.run(AI.choose.bind(board, to_move, jumps_required, 2, null, history.duplicate()), func(pick: Dictionary) -> void:
		if asked == board and _can_play():
			_show_hint(pick["move"]))
	render()


## The arrow on the board is the hint; the reason waits behind "?" > Why?.
func _show_hint(mv: Dictionary) -> void:
	if mv.is_empty():
		return
	hint_path = mv["path"]
	if two_player:
		note = I18n.t("Hint for Dark is shown.") if to_move == R.DARK else I18n.t("Hint for Light is shown.")
		last_hint_why = HintReason.reason(board, mv, to_move, jumps_required, "the search")
	else:
		note = I18n.t("Hint: %s's move is shown.") % P.name_of(2)
		last_hint_why = HintReason.reason(board, mv, R.DARK, jumps_required)
	render()


## Opens the "?" help sheet. The control that has focus now is remembered, so closing the
## sheet puts focus back where it was.
func open_help() -> void:
	sheets.show_help(last_hint_why, get_viewport().gui_get_focus_owner())


func close_help() -> void:
	sheets.close_all()


func _got_it() -> void:
	coach_step = P.COACH.size()
	persist()
	render()


func _on_new_game() -> void:
	if over:
		new_game_confirmed()
	else:
		sheets.confirm_new_game()


func new_game_confirmed() -> void:
	new_game()
	sheets.close_all()


func new_game() -> void:
	taken_marks = []
	opponent = next_opponent
	two_player = next_two_player
	board = R.start()
	to_move = R.DARK
	history = Save.fresh_history(board, to_move)
	over = false
	result = ""
	practice = false
	result_waits = false
	found = {}
	thinker.drop()
	moves_made = 0
	kings_made = 0
	taken_by_you = 0
	taken_by_them = 0
	last_path = []
	hint_path = []
	last_hint_why = ""
	ai_wait = false
	ai_token += 1
	note = ""
	_clear_selection()
	persist()
	render()


func open_menu(animate: bool = true) -> void:
	sheets.open_menu(animate)


func set_language(code: String) -> void:
	Language.switch(self, code)


func set_reduced_motion(on: bool) -> void:
	reduced_motion = on
	motion.reduced_motion = on
	persist()


## A changed rule makes a search under way, and a hint, worthless: both start again.
func set_jumps_required(on: bool) -> void:
	jumps_required = on
	note = ""
	hint_path = []
	_clear_selection()
	persist()
	if over:
		render()
		return
	thinker.drop()
	ai_wait = false
	if not _check_end():
		_schedule_ai()


func set_show_risk(on: bool) -> void:
	show_risk = on
	persist()
	render()


func pick_neighbour(i: int) -> void:
	next_opponent = i
	next_two_player = false
	persist()
	sheets.open_menu(false)


## Two people share this phone from the next game (Dark at the bottom, Light at the top).
func pick_two_player() -> void:
	next_two_player = true
	persist()
	sheets.open_menu(false)


## Starts the next game against neighbour i, as suggested on the result card.
func play_next(i: int) -> void:
	next_opponent = i
	persist()
	new_game_confirmed()


func replay_tips() -> void:
	coach_step = 0
	persist()
	sheets.close_all()
	render()


# ── render ──────────────────────────────────────────────────────────────────
func render() -> void:
	_refresh_legal()
	if title_room > 0.0:
		Page.fit_title(self, title_room)
	var opp := P.name_of(opponent)
	var ringed := R.from_squares(legal)
	var dests := _dests()
	var risk_side := to_move if two_player else R.DARK
	var risk: Array = R.at_risk(board, risk_side) if (show_risk and not over) else []
	if two_player:
		opp = I18n.t("Light")
	board_view.show_view({"board": board, "selected": selected, "ringed": ringed, "dests": dests,
		"last": last_path, "hint": hint_path, "opponent": opp, "risk": risk, "taken": taken_marks,
		"two": two_player, "mover": to_move})
	var wide := page_wide - 30.0
	if two_player:
		opp_plaque.show_text(I18n.t("Light"), I18n.t("Player 2"), R.count(board, R.LIGHT), taken_by_them, compact, wide)
		you_plaque.show_text(I18n.t("Dark"), I18n.t("Player 1"), R.count(board, R.DARK), taken_by_you, compact, wide)
	else:
		opp_plaque.show_text(opp, P.temperament(opponent), R.count(board, R.LIGHT), taken_by_them, compact, wide)
		you_plaque.show_text(I18n.t("You"), I18n.t("Practice") if practice else I18n.t("Dark"), R.count(board, R.DARK), taken_by_you, compact, wide)
	status_label.text = Talk.status(self)
	Fit.text(status_label, status_label.text, 18, page_wide - 30.0)
	if Fit.width(status_label, status_label.text) > page_wide - 30.0:
		# Two lines: with Larger text at the normal size, or the keys would leave the screen.
		Fit.text(status_label, status_label.text, 13 if Display.large_text else 18, page_wide - 30.0, 2)
	hint_btn.text = I18n.t("Why?") if over else I18n.t("Hint")
	for b in [undo_btn, hint_btn, new_btn]:
		var room := (page_wide - 16.0) / 3.0 - 26.0
		Fit.text(b, b.text, 18, room)  # one line if it can be, two if not
		if Fit.width(b, b.text) > room:
			Fit.text(b, b.text, 18, room, 2, 48.0)
	undo_btn.disabled = not _can_undo()
	hint_btn.disabled = not _can_play() and not over
	coach_box.visible = coach_step < P.COACH.size() and not two_player
	# The coach talks instead of the opponent's plaque (short screens) and of "Your move".
	opp_plaque.panel.visible = not (compact and coach_box.visible) and not tight
	status_label.get_parent().visible = not (coach_box.visible and note == "" and not ai_wait and not over)
	coach_label.text = I18n.t(P.COACH[mini(coach_step, P.COACH.size() - 1)])
	var form := [coach_box.visible, Display.large_text]
	if form != laid_out_for:  # both change how much room the board has
		laid_out_for = form
		Language.relayout_soon(self)


# ── QA hooks (tools/qa_shot.gd, store capture, tests): qa_hooks.gd ───────────
func qa_reset(seed_value: int) -> void:
	QA.reset(self, seed_value)


func qa_play_moves(n: int) -> void:
	QA.play_moves(self, n)


func qa_play_two(n: int) -> void:
	QA.play_two(self, n)


func _stage(pieces: Dictionary, side: int) -> void:
	QA.stage(self, pieces, side)


func _select_move(mv: Dictionary) -> void:
	QA._select_move(self, mv)


func qa_mode(mode: String) -> void:
	QA.mode(self, mode)
