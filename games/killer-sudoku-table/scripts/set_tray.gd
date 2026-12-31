extends ScrollContainer
## The set tray: every group of numbers that can fill the selected cage, as chips. Tap a chip to
## cross that set out, tap again to bring it back. The marks are the player's own and are never
## judged; the number pad then shows which numbers are still in play for the cage.

const P = preload("res://scripts/palette.gd")
const R = preload("res://scripts/rules.gd")
const Look = preload("res://scripts/kit/skin.gd")
const I18n = preload("res://scripts/i18n.gd")
const HEIGHT := 48.0

signal set_tapped(mask: int)

var row: HBoxContainer
var _shown: Array = []


class Chip extends Button:
	var struck := false

	func _draw() -> void:
		if struck:
			draw_line(Vector2(9, size.y - 13), Vector2(size.x - 9, 11), P.RED, 3.0, true)


func _init() -> void:
	vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	custom_minimum_size.y = HEIGHT
	row = HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	add_child(row)


## `sets` are masks, `struck` those crossed out, `sign` the operator between the numbers.
func show_sets(sets: Array, struck: Array, font: Font, sign: String = "") -> void:
	var want := [sets, struck.duplicate(), sign]
	if want == _shown:
		return
	var same_cage: bool = not _shown.is_empty() and _shown[0] == sets
	_shown = [sets.duplicate(), struck.duplicate(), sign]
	if not same_cage:
		scroll_horizontal = 0
	for c in row.get_children():
		row.remove_child(c)
		c.queue_free()
	for m in sets:
		row.add_child(_chip(m, m in struck, font, sign))


func _chip(mask: int, struck: bool, font: Font, sign: String) -> Button:
	var b := Chip.new()
	var digits: Array = R.digits_of(mask).map(func(d: int) -> String: return str(d))
	if sign in ["−", "÷"]:
		digits.reverse()
	b.text = (sign if sign != "" else " ").join(PackedStringArray(digits))
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	b.struck = struck
	b.accessibility_name = I18n.t("Set %s, crossed out") % b.text if struck else I18n.t("Set %s") % b.text
	b.name = "Set_%d" % mask
	b.custom_minimum_size = Vector2(52, HEIGHT)
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	var fill := P.PAPER if struck else P.CELL
	var pad := Vector4(9, 4, 9, 4)
	var look := Look.box(fill, 10, P.INK_SOFT, 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad)
	Look.dress(b, {"normal": look, "hover": look, "pressed": Look.box(P.HILITE_SOFT, 10, P.PEN_DEEP, 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad),
		"focus": Look.focus_ring(P.PEN_DEEP, 10), "ink": P.INK_SOFT if struck else P.INK}, font, 19)
	b.pressed.connect(func() -> void: set_tapped.emit(mask))
	return b
