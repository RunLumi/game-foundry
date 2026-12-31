extends Control
## Killer Sudoku Table: flow, state and persistence. Rules live in rules.gd, hint reasons in
## logic.gd, clue_logic.gd and expert.gd, the board drawing in board.gd, sheets in sheets.gd.
## Identity: a table of inlaid wood on a dusty blue workshop bench. See ../DESIGN.md.

const R = preload("res://scripts/rules.gd")
const L = preload("res://scripts/logic.gd")
const J = preload("res://scripts/journey.gd")
const C = preload("res://scripts/clues.gd")
const M = preload("res://scripts/modes.gd")
const Ruler = preload("res://scripts/ruler.gd")
const Wood = preload("res://scripts/wood.gd")
const SetTray = preload("res://scripts/set_tray.gd")
const ModeTab = preload("res://scripts/mode_tab.gd")
const P = preload("res://scripts/palette.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Board = preload("res://scripts/board.gd")
const Sheets = preload("res://scripts/sheets.gd")
const ToolButton = preload("res://scripts/tool_button.gd")
const NumKey = preload("res://scripts/num_key.gd")
const Daily = preload("res://scripts/daily.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Milestones = preload("res://scripts/milestones.gd")
const I18n = preload("res://scripts/i18n.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")

const SAVE := "user://killer_sudoku_v1.json"
const COACH := [
	"Tap a lit square to begin.",
	"Pick its number below.",
	"Groups add up to their corner number.",
]
const UNDO_CAP := 400
## Raise with every store release (1.0.0 was 1, 1.1.0 was 3, 1.2.0 is 4, as the build number): the review request is
## limited to one per release.
const RELEASE := 4
## The page is laid out 736 or more units tall and scaled down on short phones (0.87 at 360x640),
## so a tab needs this much to stay 44 pt there.
const TAB_HEIGHT := 54.0
const KEY_HEIGHT := 52.0
## Undo entries are [square, number, notes]; from these numbers on they stand for something else.
const UNDO_SET := 100    # [100 + cage, set, 0]: a set was crossed out or brought back
const UNDO_RULED := 200  # [200 + square, numbers ruled out before, 0]: a hint crossed numbers out
## The player's language ("" follows the device). Saved as an optional key: older saves lack it.
var lang := ""

## The kind of board on screen (modes.gd). board_no, solved, progress, undo_stack and redo_stack
## below belong to it; the other modes wait in `slots` in the same shape.
var mode := "cages"
var slots := {}
## Per mode, how many of its first-visit tips (modes.gd TIPS) are done.
var tips_done := {}
## The mode to go back to after today's board.
var daily_from := "cages"
var board_no := 1
var p: Dictionary = {}
var vals: Array = []
var notes: Array = []
var sel := -1
var hint: Dictionary = {}
## Expert boards: numbers per square that accepted hints crossed out (a mask), see expert.gd.
var ruled: Array = []
## Sets the player crossed out in the tray: cage -> masks.
var struck := {}
## The row, column or box being measured (ruler.gd), {} when none.
var measure := {}
## How the cages are cut from the veneers (wood.gd), and which of them are finished.
var cuts: Array = []
var oiled := {}
var why_text := ""
var note := ""
var notes_mode := false
var check_go := false
var cage_help := true
var show_errors := false
var reduced_motion := false
var coach_step := 0
var solved: Dictionary = {}
var progress: Dictionary = {}
var undo_stack: Array = []
var redo_stack: Array = []
## This finish is already counted; false again once an unfinished board is on screen.
var celebrated := false
## Boards finished on this device in every mode, for the review request only.
var finished := 0
var review := ReviewBridge.new()
var instant := false
## True while today's shared board is on screen. The working p/vals/notes/undo/redo are then
## the daily board's; the journey board keeps its progress and solved record untouched.
var daily_date := ""
var daily_mode := false
## Milestone line for the latest solve (journey or daily), shown on the solved sheet.
var solve_note := ""
## The journey's undo and redo while the daily board is on screen.
var journey_undo: Array = []
var journey_redo: Array = []

var f_title: Font
var f_num: Font
var f_ui: Font
var f_ui_bold: Font
var motion := Motion.new()
var board: Board
var sheets: Sheets
var scroll: ScrollContainer
var margin: MarginContainer
var page: VBoxContainer
var fx_layer: Control
var sheet_layer: Control
var title_sub: Label
var title_top: Label
var tray: SetTray
var info: VBoxContainer
var books_btn: Button
var status: Label
var help_btn: Button
var menu_btn: Button
var tools_row: HBoxContainer
var pad: GridContainer
var solved_bar: HBoxContainer
var next_btn: Button
var boards_btn: Button
var undo_btn: Button
var redo_btn: Button
var notes_btn: Button
var hint_btn: Button
var erase_key: Button
var keys: Array = []
var _anchors := {}


func _ready() -> void:
	motion.owner = self
	instant = DisplayServer.get_name() == "headless"
	_load()
	review.load_state()
	finished = maxi(finished, review.completions())
	I18n.apply(lang)
	_fonts()
	motion.reduced_motion = reduced_motion
	sheets = Sheets.new(self)
	_build()
	Display.watch(self)
	get_viewport().size_changed.connect(_layout)
	if not _restore():
		start_board(1)
	if DailyBoard.was_open(Daily.today()):
		enter_daily()
	_layout()


func _fonts() -> void:
	f_title = Look.font("res://fonts/Literata-Variable.ttf", 700, {"opsz": 36})
	f_num = Look.font("res://fonts/Literata-Variable.ttf", 700, {"opsz": 24}, {"lnum": 1, "tnum": 1})
	f_ui = Look.font("res://fonts/Manrope-Variable.ttf", 500)
	f_ui_bold = Look.font("res://fonts/Manrope-Variable.ttf", 800)
	# Burmese and Khmer lines stand very tall; the short labels of the play screen take less air.
	var air: int = {"my": 5, "km": 3}.get(TranslationServer.get_locale(), 0)
	for f in [f_title, f_ui_bold]:
		(f as FontVariation).spacing_top = -air
		(f as FontVariation).spacing_bottom = -air
	if not I18n.attach_fallbacks([f_ui, f_ui_bold, f_title]):  # f_num draws digits only
		push_warning("No readable font for locale %s; showing English" % TranslationServer.get_locale())
		TranslationServer.set_locale("en")


# ── persistence ─────────────────────────────────────────────────────────────
func _is_num(v: Variant) -> bool:
	return (v is int or v is float) and not is_nan(float(v)) and not is_inf(float(v))


func _int_or(v: Variant, lo: int, hi: int, fallback: int) -> int:
	return clampi(int(v), lo, hi) if _is_num(v) else fallback


func _clean_array(v: Variant, hi: int) -> Array:
	var out: Array = []
	if v is Array and v.size() == R.CELLS:
		for x in v:
			if not _is_num(x):
				return []
			out.append(clampi(int(x), 0, hi))
	return out


func _load() -> void:
	var s := read_data()
	board_no = _int_or(s.get("board_no"), 1, 99999, 1)
	finished = _int_or(s.get("finished"), 0, 999999999, 0)
	reduced_motion = s.get("reduced_motion", false) == true
	check_go = s.get("check_go", false) == true
	cage_help = s.get("cage_help", true) == true
	notes_mode = s.get("notes_mode", false) == true
	var c: Variant = s.get("coach", 0 if s.is_empty() else COACH.size())
	coach_step = clampi(int(c), 0, COACH.size()) if _is_num(c) else COACH.size()
	# The cages keep the top-level keys they always had; the other modes sit under "modes".
	var extra: Variant = s.get("modes")
	slots = {"cages": _read_slot(s)}
	for m in M.IDS.slice(1):
		var e: Variant = extra.get(m) if extra is Dictionary else null
		slots[m] = _read_slot(e if e is Dictionary else {})
	tips_done = {}
	var tips: Variant = s.get("tips_done")
	if tips is Dictionary:
		for m in M.TIPS:
			tips_done[m] = _int_or(tips.get(m), 0, 9, 0)
	mode = str(s.get("mode", "cages"))
	if not mode in M.IDS:
		mode = "cages"
	_take_slot(mode)
	var l := str(s.get("lang", ""))
	lang = l if I18n.is_known(l) else ""
	# Boards solved before milestones existed are credited once (no badge is shown for these).
	var no_record := Milestones.solved_count() == 0
	for n in _state_of("cages")["solved"]:
		if n <= J.COUNT:
			Milestones.record("board-%d" % n, M.TOTAL)
	if no_record and Milestones.solved_count() >= J.COUNT:
		Milestones.keep_every()


func _read_slot(s: Dictionary) -> Dictionary:
	var out := {"board_no": _int_or(s.get("board_no"), 1, 99999, 1), "solved": {}, "progress": {}, "undo": [], "redo": []}
	var done: Variant = s.get("solved", [])
	if done is Array:
		for n in done:
			if _is_num(n):
				out["solved"][clampi(int(n), 1, 99999)] = true
	var prog: Variant = s.get("progress", {})
	if prog is Dictionary:
		for k in prog:
			var e: Variant = prog[k]
			if str(k).is_valid_int() and e is Dictionary:
				var v := _clean_array(e.get("v"), 9)
				var nt := _clean_array(e.get("n"), 511)
				if not v.is_empty() and not nt.is_empty():
					var kept := {"v": v, "n": nt}
					var gone := _clean_array(e.get("r"), 511)
					if not gone.is_empty():
						kept["r"] = gone
					var sets := _read_struck(e.get("x"))
					if not sets.is_empty():
						kept["x"] = sets
					out["progress"][int(k)] = kept
	var g: Variant = s.get("game")
	if g is Dictionary:
		out["undo"] = _unpack(g.get("undo"))
		out["redo"] = _unpack(g.get("redo"))
	return out


func _read_struck(v: Variant) -> Dictionary:
	var out := {}
	if v is Dictionary:
		for k in v:
			if str(k).is_valid_int() and int(k) >= 0 and int(k) < R.CELLS and v[k] is Array:
				var masks: Array = []
				for m in v[k]:
					if _is_num(m):
						masks.append(clampi(int(m), 0, 511))
				out[int(k)] = masks
	return out


## What is kept of the board on screen.
func _board_state() -> Dictionary:
	var e := {"v": vals.duplicate(), "n": notes.duplicate()}
	if ruled != _zeros():
		e["r"] = ruled.duplicate()
	if struck.values().any(func(a: Array) -> bool: return not a.is_empty()):
		e["x"] = struck.duplicate(true)
	return e


func _take_slot(m: String) -> void:
	mode = m
	var s: Dictionary = slots[m]
	board_no = s["board_no"]
	solved = s["solved"]
	progress = s["progress"]
	undo_stack = s["undo"]
	redo_stack = s["redo"]


## A mode's state, whether it is on screen or waiting. Today's board borrows the undo stacks.
func _state_of(m: String) -> Dictionary:
	if m != mode:
		return slots[m]
	return {"board_no": board_no, "solved": solved, "progress": progress,
		"undo": journey_undo if daily_mode else undo_stack, "redo": journey_redo if daily_mode else redo_stack}


func _write_slot(m: String) -> Dictionary:
	var s := _state_of(m)
	var prog := {}
	for k in s["progress"]:
		var e: Dictionary = s["progress"][k]
		if e["v"] != _zeros() or e["n"] != _zeros() or e.has("r") or e.has("x"):
			prog[str(k)] = e
	return {"board_no": s["board_no"], "solved": s["solved"].keys(), "progress": prog,
		"game": {"undo": _pack(s["undo"]), "redo": _pack(s["redo"])}}


func solved_in(m: String) -> Dictionary:
	return _state_of(m)["solved"]


func board_in(m: String) -> int:
	return _state_of(m)["board_no"]


## Shows another kind of board where the player left it. The current board is kept as it is.
func set_mode(m: String) -> void:
	if not m in M.IDS or (m == mode and not daily_mode):
		return
	if daily_mode:
		_close_daily()
	else:
		progress[board_no] = _board_state()
	slots[mode] = _state_of(mode)
	_take_slot(m)
	why_text = ""
	if not _open(board_no):
		_open(1)
	_after_open()


func _pack(stack: Array) -> Array:
	return stack.slice(maxi(0, stack.size() - UNDO_CAP))


func _unpack(v: Variant) -> Array:
	var out: Array = []
	if v is Array:
		for entry in v:
			var changes: Array = []
			if entry is Array:
				for t in entry:
					if t is Array and t.size() == 3 and _is_num(t[0]) and _is_num(t[1]) and _is_num(t[2]) and int(t[0]) >= 0 and int(t[0]) % 100 < R.CELLS and int(t[0]) < 300:
						changes.append([int(t[0]), clampi(int(t[1]), 0, 511 if int(t[0]) > 80 else 9), clampi(int(t[2]), 0, 511)])
			if not changes.is_empty():
				out.append(changes)
	return out


## Resumes the board that was open. The puzzle itself is rebuilt from its number.
func _restore() -> bool:
	if not _open(board_no):
		return false
	_after_open()
	return true


func persist() -> void:
	if daily_mode:
		DailyBoard.save(daily_date, true, _daily_state())
	else:
		progress[board_no] = _board_state()
	var data := _write_slot("cages")
	data.merge({"reduced_motion": reduced_motion, "check_go": check_go, "cage_help": cage_help, "notes_mode": notes_mode,
		"coach": coach_step, "lang": lang, "mode": daily_from if daily_mode else mode, "tips_done": tips_done, "finished": finished,
		"modes": {"expert": _write_slot("expert"), "dots": _write_slot("dots"), "ops": _write_slot("ops")}})
	save_data(data)


func save_data(v: Dictionary) -> bool:
	var f := FileAccess.open(SAVE + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("Save failed: %s" % FileAccess.get_open_error())
		return false
	f.store_string(JSON.stringify({"version": 1, "state": v}))
	f.close()
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(SAVE + ".tmp"), ProjectSettings.globalize_path(SAVE)) == OK


func read_data() -> Dictionary:
	if not FileAccess.file_exists(SAVE):
		return {}
	var f := FileAccess.open(SAVE, FileAccess.READ)
	if f == null or f.get_length() > 8000000:
		return {}
	var v: Variant = JSON.parse_string(f.get_as_text())
	if v is Dictionary and v.get("version") == 1 and v.get("state") is Dictionary:
		return v["state"]
	return {}


func _zeros() -> Array:
	var z: Array = []
	z.resize(R.CELLS)
	z.fill(0)
	return z


## Switches the game's language ("" follows the device), saves it and rebuilds the screen
## in place; the board in progress is kept. Reopens the menu so the player sees the change.
func set_language(code: String) -> void:
	lang = code if I18n.is_known(code) else ""
	persist()
	I18n.apply(lang)
	# Lines already on screen were written in the old language; the next move writes new ones.
	note = ""
	why_text = ""
	hint = {}
	var gone: Array[Node] = []
	for c in get_children():
		if c.name != "FeedbackAudio":
			gone.append(c)
	# The kit binds viewport signals to controls (safe area); those connections outlive the
	# controls, so drop the ones bound to anything we are about to free.
	var resized := get_viewport().size_changed
	for conn in resized.get_connections():
		var cb: Callable = conn["callable"]
		for arg in cb.get_bound_arguments():
			if arg is Node and gone.any(func(n: Node) -> bool: return n == arg or n.is_ancestor_of(arg)):
				resized.disconnect(cb)
				break
	for c in gone:
		remove_child(c)
		c.queue_free()
	_fonts()
	keys = []
	sheets = Sheets.new(self)
	_build()
	Display.apply(self)
	_layout()
	render()
	sheets.open_menu("language")


# ── build ───────────────────────────────────────────────────────────────────
func _ghost(text: String, a11y: String, w: float) -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = a11y
	b.custom_minimum_size = Vector2(w, 50)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var pad_v := Vector4(8, 6, 8, 6)
	Look.dress(b, {"normal": Look.box(Color(0, 0, 0, 0), 24, P.INK_SOFT, 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad_v),
		"hover": Look.box(P.PAPER_DEEP, 24, P.INK, 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad_v),
		"pressed": Look.box(P.PEN, 24, P.PEN_DEEP, 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad_v),
		"disabled": Look.box(Color(0, 0, 0, 0), 24, P.LINE, 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad_v),
		"focus": Look.focus_ring(P.PEN_DEEP, 24), "ink": P.INK, "ink_disabled": P.INK_SOFT}, f_ui_bold, 18)
	b.add_theme_color_override("font_pressed_color", P.ON_PEN)
	b.add_theme_color_override("font_hover_pressed_color", P.ON_PEN)
	return b


func _tool(kind: String, text: String, a11y: String, toggle: bool = false) -> Button:
	var b: Button = ToolButton.new()
	b.kind = kind
	b.icon_font = f_num
	b.text = text
	b.accessibility_name = a11y
	b.toggle_mode = toggle
	b.custom_minimum_size = Vector2(60, 54)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pad_v := Vector4(2, 28, 2, 2)
	var normal := Look.key(P.PAPER_DEEP, 14, P.INK_SOFT, 3)
	var hover := Look.key(P.CELL, 14, P.INK, 3)
	for sb in [normal, hover]:
		(sb as StyleBoxFlat).content_margin_left = pad_v.x
		(sb as StyleBoxFlat).content_margin_right = pad_v.z
		(sb as StyleBoxFlat).content_margin_top = pad_v.y
		(sb as StyleBoxFlat).content_margin_bottom = pad_v.w
	var pressed := Look.box(P.PEN, 14, P.PEN_DEEP, 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad_v)
	Look.dress(b, {"normal": normal, "hover": hover, "pressed": pressed,
		"disabled": Look.box(P.PAPER, 14, P.LINE, 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad_v),
		"focus": Look.focus_ring(P.PEN_DEEP, 14), "ink": P.INK, "ink_disabled": P.INK_SOFT}, f_ui_bold, 16)
	b.add_theme_color_override("font_pressed_color", P.ON_PEN)
	b.add_theme_color_override("font_hover_pressed_color", P.ON_PEN)
	return b


func _num_key(text: String, a11y: String) -> Button:
	var b: Button = NumKey.new()
	b.text = text
	b.accessibility_name = a11y
	b.custom_minimum_size = Vector2(52, 52)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pad_v := Vector4(6, 1, 6, 3)
	var normal := Look.key(P.CELL, 12, P.INK_SOFT, 3)
	var hover := Look.key(P.HILITE_SOFT, 12, P.INK, 3)
	for sb in [normal, hover]:
		(sb as StyleBoxFlat).content_margin_left = pad_v.x
		(sb as StyleBoxFlat).content_margin_right = pad_v.z
		(sb as StyleBoxFlat).content_margin_top = pad_v.y
		(sb as StyleBoxFlat).content_margin_bottom = pad_v.w
	Look.dress(b, {"normal": normal, "hover": hover,
		"pressed": Look.box(P.PEN, 12, P.PEN_DEEP, 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad_v),
		"disabled": Look.box(P.PAPER, 12, P.LINE, 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad_v),
		"focus": Look.focus_ring(P.PEN_DEEP, 12), "ink": P.INK, "ink_disabled": P.INK_SOFT}, f_num, 26)
	b.add_theme_color_override("font_pressed_color", P.ON_PEN)
	b.add_theme_color_override("font_hover_pressed_color", P.ON_PEN)
	return b


func primary_button(text: String, a11y: String) -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = a11y
	b.custom_minimum_size = Vector2(120, 56)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var pad_v := Vector4(12, 6, 12, 6)
	var normal := Look.key(P.PEN, 14, P.PEN_DEEP, 4)
	normal.content_margin_left = pad_v.x
	normal.content_margin_right = pad_v.z
	Look.dress(b, {"normal": normal, "hover": Look.key(P.PEN.lightened(0.1), 14, P.PEN_DEEP, 4),
		"pressed": Look.box(P.PEN_DEEP, 14, P.PEN_DEEP, 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad_v),
		"focus": Look.focus_ring(P.INK, 14), "ink": P.ON_PEN}, f_ui_bold, 19)
	return b


## The tabs of the four books, two by two. `into` receives mode -> tab.
func mode_tabs(cb: Callable, into: Dictionary) -> GridContainer:
	var row := GridContainer.new()
	row.columns = 2
	row.add_theme_constant_override("h_separation", 6)
	row.add_theme_constant_override("v_separation", 6)
	for m in M.IDS:
		var b: Button = ModeTab.new()
		b.kind = m
		b.icon_font = f_num
		b.text = M.name_of(m)
		b.name = "Mode_" + m
		b.custom_minimum_size = Vector2(60, TAB_HEIGHT)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void:
			motion.press(b)
			cb.call(m))
		row.add_child(b)
		into[m] = b
		dress_tab(b, false)
	return row


func dress_tab(b: Button, on: bool) -> void:
	(b as ModeTab).open = on
	# Keep the size Larger text gave a tab that is already on screen.
	var size_px := b.get_theme_font_size("font_size") if b.is_inside_tree() else 16
	var pad_v := Vector4(4, 4, 4, 6)
	var fill := P.PEN if on else P.PAPER_DEEP
	var normal := Look.box(fill, 12, P.PEN_DEEP if on else P.INK_SOFT, 2 if on else 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad_v)
	Look.dress(b, {"normal": normal, "hover": normal, "pressed": Look.box(P.PEN_DEEP, 12, P.PEN_DEEP, 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad_v),
		"focus": Look.focus_ring(P.INK if on else P.PEN_DEEP, 12), "ink": P.ON_PEN if on else P.INK}, f_ui_bold, size_px)
	b.add_theme_color_override("font_pressed_color", P.ON_PEN)
	b.accessibility_name = (I18n.t("%s, selected") if on else "%s") % b.text
	(b as ModeTab).fit()


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = P.PAPER
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	Look.texture_layer(self, Look.grain(P.INK, 0.07, 128, 53))
	scroll = ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	margin = MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 6)
	scroll.add_child(margin)
	page = VBoxContainer.new()
	page.add_theme_constant_override("separation", 4)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_child(page)
	SafeArea.attach(scroll)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	page.add_child(row)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", -2)
	row.add_child(titles)
	title_top = Look.label(titles, "", f_title, 22, P.INK, HORIZONTAL_ALIGNMENT_LEFT, false)
	title_top.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_sub = Look.label(titles, "", f_ui_bold, 16, P.INK_SOFT, HORIZONTAL_ALIGNMENT_LEFT, true)
	books_btn = _ghost("", I18n.t("Boards"), 50)
	books_btn.name = "BooksButton"
	books_btn.pressed.connect(func() -> void:
		motion.press(books_btn)
		sheets.open_boards())
	books_btn.draw.connect(func() -> void:
		var Icons := preload("res://scripts/icons.gd")
		Icons.draw(books_btn, "books", Rect2(books_btn.size / 2.0 - Vector2(13, 13), Vector2(26, 26)), f_num, P.INK, P.PEN))
	row.add_child(books_btn)
	help_btn = _ghost("?", I18n.t("Help"), 50)
	help_btn.add_theme_font_override("font", f_title)
	help_btn.add_theme_font_size_override("font_size", 24)
	help_btn.pressed.connect(func() -> void:
		motion.press(help_btn)
		sheets.open_help())
	row.add_child(help_btn)
	menu_btn = _ghost(I18n.t("Menu"), I18n.t("Open menu"), 76)
	menu_btn.pressed.connect(func() -> void:
		motion.press(menu_btn)
		sheets.open_menu())
	row.add_child(menu_btn)
	var lift := Control.new()
	lift.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lift.size_flags_stretch_ratio = 0.35
	lift.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(lift)
	board = Board.new()
	board.host = self
	board.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	board.custom_minimum_size = Vector2(300, 300)
	board.cell_pressed.connect(select)
	board.move_requested.connect(_move_sel)
	board.swept.connect(sweep)
	board.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	page.add_child(board)
	# One strip for the status line and the set tray. A long line takes the tray's room while the
	# tray is empty, so the board never moves.
	info = VBoxContainer.new()
	info.add_theme_constant_override("separation", 4)
	info.custom_minimum_size.y = 24.0 + 4.0 + SetTray.HEIGHT
	page.add_child(info)
	status = Look.label(info, "", f_ui_bold, 18, P.INK, HORIZONTAL_ALIGNMENT_CENTER, true)
	status.custom_minimum_size.y = 24
	status.accessibility_name = I18n.t("Status")
	status.resized.connect(func() -> void: _fit_again.call_deferred())
	tray = SetTray.new()
	tray.set_tapped.connect(strike_set)
	info.add_child(tray)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.size_flags_stretch_ratio = 0.65
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(spacer)
	tools_row = HBoxContainer.new()
	tools_row.add_theme_constant_override("separation", 6)
	page.add_child(tools_row)
	undo_btn = _tool("undo", I18n.t("Undo"), I18n.t("Undo"))
	undo_btn.pressed.connect(func() -> void:
		motion.press(undo_btn)
		undo())
	tools_row.add_child(undo_btn)
	redo_btn = _tool("redo", I18n.t("Redo"), I18n.t("Redo"))
	redo_btn.pressed.connect(func() -> void:
		motion.press(redo_btn)
		redo())
	tools_row.add_child(redo_btn)
	notes_btn = _tool("pencil", I18n.t("Notes"), I18n.t("Notes"), true)
	notes_btn.toggled.connect(_on_notes_toggled)
	tools_row.add_child(notes_btn)
	hint_btn = _tool("bulb", I18n.t("Hint"), I18n.t("Hint"))
	hint_btn.pressed.connect(func() -> void:
		motion.press(hint_btn)
		give_hint())
	tools_row.add_child(hint_btn)
	pad = GridContainer.new()
	pad.columns = 5
	pad.add_theme_constant_override("h_separation", 6)
	pad.add_theme_constant_override("v_separation", 5)
	page.add_child(pad)
	for d in range(1, 10):
		var k := _num_key(str(d), I18n.t("Number %d") % d)
		k.pressed.connect(func() -> void:
			motion.press(k)
			enter_digit(d))
		pad.add_child(k)
		keys.append(k)
	erase_key = _num_key("", I18n.t("Erase"))
	erase_key.pressed.connect(func() -> void:
		motion.press(erase_key)
		erase())
	erase_key.draw.connect(func() -> void:
		var Icons := preload("res://scripts/icons.gd")
		var u := minf(erase_key.size.x, erase_key.size.y) * 0.62
		Icons.draw(erase_key, "erase", Rect2((erase_key.size - Vector2(u, u)) / 2.0, Vector2(u, u)), f_num, P.INK if not erase_key.disabled else P.INK_SOFT, P.PEN))
	pad.add_child(erase_key)
	solved_bar = HBoxContainer.new()
	solved_bar.add_theme_constant_override("separation", 8)
	solved_bar.visible = false
	page.add_child(solved_bar)
	boards_btn = _ghost(I18n.t("Boards"), I18n.t("Boards"), 110)
	boards_btn.custom_minimum_size.y = 56
	boards_btn.pressed.connect(func() -> void:
		motion.press(boards_btn)
		sheets.open_boards())
	solved_bar.add_child(boards_btn)
	next_btn = primary_button(I18n.t("Next board"), I18n.t("Next board"))
	next_btn.pressed.connect(func() -> void:
		motion.press(next_btn)
		next_board())
	solved_bar.add_child(next_btn)
	scroll.resized.connect(_fit_page)
	fx_layer = _layer()
	fx_layer.z_index = 90
	sheet_layer = _layer()
	sheet_layer.z_index = 100


