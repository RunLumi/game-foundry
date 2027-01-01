extends Control
## The house: every play of the round is a storey with its player's name and cards, and the newest is under the roof.
## It stands on the street and grows until it fills the view; then the oldest storeys sink out of sight. So one sees
## what has to be beaten, who played it and what came before. A flag on the roof: nobody went higher.

const Cards = preload("res://scripts/cards.gd")
const Palette = preload("res://scripts/palette.gd")

const SIGN := 68.0
const EDGE := 12.0
const TILE := 9.0

var pal: Dictionary = {}
var name_font: Font
var num_font: Font
var px := 17
var storeys: Array = []  # {"seat", "name", "cards"}: cards as cards.gd draws them, oldest first
var grown := 0.0  # storeys standing; runs up to storeys.size()
var flag := -1  # the seat whose flag is on the roof
var pinned := false  # the newest storey is what has to be beaten


func _init() -> void:
	clip_contents = true


func roof_room() -> float:
	return clampf(size.y * 0.24, 26.0, 84.0)


func storey_height() -> float:
	return clampf((size.y - roof_room()) * 0.56, 80.0, 112.0)


func card_width() -> float:
	return minf((storey_height() - 19.0) / Cards.RATIO, 58.0)


func roof_y() -> float:
	return maxf(roof_room(), size.y - 30.0 - grown * storey_height())


## Where storey `i` is now, counted from the oldest.
func storey_rect(i: int) -> Rect2:
	var sh := storey_height()
	var foot := roof_y() + grown * sh - i * sh
	var head := maxf(roof_y(), foot - sh)
	return Rect2(EDGE, head, size.x - 2.0 * EDGE, maxf(0.0, foot - head))


func card_rect(i: int, k: int) -> Rect2:
	var r := storey_rect(i)
	var n: int = storeys[i]["cards"].size()
	var w := card_width()
	var room := Rect2(r.position.x + SIGN + 15.0, r.position.y, r.size.x - SIGN - 21.0, r.size.y)
	var strip := minf(w + 5.0, (room.size.x - w) / maxf(1.0, n - 1.0))
	var left := room.position.x + (room.size.x - strip * (n - 1) - w) / 2.0
	return Rect2(left + k * strip, r.end.y - 9.0 - w * Cards.RATIO, w, w * Cards.RATIO)


func sign_rect(i: int) -> Rect2:
	var r := storey_rect(i)
	return Rect2(r.position.x + 5.0, r.get_center().y - 21.0, SIGN, 42.0)


func _draw() -> void:
	if size.x < 60.0 or size.y < 40.0 or pal.is_empty():
		return
	_sky()
	for i in storeys.size():
		if storey_rect(i).position.y < size.y:
			_storey(i)
	_street()
	_roof()


func _sky() -> void:
	var n := 7
	for k in n:  # a poster sky in flat bands
		draw_rect(Rect2(0, size.y * k / n, size.x, size.y / n + 1.0), (pal["sky"] as Color).lerp(pal["sky_low"], float(k) / (n - 1)))
	draw_circle(Vector2(size.x * 0.80, maxf(20.0, roof_y() * 0.46)), clampf(roof_y() * 0.17, 9.0, 24.0), pal["sun"], true, -1.0, true)
	_skyline(pal["far"], 0.62, [30, 22, 40, 26, 34, 20, 44, 28, 36, 24, 42, 30])
	_skyline(pal["near"], 0.34, [24, 46, 30, 38, 26, 50, 34, 28, 40])


func _skyline(tint: Color, high: float, widths: Array) -> void:
	var x := -8.0
	var foot := size.y
	for k in widths.size():
		var top := roof_y() - clampf(roof_y() * high, 6.0, 90.0) * (0.45 + 0.55 * absf(sin(k * 2.3 + high * 9.0)))
		draw_rect(Rect2(x, top, widths[k], foot - top), tint)
		x += widths[k] + 2.0


func _street() -> void:
	var y := roof_y() + grown * storey_height()
	if y >= size.y:
		return
	# The shop on the ground floor: shutter, awning, pavement.
	draw_rect(Rect2(EDGE, y, size.x - 2.0 * EDGE, size.y - y), pal["concrete"])
	for k in 5:
		draw_line(Vector2(EDGE, y + 14.0 + k * 4.0), Vector2(size.x - EDGE, y + 14.0 + k * 4.0), Color(pal["street"], 0.35), 1.0)
	var n := 16
	var w := (size.x - 2.0 * EDGE) / n
	for k in n:
		var tint: Color = pal["main"] if k % 2 == 0 else Palette.CARD
		draw_rect(Rect2(EDGE + k * w, y, w + 0.5, 9.0), tint)
		draw_circle(Vector2(EDGE + (k + 0.5) * w, y + 9.0), w / 2.0, tint, true, -1.0, true)
	draw_rect(Rect2(0, size.y - 4.0, size.x, 4.0), pal["street"])


