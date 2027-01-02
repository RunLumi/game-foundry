extends RefCounted
## The three court figures of the night train, drawn as mirrored half-figures in flat shapes:
## Jack = the tea boy with a glass in its holder, Queen = the conductor with her lantern,
## King = the stationmaster with his signal disc. The suit changes the coat and the detail on
## what each one holds. Original drawings; no commercial deck is copied.
## Coordinates: x 0..1 across the frame, y 0 at the top of the half, MID at the waist.
const Pal = preload("res://scripts/palette.gd")
const Display = preload("res://scripts/kit/display.gd")

const MID := 0.9


class Pen:
	var ci: CanvasItem
	var origin: Vector2
	var unit: float
	var turned := false
	var line := Color.BLACK
	var weight := 1.0

	func at(p: Vector2) -> Vector2:
		return origin - p * unit if turned else origin + p * unit

	func poly(points: Array, fill: Color, edged: bool = true) -> void:
		var pts := PackedVector2Array()
		for p in points:
			pts.append(at(p))
		ci.draw_colored_polygon(pts, fill)
		pts.append(pts[0])
		ci.draw_polyline(pts, line if edged else fill, weight if edged else 1.0, true)

	func oval(c: Vector2, rx: float, ry: float, fill: Color, edged: bool = true) -> void:
		var points: Array = []
		for i in 24:
			var a := TAU * i / 24.0
			points.append(c + Vector2(cos(a) * rx, sin(a) * ry))
		poly(points, fill, edged)

	func dot(c: Vector2, r: float, fill: Color) -> void:
		ci.draw_circle(at(c), r * unit, fill, true, -1.0, true)

	func ring(c: Vector2, r: float, col: Color, w: float = 1.0) -> void:
		ci.draw_arc(at(c), r * unit, 0.0, TAU, 32, col, maxf(1.0, w * weight), true)

	func stroke(points: Array, col: Color, w: float = 1.0) -> void:
		var pts := PackedVector2Array()
		for p in points:
			pts.append(at(p))
		ci.draw_polyline(pts, col, maxf(1.0, w * weight), true)


static func draw(ci: CanvasItem, frame: Rect2, rank: int, suit: int, ink: Color) -> void:
	var hc: bool = Display.high_contrast
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color.WHITE if hc else Pal.PANELS[suit]
	panel.border_color = ink
	panel.set_border_width_all(1)
	panel.set_corner_radius_all(int(maxf(2.0, frame.size.x * 0.06)))
	panel.anti_aliasing = true
	ci.draw_style_box(panel, frame)
	for turned in [false, true]:
		var pen := Pen.new()
		pen.ci = ci
		pen.unit = frame.size.x
		pen.turned = turned
		pen.origin = frame.end if turned else frame.position
		pen.line = Pal.HC_BLACK if hc else Pal.INK
		pen.weight = clampf(frame.size.x * 0.03, 0.8, 2.2)
		var coat: Color = Pal.COATS[suit].darkened(0.25) if hc else Pal.COATS[suit]
		match rank:
			5: _tea_boy(pen, coat, ink, suit)
			6: _conductor(pen, coat, ink, suit)
			_: _stationmaster(pen, coat, ink, suit)
	# The sash where the two halves meet.
	var y := frame.position.y + frame.size.y * 0.5
	var band := frame.size.x * 0.045
	ci.draw_rect(Rect2(frame.position.x + 1.0, y - band, frame.size.x - 2.0, band * 2.0), Pal.LAMP)
	ci.draw_line(Vector2(frame.position.x, y - band), Vector2(frame.end.x, y - band), ink, 1.0)
	ci.draw_line(Vector2(frame.position.x, y + band), Vector2(frame.end.x, y + band), ink, 1.0)


static func _mark(pen: Pen, suit: int, c: Vector2, s: float, col: Color) -> void:
	var cards: Script = load("res://scripts/cards.gd")
	cards.pip(pen.ci, suit, pen.at(c), s * pen.unit, col, pen.turned)


static func _face(pen: Pen, c: Vector2, rx: float, ry: float) -> void:
	pen.oval(c, rx, ry, Pal.SKIN)
	pen.dot(c + Vector2(-rx * 0.42, -ry * 0.05), 0.024, pen.line)
	pen.dot(c + Vector2(rx * 0.42, -ry * 0.05), 0.024, pen.line)