func _layer() -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	return c


func _layout() -> void:
	_fit_page()
	render()


## A board label stays on one line when 16 px or more allows it.
func _fit_label(l: Label) -> void:
	var base := int(l.get_meta(&"_display_px", 16))
	var px := int(round(base * Display.LARGE_SCALE)) if Display.large_text else base
	while px > 16 and l.size.x > 0.0 and l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > l.size.x:
		px -= 1
	if px != l.get_theme_font_size("font_size"):
		l.add_theme_font_size_override("font_size", px)


## A long translation steps down toward 16 px until it fits the strip it shares with the tray.
func _fit_status() -> void:
	var base := int(status.get_meta(&"_display_px", 18))
	var px := int(round(base * Display.LARGE_SCALE)) if Display.large_text else base
	var room := maxf(100.0, page.size.x)
	var tall := info.custom_minimum_size.y - (tray.HEIGHT + 4.0 if tray.visible else 0.0)
	while px > 16 and f_ui_bold.get_multiline_string_size(status.text, HORIZONTAL_ALIGNMENT_CENTER, room, px).y > maxf(tall, f_ui_bold.get_height(px)) + 1.0:
		px -= 1
	if px != status.get_theme_font_size("font_size"):
		status.add_theme_font_size_override("font_size", px)


## Sizes the board to the room left by the header, status line, tools and number pad.
func _fit_again() -> void:
	_fit_page()


