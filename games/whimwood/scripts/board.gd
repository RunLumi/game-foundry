extends Control
## The tray: a walnut frame, a birch bed and every piece that has been set. It says where it was tapped;
## main.gd decides what that means.

const Display = preload("res://scripts/kit/display.gd")
const Cut = preload("res://scripts/cut.gd")
const PieceArt = preload("res://scripts/piece_art.gd")
const Look = preload("res://scripts/kit/skin.gd")

signal tapped(at: Vector2)  ## in board units

const RIM := 7.0

var pal: Dictionary = {}
var unit := 1.0
var pieces: Array = []
var is_set := {}  # piece number -> true
var tex: Texture2D
var under := "none"  # none, lines or faint
var marked := -1  # the piece whose place a hint shows
var peek := false  # the whole picture lies over the tray
var glow := 0.0  # the figures shine when the last piece is in, 1 to 0


static func dims(u: float) -> Vector2:
	return Vector2(Cut.W * u + 2.0 * RIM, Cut.H * u + 2.0 * RIM)


func set_unit(u: float) -> void:
	if not is_equal_approx(u, unit) or custom_minimum_size != dims(u):
		unit = u
		custom_minimum_size = dims(u)
		queue_redraw()


func to_units(local: Vector2) -> Vector2:
	return (local - Vector2(RIM, RIM)) / unit


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
		tapped.emit(to_units(e.position))
		accept_event()


func _draw() -> void:
	if pal.is_empty() or tex == null:
		return
	var o := Vector2(RIM, RIM)
	var bed := Rect2(o, Vector2(Cut.W, Cut.H) * unit)
	draw_style_box(Look.box(pal["tray"], 8, pal["tray_edge"], 2, Color(0, 0, 0, 0.30), 8, Vector2(0, 3)), Rect2(Vector2.ZERO, dims(unit)))
	var strong := Display.high_contrast
	draw_rect(bed, Color.WHITE if strong else pal["bed"])
	for i in (0 if strong else 9):  # the grain of the birch
		var y := bed.position.y + bed.size.y * (i + 0.5) / 9.0
		draw_line(Vector2(bed.position.x, y), Vector2(bed.end.x, y + (i % 3 - 1) * 3.0), Color(pal["line"], 0.14), 1.0, true)
	if under == "faint":
		draw_texture_rect(tex, bed, false, Color(1, 1, 1, 0.30))
	if under != "none":
		for i in pieces.size():
			if not is_set.has(i):
				var pts := PieceArt.place(pieces[i]["poly"], o, unit)
				pts.append(pts[0])
				draw_polyline(pts, Color.BLACK if strong else Color(pal["line"], 0.75), 2.0 if strong else 1.0, true)
	for i in is_set:
		PieceArt.draw(self, pieces[i], o, unit, tex, pal, 0.0)
	draw_line(bed.position, Vector2(bed.end.x, bed.position.y), Color(0, 0, 0, 0.35), 2.0)
	draw_line(bed.position, Vector2(bed.position.x, bed.end.y), Color(0, 0, 0, 0.22), 2.0)
	if peek:
		draw_texture_rect(tex, bed, false)
	elif marked >= 0:
		PieceArt.ring(self, pieces[marked]["poly"], o, unit, pal)
	if glow > 0.0:
		for p in pieces:
			if p["figure"] != "":
				var pts := PieceArt.place(p["poly"], o, unit)
				pts.append(pts[0])
				draw_polyline(pts, Color(pal["halo"], glow), 5.0, true)