# Each figure is built to be told from the other two at a glance on a card 60 px wide, where the whole
# half-figure is about 35 px: a large head with its own outline (round cap, wide bob of hair, tall cap over a
# grey beard) and one large object of its own shape and colour at the right (an amber glass, a yellow lantern in
# its glow, a ringed disc held high). Nothing smaller than a coat button is drawn.

## Jack, the tea boy: bare young face under a small round cap, white shirt front; a tall glass of amber tea in
## its metal holder.
static func _tea_boy(pen: Pen, coat: Color, ink: Color, suit: int) -> void:
	pen.poly([Vector2(0.02, MID), Vector2(0.04, 0.74), Vector2(0.16, 0.65), Vector2(0.28, 0.62), Vector2(0.46, 0.62),
		Vector2(0.58, 0.65), Vector2(0.68, 0.74), Vector2(0.68, MID)], coat)
	pen.poly([Vector2(0.25, 0.62), Vector2(0.49, 0.62), Vector2(0.37, MID)], Pal.CARD)
	pen.poly([Vector2(0.37, 0.67), Vector2(0.27, 0.62), Vector2(0.27, 0.73)], ink)
	pen.poly([Vector2(0.37, 0.67), Vector2(0.47, 0.62), Vector2(0.47, 0.73)], ink)
	# The face, a fringe of hair, and the round cap sitting on top of it.
	_face(pen, Vector2(0.37, 0.41), 0.21, 0.2)
	pen.stroke([Vector2(0.29, 0.5), Vector2(0.37, 0.535), Vector2(0.45, 0.5)], pen.line, 1.2)
	pen.poly([Vector2(0.17, 0.33), Vector2(0.2, 0.25), Vector2(0.54, 0.25), Vector2(0.57, 0.33), Vector2(0.46, 0.29), Vector2(0.28, 0.29)], Pal.HAIR)
	pen.poly([Vector2(0.2, 0.25), Vector2(0.22, 0.08), Vector2(0.52, 0.08), Vector2(0.54, 0.25)], coat)
	pen.poly([Vector2(0.205, 0.2), Vector2(0.535, 0.2), Vector2(0.54, 0.25), Vector2(0.2, 0.25)], Pal.LAMP)
	# The glass: amber tea to the brim, the holder's metal below with the suit on it, and its handle.
	pen.stroke([Vector2(0.93, 0.5), Vector2(0.995, 0.54), Vector2(0.995, 0.7), Vector2(0.93, 0.74)], pen.line, 1.8)
	pen.poly([Vector2(0.67, 0.14), Vector2(0.93, 0.14), Vector2(0.93, 0.5), Vector2(0.67, 0.5)], Pal.TEA)
	pen.poly([Vector2(0.67, 0.14), Vector2(0.93, 0.14), Vector2(0.93, 0.21), Vector2(0.67, 0.21)], Pal.CARD)
	pen.poly([Vector2(0.645, 0.46), Vector2(0.955, 0.46), Vector2(0.93, 0.84), Vector2(0.67, 0.84)], Pal.RIM_LIGHT)
	_mark(pen, suit, Vector2(0.8, 0.65), 0.2, ink)
	pen.oval(Vector2(0.66, 0.8), 0.06, 0.055, Pal.SKIN)


## Queen, the conductor: a wide bob of dark hair round the face, a slanted cap with a badge, a scarf; the lit
## lantern in its yellow glow.
static func _conductor(pen: Pen, coat: Color, ink: Color, suit: int) -> void:
	pen.dot(Vector2(0.8, 0.5), 0.27, Color(Pal.LAMP, 0.5))
	pen.poly([Vector2(0.04, MID), Vector2(0.06, 0.76), Vector2(0.16, 0.68), Vector2(0.28, 0.64), Vector2(0.46, 0.64),
		Vector2(0.58, 0.68), Vector2(0.66, 0.76), Vector2(0.68, MID)], coat)
	# The hair first: it falls to the shoulders on both sides of the face.
	pen.poly([Vector2(0.09, 0.68), Vector2(0.07, 0.4), Vector2(0.14, 0.22), Vector2(0.37, 0.14), Vector2(0.6, 0.22),
		Vector2(0.67, 0.4), Vector2(0.65, 0.68), Vector2(0.5, 0.7), Vector2(0.24, 0.7)], Pal.HAIR)
	_face(pen, Vector2(0.37, 0.43), 0.165, 0.19)
	pen.stroke([Vector2(0.33, 0.535), Vector2(0.41, 0.535)], Pal.RED, 1.8)
	pen.poly([Vector2(0.24, 0.66), Vector2(0.37, 0.72), Vector2(0.5, 0.66), Vector2(0.47, 0.84), Vector2(0.37, 0.77), Vector2(0.27, 0.84)], Pal.LAMP)
	pen.poly([Vector2(0.1, 0.25), Vector2(0.3, 0.06), Vector2(0.62, 0.13), Vector2(0.63, 0.27), Vector2(0.14, 0.31)], coat)
	pen.dot(Vector2(0.37, 0.18), 0.04, Pal.LAMP)
	# The lantern: ring, dark cap, lit glass with the suit on it, dark base.
	pen.ring(Vector2(0.8, 0.2), 0.065, pen.line, 1.6)
	pen.poly([Vector2(0.69, 0.3), Vector2(0.91, 0.3), Vector2(0.95, 0.38), Vector2(0.65, 0.38)], pen.line)
	pen.poly([Vector2(0.67, 0.38), Vector2(0.93, 0.38), Vector2(0.93, 0.72), Vector2(0.67, 0.72)], Pal.LAMP.lightened(0.45))
	_mark(pen, suit, Vector2(0.8, 0.55), 0.2, ink)
	pen.poly([Vector2(0.64, 0.72), Vector2(0.96, 0.72), Vector2(0.96, 0.8), Vector2(0.64, 0.8)], pen.line)