func _fit_page() -> void:
	if scroll == null or margin == null or board == null:
		return
	_fit_label(title_sub)
	_fit_status()  # Larger text sets the full size again after every change
	# Measure from this control, not the scroll: the scroll's own size can be held open by
	# the board's minimum width after the window shrinks.
	var room_w := size.x - scroll.offset_left + scroll.offset_right
	var room_h := size.y - scroll.offset_top + scroll.offset_bottom
	margin.custom_minimum_size.y = maxf(0.0, room_h)
	# The rim of the table is drawn outside the squares.
	var avail_w := room_w - 16.0
	# The least a number key needs, also with Larger text.
	var key := maxf(KEY_HEIGHT, erase_key.get_minimum_size().y)
	for k in keys:
		key = maxf(key, k.get_minimum_size().y)
	# Everything that is not the board, measured from the live layout.
	var rest := page.get_combined_minimum_size().y - board.custom_minimum_size.y - pad.get_combined_minimum_size().y + 2.0 * key + 5.0 + 14.0
	var avail_h := room_h - rest
	var side := clampf(minf(avail_w, avail_h), 270.0, 640.0)
	if absf(side - board.custom_minimum_size.x) > 0.5:
		board.custom_minimum_size = Vector2(side, side)
		_fit_again.call_deferred()
	# On a tall screen the number keys take part of the room that is left.
	var tall := key + clampf((room_h - (page.get_combined_minimum_size().y - pad.get_combined_minimum_size().y) - 2.0 * key - 20.0) * 0.3, 0.0, 14.0)
	for k in pad.get_children():
		if absf((k as Control).custom_minimum_size.y - tall) > 0.5:
			(k as Control).custom_minimum_size.y = tall
	board.queue_redraw()
	solved_bar.custom_minimum_size.y = 54.0 + 4.0 + 2.0 * tall + 6.0