func _storey(i: int) -> void:
	var r := storey_rect(i)
	if r.size.y < 2.0:
		return
	var s: Dictionary = storeys[i]
	var wall: Color = pal["walls"][s["seat"]]
	draw_rect(r, wall)
	# Mosaic: small tiles, a few of them a little lighter or darker.
	var rows := int(r.size.y / TILE) + 1
	var cols := int(r.size.x / TILE) + 1
	for y in rows:
		for x in cols:
			var odd := (x * 7 + y * 13 + (x * y) % 5 + i * 3) % 11
			if odd < 3:
				var t := Rect2(r.position + Vector2(x, y) * TILE, Vector2(TILE - 1.0, TILE - 1.0)).intersection(r)
				draw_rect(t, Color(wall.lightened(0.28) if odd == 0 else wall.darkened(0.09 if odd == 1 else 0.05), 0.75))
	draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 2.0), Color(pal["rail"], 0.5))
	var full := r.size.y > storey_height() * 0.72
	if full:
		for k in s["cards"].size():
			Cards.draw(self, card_rect(i, k), s["cards"][k], num_font, Palette.GOLD if pinned and i == storeys.size() - 1 else Color.TRANSPARENT)
	# The balcony rail in front of the cards' feet.
	draw_rect(Rect2(r.position.x - 4.0, r.end.y - 6.0, r.size.x + 8.0, 6.0), pal["rail"])
	if full:
		_sign(sign_rect(i), s["name"], s["seat"])


## A shop sign that stands out from the wall.
func _sign(r: Rect2, text: String, seat: int) -> void:
	var tint: Color = Palette.TEAL if seat > 0 else Palette.DAY["main"]
	draw_rect(Rect2(r.position + Vector2(3, 4), r.size), Color(0, 0, 0, 0.28))
	draw_rect(r, tint)
	draw_rect(r.grow(-3.0), Color("#FFE2A6"), false, 1.5)
	var p := px
	while p > 16 and name_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, p).x > r.size.x - 12.0:
		p -= 1
	var w := name_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, p).x
	draw_string(name_font, Vector2(r.get_center().x - w / 2.0, r.get_center().y + name_font.get_ascent(p) * 0.37), text, HORIZONTAL_ALIGNMENT_LEFT, -1, p, Color.WHITE)


func _roof() -> void:
	var y := roof_y()
	var left := EDGE - 5.0
	var wide := size.x - 2.0 * left
	var ink: Color = pal["rail"]
	draw_rect(Rect2(left, y - 9.0, wide, 11.0), pal["concrete"])
	draw_rect(Rect2(left, y, wide, 2.5), ink)
	draw_rect(Rect2(left, y - 9.0, wide, 11.0), ink, false, 1.5)
	var s := clampf((y - 10.0) / 74.0, 0.24, 1.0)
	var base := y - 9.0
	# Water tank on legs.
	var tank := Rect2(size.x * 0.12, base - 52.0 * s, 44.0 * s, 36.0 * s)
	for k in 3:
		draw_line(Vector2(tank.position.x + 4.0 + k * (tank.size.x - 8.0) / 2.0, tank.end.y), Vector2(tank.position.x + 4.0 + k * (tank.size.x - 8.0) / 2.0, base), ink, 2.0)
	draw_rect(tank, pal["walls"][3])
	draw_rect(Rect2(tank.position - Vector2(2, 3), Vector2(tank.size.x + 4.0, 5.0)), ink)
	draw_rect(tank, ink, false, 1.5)
	draw_line(tank.position + Vector2(0, tank.size.y * 0.55), tank.position + Vector2(tank.size.x, tank.size.y * 0.55), Color(ink, 0.6), 1.5)
	# Washing on a line.
	var a := Vector2(size.x * 0.32, base - 44.0 * s)
	var b := Vector2(size.x * 0.62, base - 44.0 * s)
	for p in [a, b]:
		draw_line(p, Vector2(p.x, base), ink, 2.0)
	draw_line(a, b, ink, 1.2, true)
	for k in 4:
		var c := Rect2(lerpf(a.x, b.x, 0.08 + k * 0.23), a.y, (b.x - a.x) * 0.15, (16.0 + 7.0 * (k % 2)) * s)
		draw_rect(c, [pal["main"], Palette.CARD, pal["walls"][1], pal["walls"][2]][k])
		draw_rect(c, Color(ink, 0.6), false, 1.0)
	# A kumquat in a pot.
	var pot := Vector2(size.x * 0.70, base)
	draw_colored_polygon(PackedVector2Array([pot + Vector2(-8, -12) * s, pot + Vector2(8, -12) * s, pot + Vector2(6, 0) * s, pot + Vector2(-6, 0) * s]), pal["mark"])
	draw_circle(pot + Vector2(0, -24) * s, 13.0 * s, Color("#2E7A54"), true, -1.0, true)
	for o in [Vector2(-5, -28), Vector2(5, -24), Vector2(-1, -18), Vector2(6, -32)]:
		draw_circle(pot + o * s, 2.6 * s, Palette.GOLD, true, -1.0, true)
	# The pole, with the flag of whoever nobody could beat.
	var pole := Vector2(size.x * 0.88, base)
	var tall := 62.0 * s
	draw_line(pole, pole - Vector2(0, tall), ink, 2.5)
	if flag >= 0:
		var f := pole - Vector2(0, tall)
		var cloth := PackedVector2Array([f, f + Vector2(-34, 7) * s, f + Vector2(-26, 14) * s, f + Vector2(-34, 22) * s, f + Vector2(0, 24) * s])
		draw_colored_polygon(cloth, pal["walls"][flag])
		cloth.append(cloth[0])
		draw_polyline(cloth, ink, 1.5, true)
	else:
		for k in 3:
			draw_line(pole - Vector2(9.0 - k * 2.0, tall - k * 7.0 * s), pole - Vector2(-9.0 + k * 2.0, tall - k * 7.0 * s), ink, 1.5)
