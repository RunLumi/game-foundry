extends PanelContainer
## One side above the board: its token, its name and a pip for each token, filled when that
## token is home. A heavy border and a small pointer mark whose turn it is. A name is never
## cut: a name first uses the chip's whole width (smaller side padding), then a smaller size
## (never under 16 px shown). Only when a name still does not fit, every chip in the row wraps
## to two lines, so the row stays level.

const Board = preload("res://scripts/board.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Display = preload("res://scripts/kit/display.gd")
const Fit = preload("res://scripts/fit.gd")
const R = preload("res://scripts/rules.gd")

const NAME_PX := 16  # the smallest name shown, in points; Larger text scales the base up
const TIGHT_PAD := 2.0  # side padding used when a name needs the chip's whole width

var host = null
var side := 0
var name_label: Label
var art: Control
var _active := false


class Art:
	extends Control
	var side := 0
	var host = null

	func _draw() -> void:
		var pal: Dictionary = host.pal
		var st: Dictionary = host.st
		var r := minf(size.y / 2.0 - 2.0, 13.0)
		var rtl := is_layout_rtl()
		var x := size.x - r - 1.0 if rtl else r + 1.0
		Board.paint_token(self, Vector2(x, size.y / 2.0), r, side, pal)
		# Pips: one per token; filled when it is home.
		var n: int = st["n"]
		var home := R.home_count(st, side)
		var step := minf(11.0, (size.x - 2.0 * r - 8.0) / n)
		for i in n:
			var px_ := 2.0 * r + 9.0 + i * step
			var c := Vector2(size.x - px_ if rtl else px_, size.y / 2.0)
			if i < home:
				draw_circle(c, 4.0, pal["ink"], true, -1.0, true)
			else:
				draw_arc(c, 3.5, 0.0, TAU, 16, pal["soft"], 1.5, true)


func setup(h, which: int) -> void:
	host = h
	side = which
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", -2)
	add_child(col)
	var a := Art.new()
	a.side = side
	a.host = host
	a.custom_minimum_size = Vector2(0, 28)
	a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(a)
	art = a
	name_label = Look.label(col, "", host.f_ui_bold, NAME_PX, host.pal["ink"], HORIZONTAL_ALIGNMENT_LEFT, false)
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	resized.connect(_on_resized)


func _on_resized() -> void:
	# Deferred: the row settles its sizes first, then the names are fitted to them.
	var later := func() -> void:
		if is_instance_valid(self) and is_inside_tree() and host != null:
			refresh()
	later.call_deferred()


func refresh() -> void:
	var st: Dictionary = host.st
	_active = st["turn"] == side and not R.is_over(st)
	name_label.text = host.side_name(side)
	art.queue_redraw()
	accessibility_name = "%s. %s%s" % [name_label.text, tr("%d of %d home.") % [R.home_count(st, side), st["n"]],
		(" " + tr("To play.")) if _active else ""]
	fit_row(_row())


## The chips of this chip's row, in order.
func _row() -> Array:
	var out: Array = []
	var parent := get_parent()
	if parent == null:
		return [self]
	for n in parent.get_children():
		if n.get_script() == get_script() and not n.is_queued_for_deletion():
			out.append(n)
	return out


## The panel of a chip: its border is heavy while its side plays. The width is kept in the
## padding, so a turn change never moves the text. `tight` uses the smaller side padding.
func _frame(tight: bool) -> StyleBox:
	var pal: Dictionary = host.pal
	var w := 3 if _active else 1
	var pad := TIGHT_PAD if tight else 7.0 - w
	return Look.box(pal["panel"], 10, pal["ink"] if _active else pal["guide"], w,
		Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(pad, maxf(pad - 2.0, 0.0), pad, maxf(pad - 3.0, 0.0)))


func _apply(choice: Dictionary, min_height: float) -> void:
	add_theme_stylebox_override("panel", _frame(choice["tight"]))
	Fit.font_px(name_label, choice["base"])
	var wrap: bool = choice["wrap"]
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	name_label.custom_minimum_size.y = min_height


# ── fitting the names ───────────────────────────────────────────────────────
## The shown size of a base size: Larger text scales it by the display's factor.
static func shown_px(base: int) -> int:
	return int(round(base * Display.LARGE_SCALE)) if Display.large_text else base


## The base sizes a name may use, largest first: never a shown size under NAME_PX.
static func _bases() -> Array:
	var out: Array = []
	for b in range(NAME_PX, 0, -1):
		if shown_px(b) < NAME_PX:
			break
		out.append(b)
	return out


## Sets every chip of one row. Each name keeps the largest size and the least padding it
## fits in. If one name does not fit even at the smallest size, the whole row wraps: every name
## takes two lines at that smallest size, so all chips are the same height.
static func fit_row(chips: Array) -> void:
	if chips.is_empty():
		return
	var font: Font = chips[0].name_label.get_theme_font("font")
	var bases := _bases()
	var choices: Array = []
	var wrap := false
	for c in chips:
		var choice := _choose(c, font, bases)
		if choice.is_empty():
			wrap = true
		choices.append(choice)
	if wrap:
		var two := ceilf(2.0 * font.get_height(shown_px(bases[-1])))
		for c in chips:
			c._apply({"base": bases[-1], "tight": true, "wrap": true}, two)
		return
	var one := ceilf(font.get_height(shown_px(bases[0])))
	for i in chips.size():
		chips[i]._apply(choices[i], one)


## The first choice that fits one chip's name, or {} when none does.
static func _choose(c, font: Font, bases: Array) -> Dictionary:
	if _fits(c, font, bases[0], false):
		return {"base": bases[0], "tight": false, "wrap": false}
	for base in bases:
		if _fits(c, font, base, true):
			return {"base": base, "tight": true, "wrap": false}
	return {}


static func _fits(c, font: Font, base: int, tight: bool) -> bool:
	var frame: StyleBox = c._frame(tight)
	var room: float = c.size.x - frame.get_margin(SIDE_LEFT) - frame.get_margin(SIDE_RIGHT)
	var need: float = font.get_string_size(c.name_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, shown_px(base)).x
	return need <= room + 0.5