# ── board lifecycle ─────────────────────────────────────────────────────────
## Loads board n and any saved progress. False if the puzzle could not be built.
func _open(n: int) -> bool:
	var pz := M.puzzle(mode, n)
	if pz.is_empty():
		return false
	board_no = n
	p = pz
	vals = C.start_values(p)
	notes = _zeros()
	ruled = _zeros()
	struck = {}
	var saved: Variant = progress.get(n)
	if saved is Dictionary:
		var v: Array = saved["v"]
		var nt: Array = saved["n"]
		# Only keep progress that still agrees with the puzzle's cages (no digit outside 1..9).
		vals = v.duplicate()
		notes = nt.duplicate()
		if p.get("book") == "expert" and (saved.get("r", []) as Array).size() == R.CELLS:
			ruled = saved["r"].duplicate()
		struck = (saved.get("x", {}) as Dictionary).duplicate(true)
		for c in p.get("givens", []):
			vals[c] = int(p["solution"][c])
			notes[c] = 0
	return true


func _after_open() -> void:
	_anchors = {}
	for cells in R.cage_cells(p):
		_anchors[R.anchor(cells)] = true
	cuts = Wood.cut(p)
	_find_finished()
	sel = -1
	hint = {}
	measure = {}
	note = ""
	show_errors = false
	celebrated = R.is_solved(p, vals)
	sheets.close_sheets()
	_coach_target()
	persist()
	render()


