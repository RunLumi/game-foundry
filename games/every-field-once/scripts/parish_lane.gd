extends Control
## One parish on the page of all field maps: thirty plots along one lane that winds from row to row, five to a row,
## there and back. The lane is the record: the piece that leads to a plot is laid in chalk once that plot's road
## is finished, and is only pegged out before. The plots are buttons (plot_thumb.gd), set on the lane here.

const Display = preload("res://scripts/kit/display.gd")
const Parish = preload("res://scripts/parish.gd")

const ACROSS := 5
const SIDE := 8.0

var pal: Dictionary = {}
var plot_high := 84.0
var finished: Array = []  # per plot, in order


func _init() -> void:
	resized.connect(arrange)


func rows() -> int:
	return ceili(float(Parish.EACH) / ACROSS)


func arrange() -> void:
	custom_minimum_size.y = rows() * plot_high + 14.0
	var step := (size.x - 2.0 * SIDE) / ACROSS
	for k in get_child_count():
		var b := get_child(k) as Control
		b.size = Vector2(step, plot_high)
		b.position = Vector2(SIDE + _column(k) * step, (k / ACROSS) * plot_high + 6.0)
	queue_redraw()


## Plots stand in the order of the lane: to the right in the first row, back to the left in the next.
static func _column(k: int) -> int:
	var x := k % ACROSS
	return x if (k / ACROSS) % 2 == 0 else ACROSS - 1 - x


## Where the milestone of plot `k` stands on the lane.
func post(k: int) -> Vector2:
	var b := get_child(k) as Control
	return b.position + b.stone_at()


func _draw() -> void:
	if pal.is_empty() or get_child_count() == 0:
		return
	var hc := Display.high_contrast
	draw_rect(Rect2(Vector2.ZERO, size), pal["plain"] if hc else pal["crop5"].lerp(pal["ground"], 0.45))
	if not hc:
		var ink: Color = pal["mark5"].lerp(pal["ground"], 0.5)
		for k in 90:
			var at := Vector2(fposmod(k * 61.7, size.x), fposmod(k * 97.3 + 11.0, size.y))
			draw_line(at, at + Vector2(-2, -5), ink, 1.3, true)
			draw_line(at, at + Vector2(2, -5), ink, 1.3, true)
	# the pegs first, so that the chalk lies over them
	for k in range(1, get_child_count()):
		if not finished[k]:
			for way in _ways(k):
				draw_dashed_line(way[0], way[1], pal["soft"], 2.5, 5.0, true, true)
	var layers: Array = [[pal["ink"], 13.0], [pal["plain"], 4.0]] if hc else [[pal["lane_edge"], 13.0], [pal["lane"], 9.0]]
	for layer in layers:
		for k in range(1, get_child_count()):
			if finished[k]:
				for way in _ways(k):
					draw_line(way[0], way[1], layer[0], layer[1], true)
					draw_circle(way[0], layer[1] * 0.5, layer[0], true, -1.0, true)
					draw_circle(way[1], layer[1] * 0.5, layer[0], true, -1.0, true)


## The lane from the plot before `k` to plot `k`: along the row, or round the bend to the next one.
func _ways(k: int) -> Array:
	var a := post(k - 1)
	var b := post(k)
	if k % ACROSS != 0:
		return [[a, b]]
	var right := a.x > size.x * 0.5
	var x := size.x - 7.0 if right else 7.0
	return [[a, Vector2(x, a.y)], [Vector2(x, a.y), Vector2(x, b.y)], [Vector2(x, b.y), b]]
