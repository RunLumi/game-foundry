extends Control
## Small drawn examples for the help sheet and the result, using the board's own painters,
## and the dice record: how often each face came up for each side in this game.

const Board = preload("res://scripts/board.gd")
const Die = preload("res://scripts/die.gd")
const R = preload("res://scripts/rules.gd")

const BADGES := {"capture": "capture", "safe": "safe", "house": "home", "enter": "enter", "block": "block", "plain": "move"}

var kind := ""
var side := 0
var pal: Dictionary = {}
var font: Font
var host = null


func _tile(rect: Rect2, fill: Color) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.set_corner_radius_all(int(minf(6.0, rect.size.x * 0.22)))
	box.border_color = pal["tile_edge"]
	box.set_border_width_all(1)
	draw_style_box(box, rect)


func _draw() -> void:
	var c := size / 2.0
	var r := minf(size.x, size.y) * 0.36
	match kind:
		"record":
			_record()
		"token":
			Board.paint_token(self, c, r, side, pal)
		"roll":
			_backdrop()
			Die.paint(self, Rect2(c - Vector2(22, 22) + Vector2(-20, 0), Vector2(44, 44)), 6, pal["die"], pal["pip"], pal["side0"], 3.0)
			Board.paint_badge(self, c + Vector2(32, 0), 13.0, "enter", pal)
		"move":
			_backdrop()
			for i in 4:
				_tile(Rect2(8.0 + i * 23.0, c.y - 11.0, 22.0, 22.0), pal["tile"])
			Board.paint_token(self, Vector2(19, c.y), 9.0, 0, pal)
			Board.paint_token(self, Vector2(88, c.y), 9.0, 1, pal)
			draw_line(Vector2(31, c.y), Vector2(74, c.y), pal["ink"], 2.0, true)
			Board.paint_badge(self, Vector2(94, c.y - 17.0), 9.0, "capture", pal)
		"win":
			_backdrop()
			for i in 3:
				_tile(Rect2(8.0 + i * 23.0, c.y - 11.0, 22.0, 22.0), pal["side0"].lerp(pal["tile"], 0.45))
			Board.paint_star(self, Vector2(19, c.y), 8.0, pal["star"])
			Board.paint_token(self, Vector2(42, c.y), 9.0, 0, pal)
			Board.paint_badge(self, Vector2(88, c.y), 13.0, "home", pal)
		"tokens":
			for s in 4:
				Board.paint_token(self, Vector2(size.x * (0.14 + 0.24 * s), c.y), minf(size.x * 0.105, r), s, pal)
		"star":
			_tile(Rect2(c - Vector2(17, 17), Vector2(34, 34)), pal["tile"])
			Board.paint_star(self, c, 12.0, pal["star"])
		"gate":
			_tile(Rect2(c - Vector2(17, 17), Vector2(34, 34)), pal["side0"].lerp(pal["tile"], 0.35))
			Board.paint_mark(self, c, 10.0, 0, pal["mark0"])
		"halo":
			_backdrop()
			draw_arc(c, r * 0.8 + 4.0, 0.0, TAU, 40, pal["tile"], 5.0, true)
			draw_arc(c, r * 0.8 + 4.0, 0.0, TAU, 40, pal["ink"], 2.0, true)
			Board.paint_token(self, c, r * 0.8, 0, pal)
		"land":
			_backdrop()
			draw_line(Vector2(8, c.y), Vector2(size.x - 18, c.y), pal["rim"], 4.0, true)
			draw_line(Vector2(8, c.y), Vector2(size.x - 18, c.y), pal["side0"].lerp(pal["tile"], 0.3), 2.0, true)
			draw_arc(Vector2(size.x - 16, c.y), 10.0, 0.0, TAU, 32, pal["rim"], 4.5, true)
			draw_arc(Vector2(size.x - 16, c.y), 10.0, 0.0, TAU, 32, pal["side0"], 2.5, true)
		"trail":
			_backdrop()
			draw_arc(Vector2(11, c.y), 6.0, 0.0, TAU, 24, pal["side1"], 2.5, true)
			draw_dashed_line(Vector2(18, c.y), Vector2(size.x - 6, c.y), pal["rim"], 4.0, 7.0, true, true)
			draw_dashed_line(Vector2(18, c.y), Vector2(size.x - 6, c.y), pal["side1"], 2.0, 7.0, true, true)
		"hint":
			_backdrop()
			Board.dashed_ring(self, c, r * 0.8, pal["rim"], 5.0)
			Board.dashed_ring(self, c, r * 0.8, pal["hint"], 3.0)
		"tiles":
			# Three home-column tiles, drawn as the board paints them for side 0.
			_backdrop()
			for i in 3:
				_tile(Rect2(Vector2(4.0 + i * 14.0, c.y - 6.5), Vector2(13.0, 13.0)), pal["side0"].lerp(pal["tile"], 0.45))
		"middle":
			# The four coloured triangles of the middle square, each in its side's colour.
			_backdrop()
			var h := minf(size.x, size.y) * 0.36
			var corners := [c + Vector2(-h, -h), c + Vector2(h, -h), c + Vector2(h, h), c + Vector2(-h, h)]
			for k in 4:
				draw_colored_polygon(PackedVector2Array([corners[k], corners[(k + 1) % 4], c]), pal["side%d" % k])
			draw_polyline(PackedVector2Array([corners[0], corners[1], corners[2], corners[3], corners[0]]), pal["rim"], 1.5, true)
		"border":
			# A small chip with the heavy border and side 0's token, as the chips above the board.
			var chip := StyleBoxFlat.new()
			chip.bg_color = pal["panel"]
			chip.set_corner_radius_all(8)
			chip.border_color = pal["ink"]
			chip.set_border_width_all(3)
			draw_style_box(chip, Rect2(Vector2(2.0, 4.0), size - Vector2(4.0, 8.0)))
			Board.paint_token(self, Vector2(c.x - 8.0, c.y), 9.0, 0, pal)
			draw_line(Vector2(c.x + 5.0, c.y), Vector2(size.x - 9.0, c.y), pal["ink"], 3.0, true)
		"rolls":
			_backdrop()
			for i in 2:
				var x := c.x + (i - 0.5) * 22.0
				Die.paint(self, Rect2(x - 9.0, c.y - 15.0, 18.0, 18.0), [4, 2][i], pal["die"], pal["pip"], pal["soft"], 1.5)
				Board.paint_token(self, Vector2(x, c.y + 11.0), 6.0, [0, 3][i], pal)
		"ring":
			# The die with its thick ring: the tap-to-roll mark.
			_backdrop()
			var face := Rect2(c - Vector2(14.0, 14.0), Vector2(28.0, 28.0))
			Die.paint(self, face, 5, pal["die"], pal["pip"], pal["side0"], 2.0)
			var halo := StyleBoxFlat.new()
			halo.draw_center = false
			halo.border_color = pal["ink"]
			halo.set_border_width_all(3)
			halo.set_corner_radius_all(8)
			draw_style_box(halo, face.grow(4.0))
		"number":
			_backdrop()
			Board.paint_token(self, c, r * 0.8, 0, pal)
			Board.paint_tag(self, c + Vector2(-r, r) * 0.7, 9.0, 1, font, pal)
		"pips":
			for i in 4:
				var p := Vector2(size.x * (0.2 + 0.2 * i), c.y)
				if i < 2:
					draw_circle(p, 4.5, pal["ink"], true, -1.0, true)
				else:
					draw_arc(p, 4.0, 0.0, TAU, 16, pal["soft"], 1.5, true)
		_:
			if BADGES.has(kind):
				_backdrop()
				Board.paint_badge(self, c, r * 0.8, BADGES[kind], pal)


