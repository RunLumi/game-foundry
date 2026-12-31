extends RefCounted
## Puffins, drawn by code. paint() is a mallet: a puffin seen from above whose beak follows the puck;
## the black circle is exactly the mallet's size in sim.gd. stand() is one of the crowd on the boardwalk.

const COAT := Color("#15181E")
const COAT_EDGE := Color("#3A414C")
const WING := Color("#262C35")
const CHEEK := Color("#F7F4EC")
const BEAK := Color("#F26A1B")
const BEAK_BASE := Color("#5B7A8C")
const BEAK_STRIPE := Color("#C93A12")
const FOOT := Color("#F07A24")

## Who is who by what they wear, never by colour alone: 0 you, bare; 1 Pip, a tuft of down; 2 Skerry, a
## sou'wester; 3 Marlow, a peaked cap; 4 Fern, a bobble hat; 5 Old Tam, side whiskers and a pipe-band cap.
const DRESSES := 6


static func oval(ci: CanvasItem, at: Vector2, rx: float, ry: float, turn: float, c: Color) -> void:
	var pts := PackedVector2Array()
	for k in 24:
		var a := TAU * k / 24.0
		pts.append(at + Vector2(cos(a) * rx, sin(a) * ry).rotated(turn))
	ci.draw_colored_polygon(pts, c)
	pts.append(pts[0])
	ci.draw_polyline(pts, c, 1.0, true)


static func disc(ci: CanvasItem, at: Vector2, r: float, c: Color) -> void:
	ci.draw_circle(at, r, c, true, -1.0, true)


## `d` is the way the beak points, `r` the mallet's radius, `flap` 0..1 how far the wings are out.
static func paint(ci: CanvasItem, at: Vector2, r: float, d: Vector2, dress: int, flap: float = 0.0) -> void:
	var n := d.orthogonal()
	var turn := d.angle()
	disc(ci, at + Vector2(r * 0.08, r * 0.16), r * 1.02, Color(0, 0.05, 0.1, 0.22))
	disc(ci, at, r, COAT_EDGE)
	disc(ci, at, r * 0.95, COAT)
	for s in [-1.0, 1.0]:
		oval(ci, at + n * s * r * (0.66 + 0.06 * flap) - d * r * 0.22, r * 0.5, r * 0.19, turn + s * (0.12 + 0.35 * flap), WING)
	oval(ci, at - d * r * 0.78, r * 0.16, r * 0.24, turn, WING)  # tail
	# The head: a dark crown between two white cheeks.
	var head := at + d * r * 0.3
	for s in [-1.0, 1.0]:
		oval(ci, head + n * s * r * 0.27, r * 0.34, r * 0.25, turn, CHEEK)
	oval(ci, head - d * r * 0.08, r * 0.4, r * 0.2, turn, COAT)
	_beak(ci, head + d * r * 0.24, d, n, r * 0.44, r * 0.19)
	for s in [-1.0, 1.0]:
		var eye: Vector2 = head + n * s * r * 0.3 + d * r * 0.1
		disc(ci, eye, r * 0.085, BEAK_STRIPE)
		disc(ci, eye, r * 0.055, COAT)
	_dress(ci, head - d * r * 0.16, r, d, n, turn, dress)


static func _beak(ci: CanvasItem, from: Vector2, d: Vector2, n: Vector2, length: float, half: float) -> void:
	var tip := from + d * length
	ci.draw_colored_polygon(PackedVector2Array([from + n * half, tip + n * half * 0.16, tip - n * half * 0.16, from - n * half]), BEAK)
	ci.draw_colored_polygon(PackedVector2Array([from + n * half, from + n * half * 0.8 + d * length * 0.24, from - n * half * 0.8 + d * length * 0.24, from - n * half]), BEAK_BASE)
	var at := from + d * length * 0.36
	ci.draw_line(at + n * half * 0.68, at - n * half * 0.68, CHEEK, maxf(1.0, half * 0.22), true)
	at = from + d * length * 0.6
	ci.draw_line(at + n * half * 0.45, at - n * half * 0.45, BEAK_STRIPE, maxf(1.0, half * 0.2), true)


