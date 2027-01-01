extends RefCounted
## What hangs on the board, drawn by code: paper, pins and cork. No picture files, so it is sharp at every size.

const EDGE := Color("#1F2A33")
const STEEL := Color("#F4F7FA")


## A drawing pin seen from above: a shadow to one side, a round head, a small light on it.
static func pin(ci: CanvasItem, c: Vector2, r: float, head: Color, chosen: bool = false) -> void:
	ci.draw_circle(c + Vector2(r * 0.28, r * 0.42), r * 1.02, Color(0, 0, 0, 0.28), true, -1.0, true)
	if chosen:
		ci.draw_arc(c, r * 1.75, 0, TAU, 40, EDGE, maxf(5.0, r * 0.5), true)
		ci.draw_arc(c, r * 1.75, 0, TAU, 40, Color.WHITE, maxf(2.5, r * 0.26), true)
	ci.draw_circle(c, r, EDGE, true, -1.0, true)
	ci.draw_circle(c, r - maxf(1.5, r * 0.16), head, true, -1.0, true)
	ci.draw_circle(c + Vector2(-r * 0.30, -r * 0.32), r * 0.24, Color(1, 1, 1, 0.85), true, -1.0, true)


## Cork: a warm ground with darker and lighter grains, the same every time for the same board.
static func cork(ci: CanvasItem, r: Rect2, ground: Color, grain: Color, seed_value: int) -> void:
	ci.draw_rect(r, ground)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 7919 + 17
	var n := int(r.get_area() / 420.0)
	for i in n:
		var p := r.position + Vector2(rng.randf(), rng.randf()) * r.size
		var dark := rng.randf() < 0.6
		ci.draw_circle(p, rng.randf_range(0.8, 2.1), Color(grain, 0.55) if dark else Color(1, 1, 1, 0.16), true, -1.0, true)


## Lines across a square of paper that has come away from its pin.
static func hatch(ci: CanvasItem, r: Rect2, color: Color) -> void:
	var s := r.size.x
	for k in [0.25, 0.5, 0.75]:
		ci.draw_line(r.position + Vector2(s * k, 0), r.position + Vector2(0, s * k), color, 2.0, true)
		ci.draw_line(r.position + Vector2(s, s * k), r.position + Vector2(s * k, s), color, 2.0, true)
	ci.draw_line(r.position + Vector2(s, 0), r.position + Vector2(0, s), color, 2.0, true)


## A ring round something the hint points at.
static func ring(ci: CanvasItem, c: Vector2, r: float) -> void:
	ci.draw_arc(c, r, 0, TAU, 40, EDGE, 6.0, true)
	ci.draw_arc(c, r, 0, TAU, 40, Color.WHITE, 3.0, true)