func start_board(n: int) -> void:
	if not _open(n):
		_open(1)
	undo_stack.clear()
	redo_stack.clear()
	why_text = ""
	_after_open()


## The solved sheet's next step: the next journey board, or back to the journey from today's board.
func next_board() -> void:
	if daily_mode:
		leave_daily()
		return
	progress[board_no] = _board_state()
	var n := board_no + 1
	# Skip ahead to the next board not yet solved, within the journey.
	var guard := 0
	while solved.has(n) and guard < 200:
		n += 1
		guard += 1
	goto_board(n)


## Opens a journey board, in mode `m` when given. Leaving today's board first keeps the journey
## progress as it was.
func goto_board(n: int, m: String = "") -> void:
	if m != "" and m != mode:
		set_mode(m)
	if daily_mode:
		_close_daily()
	else:
		progress[board_no] = _board_state()
	sheets.close_sheets()
	start_board(clampi(n, 1, 99999))


## Opens a mode from the Boards sheet, on the board the player left.
func open_mode(m: String) -> void:
	sheets.close_sheets()
	set_mode(m)
	board.grab_focus()


func restart_board() -> void:
	sheets.close_sheets()
	if daily_mode:
		# Today's board starts again; its solved record in Daily stays as it is.
		vals = _zeros()
		notes = _zeros()
		struck = {}
		undo_stack = []
		redo_stack = []
		why_text = ""
		_after_open()
		return
	progress.erase(board_no)
	solved.erase(board_no)
	start_board(board_no)


# ── today's board ───────────────────────────────────────────────────────────
## Shows today's shared board. The journey board, its progress and its solved record are kept
## as they are; the journey's undo stacks wait aside until the journey board is shown again.
func enter_daily() -> void:
	if daily_mode or p.is_empty():
		return
	var today := Daily.today()
	var pz := J.daily(today)
	if pz.is_empty():
		return
	progress[board_no] = _board_state()
	daily_from = mode
	why_text = ""
	if mode != "cages":
		slots[mode] = _state_of(mode)
		_take_slot("cages")
	daily_date = today
	journey_undo = undo_stack
	journey_redo = redo_stack
	daily_mode = true
	p = pz
	vals = _zeros()
	notes = _zeros()
	ruled = _zeros()
	struck = {}
	undo_stack = []
	redo_stack = []
	_restore_daily(DailyBoard.state_for(today))
	sheets.close_sheets()
	_after_open()


## Back to the board, and the mode, that was open before today's board.
func leave_daily() -> void:
	if not daily_mode:
		return
	var back := daily_from
	_close_daily()
	why_text = ""
	if back != mode:
		slots[mode] = _state_of(mode)
		_take_slot(back)
	if not _open(board_no):
		_open(1)
	_after_open()


## Puts today's board away and hands the undo stacks back to the journey.
func _close_daily() -> void:
	DailyBoard.save(daily_date, false, _daily_state())
	daily_mode = false
	undo_stack = journey_undo
	redo_stack = journey_redo
	journey_undo = []
	journey_redo = []


func _daily_state() -> Dictionary:
	return {"vals": vals.duplicate(), "notes": notes.duplicate(), "undo": _pack(undo_stack), "redo": _pack(redo_stack), "x": struck.duplicate(true)}


func _restore_daily(s: Dictionary) -> void:
	if s.is_empty():
		return
	var v := _clean_array(s.get("vals"), 9)
	var nt := _clean_array(s.get("notes"), 511)
	if v.is_empty() or nt.is_empty():
		return
	vals = v
	notes = nt
	struck = _read_struck(s.get("x"))
	undo_stack = _unpack(s.get("undo"))
	redo_stack = _unpack(s.get("redo"))


## Opens today's board from the Boards sheet (no-op when it is already on screen).
func open_daily() -> void:
	sheets.close_sheets()
	if not daily_mode:
		enter_daily()


func is_anchor(i: int) -> bool:
	return _anchors.has(i)


func wrong_cells() -> Array:
	if p.is_empty() or not (check_go or show_errors):
		return []
	return R.mistakes(p, vals)


func is_done() -> bool:
	return not p.is_empty() and R.is_solved(p, vals)


func filled() -> int:
	var n := 0
	for v in vals:
		if int(v) != 0:
			n += 1
	return n


# ── coach ───────────────────────────────────────────────────────────────────
## On a fresh first board the coach lights a lone-number square to start on.
func _coach_target() -> void:
	if mode != "cages" or coach_step != 0 or p.is_empty() or filled() > 0:
		return
	var lone := -1
	for cells in R.cage_cells(p):
		if (cells as Array).size() == 1:
			lone = cells[0]
			break
	if lone >= 0:
		hint = {"cell": lone, "marks": [], "kind": "coach", "text": ""}


# ── input ───────────────────────────────────────────────────────────────────
func select(i: int) -> void:
	if i < 0 or i >= R.CELLS or p.is_empty():
		return
	sel = i
	note = ""
	measure = {}
	# Looking at another square puts the hint away; Hint finds it again.
	if hint.get("kind", "") == "coach" or int(hint.get("cell", i)) != i:
		hint = {}
	if coach_step == 0 and mode == "cages":
		coach_step = 1
	Feedback.play("tap", self)
	render()


