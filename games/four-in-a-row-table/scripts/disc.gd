extends Control
## One drawn piece or icon. Players are told apart by shape as well as colour:
## player 1 is a SOLID coral disc, player 2 a RINGED cream disc (a dark ring with a
## small centre dot). Kinds 3 to 6 are the small marks the help key explains.
##   1 solid disc    2 ringed disc    3 drop marker (disc above a chevron)
##   4 lit column (gold outline)      5 winning line (gold bar through four discs)
##   6 empty hole    7 a disc dropping into a column    8 solid, arrow, ringed (turns)
##   9 faint discs (a puzzle try and its answer)
## `flat` draws the disc at hole size (icons); on the board the body is a little
## larger than the hole so the board face clips it cleanly.

const CORAL := Color("#F26B5B")
const CORAL_EDGE := Color("#A83A2C")
const CREAM := Color("#F6EBD3")
const CREAM_EDGE := Color("#B79F72")
const TEAL := Color("#0E3B43")
## The colours a player may pick, [face, edge]. Solid discs are strong colours and ringed ones
## pale, so any pair differs in lightness as well as in shape. The first is the usual one.
const SOLID := [[CORAL, CORAL_EDGE], [Color("#5BB974"), Color("#2C6B40")], [Color("#5AA5E8"), Color("#245F99")], [Color("#C08BEA"), Color("#74419E")]]
const RINGED := [[CREAM, CREAM_EDGE], [Color("#F9CFD8"), Color("#B87A88")], [Color("#C6EFD6"), Color("#76A88A")], [Color("#CFE4F8"), Color("#7C9DBD")]]
const SOLID_NAMES := ["Coral", "Green", "Blue", "Purple"]
const RINGED_NAMES := ["Cream", "Pink", "Mint", "Ice blue"]
const GOLD := Color("#F2C14E")
const GOLD_EDGE := Color("#7A5A0E")
const HOLE := Color("#061F25")
const HOLE_FRAC := 0.40
const BODY_FRAC := 0.47

## The chosen colours: indexes into SOLID and RINGED, shared by every disc on the screen.
static var skin: Array = [0, 0]
## Shows a given colour (the picker's samples); -1 follows the chosen one.
var sample := -1
var kind := 1:
	set(v):
		kind = v
		queue_redraw()
var flat := true:
	set(v):
		flat = v
		queue_redraw()
## Draw a gold ring around the piece (a hinted disc or marker).
var lit := false:
	set(v):
		lit = v
		queue_redraw()


func _init(k: int = 1, is_flat: bool = true) -> void:
	kind = k
	flat = is_flat
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE


static func face_of(who: int) -> Color:
	return SOLID[skin[0]][0] if who == 1 else RINGED[skin[1]][0]


static func edge_of(who: int) -> Color:
	return SOLID[skin[0]][1] if who == 1 else RINGED[skin[1]][1]


func _draw() -> void:
	var c := size / 2.0
	var u := minf(size.x, size.y)
	match kind:
		1, 2:
			_disc(c, u, kind)
		3:
			_marker(c, u)
		4:
			_lit_column(u)
		5:
			_line_icon(u)
		6:
			draw_circle(c, u * HOLE_FRAC, HOLE)
		7:
			_stack_icon()
		8:
			_turns_icon()
		9:
			var r := u * 0.36
			draw_ghost(self, Vector2(c.x - r * 1.15, c.y), r, 1)
			draw_ghost(self, Vector2(c.x + r * 1.15, c.y), r, 2)
	if lit and (kind == 1 or kind == 2):
		draw_arc(c, u * (HOLE_FRAC + 0.08), 0.0, TAU, 40, GOLD, maxf(3.0, u * 0.07), true)


func _disc(c: Vector2, u: float, who: int) -> void:
	var hole := u * HOLE_FRAC
	var body := hole if flat else u * BODY_FRAC
	var face := face_of(who)
	var edge := edge_of(who)
	if sample >= 0:
		face = (SOLID if who == 1 else RINGED)[sample][0]
		edge = (SOLID if who == 1 else RINGED)[sample][1]
	draw_circle(c, body, edge)
	draw_circle(c, body - maxf(1.5, u * 0.03), face)
	if who == 2:
		# The ring and dot sit inside the hole radius, so they always show.
		var rr := hole * 0.66
		draw_arc(c, rr, 0.0, TAU, 40, TEAL, maxf(2.5, hole * 0.2), true)
		draw_circle(c, hole * 0.2, TEAL)
	else:
		# A soft inner shade so the solid disc reads as one piece.
		draw_arc(c, hole * 0.62, 0.0, TAU, 40, Color(edge, 0.35), maxf(1.5, hole * 0.08), true)


