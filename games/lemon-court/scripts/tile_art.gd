extends RefCounted
## Draws one glazed tile: number, and under it the mark of its colour, so that nobody has to tell colours
## apart. A lemon shows what it stands for once it lies in a group.

const Tiles = preload("res://scripts/tiles.gd")
const Palette = preload("res://scripts/palette.gd")
const Display = preload("res://scripts/kit/display.gd")
const Look = preload("res://scripts/kit/skin.gd")

static var _lemon: Texture2D
static var _boxes := {}


static func ink(col: int) -> Color:
	return Palette.INKS_HIGH[col] if Display.high_contrast else Palette.INKS[col]


## `ring`: a colour round the tile (chosen, just laid, hinted), or transparent. `stands`: [colour, number] for a lemon.
static func draw(on: CanvasItem, r: Rect2, id: int, font: Font, ring: Color = Color.TRANSPARENT, stands: Array = [], faded: bool = false) -> void:
	on.draw_style_box(_box(Color(0.05, 0.05, 0.1, 0.22), r.size.x), Rect2(r.position + Vector2(1, 3), r.size))
	on.draw_style_box(_box(Palette.GLAZE_EDGE, r.size.x), r)
	var face := Rect2(r.position, r.size - Vector2(0, maxf(3.0, r.size.y * 0.075)))
	on.draw_style_box(_box(Palette.GLAZE_HIGH if Display.high_contrast else Palette.GLAZE, r.size.x), face)
	if Tiles.is_lemon(id):
		_draw_lemon(on, face, font, stands)
	else:
		var col := Tiles.color(id)
		_number(on, face, str(Tiles.number(id)), font, ink(col), face.size.y * 0.52, face.size.y * 0.47)
		mark(on, col, Vector2(face.get_center().x, face.position.y + face.size.y * 0.77), minf(face.size.x * 0.40, face.size.y * 0.32), ink(col))
	if ring.a > 0.0:
		on.draw_style_box(_ring(ring), r.grow(2.0))
	if faded:
		on.draw_style_box(_box(Color(Palette.GLAZE_EDGE, 0.45), r.size.x), r)


static func _number(on: CanvasItem, face: Rect2, text: String, font: Font, tint: Color, px: float, base: float) -> void:
	var size := int(px)
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	if wide > face.size.x - 4.0:  # a long run on a small phone: narrow tiles
		size = int(size * (face.size.x - 4.0) / wide)
		wide = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	on.draw_string(font, Vector2(face.get_center().x - wide / 2.0, face.position.y + base + 3.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, tint)


static func _draw_lemon(on: CanvasItem, face: Rect2, font: Font, stands: Array) -> void:
	if _lemon == null:
		_lemon = load("res://assets/lemon.png")
	var side := minf(face.size.x - 4.0, face.size.y - 4.0)
	if stands.is_empty():
		on.draw_texture_rect(_lemon, Rect2(face.get_center() - Vector2(side, side) / 2.0, Vector2(side, side)), false)
		return
	side = minf(side, face.size.y * 0.60)
	on.draw_texture_rect(_lemon, Rect2(Vector2(face.get_center().x - side / 2.0, face.position.y + 1.0), Vector2(side, side)), false)
	var tint := ink(stands[0])
	var px := int(face.size.y * 0.33)
	var text := str(stands[1])
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var m := face.size.y * 0.20
	var x := face.get_center().x - (wide + m + 1.0) / 2.0
	on.draw_string(font, Vector2(x, face.position.y + face.size.y * 0.93), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, tint)
	mark(on, stands[0], Vector2(x + wide + 1.0 + m / 2.0, face.position.y + face.size.y * 0.81), m, tint)


## Fish, sun, leaf or star, `s` wide.
static func mark(on: CanvasItem, col: int, at: Vector2, s: float, tint: Color) -> void:
	var h := s / 2.0
	match col:
		0:
			var body := PackedVector2Array()
			for i in 20:
				var a := TAU * i / 20.0
				body.append(at + Vector2(cos(a) * h * 0.78 - h * 0.2, sin(a) * h * 0.56))
			on.draw_colored_polygon(body, tint)
			on.draw_colored_polygon(PackedVector2Array([at + Vector2(h * 0.35, 0), at + Vector2(h, -h * 0.6), at + Vector2(h, h * 0.6)]), tint)
			on.draw_circle(at + Vector2(-h * 0.6, -h * 0.12), maxf(0.8, h * 0.12), Palette.GLAZE)
		1:
			on.draw_circle(at, h * 0.52, tint, true, -1.0, true)
			for i in 8:
				var way := Vector2.RIGHT.rotated(TAU * i / 8.0)
				on.draw_line(at + way * h * 0.66, at + way * h * 1.02, tint, maxf(1.5, h * 0.24), true)
		2:
			var leaf := PackedVector2Array()
			for i in 11:
				var t := i / 10.0
				leaf.append(at + Vector2(lerpf(-h, h, t), -sin(PI * t) * h * 0.62).rotated(-0.6))
			for i in range(9, 0, -1):
				var t := i / 10.0
				leaf.append(at + Vector2(lerpf(-h, h, t), sin(PI * t) * h * 0.62).rotated(-0.6))
			on.draw_colored_polygon(leaf, tint)
			on.draw_line(at + Vector2(-h * 1.05, 0).rotated(-0.6), at + Vector2(h * 0.55, 0).rotated(-0.6), Palette.GLAZE, maxf(1.0, h * 0.13), true)
		3:
			var star := PackedVector2Array()
			for i in 10:
				star.append(at + Vector2.UP.rotated(TAU * i / 10.0) * (h * 1.05 if i % 2 == 0 else h * 0.44))
			on.draw_colored_polygon(star, tint)


static func _box(fill: Color, wide: float) -> StyleBoxFlat:
	var key := [fill, int(wide)]
	if not _boxes.has(key):
		var s := StyleBoxFlat.new()
		s.bg_color = fill
		s.set_corner_radius_all(int(clampf(wide * 0.16, 4.0, 9.0)))
		_boxes[key] = s
	return _boxes[key]


static func _ring(tint: Color) -> StyleBoxFlat:
	var key := [tint, -1]
	if not _boxes.has(key):
		var s := StyleBoxFlat.new()
		s.draw_center = false
		s.border_color = tint
		s.set_border_width_all(3)
		s.set_corner_radius_all(9)
		_boxes[key] = s
	return _boxes[key]
