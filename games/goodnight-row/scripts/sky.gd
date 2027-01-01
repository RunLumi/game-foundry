extends Control
## Stars over the whole screen, behind everything. The same stars every night.

var star := Color.WHITE
var many := 46


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1906
	for _k in many:
		var p := Vector2(rng.randf() * size.x, rng.randf() * size.y * 0.62)
		var c := star
		c.a = rng.randf_range(0.25, 0.8) * (1.0 - p.y / maxf(1.0, size.y))
		draw_circle(p, rng.randf_range(0.8, 1.7), c)
