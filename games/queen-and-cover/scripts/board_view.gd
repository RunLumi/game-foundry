extends Control
## The board: wood and lines are a picture (art/make_board.py), discs, powder tracks and the aiming line are drawn.
## Every stroke leaves its tracks in the powder; they stay until the next one is over, so one sees what to change.
## Touch the striker to slide it along its line, touch anywhere else and the aiming line goes there.

signal slid(x: float)
signal aimed(angle: float)

const Sim = preload("res://scripts/sim.gd")
const Palette = preload("res://scripts/palette.gd")
const PICTURE := preload("res://assets/board.jpg")
const FRAME := 4.2  # as in art/make_board.py

var table
var turned := false  # the far side plays and holds the phone: the board is turned round
var x := 37.0  # the striker on its line, as the player sees it
var angle := 0.0
var show_striker := true
var active := false  # the player may slide and aim
var guide: Dictionary = {}  # aim.gd path(), in the player's view
var guide_kind := "long"
var tracks: Array = []  # of the last stroke: [disc, places on the board]
var older: Array = []  # of the one before
var goal := []  # a hint: [piece, corner]
var moving := false
var sinking := {}  # disc: 0..1, for the little moment in which it goes down
var _drag := ""


func _init() -> void:
	clip_contents = true
	focus_mode = Control.FOCUS_NONE


func unit() -> float:
	return minf(size.x, size.y) / (Sim.SIZE + 2.0 * FRAME)


func origin() -> Vector2:
	return (size - Vector2.ONE * (Sim.SIZE + 2.0 * FRAME) * unit()) / 2.0 + Vector2.ONE * FRAME * unit()


## From the board to the screen and back. The player's view is the board, or the board turned round.
func seat(p: Vector2) -> Vector2:
	return Vector2.ONE * Sim.SIZE - p if turned else p


func to_screen(p: Vector2) -> Vector2:
	return origin() + seat(p) * unit()


func to_seat(at: Vector2) -> Vector2:
	return (at - origin()) / unit()


# ── touch ───────────────────────────────────────────────────────────────────
func _gui_input(e: InputEvent) -> void:
	if not active:
		_drag = ""
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			var at := to_seat(e.position)
			_drag = "slide" if at.distance_to(Vector2(x, Sim.BASE)) < maxf(7.0, 26.0 / unit()) else "aim"
			_moved(at)
		else:
			_drag = ""
		accept_event()
	elif e is InputEventMouseMotion and _drag != "":
		_moved(to_seat(e.position))
		accept_event()


func _moved(at: Vector2) -> void:
	if _drag == "slide":
		slid.emit(at.x)
	else:
		var d := at - Vector2(x, Sim.BASE)
		if d.length() > 3.5:
			aimed.emit(d.angle() + PI / 2.0)


# ── drawing ─────────────────────────────────────────────────────────────────
func _draw() -> void:
	if table == null or size.x < 40.0:
		return
	var u := unit()
	var o := origin() - Vector2.ONE * FRAME * u
	draw_texture_rect(PICTURE, Rect2(o, Vector2.ONE * (Sim.SIZE + 2.0 * FRAME) * u), false)
	_powder(older, 0.35)
	_powder(tracks, 1.0)
	if not goal.is_empty() and goal[1] >= 0:
		_corner(Sim.pockets()[goal[1]])
	if active and guide_kind != "none" and not guide.is_empty():
		_line()
	for i in range(1, Sim.COUNT):
		if table.sim.on[i] == 1:
			if not goal.is_empty() and goal[0] == i:
				draw_arc(to_screen(table.sim.pos[i]), (Sim.COIN + 1.1) * u, 0.0, TAU, 40, Palette.LINE, 2.5, true)
			disc(self, to_screen(table.sim.pos[i]), Sim.COIN * u, kind(i))
	for i in sinking:
		var k: float = sinking[i]
		disc(self, to_screen(table.sim.pos[i]), Sim.radius(i) * u * (1.0 - 0.35 * k), kind(i), 1.0 - k)
	if moving and table.sim.on[0] == 1:
		disc(self, to_screen(table.sim.pos[0]), Sim.STRIKER * u, "striker")
	elif show_striker and not moving:
		var at := origin() + Vector2(x, Sim.BASE) * u if active else to_screen(Vector2(x, Sim.SIZE - Sim.BASE))
		if active:
			draw_arc(at, (Sim.STRIKER + 1.3) * u, 0.0, TAU, 40, Palette.LINE, 2.0, true)
		disc(self, at, Sim.STRIKER * u, "striker")


static func kind(i: int) -> String:
	return "striker" if i == 0 else "queen" if i == Sim.QUEEN else "cream" if i < Sim.FIRST_BLACK else "black"