static func _dress(ci: CanvasItem, at: Vector2, r: float, d: Vector2, n: Vector2, turn: float, dress: int) -> void:
	match dress:
		1:  # a tuft of grey down
			for k in 5:
				var a := turn + PI + (k - 2) * 0.55
				ci.draw_line(at, at + Vector2.from_angle(a) * r * 0.34, Color("#B9C2C8"), r * 0.13, true)
			disc(ci, at, r * 0.17, Color("#D5DBDF"))
		2:  # a yellow sou'wester, long at the back
			oval(ci, at - d * r * 0.16, r * 0.46, r * 0.37, turn, Color("#C98A0B"))
			oval(ci, at - d * r * 0.13, r * 0.43, r * 0.34, turn, Color("#F5B921"))
			oval(ci, at, r * 0.25, r * 0.24, turn, Color("#FFD35C"))
		3:  # a blue peaked cap with a white crown
			oval(ci, at + d * r * 0.2, r * 0.14, r * 0.27, turn, Color("#0D1E33"))
			disc(ci, at, r * 0.33, Color("#23497A"))
			disc(ci, at, r * 0.25, Color("#F3F1EA"))
			disc(ci, at, r * 0.08, Color("#D9A62E"))
		4:  # a green knitted hat with a bobble
			disc(ci, at, r * 0.34, Color("#1F6B4F"))
			disc(ci, at, r * 0.27, Color("#2F8F6B"))
			for k in 6:
				var a := turn + TAU * k / 6.0
				ci.draw_line(at, at + Vector2.from_angle(a) * r * 0.27, Color("#1F6B4F"), maxf(1.0, r * 0.035), true)
			disc(ci, at, r * 0.13, Color("#F3EBD8"))
		5:  # white whiskers and a dark red tam with a stalk
			for s in [-1.0, 1.0]:
				oval(ci, at + n * s * r * 0.44 + d * r * 0.1, r * 0.2, r * 0.11, turn + s * 0.5, Color("#DDE3E6"))
			disc(ci, at, r * 0.36, Color("#6E1423"))
			disc(ci, at, r * 0.29, Color("#94203A"))
			disc(ci, at, r * 0.07, Color("#F2C14E"))


## One of the crowd: `h` high, feet at `at`, looking left (-1) or right (1).
static func stand(ci: CanvasItem, at: Vector2, h: float, look: float, dress: int) -> void:
	for s in [-1.0, 1.0]:
		oval(ci, at + Vector2(s * h * 0.12, -h * 0.03), h * 0.1, h * 0.04, 0.0, FOOT)
	oval(ci, at + Vector2(0, -h * 0.38), h * 0.27, h * 0.36, 0.0, COAT)
	oval(ci, at + Vector2(look * h * 0.05, -h * 0.33), h * 0.18, h * 0.28, 0.0, CHEEK)
	disc(ci, at + Vector2(look * h * 0.03, -h * 0.77), h * 0.2, COAT)
	oval(ci, at + Vector2(look * h * 0.09, -h * 0.75), h * 0.14, h * 0.13, 0.0, CHEEK)
	disc(ci, at + Vector2(look * h * 0.09, -h * 0.79), h * 0.032, COAT)
	_beak(ci, at + Vector2(look * h * 0.19, -h * 0.74), Vector2(look, 0.12).normalized(), Vector2(-0.12, look).normalized(), h * 0.2, h * 0.1)
	var top := at + Vector2(0, -h * 0.93)
	match dress:
		1:
			for k in 3:
				ci.draw_line(top + Vector2(0, h * 0.03), top + Vector2((k - 1) * h * 0.08, -h * 0.09), Color("#B9C2C8"), h * 0.045, true)
		2:
			oval(ci, top + Vector2(-look * h * 0.04, h * 0.05), h * 0.27, h * 0.05, -look * 0.15, Color("#F5B921"))
			oval(ci, top, h * 0.15, h * 0.1, 0.0, Color("#F5B921"))
		3:
			oval(ci, top, h * 0.2, h * 0.07, 0.0, Color("#F3F1EA"))
			oval(ci, top + Vector2(look * h * 0.08, h * 0.06), h * 0.16, h * 0.035, 0.0, Color("#23497A"))
		4:
			oval(ci, top, h * 0.17, h * 0.12, 0.0, Color("#2F8F6B"))
			disc(ci, top + Vector2(0, -h * 0.12), h * 0.06, Color("#F3EBD8"))
		5:
			oval(ci, top, h * 0.23, h * 0.08, look * 0.12, Color("#94203A"))
			disc(ci, top + Vector2(0, -h * 0.08), h * 0.035, Color("#F2C14E"))
