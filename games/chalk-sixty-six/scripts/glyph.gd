extends Button
## A round button with a mark drawn in chalk strokes, and the marks themselves (`paint`) for the
## help sheet's key. Every mark has a name for screen readers, set by whoever makes the button.
const Chalk = preload("res://scripts/chalk.gd")
const DeckArt = preload("res://scripts/deck_art.gd")

var glyph := "help"
var ink := Chalk.CHALK
var surface := Chalk.SLATE_RAISED
var ring := true


static func make(kind: String, spoken: String, on_wood: bool = false) -> Button:
	var b: Button = load("res://scripts/glyph.gd").new()
	b.glyph = kind
	b.text = ""
	b.custom_minimum_size = Vector2(Chalk.TOUCH, Chalk.TOUCH)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.focus_mode = Control.FOCUS_ALL
	b.accessibility_name = spoken
	b.tooltip_text = spoken
	if on_wood:
		b.surface = Color("#4A2F18")
	var none := StyleBoxEmpty.new()
	for k in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
		b.add_theme_stylebox_override(k, none)
	b.add_theme_stylebox_override("focus", Chalk.Look.focus_ring(Chalk.BRASS, 24))
	b.add_theme_font_size_override("font_size", 16)
	return b


func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5 - 2.0
	var down := get_draw_mode() == DRAW_PRESSED or get_draw_mode() == DRAW_HOVER_PRESSED
	draw_circle(c, r, surface.darkened(0.25) if down else surface, true, -1.0, true)
	if ring:
		draw_arc(c, r, 0.0, TAU, 40, Color(ink, 0.3 if disabled else 0.75), 2.0, true)
	paint(self, glyph, Rect2(c - Vector2(r, r) * 0.62, Vector2(r, r) * 1.24), Color(ink, 0.4) if disabled else ink)


## Draws one mark inside `box` on any canvas item.
static func paint(ci: CanvasItem, kind: String, box: Rect2, color: Color) -> void:
	var w := maxf(2.0, box.size.x * 0.1)
	var p := func(x: float, y: float) -> Vector2: return box.position + Vector2(x, y) * box.size
	match kind:
		"help":
			var font := Chalk.hand(700)
			var px := int(box.size.y * 1.15)
			var tw := font.get_string_size("?", HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			ci.draw_string(font, Vector2(box.get_center().x - tw * 0.5, box.position.y + box.size.y * 0.5 + font.get_ascent(px) * 0.36), "?",
				HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)
		"slate":
			# The slate in its frame, with two chalked lines.
			ci.draw_rect(Rect2(p.call(0.08, 0.14), box.size * Vector2(0.84, 0.72)), color, false, w)
			ci.draw_line(p.call(0.26, 0.40), p.call(0.74, 0.40), color, w * 0.8, true)
			ci.draw_line(p.call(0.26, 0.62), p.call(0.58, 0.62), color, w * 0.8, true)
		"hint":
			# A candle: the tavern's light on the matter.
			ci.draw_rect(Rect2(p.call(0.36, 0.48), box.size * Vector2(0.28, 0.46)), color, false, w)
			var flame := PackedVector2Array([p.call(0.5, 0.02), p.call(0.66, 0.26), p.call(0.5, 0.42), p.call(0.34, 0.26)])
			ci.draw_colored_polygon(flame, color)
			ci.draw_line(p.call(0.14, 0.96), p.call(0.86, 0.96), color, w, true)
		"gear":
			ci.draw_arc(box.get_center(), box.size.x * 0.26, 0.0, TAU, 24, color, w, true)
			for i in 8:
				var a := TAU * i / 8.0
				var d := Vector2(cos(a), sin(a))
				ci.draw_line(box.get_center() + d * box.size.x * 0.32, box.get_center() + d * box.size.x * 0.48, color, w * 1.2, true)
		"cross":
			ci.draw_line(p.call(0.18, 0.18), p.call(0.82, 0.82), color, w * 1.2, true)
			ci.draw_line(p.call(0.82, 0.18), p.call(0.18, 0.82), color, w * 1.2, true)
		"back":
			ci.draw_polyline(PackedVector2Array([p.call(0.62, 0.14), p.call(0.28, 0.5), p.call(0.62, 0.86)]), color, w * 1.2, true)
		"pack":
			# Three cards fanned out.
			for i in 3:
				var x := 0.08 + i * 0.2
				ci.draw_rect(Rect2(p.call(x, 0.16 + i * 0.04), box.size * Vector2(0.42, 0.62)), color, false, w * 0.8)
		"tally":
			for i in 4:
				ci.draw_line(p.call(0.16 + i * 0.2, 0.16), p.call(0.16 + i * 0.2, 0.84), color, w, true)
			ci.draw_line(p.call(0.04, 0.72), p.call(0.92, 0.26), color, w, true)
		"dot":
			ci.draw_circle(box.get_center(), box.size.x * 0.3, color, true, -1.0, true)
		"tick":
			ci.draw_polyline(PackedVector2Array([p.call(0.14, 0.54), p.call(0.40, 0.80), p.call(0.88, 0.20)]), color, w * 1.3, true)
		"globe":
			ci.draw_arc(box.get_center(), box.size.x * 0.44, 0.0, TAU, 32, color, w * 0.9, true)
			ci.draw_line(p.call(0.06, 0.5), p.call(0.94, 0.5), color, w * 0.7, true)
			ci.draw_arc(box.get_center(), box.size.x * 0.44, -PI * 0.5, PI * 0.5, 16, color, w * 0.7, true)
			ci.draw_line(p.call(0.5, 0.06), p.call(0.5, 0.94), color, w * 0.7, true)
		"closed":
			# The trump card turned over and laid across: the talon is closed.
			ci.draw_rect(Rect2(p.call(0.27, 0.02), box.size * Vector2(0.46, 0.96)), color, false, w * 0.8)
			ci.draw_rect(Rect2(p.call(0.0, 0.32), box.size * Vector2(1.0, 0.36)), color, true)
		"swap":
			ci.draw_polyline(PackedVector2Array([p.call(0.12, 0.34), p.call(0.82, 0.34), p.call(0.64, 0.14)]), color, w, true)
			ci.draw_polyline(PackedVector2Array([p.call(0.88, 0.66), p.call(0.18, 0.66), p.call(0.36, 0.86)]), color, w, true)
		_:
			if kind.begins_with("suit"):
				DeckArt.pip(ci, box.get_center(), box.size.x * 0.9, int(kind.trim_prefix("suit")), color)
