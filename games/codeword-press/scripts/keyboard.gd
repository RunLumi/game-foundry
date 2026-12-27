extends GridContainer
## Twenty-six letters, Undo and Clear in four rows of seven. A letter in use shows the number it
## stands on, so the keys are also the key to the cipher.

const Look = preload("res://scripts/kit/skin.gd")
const Display = preload("res://scripts/kit/display.gd")
const Icon = preload("res://scripts/icon.gd")
const I18n = preload("res://scripts/i18n.gd")
const SLATE := Color("#1E242B")
const SLATE_RAISED := Color("#2A323B")
const INK := Color("#1E242B")
const COPPER := Color("#D08A4E")
const COPPER_SOFT := Color("#F0C9A2")
const CREAM_TEXT := Color("#EDE4D3")
const DIM_TEXT := Color("#AEB6BF")
const EDGE := Color("#3B4651")
const LETTERS := "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
const KEY_H := 44.0

signal letter_pressed(letter: String)
signal undo_pressed
signal clear_pressed

var keys: Dictionary = {}
var numbers: Dictionary = {}
var undo_btn: Button
var clear_btn: Button
var font: Font


func _init(f: Font) -> void:
	font = f
	columns = 7
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("h_separation", 4)
	add_theme_constant_override("v_separation", 3)
	for ch in LETTERS:
		_letter(ch)
	undo_btn = _tool("undo", I18n.t("Undo"), undo_pressed)
	clear_btn = _tool("clear", I18n.t("Clear"), clear_pressed)


func set_key_height(h: float) -> void:
	for b in get_children():
		(b as Control).custom_minimum_size.y = roundf(h)


func _key() -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(44, KEY_H)
	# Set once, here: the display settings scale the size they find when the key is made.
	b.add_theme_font_size_override("font_size", 21)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(b)
	return b


func _letter(ch: String) -> void:
	var b := _key()
	b.text = ch
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	var n := Look.label(b, "", font, 16, COPPER_SOFT, HORIZONTAL_ALIGNMENT_RIGHT, false)
	n.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	n.offset_right = -3
	n.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	keys[ch] = b
	numbers[ch] = n
	b.pressed.connect(func() -> void: letter_pressed.emit(ch))


func _tool(kind: String, a11y: String, what: Signal) -> Button:
	var b := _key()
	b.accessibility_name = a11y
	_dress(b, "plain")
	b.add_child(Icon.new(kind, CREAM_TEXT))
	b.pressed.connect(func() -> void: what.emit())
	return b


func _dress(b: Button, state: String) -> void:
	if b.get_meta("dressed", "") == state:
		return
	b.set_meta("dressed", state)
	var pad := Vector4(2, 2, 2, 2) if state == "plain" else Vector4(7, 2, 2, 2)
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER if state == "plain" else HORIZONTAL_ALIGNMENT_LEFT
	var copper := COPPER_SOFT if Display.high_contrast else COPPER
	var fill := {"plain": SLATE_RAISED.lightened(0.06), "used": SLATE, "current": copper}[state] as Color
	var edge := COPPER.darkened(0.3) if state == "current" else EDGE
	var ink := INK if state == "current" else CREAM_TEXT
	var none := Color(0, 0, 0, 0)
	Look.dress(b, {"normal": Look.box(fill, 9, edge, 2, none, 0, Vector2.ZERO, pad),
		"hover": Look.box(fill.lightened(0.1), 9, COPPER, 2, none, 0, Vector2.ZERO, pad),
		"pressed": Look.box(COPPER, 9, COPPER_SOFT, 2, none, 0, Vector2.ZERO, pad),
		"disabled": Look.box(SLATE, 9, EDGE, 1, none, 0, Vector2.ZERO, pad),
		"focus": Look.focus_ring(COPPER_SOFT, 9), "ink": ink, "ink_disabled": DIM_TEXT}, font)


## The display settings recolour text by themselves; the next paint() dresses every key again.
func forget_dress() -> void:
	for b in get_children():
		b.remove_meta("dressed")


func paint(a: Array, givens: Array, selected: int, open: bool, can_undo: bool) -> void:
	for ch in keys:
		var b: Button = keys[ch]
		var at: int = a.find(ch)
		var current := at > 0 and at == selected
		_dress(b, "current" if current else ("used" if at > 0 else "plain"))
		b.disabled = not open
		var n: Label = numbers[ch]
		n.text = str(at) if at > 0 else ""
		n.add_theme_color_override("font_color", INK if current and open else COPPER_SOFT)
		b.accessibility_name = ch if at <= 0 else "%s, %s" % [ch, I18n.t("on number %d") % at]
	undo_btn.disabled = not can_undo
	clear_btn.disabled = not open or selected <= 0 or a[selected] == "" or givens.has(selected)
	for b in [undo_btn, clear_btn]:
		_dress(b, "plain")
		(b.get_child(0) as Icon).tint(EDGE.lightened(0.25) if b.disabled else CREAM_TEXT)