## A disc that is not on the board: see-through, in a dashed ring. Ringed players keep their dot.
static func draw_ghost(on: CanvasItem, c: Vector2, r: float, who: int) -> void:
	var face := face_of(who)
	on.draw_circle(c, r * 0.92, Color(face, 0.28))
	for i in 8:
		on.draw_arc(c, r * 0.86, TAU * i / 8.0, TAU * (i + 0.6) / 8.0, 8, face, maxf(2.0, r * 0.14), true)
	if who == 2:
		on.draw_circle(c, r * 0.3, face)


func _marker(c: Vector2, u: float) -> void:
	var r := u * 0.26
	var top := Vector2(c.x, u * 0.30)
	draw_circle(top, r, face_of(1))
	draw_arc(top, r, 0.0, TAU, 32, GOLD, maxf(2.0, u * 0.06), true)
	var tip := Vector2(c.x, u * 0.86)
	var pts := PackedVector2Array([Vector2(c.x - u * 0.2, u * 0.60), Vector2(c.x + u * 0.2, u * 0.60), tip])
	draw_colored_polygon(pts, GOLD)


func _lit_column(u: float) -> void:
	var rect := Rect2(Vector2(size.x * 0.2, 2), Vector2(size.x * 0.6, size.y - 4))
	draw_rect(rect, Color(GOLD, 0.16))
	draw_rect(rect, GOLD, false, maxf(2.5, u * 0.06))
	for i in 3:
		draw_circle(Vector2(size.x / 2.0, size.y * (0.2 + 0.3 * i)), u * 0.16, HOLE)


func _line_icon(u: float) -> void:
	var y := size.y / 2.0
	var step := (size.x - u * 0.5) / 3.0
	var x0 := u * 0.25
	for i in 4:
		draw_circle(Vector2(x0 + step * i, y), u * 0.17, face_of(1))
	draw_line(Vector2(x0, y), Vector2(x0 + step * 3.0, y), GOLD, maxf(4.0, u * 0.12), true)
	for i in 4:
		draw_circle(Vector2(x0 + step * i, y), u * 0.06, GOLD_EDGE)


## A narrow column with one disc at the bottom and another dropping in from above.
func _stack_icon() -> void:
	var w := minf(size.x, size.y * 0.56)
	var x := (size.x - w) / 2.0
	var cellw := w
	var col := StyleBoxFlat.new()
	col.bg_color = TEAL
	col.set_corner_radius_all(int(w * 0.3))
	col.anti_aliasing = true
	draw_style_box(col, Rect2(x, size.y * 0.30, w, size.y * 0.70))
	for i in 3:
		var cy := size.y * (0.46 + 0.19 * i)
		draw_circle(Vector2(size.x / 2.0, cy), cellw * 0.36, HOLE)
	draw_circle(Vector2(size.x / 2.0, size.y * 0.84), cellw * 0.36, face_of(1))
	draw_circle(Vector2(size.x / 2.0, size.y * 0.12), cellw * 0.36, face_of(1))
	var ax := size.x / 2.0
	draw_line(Vector2(ax, size.y * 0.23), Vector2(ax, size.y * 0.33), GOLD, 3.0, true)
	draw_colored_polygon(PackedVector2Array([Vector2(ax - 7, size.y * 0.29), Vector2(ax + 7, size.y * 0.29), Vector2(ax, size.y * 0.37)]), GOLD)


## Solid disc, an arrow, then a ringed disc: players take turns.
func _turns_icon() -> void:
	var u := size.y
	var y := size.y / 2.0
	var r := u * 0.36
	var left := Vector2(size.x * 0.18, y)
	var right := Vector2(size.x * 0.82, y)
	_icon_disc(left, r, 1)
	_icon_disc(right, r, 2)
	var a0 := Vector2(size.x * 0.36, y)
	var a1 := Vector2(size.x * 0.64, y)
	draw_line(a0, a1, GOLD, 4.0, true)
	draw_colored_polygon(PackedVector2Array([a1 + Vector2(10, 0), a1 + Vector2(-4, -10), a1 + Vector2(-4, 10)]), GOLD)


func _icon_disc(c: Vector2, r: float, who: int) -> void:
	draw_circle(c, r, edge_of(who))
	draw_circle(c, r - 2.0, face_of(who))
	if who == 2:
		draw_arc(c, r * 0.62, 0.0, TAU, 32, TEAL, maxf(2.5, r * 0.2), true)
		draw_circle(c, r * 0.2, TEAL)
	else:
		draw_arc(c, r * 0.6, 0.0, TAU, 32, Color(edge_of(1), 0.35), 2.0, true)