## The kinds differ in their rings as well as in colour: two rings, one ring and a dot, a star, a cross of dots.
static func disc(ci: CanvasItem, at: Vector2, r: float, what: String, see: float = 1.0) -> void:
	var body: Color = {"cream": Palette.CREAM, "black": Palette.BLACK, "queen": Palette.QUEEN, "striker": Palette.STRIKER}[what]
	var ring: Color = {"cream": Palette.CREAM_RING, "black": Palette.BLACK_RING, "queen": Palette.QUEEN_RING, "striker": Palette.STRIKER_RING}[what]
	var thin := maxf(1.0, r * 0.11)
	ci.draw_circle(at + Vector2(r * 0.14, r * 0.24), r * 1.03, Color(0.16, 0.06, 0.03, 0.34 * see), true, -1.0, true)
	ci.draw_circle(at, r, Color(body.darkened(0.30), see), true, -1.0, true)
	ci.draw_circle(at - Vector2(0, r * 0.06), r * 0.91, Color(body, see), true, -1.0, true)
	ring.a = see
	if r < 7.5 and what != "queen":  # a mark on a plate, too small for rings
		ci.draw_arc(at, r * 0.92, 0.0, TAU, 20, Color(ring, 0.8), 1.0, true)
		return
	match what:
		"cream":
			ci.draw_arc(at, r * 0.64, 0.0, TAU, 32, ring, thin, true)
			ci.draw_arc(at, r * 0.34, 0.0, TAU, 24, ring, thin, true)
		"black":
			ci.draw_arc(at, r * 0.60, 0.0, TAU, 32, ring, thin, true)
			ci.draw_circle(at, r * 0.16, ring, true, -1.0, true)
		"queen":
			ci.draw_arc(at, r * 0.72, 0.0, TAU, 32, ring, thin, true)
			star(ci, at, r * 0.5, ring)
		"striker":
			ci.draw_arc(at, r * 0.70, 0.0, TAU, 40, ring, thin, true)
			for k in 4:
				ci.draw_circle(at + Vector2(0, r * 0.38).rotated(k * PI / 2.0), r * 0.11, ring, true, -1.0, true)
	ci.draw_arc(at - Vector2(0, r * 0.05), r * 0.86, -PI * 0.86, -PI * 0.36, 16, Color(1, 1, 1, (0.55 if what != "black" else 0.28) * see), thin, true)


static func star(ci: CanvasItem, at: Vector2, r: float, tint: Color) -> void:
	var p := PackedVector2Array()
	for k in 10:
		p.append(at + Vector2(0, -r if k % 2 == 0 else -r * 0.42).rotated(TAU * k / 10.0))
	ci.draw_colored_polygon(p, tint)


func _powder(rows: Array, strong: float) -> void:
	var u := unit()
	for row in rows:
		var pts := PackedVector2Array()
		for p in row[1]:
			pts.append(to_screen(p))
		if pts.size() < 2:
			continue
		_trail(pts, (1.9 if row[0] == 0 else 1.5) * u, strong, row[0] == 0)


## One disc's way: a pale band with a darker edge. The striker's is hollow. Turns are rounded.
func _trail(pts: PackedVector2Array, wide: float, strong: float, hollow: bool) -> void:
	var parts: Array = [PackedVector2Array([pts[0]])]
	for k in range(1, pts.size()):
		parts[-1].append(pts[k])
		if k < pts.size() - 1 and absf((pts[k] - pts[k - 1]).angle_to(pts[k + 1] - pts[k])) > 0.5:
			parts.append(PackedVector2Array([pts[k]]))
	var coats := [[1.6, Color(0.36, 0.17, 0.06, 0.22 * strong)], [1.0, Color(Palette.POWDER, 0.86 * strong)]]
	if hollow:
		coats.append([0.45, Color(Palette.WOOD.darkened(0.12), 0.9 * strong)])
	for coat in coats:
		for part in parts:
			if part.size() > 1:
				draw_polyline(part, coat[1], wide * coat[0], true)
		if coat[1].a > 0.5:
			for part in parts.slice(1):
				draw_circle(part[0], wide * coat[0] * 0.5, coat[1], true, -1.0, true)


func _corner(hole: Vector2) -> void:
	draw_arc(to_screen(hole), (Sim.POCKET + 0.9) * unit(), 0.0, TAU, 40, Palette.GOLD, 3.0, true)


func _line() -> void:
	var u := unit()
	var o := origin()
	var pts := PackedVector2Array()
	for p in guide["line"]:
		pts.append(o + p * u)
	for w in [[5.0, Color(1, 1, 1, 0.75)], [2.5, Palette.LINE]]:
		for k in pts.size() - 1:
			if w[0] > 3.0:
				draw_line(pts[k], pts[k + 1], w[1], w[0], true)
			else:
				draw_dashed_line(pts[k], pts[k + 1], w[1], w[0], 7.0, true, true)
	var ghost: Vector2 = o + guide["ghost"] * u
	draw_arc(ghost, Sim.STRIKER * u, 0.0, TAU, 32, Color(1, 1, 1, 0.85), 4.0, true)
	draw_arc(ghost, Sim.STRIKER * u, 0.0, TAU, 32, Palette.LINE, 2.0, true)
	if guide["falls"]:  # a cross: the striker itself would go down
		for s in [1.0, -1.0]:
			draw_line(ghost + Vector2(-5, -5 * s), ghost + Vector2(5, 5 * s), Palette.QUEEN, 3.0, true)
	elif guide["hit"] >= 0 and guide_kind == "long":
		var from: Vector2 = o + seat(table.sim.pos[guide["hit"]]) * u
		# As far as the rail, and no further than one can judge.
		var seat_at: Vector2 = seat(table.sim.pos[guide["hit"]])
		var far := 13.0
		for axis in 2:
			if absf(guide["out"][axis]) > 0.001:
				far = minf(far, ((Sim.SIZE if guide["out"][axis] > 0.0 else 0.0) - seat_at[axis]) / guide["out"][axis] - 1.8)
		if far > 2.0:
			_arrow(from, guide["out"], far * u)


func _arrow(from: Vector2, way: Vector2, long: float) -> void:
	var tip := from + way * long
	draw_line(from, tip, Color(1, 1, 1, 0.75), 5.0, true)
	draw_line(from, tip, Palette.LINE, 2.5, true)
	var side := way.orthogonal() * 5.0
	draw_colored_polygon(PackedVector2Array([tip + way * 8.0, tip + side, tip - side]), Palette.LINE)