func _backdrop() -> void:
	var tile := StyleBoxFlat.new()
	tile.bg_color = pal["court"]
	tile.set_corner_radius_all(8)
	draw_style_box(tile, Rect2(Vector2.ZERO, size))


## Six die faces across the top, one row per side: how often that side rolled each face, and
## its number of rolls at the end of the row.
func _record() -> void:
	var st: Dictionary = host.st
	var col := size.x / 8.0
	var row := 34.0
	var rtl := is_layout_rtl()
	var x_of := func(i: int) -> float: return size.x - (i + 0.5) * col if rtl else (i + 0.5) * col
	for f in 6:
		Die.paint(self, Rect2(Vector2(x_of.call(f + 1) - 11.0, 5.0), Vector2(22, 22)), f + 1, pal["die"], pal["pip"], pal["ink"], 2.0)
	var y := row
	for s in R.SIDES:
		if not st["active"][s]:
			continue
		Board.paint_token(self, Vector2(x_of.call(0), y + row / 2.0), 11.0, s, pal)
		var total := 0
		for f in 6:
			var n: int = st["counts"][s][f]
			total += n
			_number(str(n), x_of.call(f + 1), y, row, pal["ink"])
		_number(str(total), x_of.call(7), y, row, pal["soft"])
		y += row


func _number(text: String, x: float, y: float, row: float, ink: Color) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	draw_string(font, Vector2(x - w / 2.0, y + row / 2.0 + (font.get_ascent(16) - font.get_descent(16)) / 2.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, ink)


## The record in words, for screen readers.
static func record_words(h) -> String:
	var st: Dictionary = h.st
	var parts: Array = []
	for s in R.SIDES:
		if st["active"][s]:
			var c: Array = st["counts"][s]
			parts.append("%s: %s" % [h.side_name(s), h.tr("ones %d, twos %d, threes %d, fours %d, fives %d, sixes %d.") % c])
	return " ".join(parts)
