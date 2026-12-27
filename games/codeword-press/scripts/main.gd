extends Control
## Codeword Press: flow, state and saving for its two games, Codewords and Cryptograms (games.gd).
## Rules are rules.gd, the puzzle is board.gd, the keys are keyboard.gd, sheets are sheets.gd.
## Identity: night press. Charcoal slate, cream slips, copper type. See ../DESIGN.md.

const R = preload("res://scripts/rules.gd")
const Games = preload("res://scripts/games.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Board = preload("res://scripts/board.gd")
const Keyboard = preload("res://scripts/keyboard.gd")
const Icon = preload("res://scripts/icon.gd")
const Sheets = preload("res://scripts/sheets.gd")
const SaveFile = preload("res://scripts/save_file.gd")
const I18n = preload("res://scripts/i18n.gd")
const QaHooks = preload("res://scripts/qa_hooks.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")

## Raise with every store release (the build number): the system review request is made at
## most once per release.
const RELEASE := 9
## Design sizes. The page scales to the window from these: the smallest phone window, and a roomier
## one for windows as broad as a tablet, where phone sizes would leave the grid too little height.
const PHONE := Vector2i(360, 592)
const TABLET := Vector2i(440, 700)
const TABLET_ASPECT := 1.56
const REST_S := 2.5
const UNDO_DEPTH := 200
const COACH_STEPS := 3

# ── tokens (DESIGN.md §Visual system) ───────────────────────────────────────
const SLATE := Color("#1E242B")
const SLATE_RAISED := Color("#2A323B")
const SLIP := Color("#F3EBDD")
const INK := Color("#1E242B")
const COPPER := Color("#D08A4E")
const COPPER_SOFT := Color("#F0C9A2")
const CREAM_TEXT := Color("#EDE4D3")
const DIM_TEXT := Color("#AEB6BF")
const EDGE := Color("#3B4651")
const SHADOW := Color(0, 0, 0, 0.35)

# ── state ───────────────────────────────────────────────────────────────────
var game_id := Games.CODEWORD
var shelf: Dictionary = {}  # what the other game keeps, by id
var index := 0
var a: Array = []  # a[n] is the letter on number n, "" when open
var selected := 0
var square := -1  # the square last tapped or filled: the next open one is looked for after it
var history: Array = []
var boards: Dictionary = {}
var solved: Array = []
var coach_step := 0
var lit_slot := -1  # the word the hint points at
var note := ""
var why_text := ""
var reduced_motion := false
var instant := false  # tests and captures: no waiting
var lang := ""  # the chosen language; "" follows the device
var today_override := -1

# ── nodes ───────────────────────────────────────────────────────────────────
var motion := Motion.new()
var review := ReviewBridge.new()
var sheets: Sheets
var page: VBoxContainer
var scroll: ScrollContainer
var margin: MarginContainer
var f_title: Font
var f_letter: Font
var f_ui: Font
var f_ui_bold: Font
var title: Label
var title_sub: Label
var status: Label
var board: Board
var bank: HBoxContainer
var chips: Array = []
var keyboard: Keyboard
var help_btn: Button
var menu_btn: Button
var hint_btn: Button
var check_btn: Button
var fx_layer: Control
var sheet_layer: Control


func puzzle() -> Dictionary:
	return Games.puzzle(game_id, index)


func done() -> bool:
	return R.complete(puzzle(), a)


func _ready() -> void:
	motion.owner = self
	# Every string is translated explicitly (I18n.t), so the scene must not translate it again.
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_load()
	review.load_state()
	I18n.apply(lang)
	_fonts()
	motion.reduced_motion = reduced_motion
	_build()
	Display.watch(self)
	get_viewport().size_changed.connect(_fit_page)
	get_viewport().size_changed.connect(_fit_window)
	_fit_window()
	_open_puzzle()
	if a != R.blank(puzzle()) and not done():
		note = I18n.t("Your letters are where you left them.")
	_fit_page()
	render()
	if not instant:
		motion.stagger_in(board.live())


## Android's Back: a sheet closes first; with no sheet open the game saves and leaves. Godot's own
## quit is off in project.godot.
func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_GO_BACK_REQUEST or sheets == null:
		return
	if sheets.is_open():
		sheets.back()
	else:
		persist()
		get_tree().quit()


func _fonts() -> void:
	f_title = Look.font("res://fonts/Literata-Variable.ttf", 700, {"opsz": 36})
	f_letter = Look.font("res://fonts/Literata-Variable.ttf", 700, {"opsz": 48})
	f_ui = Look.font("res://fonts/AtkinsonHyperlegible-Regular.ttf")
	f_ui_bold = Look.font("res://fonts/AtkinsonHyperlegible-Bold.ttf")
	if not I18n.attach_fallbacks([f_ui, f_ui_bold, f_title]):
		push_warning("No readable font for locale %s; showing English" % TranslationServer.get_locale())
		TranslationServer.set_locale("en")


# ── persistence ─────────────────────────────────────────────────────────────
## Codewords keeps its fields where 1.0 kept them, so an old save loads as it is.
func _load() -> void:
	var s := SaveFile.read()
	var calm: Variant = s.get("reduced_motion")
	reduced_motion = calm is bool and calm
	var l: Variant = s.get("lang", "")
	lang = l if l is String and I18n.is_known(l) else ""
	shelf = {}
	if s.get(Games.CRYPTOGRAM) is Dictionary:
		shelf[Games.CRYPTOGRAM] = s[Games.CRYPTOGRAM]
	game_id = Games.CODEWORD
	_read_slot(s)
	var on: Variant = s.get("game")
	if on is String and on == Games.CRYPTOGRAM:
		shelf[Games.CODEWORD] = _slot()
		_read_game(Games.CRYPTOGRAM)


func _read_game(id: String) -> void:
	game_id = id
	_read_slot(shelf.get(id, {}))
	shelf.erase(id)


func _read_slot(s: Dictionary) -> void:
	var n_levels := Games.count(game_id)
	index = SaveFile.int_or(s.get("level"), 0, n_levels - 1, 0)
	boards = {}
	solved = []
	var kept: Variant = s.get("boards")
	if kept is Dictionary:
		for k in kept:
			if String(k).is_valid_int() and int(k) >= 0 and int(k) < n_levels and kept[k] is Array \
					and R.valid(Games.puzzle(game_id, int(k)), kept[k]):
				boards[str(int(k))] = kept[k]
	if s.get("a") is Array and R.valid(puzzle(), s["a"]):
		boards[str(index)] = s["a"]
	if s.get("solved") is Array:
		for n in s["solved"]:
			if SaveFile.is_num(n) and n == int(n) and n >= 0 and n < n_levels and not int(n) in solved:
				solved.append(int(n))
	coach_step = SaveFile.int_or(s.get("coach", 0 if s.is_empty() else COACH_STEPS), 0, COACH_STEPS, COACH_STEPS)


func _slot() -> Dictionary:
	var out := {"level": index, "boards": boards, "solved": solved, "coach": coach_step}
	if boards.has(str(index)):
		out["a"] = boards[str(index)]
	return out


func persist() -> void:
	if a == R.blank(puzzle()):
		boards.erase(str(index))
	else:
		boards[str(index)] = a.duplicate()
	if done() and not solved.has(index):
		solved.append(index)
	var state: Dictionary = (_slot() if game_id == Games.CODEWORD else shelf.get(Games.CODEWORD, {})).duplicate()
	var other: Dictionary = _slot() if game_id == Games.CRYPTOGRAM else shelf.get(Games.CRYPTOGRAM, {})
	if not other.is_empty():
		state[Games.CRYPTOGRAM] = other
	state.merge({"game": game_id, "reduced_motion": reduced_motion, "lang": lang}, true)
	SaveFile.write(state)


# ── build ───────────────────────────────────────────────────────────────────
func _build() -> void:
	sheets = Sheets.new(self)
	var bg := ColorRect.new()
	bg.color = SLATE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	Look.texture_layer(self, Look.grain(Color.WHITE, 0.03, 128, 11))
	scroll = ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	margin = MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_top", 4)
	margin.add_theme_constant_override("margin_bottom", 4)
	scroll.add_child(margin)
	page = VBoxContainer.new()
	page.add_theme_constant_override("separation", 5)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_child(page)
	SafeArea.attach(scroll)
	_build_header()
	board = Board.new()
	board.f_letter = f_letter
	board.f_num = f_ui_bold
	board.tapped.connect(_tap_square)
	page.add_child(board)
	bank = HBoxContainer.new()
	bank.layout_direction = Control.LAYOUT_DIRECTION_LTR
	bank.add_theme_constant_override("separation", 6)
	page.add_child(bank)
	chips.clear()
	for i in 4:
		chips.append(_chip())
	_build_status()
	keyboard = Keyboard.new(f_ui_bold)
	keyboard.letter_pressed.connect(put)
	keyboard.undo_pressed.connect(undo)
	keyboard.clear_pressed.connect(func() -> void: put(""))
	page.add_child(keyboard)
	scroll.resized.connect(_fit_page)
	fx_layer = _layer()
	sheet_layer = _layer()
	sheet_layer.layout_direction = I18n.direction()


func _layer() -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	return c


func _build_header() -> void:
	var row := HBoxContainer.new()
	row.layout_direction = I18n.direction()
	row.add_theme_constant_override("separation", 6)
	page.add_child(row)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", -5)
	row.add_child(titles)
	title = Look.label(titles, "", f_title, 22, CREAM_TEXT)
	title_sub = Look.label(titles, "", f_ui, 16, DIM_TEXT)
	for l in [title, title_sub]:
		l.add_theme_constant_override("line_spacing", -6)
	help_btn = _icon_button(row, "", I18n.t("Help"), sheets.open_help)
	help_btn.text = "?"
	# Without fallbacks: a tall script (Burmese) would stretch the round button.
	help_btn.add_theme_font_override("font", Look.font("res://fonts/Literata-Variable.ttf", 700))
	menu_btn = _icon_button(row, "menu", I18n.t("Open menu"), sheets.open_menu)


func _build_status() -> void:
	var row := HBoxContainer.new()
	row.layout_direction = I18n.direction()
	row.add_theme_constant_override("separation", 6)
	page.add_child(row)
	status = Look.label(row, "", f_ui_bold, 17, CREAM_TEXT)
	status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	status.custom_minimum_size.y = 46  # two lines, so the page does not jump
	status.add_theme_constant_override("line_spacing", -6)
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	check_btn = _icon_button(row, "tick", I18n.t("Check"), check)
	hint_btn = _icon_button(row, "hint", I18n.t("Hint"), hint)


func _icon_button(parent: Node, kind: String, a11y: String, cb: Callable) -> Button:
	var b := Button.new()
	b.accessibility_name = a11y
	b.custom_minimum_size = Vector2(48, 46)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var none := Color(0, 0, 0, 0)
	var ring := func(fill: Color, edge: Color, w: int) -> StyleBoxFlat:
		return Look.box(fill, 23, edge, w, none, 0, Vector2.ZERO, Vector4.ZERO)  # no padding: "?" keeps the button round
	Look.dress(b, {"normal": ring.call(SLATE_RAISED, EDGE.lightened(0.25), 2),
		"hover": ring.call(SLATE_RAISED.lightened(0.1), COPPER, 2),
		"pressed": ring.call(EDGE, COPPER_SOFT, 2),
		"disabled": ring.call(SLATE, EDGE, 1),
		"focus": Look.focus_ring(COPPER_SOFT, 23), "ink": CREAM_TEXT, "ink_disabled": DIM_TEXT}, f_ui_bold, 24)
	if kind != "":
		b.add_child(Icon.new(kind, COPPER_SOFT if kind == "hint" else CREAM_TEXT))
	b.pressed.connect(func() -> void:
		motion.press(b)
		cb.call())
	parent.add_child(b)
	return b


func _chip() -> Array:
	var chip := PanelContainer.new()
	chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chip.custom_minimum_size = Vector2(0, 34)
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bank.add_child(chip)
	var word := Look.label(chip, "", f_ui_bold, 16, INK, HORIZONTAL_ALIGNMENT_CENTER, false)
	var strike := ColorRect.new()
	strike.color = CREAM_TEXT
	strike.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strike.anchor_left = 0.1
	strike.anchor_right = 0.9
	strike.anchor_top = 0.5
	strike.anchor_bottom = 0.5
	strike.offset_top = -1
	strike.offset_bottom = 1
	word.add_child(strike)
	return [chip, word, strike]


func _fit_window() -> void:
	var win := get_tree().root
	var base := PHONE if win.size.y >= win.size.x * TABLET_ASPECT else TABLET
	if win.content_scale_size != base:
		win.content_scale_size = base


func _fit_page() -> void:
	if scroll == null or margin == null:
		return
	var side := int(maxf(4.0, (scroll.size.x - 600.0) / 2.0))
	margin.add_theme_constant_override("margin_left", side)
	margin.add_theme_constant_override("margin_right", side)
	margin.custom_minimum_size.y = maxf(0.0, scroll.size.y)
	keyboard.set_key_height(clampf(44.0 + (scroll.size.y - 680.0) * 0.06, 44.0, 58.0))  # tall phones have room for taller keys


## Switches the game's language ("" follows the device), saves it and rebuilds the screen in place.
func set_language(code: String) -> void:
	lang = code if I18n.is_known(code) else ""
	persist()
	I18n.apply(lang)
	note = ""  # written in the old language, like the reason
	why_text = ""
	lit_slot = -1
	var gone: Array[Node] = []
	for c in get_children():
		if c.name != "FeedbackAudio":
			gone.append(c)
	_unhook(get_viewport().size_changed, gone)
	for n in gone:
		remove_child(n)
		n.queue_free()
	_fonts()
	_build()
	board.open(puzzle(), game_id == Games.CRYPTOGRAM)
	Display.apply(self)
	_fit_page()
	repaint()


## Drops the viewport signals the kit bound to controls that are about to go.
static func _unhook(resized: Signal, gone: Array[Node]) -> void:
	for conn in resized.get_connections():
		var cb: Callable = conn["callable"]
		if cb.get_bound_arguments().any(func(arg: Variant) -> bool:
				return arg is Node and gone.any(func(n: Node) -> bool: return n == arg or n.is_ancestor_of(arg))):
			resized.disconnect(cb)


# ── puzzle flow ─────────────────────────────────────────────────────────────
func _open_puzzle() -> void:
	a = (boards.get(str(index), R.blank(puzzle())) as Array).duplicate()
	history.clear()
	note = ""
	why_text = ""
	lit_slot = -1
	board.open(puzzle(), game_id == Games.CRYPTOGRAM)
	square = -1
	selected = 0
	if coach_step > 0 and not done():
		_go_to_open()
	if game_id == Games.CODEWORD and index >= R.LEVELS.size() and coach_step >= COACH_STEPS and solved.size() < R.LEVELS.size() \
			and not boards.has(str(index)):
		note = I18n.t("No word list here. The words cross.")


## Chooses the next open square after the one last used.
func _go_to_open() -> void:
	var q := R.next_square(puzzle(), a, square)
	if q >= 0:
		square = q
		selected = puzzle()["codes"][q]


## Opens a puzzle from a list. The one on the page stays as it is, with its undo steps.
func go_to(i: int) -> void:
	if i == index:
		sheets.close_and_return()
	else:
		level(i)


func level(i: int) -> void:
	persist()
	sheets.close_sheets()
	index = posmod(i, Games.count(game_id))
	_open_puzzle()
	persist()
	render()
	motion.slide_swap(board, 1)
	Feedback.play("page", self)


## Changes the game. The one on the page is put aside as it is and waits there.
func change_game(id: String, i: int = -1) -> void:
	sheets.close_sheets()
	if id != game_id and id in Games.IDS:
		persist()
		shelf[game_id] = _slot()
		_read_game(id)
		_open_puzzle()
	if i >= 0 and i != index:
		level(i)
		return
	persist()
	render()


func today() -> int:
	if today_override >= 0:
		return today_override
	var d := Time.get_date_dict_from_system()
	return int(Time.get_unix_time_from_datetime_dict({"year": d["year"], "month": d["month"], "day": d["day"]}) / 86400)


func today_index() -> int:
	return Games.daily(game_id, today())


## The next puzzle that is not printed yet, or simply the next one when all are.
func next() -> void:
	for offset in range(1, Games.count(game_id) + 1):
		var n := posmod(index + offset, Games.count(game_id))
		if not solved.has(n):
			level(n)
			return
	level(index + 1)


func restart_press() -> void:
	sheets.close_sheets()
	var had_letters := a != R.blank(puzzle())
	if had_letters:
		_remember()
	a = R.blank(puzzle())
	square = -1
	_go_to_open()
	_say(I18n.t("Started over. Undo brings your letters back.") if had_letters else "")
	why_text = ""
	persist()
	render()


func _remember() -> void:
	history.append(a.duplicate())
	if history.size() > UNDO_DEPTH:
		history.pop_front()


## One line under the puzzle. It answers the last action and goes with the next one.
func _say(text: String) -> void:
	note = text
	lit_slot = -1


func _tap_square(q: int) -> void:
	square = q
	motion.press(board.cells[q])
	Feedback.play("tap", self)
	choose(puzzle()["codes"][q])


func choose(n: int) -> void:
	if n <= 0 or done():
		return
	selected = n
	if square < 0 or puzzle()["codes"][square] != n:
		square = puzzle()["codes"].find(n)
	if coach_step == 0:
		coach_step = 1
	_say(I18n.t("%s is a given letter.") % a[n] if puzzle()["givens"].has(n) else "")
	for c in board.with_code(n):
		motion.pulse(c, 0.04)
	persist()
	render()


func _refuse(text: String, n: int) -> void:
	_say(text)
	for c in board.with_code(n):
		motion.shake(c, 4.0)
	Feedback.play("error", self)
	render()


## Puts letter c on the chosen number, or clears it when c is "".
func put(c: String) -> void:
	var p := puzzle()
	if done():
		return
	if selected <= 0:
		_say(I18n.t("Tap a numbered square first."))
		render()
		return
	if p["givens"].has(selected):
		_refuse(I18n.t("%s is a given letter.") % a[selected], selected)
		return
	if a[selected] == c:
		return
	var other := a.find(c) if c != "" else -1
	if other > 0 and p["givens"].has(other):
		_refuse(I18n.t("%s is a given letter.") % c, other)
		return
	var next_a: Array = R.assign(p, a, selected, c)
	if next_a == a:
		return
	var was_open: bool = a[selected] == ""
	var before := R.words_done(p, a)
	_remember()
	a = next_a
	_say("")
	why_text = ""
	if other > 0:
		note = I18n.t("%s moved from %d to %d.") % [c, other, selected]
	if coach_step in [1, 2] and c != "":
		coach_step += 1
	_ripple(board.with_code(selected))
	Feedback.play("place", self)
	if done():
		_finish()
		return
	_after_letter(before, was_open and c != "")


func _after_letter(before: Array, move_on: bool) -> void:
	var p := puzzle()
	var after := R.words_done(p, a)
	for k in after.size():
		if after[k] and not before[k]:
			motion.sweep(board.slot_cells(k), COPPER_SOFT)
	if R.filled(p, a):
		note = I18n.t("Letters to change: %d") % R.wrong_count(p, a)
	elif move_on:
		_go_to_open()
	persist()
	render()


func _finish() -> void:
	selected = 0
	coach_step = COACH_STEPS
	var first := not solved.has(index)
	persist()
	render()
	if first:  # undoing the last letter and writing it again is not another puzzle
		review.record_completion(maxi(total_solved(), review.completions() + 1))
	motion.sweep(board.live(), Color(1.0, 0.85, 0.6))
	if instant or motion.reduced_motion or not is_inside_tree():
		sheets.show_win()
		return
	get_tree().create_timer(0.75).timeout.connect(sheets.show_win)
	get_tree().create_timer(0.75 + REST_S).timeout.connect(at_rest)


## Puzzles finished in both games: they share one review request.
func total_solved() -> int:
	var n := solved.size()
	for id in shelf:
		var s: Variant = shelf[id].get("solved")
		n += s.size() if s is Array else 0
	return n


## The pause after a finished puzzle is the one place for the system review request; the bridge
## decides, and does nothing without its plugin.
func at_rest() -> void:
	review.maybe_request_review(RELEASE, done() and sheets.page in ["", "win"])


# ── help while playing ──────────────────────────────────────────────────────
## The first tap shows where to look; the second, on the same place, writes the letter.
func hint() -> void:
	var p := puzzle()
	var h := R.hint(p, a)
	if h.is_empty():
		return
	var n: int = h["code"]
	var wrong: bool = h["kind"] == "fix"
	if lit_slot != h["slot"] or selected != n:
		selected = n
		square = R.slots(p)[h["slot"]].filter(func(q: int) -> bool: return p["codes"][q] == n)[0]
		_say(I18n.t("The letter on %d is not right.") % n if wrong else I18n.t("Look at this word."))
		lit_slot = h["slot"]
		var gaps: int = R.slots(p)[lit_slot].filter(func(q: int) -> bool: return a[p["codes"][q]] == "").size()
		why_text = I18n.t("Another letter fits %d. Tap the lamp again to see it.") % n if wrong \
			else I18n.t("%s: of all the words, this one is closest to complete. Squares still open: %d") % [R.reading(p, a, lit_slot, "_"), gaps]
		if coach_step == 0:
			coach_step = 1
		Feedback.play("tap", self)
		persist()
		render()
		return
	var slot: int = h["slot"]
	put(h["letter"])
	why_text = I18n.t("%d is %s. With it the word reads %s.") % [n, h["letter"], R.reading(p, a, slot, "_")]
	if not done():
		if not R.filled(p, a):
			note = I18n.t("%d is %s.") % [n, h["letter"]]
		render()


func undo() -> void:
	if history.is_empty():
		return
	var was := a
	a = history.pop_back()
	for n in range(1, 27):
		if was[n] != a[n] and (a[n] == "" or not was.has(a[n])):
			selected = n
			square = puzzle()["codes"].find(n)
			break
	_say("")
	why_text = ""
	Feedback.play("tap", self)
	persist()
	render()


## Counts wrong letters without naming them; the lamp shows one.
func check() -> void:
	var p := puzzle()
	var wrong := R.wrong_count(p, a)
	if a == R.blank(p):
		_say(I18n.t("No letters to check yet."))
	else:
		_say(I18n.t("All right so far.") if wrong == 0 else I18n.t("Letters to change: %d") % wrong)
	Feedback.play("chime" if wrong == 0 else "tap", self)
	render()


## Hardware keyboard: letters, Backspace and Delete, Ctrl or Cmd with Z. Arrows and Tab step
## through the numbers when no button holds the focus.
func _unhandled_key_input(event: InputEvent) -> void:
	var ev := event as InputEventKey
	if ev == null or not ev.pressed or ev.echo or sheets.is_open():
		return
	var command := ev.ctrl_pressed or ev.meta_pressed
	if command and not ev.alt_pressed and ev.keycode == KEY_Z:
		undo()
	elif command or ev.alt_pressed:
		return
	elif ev.keycode >= KEY_A and ev.keycode <= KEY_Z:
		put(String.chr(ev.keycode))
	elif ev.keycode in [KEY_BACKSPACE, KEY_DELETE]:
		put("")
	elif ev.keycode in [KEY_RIGHT, KEY_DOWN] or (ev.keycode == KEY_TAB and not ev.shift_pressed):
		choose(R.step_code(puzzle(), selected, 1))
	elif ev.keycode in [KEY_LEFT, KEY_UP] or (ev.keycode == KEY_TAB and ev.shift_pressed):
		choose(R.step_code(puzzle(), selected, -1))
	else:
		return
	get_viewport().set_input_as_handled()


func _ripple(cells: Array) -> void:
	if motion.reduced_motion or not is_inside_tree():
		return
	for i in cells.size():
		var tw: Tween = cells[i].create_tween()
		tw.tween_interval(i * 0.03)
		tw.tween_callback(motion.pop.bind(cells[i], 1.0))


# ── render ──────────────────────────────────────────────────────────────────
func status_text() -> String:
	if done():
		return I18n.t("Printed.")
	if note != "":
		return note
	if coach_step == 0:
		return I18n.t("Tap a numbered square.")
	if coach_step == 1 and selected > 0:
		return I18n.t("Choose the letter for %d.") % selected
	if coach_step == 2:
		return I18n.t("Same number, same letter, everywhere.")
	return ""


## After a display setting changed: colours and sizes are read again.
func repaint() -> void:
	keyboard.forget_dress()
	render()
	for c in board.live():
		c.queue_redraw()


func render() -> void:
	if board == null or status == null:
		return
	var p := puzzle()
	title.text = I18n.t(Games.title(game_id))
	title_sub.text = I18n.t("%d of %d") % [index + 1, Games.count(game_id)]
	if index == today_index():
		title_sub.text += " · " + I18n.t("Today")
	status.text = status_text()
	board.paint(a, selected, lit_slot)
	bank.visible = p.has("bank")
	if p.has("bank"):
		_render_bank(p)
	var open := not done()
	keyboard.paint(a, p["givens"], selected, open, not history.is_empty())
	hint_btn.disabled = not open
	check_btn.disabled = not open


func _render_bank(p: Dictionary) -> void:
	var words: Array = range(4).map(func(k: int) -> String: return R.reading(p, a, k, "_"))
	for i in chips.size():
		var word: Label = chips[i][1]
		var got: bool = words.has(p["bank"][i])
		word.text = p["bank"][i]
		word.add_theme_color_override("font_color", CREAM_TEXT if got else INK)
		(chips[i][2] as Control).visible = got
		(chips[i][0] as Control).add_theme_stylebox_override("panel", Look.box(SLATE_RAISED if got else SLIP, 8, EDGE if got else SLIP, 1,
			Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(4, 4, 4, 4)))
		(chips[i][0] as Control).accessibility_name = "%s, %s" % [word.text, I18n.t("found") if got else I18n.t("not found yet")]


# ── QA hooks (tools/qa_shot.gd, store capture) ──────────────────────────────
func qa_mode(mode: String) -> void:
	QaHooks.run(self, mode)