## A finger drawn over the board measures the rows, columns or box it passes (ruler.gd).
func sweep(from: int, to: int) -> void:
	if p.is_empty() or is_done() or cuts.is_empty() or p.has("ops"):
		return
	var found := Ruler.measure(p, vals, Ruler.units_between(from, to))
	if measure.get("cells") == found["cells"]:
		return
	measure = found
	hint = {}
	note = ""
	if mode == "expert":
		tips_done["expert"] = M.TIPS["expert"].size()
	Feedback.play("tap", self)
	render()


## Crosses a set out of the selected cage, or brings it back.
func strike_set(mask: int) -> void:
	if sel < 0 or is_done() or cuts.is_empty():
		return
	var k := int(p["cage"][sel])
	_flip_set(k, mask)
	_record([[UNDO_SET + k, mask, 0]])
	Feedback.play("tap", self)
	persist()
	render()


func _flip_set(k: int, mask: int) -> void:
	var now: Array = struck.get(k, []).duplicate()
	if mask in now:
		now.erase(mask)
	else:
		now.append(mask)
	struck[k] = now


## Numbers still in play for the selected square's cage, by the sets not crossed out.
func in_play() -> int:
	if sel < 0 or not cage_help or cuts.is_empty() or int(vals[sel]) != 0:
		return R.FULL
	var k := int(p["cage"][sel])
	var used := 0
	for i in R.CELLS:
		if int(p["cage"][i]) == k and int(vals[i]) != 0:
			used |= R.bit(int(vals[i]))
	var open := 0
	for m in M.sets(p, vals, k):
		if not m in struck.get(k, []):
			open |= m
	return open & ~used if open != 0 else R.FULL


## Cages that are full and right by the rules the player can see, never by the solution.
func _find_finished() -> void:
	oiled = {}
	if cuts.is_empty():
		return
	var bad := C.conflicts(p, vals) if p.has("mode") else R.conflicts(p, vals)
	var cells := R.cage_cells(p)
	for k in cells.size():
		if cells[k].all(func(c: int) -> bool: return int(vals[c]) != 0 and not c in bad):
			oiled[k] = true


func _move_sel(dr: int, dc: int) -> void:
	var base := sel if sel >= 0 else 40
	select(clampi(base / 9 + dr, 0, 8) * 9 + clampi(base % 9 + dc, 0, 8))


func _refuse(message: String) -> void:
	note = message
	Feedback.play("error", self)
	render()


func _on_notes_toggled(on: bool) -> void:
	notes_mode = on
	note = ""
	Feedback.play("tap", self)
	persist()
	render()


func set_notes_mode(on: bool) -> void:
	notes_btn.set_pressed_no_signal(on)
	_on_notes_toggled(on)


func is_given(i: int) -> bool:
	return i in p.get("givens", [])


func enter_digit(d: int) -> void:
	if is_done() or p.is_empty():
		return
	if sel < 0:
		_refuse(I18n.t("Tap a square first."))
		return
	if is_given(sel):
		_refuse(I18n.t("That number is part of the puzzle."))
		return
	if notes_mode:
		if int(vals[sel]) != 0:
			_refuse(I18n.t("Erase the number to add notes."))
			return
		_toggle_note(sel, d)
		return
	if int(vals[sel]) == d:
		erase()
		return
	_place(sel, d)


func _toggle_note(cell: int, d: int) -> void:
	var before := [[cell, int(vals[cell]), int(notes[cell])]]
	notes[cell] = int(notes[cell]) ^ (1 << (d - 1))
	_record(before)
	hint = {}
	measure = {}
	note = ""
	show_errors = false
	Feedback.play("tap", self)
	persist()
	render()


func _place(cell: int, d: int) -> void:
	var before: Array = [[cell, int(vals[cell]), int(notes[cell])]]
	vals[cell] = d
	notes[cell] = 0
	var b := 1 << (d - 1)
	for q in R.peers()[cell]:
		if int(vals[q]) == 0 and (int(notes[q]) & b) != 0:
			before.append([q, int(vals[q]), int(notes[q])])
			notes[q] = int(notes[q]) & ~b
	for cells in R.cage_cells(p):
		if (cells as Array).has(cell):
			for q in cells:
				if q != cell and int(vals[q]) == 0 and (int(notes[q]) & b) != 0 and not before.any(func(t: Array) -> bool: return t[0] == q):
					before.append([q, int(vals[q]), int(notes[q])])
					notes[q] = int(notes[q]) & ~b
	_record(before)
	hint = {}
	measure = {}
	note = ""
	show_errors = false
	if mode != "cages":
		tips_done[mode] = int(tips_done.get(mode, 0)) + 1
	elif coach_step <= 1:
		coach_step = 2
	elif coach_step == 2:
		coach_step = COACH.size()
	var had := oiled.size()
	_find_finished()
	var bad := int(p["solution"][cell]) != d
	if bad and check_go:
		note = I18n.t("That number does not fit.")
		Feedback.play("error", self)
	else:
		Feedback.play("place", self)
		if oiled.size() > had and not motion.reduced_motion:
			board.shine(int(p["cage"][cell]))
	board.pop(cell)
	_after_move()


func erase() -> void:
	if p.is_empty() or is_done():
		return
	if sel < 0:
		_refuse(I18n.t("Tap a square first."))
		return
	if is_given(sel):
		_refuse(I18n.t("That number is part of the puzzle."))
		return
	if int(vals[sel]) == 0 and int(notes[sel]) == 0:
		_refuse(I18n.t("Nothing to erase here."))
		return
	_record([[sel, int(vals[sel]), int(notes[sel])]])
	vals[sel] = 0
	notes[sel] = 0
	hint = {}
	measure = {}
	note = ""
	show_errors = false
	_find_finished()
	Feedback.play("tap", self)
	_after_move()


func _record(before: Array) -> void:
	undo_stack.append(before)
	if undo_stack.size() > UNDO_CAP:
		undo_stack.pop_front()
	redo_stack.clear()


func _swap(from: Array, to: Array) -> void:
	var entry: Array = from.pop_back()
	var now: Array = []
	for t in entry:
		if t[0] >= UNDO_RULED:
			now.append([t[0], int(ruled[t[0] - UNDO_RULED]), 0])
			ruled[t[0] - UNDO_RULED] = t[1]
			continue
		if t[0] >= UNDO_SET:
			now.append(t)
			_flip_set(t[0] - UNDO_SET, t[1])
			# Show the cage whose set changed.
			if sel < 0 or int(p["cage"][sel]) != t[0] - UNDO_SET:
				sel = p["cage"].find(t[0] - UNDO_SET)
			continue
		now.append([t[0], int(vals[t[0]]), int(notes[t[0]])])
		vals[t[0]] = t[1]
		notes[t[0]] = t[2]
	to.append(now)
	if not entry.is_empty() and entry[0][0] < UNDO_SET:
		sel = entry[0][0]
	_find_finished()
	hint = {}
	measure = {}
	note = ""
	show_errors = false
	Feedback.play("tap", self)
	persist()
	render()


func can_undo() -> bool:
	return not undo_stack.is_empty() and not is_done()


func can_redo() -> bool:
	return not redo_stack.is_empty() and not is_done()


func undo() -> void:
	if can_undo():
		_swap(undo_stack, redo_stack)


func redo() -> void:
	if can_redo():
		_swap(redo_stack, undo_stack)


func _after_move() -> void:
	if R.is_solved(p, vals):
		sel = -1
		solve_note = ""
		var first_time := not celebrated
		celebrated = true
		if daily_mode:
			# Today's board counts for the day, not toward journey milestones (badges track boards 1..J.COUNT).
			Daily.record_solve(daily_date)
		else:
			solved[board_no] = true
			if board_no <= M.count_of(mode):
				solve_note = Milestones.record(M.badge_key(mode, board_no), M.TOTAL)
		if first_time:
			finished += 1
		persist()
		if first_time:
			review.record_completion(finished)
		render()
		_celebrate.call_deferred()
		return
	if R.is_full(vals):
		show_errors = true
		note = I18n.t("Some numbers are wrong.")
	persist()
	render()


