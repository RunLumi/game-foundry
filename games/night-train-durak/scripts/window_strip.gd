extends Control
## The compartment window: night country going by (hills, far lights, telegraph poles), still
## with Reduce motion, and the route as station lamps: lit means reached.
const Pal = preload("res://scripts/palette.gd")
const Fonts = preload("res://scripts/fonts.gd")
const Icons = preload("res://scripts/icons.gd")
const Display = preload("res://scripts/kit/display.gd")

var travelled := 0.0
var still := false
var stations := 0
var pulling_out := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	set_process(DisplayServer.get_name() != "headless")


func _process(delta: float) -> void:
	if still or not is_visible_in_tree():
		return
	pulling_out = maxf(0.0, pulling_out - delta)
	travelled += delta * (14.0 + 40.0 * pulling_out)
	queue_redraw()


func set_stations(n: int) -> void:
	if n > stations and not still:
		pulling_out = 1.6
	stations = n
	accessibility_name = tr("Stations reached: %d") % n
	queue_redraw()


func lamp_px() -> int:
	return 20 if Display.large_text else 16


func _draw() -> void:
	var w := size.x
	var h := size.y
	draw_rect(Rect2(0, 0, w, h), Pal.NIGHT)
	draw_rect(Rect2(0, h * 0.45, w, h * 0.55), Pal.NIGHT.lightened(0.04))
	for i in 26:
		var sx := fposmod(i * 97.3 - travelled * 0.05, w)
		var sy := fposmod(i * 53.7, h * 0.5)
		draw_circle(Vector2(sx, sy), 0.6 + (i % 3) * 0.35, Color(1, 1, 1, 0.25 + 0.12 * (i % 4)))
	# far hills
	var hills := PackedVector2Array([Vector2(0, h)])
	var steps := 24
	for i in steps + 1:
		var x := w * i / steps
		var p := (x + travelled * 0.35) * 0.012
		hills.append(Vector2(x, h * (0.6 - 0.13 * sin(p) - 0.07 * sin(p * 2.3 + 1.0))))
	hills.append(Vector2(w, h))
	draw_colored_polygon(hills, Pal.NIGHT_FAR)
	# lit windows of far houses
	for i in 7:
		var lx := fposmod(i * 173.0 - travelled * 0.6, w + 80.0) - 40.0
		var ly := h * (0.66 + 0.04 * (i % 3))
		draw_rect(Rect2(lx, ly, 3, 2.5), Color(Pal.LAMP, 0.85))
		if i % 2 == 0:
			draw_rect(Rect2(lx + 7, ly + 1, 2.5, 2), Color(Pal.LAMP, 0.6))
	# the embankment and the telegraph line
	draw_rect(Rect2(0, h * 0.86, w, h * 0.14), Pal.NIGHT_NEAR)
	var gap := 150.0
	var first := -fposmod(travelled * 2.2, gap)
	var top := h * 0.3
	var x0 := first - gap
	while x0 < w + gap:
		var wire := PackedVector2Array()
		for k in 9:
			var q := k / 8.0
			wire.append(Vector2(x0 + gap * q, top + 6.0 + 26.0 * 4.0 * q * (1.0 - q) * 0.4))
		draw_polyline(wire, Color(Pal.RIM_DARK, 0.9), 1.0, true)
		draw_line(Vector2(x0, top), Vector2(x0, h * 0.9), Pal.NIGHT_NEAR.lightened(0.12), 3.0)
		draw_line(Vector2(x0 - 9, top + 6), Vector2(x0 + 9, top + 6), Pal.NIGHT_NEAR.lightened(0.12), 2.5)
		x0 += gap
	# the glass: a faint reflection, and the sill
	draw_line(Vector2(w * 0.12, 0), Vector2(w * 0.02, h), Color(1, 1, 1, 0.05), 14.0)
	draw_rect(Rect2(0, h - 6, w, 6), Pal.RIM_DARK)
	draw_rect(Rect2(0, h - 6, w, 2), Pal.RIM_LIGHT)
	_route()


## Seven lamps and the number of stations behind you.
func _route() -> void:
	var lit := stations % Pal.ROUTE_LAMPS
	if stations > 0 and lit == 0:
		lit = Pal.ROUTE_LAMPS
	var x := 16.0
	var y := 26.0
	for i in Pal.ROUTE_LAMPS:
		var r := Rect2(x + i * 21.0 - 9.0, y - 9.0, 18, 18)
		if i > 0:
			draw_line(Vector2(r.position.x - 5.0, y), Vector2(r.position.x + 2.0, y), Pal.RIM, 1.5)
		Icons.draw(self, "lamp_on" if i < lit else "lamp_off", r, Pal.RIM_LIGHT)
	var f := Fonts.display(600)
	var px := lamp_px() + 2
	draw_string(f, Vector2(x + Pal.ROUTE_LAMPS * 21.0, y + f.get_ascent(px) * 0.36), str(stations), HORIZONTAL_ALIGNMENT_LEFT, -1, px, Pal.CREAM_TEXT)
