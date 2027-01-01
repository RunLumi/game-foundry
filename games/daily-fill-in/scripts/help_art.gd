extends Control
## The small pictures in the "?" sheet, drawn like the page they explain.

const ToolButton_ = preload("res://scripts/tool_button.gd")
const Look = preload("res://scripts/kit/skin.gd")

var kind := ""
var pal: Dictionary = {}
var host = null


func _ready() -> void:
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	clip_contents = true


## A row or column of squares; "." is an empty one. by_hand: blue pen instead of print.
func _word(text: String, at: Vector2, px: float, across: bool, by_hand: bool, marked: bool) -> void:
	for k in text.length():
		var r := Rect2(at + (Vector2(k, 0) if across else Vector2(0, k)) * px, Vector2(px, px))
		draw_rect(r, pal["marker"] if marked else pal["square"])
		draw_rect(r, pal["soft"] if pal["night"] > 0.0 else pal["black"], false, 1.5)
		if text[k] == ".":
			continue
		var font: Font = host.f_pen if by_hand else (host.f_digit if host.numbers else host.f_letter)
		var fs := int(px * (0.86 if by_hand else 0.66))
		var ink: Color = pal["letter"] if by_hand else pal["printed"]
		if marked:
			ink = Color("#14306B") if by_hand else pal["on_marker"]
		var wide := font.get_string_size(text[k], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, r.get_center() + Vector2(-wide / 2.0, fs * 0.35), text[k], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)


func _draw() -> void:
	if pal.is_empty():
		return
	var n: bool = host.numbers
	var c := size / 2.0
	match kind:
		"step_list":
			_word("41" if n else "TE", Vector2(6, 30), 26, true, true, true)
			_word(".." if n else "..", Vector2(58, 30), 26, true, true, true)
			for k in 3:
				draw_line(Vector2(16, 8 + k * 6), Vector2(52 + k * 9, 8 + k * 6), pal["soft"], 2.4, true)
			draw_line(Vector2(10, 20), Vector2(76, 18), pal["ring"], 2.4, true)
		"step_cross":
			_word("4.7" if n else "T.A", Vector2(12, 30), 26, true, true, false)
			_word("37." if n else "EA.", Vector2(64, 4), 26, false, true, false)
			draw_arc(Vector2(77, 43), 17, 0, TAU, 32, pal["ring"], 3.0, true)
		"step_start":
			_word("528" if n else "OAK", Vector2(12, 8), 26, true, false, false)
			_word("8.." if n else "K..", Vector2(64, 8), 26, false, false, true)
		"marker":
			_word("..", c - Vector2(24, 12), 24, true, true, true)
			draw_rect(Rect2(c - Vector2(24, 12), Vector2(48, 24)), pal["ink"], false, 2.5)
		"pen":
			_word("5" if n else "R", c - Vector2(26, 13), 26, true, true, false)
			_word("5" if n else "R", c - Vector2(0, 13), 26, true, false, false)
		"tab":
			draw_style_box(Look.box(pal["marker"], 7, pal["ink"], 2), Rect2(c - Vector2(20, 21), Vector2(40, 42)))
			draw_string(host.f_digit, c + Vector2(-6, 3), "5", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, pal["on_marker"])
			for k in 3:
				draw_line(c + Vector2(-5 + k * 5, 9), c + Vector2(-5 + k * 5, 15), pal["on_marker"], 2.0, true)
		"used":
			var s := "528" if n else "OAK"
			var f: Font = host.f_digit if n else host.f_word
			var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
			draw_string(f, c + Vector2(-w / 2, 7), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, pal["soft"])
			draw_line(c + Vector2(-w / 2 - 4, 3), c + Vector2(w / 2 + 4, -3), pal["soft"], 2.4, true)
		"ringed":
			_word("..", c - Vector2(20, 10), 20, true, true, false)
			var pts := PackedVector2Array()
			for k in 50:
				var t := TAU * k / 46.0 - 2.0
				pts.append(c + Vector2(cos(t) * 27.0, sin(t) * 17.0) * (1.0 + 0.001 * k))
			draw_polyline(pts, pal["ring"], 3.0, true)
		_:
			ToolButton_.draw_kind(self, kind, c, pal["ink"], pal["glow"], kind in ["hint", "fits"])