## A finished board is on screen and nothing is happening: the one pause where the system review
## request may appear. The bridge decides; without the native plugin it does nothing.
func at_rest() -> void:
	review.maybe_request_review(RELEASE, is_done())


## The finished table is the reward: light runs over the whole of it before the sheet comes up.
func _celebrate() -> void:
	var finished_board := [mode, board_no, daily_mode]
	if not instant and not motion.reduced_motion and is_inside_tree():
		board.shine(board.ALL)
		await get_tree().create_timer(1.3).timeout
	if finished_board != [mode, board_no, daily_mode]:
		return
	if is_done() and sheet_layer.get_child_count() == 0:
		sheets.show_solved()


# ── hints ───────────────────────────────────────────────────────────────────
func give_hint() -> void:
	if p.is_empty() or is_done():
		return
	var kind: String = hint.get("kind", "")
	if hint.has("drop"):
		_cross_out(hint["drop"])
		return
	if kind != "" and kind != "coach" and kind != "wrong" and hint.has("digit"):
		# Second tap: fill it in.
		var c: int = hint["cell"]
		var d: int = hint["digit"]
		sel = c
		var was := notes_mode
		notes_mode = false
		notes_btn.set_pressed_no_signal(false)
		_place(c, d)
		notes_mode = was
		notes_btn.set_pressed_no_signal(was)
		return
	var bad := R.mistakes(p, vals)
	if not bad.is_empty():
		var cell: int = bad[0]
		hint = {"cell": cell, "marks": [], "kind": "wrong", "text": I18n.t("This %d is wrong. Erase it and try again.") % int(vals[cell])}
	else:
		hint = M.step(p, vals, ruled)
		if hint.is_empty():
			hint = _fallback_hint()
	if hint.is_empty():
		return
	why_text = hint["text"]
	sel = hint["cell"] if not hint.has("drop") else -1
	measure = {}
	note = ""
	Feedback.play("tap", self)
	render()


## Second tap on a hint that rules numbers out: they are gone for later hints, and the squares
## show what is left as notes. One undo takes both back.
func _cross_out(drop: Dictionary) -> void:
	var before: Array = []
	for c in drop:
		before.append([c, int(vals[c]), int(notes[c])])
		before.append([UNDO_RULED + int(c), int(ruled[c]), 0])
		ruled[c] = int(ruled[c]) | int(drop[c])
	var left := M.candidates(p, vals, ruled)
	for c in drop:
		# Numbers the player already took out of the notes stay out.
		var own := int(notes[c]) & left[c]
		notes[c] = own if own != 0 else left[c]
	_record(before)
	hint = {}
	note = ""
	Feedback.play("place", self)
	persist()
	render()


## When no human deduction is found, name the square with the fewest candidates.
func _fallback_hint() -> Dictionary:
	var cand := M.candidates(p, vals, ruled)
	var best := -1
	var best_n := 10
	for i in R.CELLS:
		if int(vals[i]) == 0 and R.pop(cand[i]) < best_n:
			best_n = R.pop(cand[i])
			best = i
	if best < 0:
		return {}
	var d := int(p["solution"][best])
	return {"cell": best, "digit": d, "kind": "solution", "tier": 3, "marks": [],
		"text": I18n.t("Every other number here breaks a rule somewhere, so this is %d.") % d}


# ── render ──────────────────────────────────────────────────────────────────
func status_text() -> String:
	if is_done():
		return I18n.t("Board solved.")
	if note != "":
		return note
	var kind: String = hint.get("kind", "")
	if not wrong_cells().is_empty() and kind == "":
		return I18n.t("A slashed number does not fit.")
	if kind == "wrong":
		return I18n.t("A number is wrong. Erase it.")
	if kind == "coach":
		return I18n.t(COACH[0])
	if hint.has("drop"):
		return I18n.t("Hint again crosses these numbers out.")
	if kind != "":
		return I18n.t("Lit square is next. Hint again fills it.")
	if not measure.is_empty():
		return measure["text"]
	if mode == "cages" and coach_step < COACH.size():
		return I18n.t(COACH[coach_step])
	if notes_mode:
		return I18n.t("Pencil on: numbers go in as notes.")
	if mode != "cages" and int(tips_done.get(mode, 0)) < M.TIPS[mode].size():
		return I18n.t(M.TIPS[mode][int(tips_done.get(mode, 0))])
	return I18n.t("%d of 81 filled.") % filled()


## The sets that can fill the selected cage go on the tray: with Cage sums on, for 2+ squares.
func _show_tray() -> void:
	var sets: Array = []
	var out: Array = []
	var sign := ""
	if cage_help and sel >= 0 and not cuts.is_empty() and not is_done() and measure.is_empty() and hint.is_empty():
		var k := int(p["cage"][sel])
		if p["cage"].count(k) > 1:
			sets = M.sets(p, vals, k)
			out = struck.get(k, [])
			sign = str(C.SIGNS[p["ops"][k]]) if p.has("ops") else ""
	tray.show_sets(sets, out, f_ui_bold, sign)
	tray.visible = not sets.is_empty()


func render() -> void:
	if not is_inside_tree() or board == null or status == null or p.is_empty():
		return
	title_top.text = M.name_of(mode)
	title_sub.text = (I18n.t("Today · %s") % I18n.t(R.DIFFS[1])) if daily_mode else M.label(mode, board_no)
	next_btn.text = I18n.t("Back to the journey") if daily_mode else I18n.t("Next board")
	next_btn.accessibility_name = next_btn.text
	status.text = status_text()
	_show_tray()
	_fit_status()
	var over := is_done()
	tools_row.visible = not over
	pad.visible = not over
	solved_bar.visible = over
	undo_btn.disabled = not can_undo()
	redo_btn.disabled = not can_redo()
	notes_btn.set_pressed_no_signal(notes_mode)
	(notes_btn as ToolButton).lit = notes_mode
	hint_btn.disabled = over
	_refresh_keys()
	board.accessibility_name = I18n.t("Killer Sudoku board") if mode in ["cages", "expert"] else M.name_of(mode)
	board.accessibility_description = _describe_selection()
	board.queue_redraw()
	_fit_again.call_deferred()


func _refresh_keys() -> void:
	var live := in_play()
	for d in range(1, 10):
		var k: Button = keys[d - 1]
		var done := R.count_digit(vals, d) >= 9
		k.disabled = done
		var m := ""
		if done:
			m = "done"
		elif sel >= 0 and int(vals[sel]) == d:
			m = "value"
		elif sel >= 0 and int(vals[sel]) == 0 and (int(notes[sel]) & (1 << (d - 1))) != 0:
			m = "note"
		elif live & (1 << (d - 1)) == 0:
			m = "out"
		(k as NumKey).mark = m
		(k as NumKey).mark_ink = P.INK
		k.accessibility_description = I18n.t("All nine placed") if done else ""


