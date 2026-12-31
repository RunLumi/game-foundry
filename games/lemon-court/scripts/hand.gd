extends Control
## The tiles under the finger while they are carried, a little above it so that they can be seen.

const TileArt = preload("res://scripts/tile_art.gd")
const Rack = preload("res://scripts/rack_view.gd")

const ABOVE := Vector2(0, -34)

var pal: Dictionary = {}
var font: Font
var ids: Array = []


func take(list: Array, at: Vector2) -> void:
	ids = list
	visible = true
	carry(at)


func carry(at: Vector2) -> void:
	global_position = at + ABOVE
	queue_redraw()


func leave() -> void:
	ids = []
	visible = false


func _draw() -> void:
	var t := Rack.tile_size()
	var step := minf(t.x + 1.0, 240.0 / maxf(1.0, ids.size()))
	for i in ids.size():
		TileArt.draw(self, Rect2(Vector2((i - ids.size() / 2.0) * step, -t.y / 2.0), t), ids[i], font, pal["mark"])
