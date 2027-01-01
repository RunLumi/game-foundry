extends Button
## One house in the street with all houses, drawn by the same painter as on the play screen: its own outline and
## colours, its lights exactly as they stand now, the number on the pavement under it, and a moon over the roof
## when it went to sleep in the fewest presses. Sky and pavement run on from house to house.

const Save = preload("res://scripts/save.gd")
const Facade = preload("res://scripts/facade.gd")
const Houses = preload("res://scripts/houses.gd")
const Palette = preload("res://scripts/palette.gd")

const SKY := 20.0  # free above the highest roof
const MOST := 17.0  # the widest a small window gets

var mask := ""
var how := 0
var lit := 0  # the lights as they stand now; 0 when the house sleeps
var here := false
var number := 1
var index := 0
var pal: Dictionary = {}
var font: Font
var number_px := 16
var _facade := Facade.new()


## The height a house of this street needs when it is `wide` points wide.
static func height_for(w: int, h: int, wide: float, px: int) -> float:
	return ceilf(SKY + _unit(w, wide) * (h + 0.7) + px + 10.0)


static func _unit(w: int, wide: float) -> float:
	return minf(MOST, (wide - 4.0) / (w + 0.5))


func _draw() -> void:
	var house: Dictionary = Houses.all()[index]
	var front: Dictionary = house["front"]
	var street := Houses.street_of(index)
	var w := int(front["w"])
	var h := int(front["h"])
	var pave := float(number_px) + 8.0
	var u := minf(_unit(w, size.x), (size.y - pave - SKY) / (h + 0.7))
	var ground := size.y - pave
	_sky(ground)
	_facade.c = self
	_facade.fine = false
	_facade.set_house(front, index, street)
	_facade.pal = Palette.of_street(pal, street, index)
	_facade.cell = u
	_facade.origin = Vector2((size.x - w * u) / 2.0, ground - h * u - u * 0.1)
	_facade.walls()
	_facade.roofs()
	for blank in _facade.blanks(front):
		var r := _facade.square(blank[0])
		if blank[1]:
			draw_rect(Rect2(r.position + Vector2(u * 0.24, u * 0.2), Vector2(u * 0.52, u * 0.9)), _facade.pal["door"])
		else:
			draw_rect(r.grow(-u * 0.2), _facade.blind_line(), false, 1.0)
	for k in int(front["n"]):
		_window(_facade.square(front["cells"][k]), bool(lit >> k & 1))
	draw_rect(Rect2(0, ground, size.x, pave), pal["ground"])
	draw_rect(Rect2(0, ground, size.x, 2), pal["kerb"])
	if how == Save.FEWEST:
		var at := Vector2(size.x - 11.0, 10.0)
		draw_colored_polygon(Facade.crescent(at, 6.5), pal["moon"])
	if here:
		draw_rect(Rect2(Vector2(2, 2), size - Vector2(4, 4)), pal["frame"], false, 4.0)
		draw_rect(Rect2(Vector2(2, 2), size - Vector2(4, 4)), pal["ring"], false, 2.0)
	var text := str(number)
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, number_px).x
	draw_string(font, Vector2((size.x - wide) / 2.0, size.y - 6.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, number_px, pal["ink"])


func _sky(ground: float) -> void:
	var top: Color = pal["sky_top"]
	var low: Color = pal["sky_low"]
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x, ground), Vector2(0, ground)]), PackedColorArray([top, top, low, low]))
	var rng := RandomNumberGenerator.new()
	rng.seed = 300 + index
	for _k in 3:
		draw_circle(Vector2(rng.randf() * size.x, rng.randf() * SKY), 0.9, pal["star"])
	var tall := ground * rng.randf_range(0.2, 0.34)  # the town behind, darker than the sky, between two houses
	draw_rect(Rect2(0, ground - tall, size.x, tall), pal["far"])


func _window(r: Rect2, on: bool) -> void:
	var f := r.grow(-r.size.x * 0.12)
	draw_rect(f, pal["frame"])
	var pane := f.grow(-maxf(0.8, r.size.x * 0.07))
	draw_rect(pane, pal["lit"] if on else pal["dark"])
	if on:
		var cut := pane.size.x * 0.36
		draw_colored_polygon(PackedVector2Array([pane.position, pane.position + Vector2(cut, 0), pane.position + Vector2(0, pane.size.y * 0.6)]), pal["curtain"])
		draw_colored_polygon(PackedVector2Array([Vector2(pane.end.x, pane.position.y), Vector2(pane.end.x - cut, pane.position.y), Vector2(pane.end.x, pane.position.y + pane.size.y * 0.6)]), pal["curtain"])
	else:
		draw_line(Vector2(pane.position.x, pane.get_center().y), Vector2(pane.end.x, pane.get_center().y), pal["slat"], 1.0)
