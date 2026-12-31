extends RefCounted
## Draws glass tubes: dark, lit, one-way and double. The same on the wall, in the books and in "?".

const P = preload("res://scripts/palette.gd")
const STEPS := 14


## The points of a line from a to b; `bend` curves it to the left of its direction.
static func run(a: Vector2, b: Vector2, bend: float) -> PackedVector2Array:
	if is_zero_approx(bend):
		return PackedVector2Array([a, b])
	var d := b - a
	var c := (a + b) * 0.5 + Vector2(d.y, -d.x) * 2.0 * bend
	var out := PackedVector2Array()
	for s in STEPS + 1:
		var t := float(s) / STEPS
		out.append(a.lerp(c, t).lerp(c.lerp(b, t), t))
	return out


## The same run, moved sideways: the two tubes of a double line.
static func beside(points: PackedVector2Array, by: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in points.size():
		var along := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		out.append(points[i] + along.orthogonal() * by)
	return out


## The first part of a run, `share` of its length.
static func part(points: PackedVector2Array, share: float) -> PackedVector2Array:
	var goal := length(points) * clampf(share, 0.0, 1.0)
	var out := PackedVector2Array([points[0]])
	for i in points.size() - 1:
		var step := points[i].distance_to(points[i + 1])
		if goal <= step:
			out.append(points[i].lerp(points[i + 1], goal / maxf(step, 0.001)))
			return out
		out.append(points[i + 1])
		goal -= step
	return out


static func length(points: PackedVector2Array) -> float:
	var sum := 0.0
	for i in points.size() - 1:
		sum += points[i].distance_to(points[i + 1])
	return sum


## A tube that is still dark. `strong` is for High contrast.
static func dark(on: CanvasItem, points: PackedVector2Array, wide: float, strong: bool = false) -> void:
	on.draw_polyline(points, P.INK, wide + 4.0, true)
	on.draw_polyline(points, P.CREAM if strong else P.GLASS, wide * (0.6 if strong else 1.0), true)
	if not strong:
		on.draw_polyline(points, Color(P.SHINE, 0.75), maxf(1.0, wide * 0.25), true)


## The light round a lit tube; drawn on the layer that adds light.
static func glow(on: CanvasItem, points: PackedVector2Array, wide: float, light: Color, power: float) -> void:
	for ring in [[8.0, 0.025], [6.6, 0.03], [5.4, 0.04], [4.3, 0.055], [3.3, 0.08], [2.4, 0.12]]:
		on.draw_polyline(points, Color(light, ring[1] * power), wide * ring[0], true)


static func lit(on: CanvasItem, points: PackedVector2Array, wide: float, light: Color) -> void:
	on.draw_polyline(points, light, wide * 1.3, true)
	on.draw_polyline(points, light.lerp(Color.WHITE, 0.72), maxf(1.0, wide * 0.5), true)


## Three arrow heads along a one-way line.
static func arrows(on: CanvasItem, points: PackedVector2Array, wide: float, ink: Color) -> void:
	for share in [0.36, 0.5, 0.64]:
		var tip := part(points, share)
		var at := tip[-1]
		var along := (at - tip[-2]).normalized()
		var head := PackedVector2Array([at - along.rotated(0.75) * wide * 1.9, at + along * wide * 0.5, at - along.rotated(-0.75) * wide * 1.9])
		on.draw_polyline(head, P.INK, wide * 0.55 + 3.5, true)
		on.draw_polyline(head, ink, wide * 0.55, true)


## A whole drawing in a small box: dark, or lit in one color.
static func small(on: CanvasItem, level: Dictionary, box: Rect2, light: Color, shine: bool) -> void:
	var side := minf(box.size.x, box.size.y)
	var origin := box.get_center() - Vector2.ONE * side * 0.5
	var runs: Array = level["edges"].map(func(e: Array) -> PackedVector2Array:
		return run(origin + level["points"][e[0]] * side, origin + level["points"][e[1]] * side, e[3]))
	for points in runs:
		if shine:
			on.draw_polyline(points, Color(light, 0.2), 6.0, true)
	var ink := light if shine else P.SHINE
	for i in runs.size():
		var kind: int = level["edges"][i][2]
		for by in ([-1.8, 1.8] if kind == 2 else [0.0]):
			on.draw_polyline(beside(runs[i], by), ink, 2.2 if shine else 1.6, true)
		if kind == 1:  # one arrow head is enough at this size
			var tip := part(runs[i], 0.6)
			var along := (tip[-1] - tip[-2]).normalized()
			on.draw_polyline(PackedVector2Array([tip[-1] - along.rotated(0.6) * 6.0, tip[-1], tip[-1] - along.rotated(-0.6) * 6.0]), P.CREAM, 1.8, true)