func _describe_selection() -> String:
	if sel < 0:
		return I18n.t("No square selected.")
	var row := sel / 9 + 1
	var col := sel % 9 + 1
	if mode in ["cages", "expert"]:
		var total := int(p["sums"][int(p["cage"][sel])])
		if int(vals[sel]) != 0:
			return I18n.t("Row %d, column %d. Number %d. Cage total %d.") % [row, col, int(vals[sel]), total]
		return I18n.t("Row %d, column %d. Empty. Cage total %d.") % [row, col, total]
	var text := I18n.t("Row %d, column %d. Empty.") % [row, col] if int(vals[sel]) == 0 \
		else I18n.t("Row %d, column %d. Number %d.") % [row, col, int(vals[sel])]
	if is_given(sel):
		text += " " + I18n.t("That number is part of the puzzle.")
	if mode == "ops":
		return text + " " + I18n.t("Cage %s.") % M.corner(p, sel)
	for kind in [C.WHITE, C.BLACK]:
		var sides: Array[String] = []
		for link in p["links"][sel]:
			if link[1] == kind:
				sides.append(I18n.t({-9: "above", 9: "below", -1: "left", 1: "right"}[link[0] - sel]))
		if not sides.is_empty():
			text += " " + (I18n.t("White dot: %s.") if kind == C.WHITE else I18n.t("Black dot: %s.")) % ", ".join(sides)
	return text


# ── QA hooks (tests, tools/qa_shot.gd, store capture) ───────────────────────
## Fills `count` cells (in a fixed shuffled order) with their solution digits.
func qa_fill(count: int, seed_no: int = 7) -> void:
	var order: Array = range(R.CELLS)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_no
	for j in range(80, 0, -1):
		var k := rng.randi_range(0, j)
		var t: int = order[j]
		order[j] = order[k]
		order[k] = t
	for n in mini(count, R.CELLS):
		vals[order[n]] = int(p["solution"][order[n]])
	notes = _zeros()
	undo_stack.clear()
	redo_stack.clear()


## Pencil marks for the empty squares around `cell`, from the real candidates.
func qa_notes(max_cells: int) -> void:
	var cand := M.candidates(p, vals, ruled)
	var n := 0
	for i in R.CELLS:
		if int(vals[i]) == 0 and R.pop(cand[i]) <= 4 and n < max_cells:
			notes[i] = int(cand[i])
			n += 1


func qa_mode(shot: String) -> void:
	# "mid@ru" captures a state in another language.
	if "@" in shot:
		var parts := shot.split("@")
		shot = parts[0]
		set_language(parts[1])
	instant = true
	coach_step = COACH.size()
	notes_mode = false
	check_go = false
	if daily_mode:
		leave_daily()
	var kind := "cages"
	for m in ["dots", "ops", "expert"]:
		if shot.begins_with(m):
			kind = m
	set_mode(kind)
	if shot.ends_with("_large"):
		Display.set_large_text(true)
	if shot.ends_with("_contrast"):
		Display.set_high_contrast(true)
	match shot:
		"expert", "expert_start", "expert_sets", "expert_ruler", "expert_hint", "expert_help", "expert_boards", "expert_win", "expert_large", "expert_contrast":
			_qa_expert_shot(shot)
		"dots", "ops", "dots_hint", "ops_hint", "dots_help", "ops_help", "dots_boards", "ops_boards", "dots_start", "ops_start", "dots_win", "ops_win", "dots_large", "ops_large", "dots_contrast", "ops_contrast":
			_qa_clue_shot(shot, kind)
		"launch":
			coach_step = 0
			progress.clear()
			solved.clear()
			start_board(1)
		"mid", "help", "menu", "journey", "wrong", "notes", "hint":
			progress.clear()
			start_board(14)
			qa_fill(34)
			qa_notes(14)
			sel = 30
			if shot in ["wrong", "notes", "hint"]:
				pass
			if shot == "wrong":
				check_go = true
				var empties: Array = []
				for i in R.CELLS:
					if int(vals[i]) == 0:
						empties.append(i)
				var cell: int = empties[3]
				vals[cell] = 1 + int(p["solution"][cell]) % 9
			if shot in ["help", "hint"]:
				give_hint()
			if shot == "help":
				sheets.open_help()
			elif shot == "menu":
				sheets.open_menu()
			elif shot == "journey":
				solved = {1: true, 2: true, 3: true, 4: true, 13: true}
				for n in solved:
					Milestones.record("board-%d" % n, M.TOTAL)
				sheets.open_boards()
			elif shot == "notes":
				set_notes_mode(true)
		"large":
			Display.set_large_text(true)
			Display.apply(self)
			progress.clear()
			start_board(14)
			qa_fill(34)
			sel = 30
		"contrast":
			Display.set_high_contrast(true)
			Display.apply(self)
			progress.clear()
			start_board(14)
			qa_fill(34)
			qa_notes(14)
			sel = 30
		"win":
			progress.clear()
			start_board(9)
			qa_fill(R.CELLS - 1)
			var last := 0
			for i in R.CELLS:
				if int(vals[i]) == 0:
					last = i
			sel = last
			enter_digit(int(p["solution"][last]))
	instant = DisplayServer.get_name() == "headless"
	render()


func _qa_clue_shot(shot: String, kind: String) -> void:
	progress.clear()
	tips_done[kind] = 9
	if shot.ends_with("_start"):
		tips_done.erase(kind)
		start_board(1)
		return
	start_board(22)
	if shot.ends_with("_win"):
		qa_fill(R.CELLS)
		var last := range(81).filter(func(i: int) -> bool: return not is_given(i))[-1] as int
		vals[last] = 0
		sel = last
		enter_digit(int(p["solution"][last]))
		return
	qa_fill(30)
	qa_notes(10)
	sel = 40
	if shot.ends_with("_hint") or shot.ends_with("_help"):
		give_hint()
	if shot.ends_with("_help"):
		sheets.open_help()
	elif shot.ends_with("_boards"):
		for n in [1, 2, 3, 5, 19]:
			solved[n] = true
		sheets.open_boards()


## Positions already played, by numbers filled: the language gate opens them 75 times.
static var _qa_played := {}


## Expert states played forward with hints only, so notes, crossed numbers and finished cages are real.
func _qa_expert_shot(shot: String) -> void:
	progress.clear()
	tips_done["expert"] = 9
	if shot == "expert_start":
		tips_done.erase("expert")
		start_board(1)
		return
	start_board(241)
	if shot == "expert_win":
		qa_fill(R.CELLS)
		vals[80] = 0
		sel = 80
		enter_digit(int(p["solution"][80]))
		return
	var goal: int = {"expert_ruler": 0, "expert_hint": 12, "expert_sets": 18}.get(shot, 38)
	if _qa_played.has(goal):
		vals = _qa_played[goal][0].duplicate()
		notes = _qa_played[goal][1].duplicate()
		ruled = _qa_played[goal][2].duplicate()
	while filled() < goal:
		give_hint()
	_qa_played[goal] = [vals.duplicate(), notes.duplicate(), ruled.duplicate()]
	hint = {}
	_find_finished()
	match shot:
		"expert_sets":
			var best := -1
			for i in R.CELLS:
				if int(vals[i]) == 0 and (best < 0 or absi(M.sets(p, vals, p["cage"][i]).size() - 5) < absi(M.sets(p, vals, p["cage"][best]).size() - 5)):
					best = i
			select(best)
			var sets := M.sets(p, vals, p["cage"][best])
			for m in sets.slice(0, 2):
				strike_set(m)
		"expert_ruler":
			for u in 27:
				var m := Ruler.measure(p, vals, [u])
				if m["lit"].size() == 1:
					measure = m
					break
		"expert_hint", "expert_help":
			for _k in 60:
				give_hint()
				if hint.has("drop"):
					break
			if shot == "expert_help":
				sheets.open_help()
		"expert_boards":
			for n in range(1, 24):
				solved[n] = true
			sheets.open_boards()
		_:
			for i in R.CELLS:
				if int(vals[i]) == 0:
					sel = i
					break
