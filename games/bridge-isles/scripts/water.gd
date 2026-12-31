extends Control
## The sea behind everything: one color and a few short waves, always in the same places.

const P = preload("res://scripts/palette.gd")
const GAP := 58.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), P.PAGE)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for y in range(int(size.y / GAP) + 1):
		for x in range(int(size.x / GAP) + 1):
			var at := Vector2(x + rng.randf() * 0.8, y + rng.randf() * 0.8) * GAP
			wave(self, at, rng.randf_range(6.0, 11.0), Color(P.EDGE, rng.randf_range(0.1, 0.24)))


static func wave(on: CanvasItem, at: Vector2, r: float, ink: Color) -> void:
	for k in 2:
		on.draw_arc(at + Vector2(r * 1.7 * k, 0), r, PI * 0.2, PI * 0.8, 10, ink, 1.6, true)
