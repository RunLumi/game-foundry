extends Control
## The open country round the map that is being played: paler fields that run on from its outer hedge to the edges
## of the screen, and what the parish is known by. Only a picture: it is pale and has neither posts nor milestones,
## so it is never taken for part of the puzzle. With High contrast there is none.

const Display = preload("res://scripts/kit/display.gd")
const Landmark = preload("res://scripts/landmark.gd")

const PALE := 0.58  # how far its colours go towards the paper
const LEAST := 26.0  # a strip of land lower than this is not divided

var pal: Dictionary = {}
var parish := 0
var salt := 0
var land := Rect2()  # the played map with its hedge, in this control's coordinates
var end := 0.0  # where the title block begins


func show_round(r: Rect2, title_top: float, which: int, map: int) -> void:
	if r == land and title_top == end and which == parish and map == salt:
		return
	land = r
	end = title_top
	parish = which
	salt = map
	queue_redraw()


## A number from 0 to 1 that is always the same for the same map and place.
func _chance(k: int) -> float:
	return fposmod(sin(float(salt * 37 + k * 101 + 7)) * 4375.85, 1.0)


func _draw() -> void:
	if pal.is_empty() or Display.high_contrast or land.size.x <= 0.0:
		return
	_band(0.0, land.position.y, true)
	_band(land.end.y, end, false)
	var above := land.position.y - 58.0  # under the bar at the top
	var below := end - land.end.y
	var high := maxf(above, below)
	if high >= 46.0:
		var y := 58.0 + above * 0.5 if above >= below else land.end.y + below * 0.5
		var x := size.x * (0.24 + 0.52 * _chance(91))
		Landmark.paint(self, parish, Vector2(x, y), minf(high * 0.72, 74.0) / 56.0, pal)


## The land between two heights, cut by slanting hedges into fields.
func _band(from: float, to: float, upper: bool) -> void:
	if to - from <= 1.0:
		return
	var hedge: Color = pal["hedge"].lerp(pal["ground"], 0.35)
	var cuts := 3
	var tops: Array = [0.0]
	var feet: Array = [0.0]
	for k in cuts:
		var x := size.x * (k + 1.0) / (cuts + 1.0)
		var lean := (_chance(k + (10 if upper else 20)) - 0.5) * size.x * 0.2
		tops.append(x + (lean if upper else 0.0))
		feet.append(x + (0.0 if upper else lean))
	tops.append(size.x)
	feet.append(size.x)
	for k in cuts + 1:
		var quad := PackedVector2Array([Vector2(tops[k], from), Vector2(tops[k + 1], from), Vector2(feet[k + 1], to), Vector2(feet[k], to)])
		var split := 0.3 + 0.4 * _chance(k + (30 if upper else 40))
		if to - from > LEAST * 3.0:
			var l := quad[0].lerp(quad[3], split)
			var r := quad[1].lerp(quad[2], split + 0.07 * (_chance(k + 50) - 0.5))
			_field(PackedVector2Array([quad[0], quad[1], r, l]), k * 2 + (0 if upper else 9))
			_field(PackedVector2Array([l, r, quad[2], quad[3]]), k * 2 + 1 + (0 if upper else 9))
			draw_line(l, r, hedge, 3.5, true)
		else:
			_field(quad, k * 2 + (0 if upper else 9))
	for k in range(1, cuts + 1):
		draw_line(Vector2(tops[k], from), Vector2(feet[k], to), hedge, 3.5, true)


func _field(quad: PackedVector2Array, k: int) -> void:
	var crop := (k * 5 + salt * 3 + parish) % 6
	var ink: Color = pal["mark%d" % crop].lerp(pal["ground"], PALE + 0.1)
	draw_colored_polygon(quad, pal["crop%d" % crop].lerp(pal["ground"], PALE))
	var box := Rect2(quad[0], Vector2.ZERO)
	for p in quad:
		box = box.expand(p)
	var lean := Vector2.from_angle(PI * (0.12 + 0.3 * _chance(k + 70)) * (1.0 if k % 2 == 0 else -1.0))
	var across := lean.orthogonal()
	var reach := box.size.length() * 0.5
	var off := -reach
	while off < reach:
		var mid := box.get_center() + across * off
		for piece in Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([mid - lean * reach, mid + lean * reach]), quad):
			if crop % 2 == 0:
				draw_dashed_line(piece[0], piece[piece.size() - 1], ink, 1.5, 5.0, true, true)
			else:
				draw_line(piece[0], piece[piece.size() - 1], ink, 1.5, true)
		off += 13.0