## King, the stationmaster: a tall red cap with a wide black peak, a grey beard under a dark moustache, a
## shoulder board; the signal disc held high on its stick.
static func _stationmaster(pen: Pen, coat: Color, ink: Color, suit: int) -> void:
	pen.poly([Vector2(0.0, MID), Vector2(0.02, 0.74), Vector2(0.12, 0.66), Vector2(0.28, 0.62), Vector2(0.46, 0.62),
		Vector2(0.62, 0.66), Vector2(0.72, 0.74), Vector2(0.72, MID)], coat)
	pen.poly([Vector2(0.5, 0.63), Vector2(0.7, 0.71), Vector2(0.68, 0.78), Vector2(0.48, 0.7)], Pal.LAMP)
	pen.dot(Vector2(0.28, 0.82), 0.03, Pal.LAMP)
	pen.dot(Vector2(0.46, 0.82), 0.03, Pal.LAMP)
	# The face, the beard that covers its lower half, and the moustache across it.
	_face(pen, Vector2(0.37, 0.42), 0.21, 0.19)
	pen.poly([Vector2(0.16, 0.45), Vector2(0.27, 0.5), Vector2(0.47, 0.5), Vector2(0.58, 0.45), Vector2(0.56, 0.6),
		Vector2(0.46, 0.7), Vector2(0.37, 0.73), Vector2(0.28, 0.7), Vector2(0.18, 0.6)], Color("#D9DBDF"))
	pen.poly([Vector2(0.37, 0.475), Vector2(0.46, 0.45), Vector2(0.57, 0.5), Vector2(0.46, 0.535), Vector2(0.37, 0.51),
		Vector2(0.28, 0.535), Vector2(0.17, 0.5), Vector2(0.28, 0.45)], pen.line, false)
	# The cap: red crown, black band, and the peak standing out on both sides.
	pen.poly([Vector2(0.1, 0.0), Vector2(0.64, 0.0), Vector2(0.61, 0.2), Vector2(0.13, 0.2)], Pal.RED)
	pen.poly([Vector2(0.13, 0.2), Vector2(0.61, 0.2), Vector2(0.61, 0.28), Vector2(0.13, 0.28)], pen.line)
	pen.dot(Vector2(0.37, 0.11), 0.05, Pal.LAMP)
	pen.poly([Vector2(0.13, 0.28), Vector2(0.61, 0.28), Vector2(0.7, 0.33), Vector2(0.37, 0.355), Vector2(0.04, 0.33)], pen.line)
	# The disc on its stick: black edge, white rim, the suit's colour inside, held above the shoulder.
	pen.stroke([Vector2(0.84, 0.4), Vector2(0.84, 0.86)], pen.line, 2.6)
	pen.dot(Vector2(0.83, 0.22), 0.17, pen.line)
	pen.dot(Vector2(0.83, 0.22), 0.15, Pal.CARD)
	pen.dot(Vector2(0.83, 0.22), 0.115, ink)
	_mark(pen, suit, Vector2(0.83, 0.225), 0.13, Pal.CARD)
	pen.oval(Vector2(0.84, 0.78), 0.06, 0.055, Pal.SKIN)
