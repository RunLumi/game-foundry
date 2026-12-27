extends Button
## One numbered square. In a grid the number sits in the corner, as in print; in a saying it sits
## under a line, as in a newspaper cryptogram. State is a shape as well as a colour: the chosen
## number has a bar under it, a given letter a frame, the hint's word an outline.

const Display = preload("res://scripts/kit/display.gd")
const SLIP := Color("#F3EBDD")
const INK := Color("#1E242B")
const COPPER := Color("#D08A4E")
const COPPER_SOFT := Color("#F0C9A2")
const GIVEN := Color("#6B5B4A")
const NUM_PX := 16

var code := 0
var letter := ""
var given := false
var on := false
var lit := false
var in_text := false
var f_letter: Font
var f_num: Font


func _init() -> void:
	var none := StyleBoxEmpty.new()
	for s in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		add_theme_stylebox_override(s, none)
	for s in [mouse_entered, mouse_exited, focus_entered, focus_exited, button_down, button_up]:
		s.connect(queue_redraw)


func paint(new_letter: String, is_given: bool, is_on: bool, is_lit: bool) -> void:
	letter = new_letter
	given = is_given
	on = is_on
	lit = is_lit
	queue_redraw()


## Sizes that fit the square: the number never under 16 px, the letter as large as the rest allows.
func letter_px() -> int:
	# A capital of Literata is 0.7 of its size: it stands between the number and the bar.
	var room := size.y - num_px() - 9.0 if in_text else _base() - num_px() * 0.86 - 4.0
	if letter_only():
		room = size.y - 11.0
	return int(clampf(minf(room / 0.7, size.x * 0.84), 16.0, 60.0))


## In a very small square a letter and its number would touch. There a filled square shows the
## letter alone: the key with that letter carries the number.
func letter_only() -> bool:
	return not in_text and size.y < 36.0 and letter != ""


func _base() -> float:
	return size.y - 6.0


func num_px() -> int:
	return NUM_PX + (2 if Display.large_text and size.x >= 42.0 else 0)


func fill() -> Color:
	if on:
		return COPPER_SOFT if Display.high_contrast else COPPER
	return SLIP.lerp(COPPER_SOFT, 0.45) if is_hovered() or button_pressed else SLIP


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, fill())
	if given:
		draw_rect(r.grow(-2.0), GIVEN, false, 2.0)
	var n := num_px()
	var l := letter_px()
	var ink := INK if on or not given or Display.high_contrast else GIVEN
	if in_text:
		var line := size.y - n - 2.0
		draw_line(Vector2(5, line), Vector2(size.x - 5, line), INK, 1.5)
		_centered(f_num, str(code), size.y - n * 0.18, n, INK)
		if letter != "":
			_centered(f_letter, letter, line - maxf(2.0, (line - l * 0.72) / 2.0), l, ink)
	else:
		if not letter_only():
			draw_string(f_num, Vector2(4, n * 0.86 + 1.0), str(code), HORIZONTAL_ALIGNMENT_LEFT, -1, n, INK)
		if letter != "":
			_centered(f_letter, letter, _base(), l, ink)
	if on:
		var y := size.y - num_px() - 5.0 if in_text else size.y - 5.0
		draw_rect(Rect2(5, y, size.x - 10, 3), INK)
	if lit:
		draw_rect(r.grow(-1.5), INK, false, 3.0)
		draw_rect(r.grow(1.0), COPPER_SOFT, false, 2.0)
	if has_focus(true):
		draw_rect(r.grow(1.5), Color.WHITE, false, 3.0)


func _centered(f: Font, text: String, y: float, px: int, ink: Color) -> void:
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_string(f, Vector2((size.x - w) / 2.0, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)
