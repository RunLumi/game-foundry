extends Control
## What never moves in a room: parquet, walls, pillars, the door and the mat before it. The door
## leaves are drawn at `open` 0 (shut) to 1 (swung out of the room).

const R = preload("res://scripts/rules.gd")
const Furniture = preload("res://scripts/furniture.gd")

var pal: Dictionary = {}
var room: Dictionary = {}
var origin := Vector2.ZERO
var unit := 60.0
var open := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Pointing out of the room, for each side: bottom, right, left, top.
static func outward(side: int) -> Vector2:
	return [Vector2.DOWN, Vector2.RIGHT, Vector2.LEFT, Vector2.UP][side]


func _draw() -> void:
	if room.is_empty():
		return
	var w: int = room["w"]
	var h: int = room["h"]
	var u := unit
	var wall := 0.28 * u
	var floor_rect := Rect2(origin, Vector2(w, h) * u)
	Furniture.rr(self, floor_rect.grow(wall), pal["wall"], u * 0.10, pal["wall_edge"], 1)
	draw_rect(floor_rect, pal["floor"])
	_parquet(w, h, u)
	draw_rect(floor_rect.grow(2.0), pal["wall"], false, 4.0)  # covers the joints' ends
	_goal(u)
	# The walls throw a soft shadow on the floor, top and left.
	for k in 3:
		var t := u * 0.05 * (k + 1)
		draw_rect(Rect2(origin, Vector2(w * u, t)), Color(0.15, 0.08, 0.0, 0.07))
		draw_rect(Rect2(origin, Vector2(t, h * u)), Color(0.15, 0.08, 0.0, 0.06))
	for c in room["pillars"]:
		var o := origin + Vector2(c % w, c / w) * u
		Furniture.rr(self, Rect2(o + Vector2(0.10, 0.13) * u, Vector2.ONE * u * 0.92), Color(0.12, 0.07, 0.02, 0.26), u * 0.08)
		Furniture.rr(self, Rect2(o + Vector2.ONE * u * 0.04, Vector2.ONE * u * 0.92), pal["wall"], u * 0.08, pal["wall_edge"], 1)
		for i in 5:  # hatched, as solid walls are on a plan
			var f := 0.18 + i * 0.16
			draw_line(o + Vector2(0.14, f) * u, o + Vector2(f, 0.14) * u, pal["wall_edge"], 1.4, true)
			draw_line(o + Vector2(0.86, f + 0.04) * u, o + Vector2(f + 0.04, 0.86) * u, pal["wall_edge"], 1.4, true)
	_door(u, wall)


func _parquet(w: int, h: int, u: float) -> void:
	var b := u * 0.5
	for y in h * 2:
		for x in w * 2:
			var o := origin + Vector2(x, y) * b
			var across := (x + y) % 2 == 0
			for k in 4:
				if (x * 7 + y * 13 + k * 5) % 6 < 2:
					var r := Rect2(o + (Vector2(0, k) if across else Vector2(k, 0)) * b * 0.25, (Vector2(1, 0.25) if across else Vector2(0.25, 1)) * b)
					draw_rect(r, pal["floor_dark"])
			for k in 4:
				var a := (Vector2(0, k) if across else Vector2(k, 0)) * b * 0.25
				draw_line(o + a, o + a + (Vector2(b, 0) if across else Vector2(0, b)), pal["floor_line"], 1.6 if k == 0 else 0.9)


## Where the piano has to stand: a strip of protective felt with stitched corners.
func _goal(u: float) -> void:
	var at := int(room["goal"])
	var o := origin + Vector2(at % int(room["w"]), at / int(room["w"])) * u
	var r := Rect2(o + Vector2.ONE * u * 0.07, Vector2.ONE * u * 1.86)
	Furniture.rr(self, r, Color(Furniture.FELT, 0.20), u * 0.08)
	var c := Color(pal["leaf"].darkened(0.1) if pal["leaf"].get_luminance() < 0.3 else Color("#6E2016"), 0.85)
	for k in 4:
		var corner := r.position + Vector2(k % 2, k / 2) * r.size
		var into := Vector2(1 - 2 * (k % 2), 1 - 2 * (k / 2)) * u * 0.30
		draw_line(corner, corner + Vector2(into.x, 0), c, maxf(2.0, u * 0.035), true)
		draw_line(corner, corner + Vector2(0, into.y), c, maxf(2.0, u * 0.035), true)
	var out := outward(room["side"])
	var mid := r.get_center()
	for k in 3:  # three chevrons to the door
		var tip := mid + out * u * (0.10 + k * 0.30)
		var n := out.orthogonal() * u * 0.20
		draw_polyline(PackedVector2Array([tip - out * u * 0.16 + n, tip, tip - out * u * 0.16 - n]), Color(c, 0.35 + 0.22 * k), maxf(2.0, u * 0.045), true)


func _door(u: float, wall: float) -> void:
	var at := int(room["goal"])
	var o := origin + Vector2(at % int(room["w"]), at / int(room["w"])) * u
	var out := outward(room["side"])
	var along := Vector2(absf(out.y), absf(out.x))  # from the first door post to the second
	var post := o + (out * 2.0 * u if out.x + out.y > 0.0 else Vector2.ZERO)
	var gap := Rect2(post, along * 2.0 * u).expand(post + along * 2.0 * u + out * (wall + 1.5)).abs()
	draw_rect(gap, pal["floor_dark"])
	for k in range(1, 8):  # the threshold
		var p := post + along * u * 0.25 * k
		draw_line(p, p + out * wall, pal["floor_line"], 1.0)
	for k in 2:
		var hinge := post + along * 2.0 * u * k + out * wall * 0.55
		var shut := along * (1.0 if k == 0 else -1.0)
		var dir := shut.slerp(out, open) if open < 1.0 else out
		var leaf := hinge + dir * u * 0.985
		if open > 0.0:
			var arc := PackedVector2Array()
			for i in 13:
				arc.append(hinge + shut.slerp(out, minf(open, i / 12.0)) * u * 0.985)
			draw_polyline(arc, Color(pal["soft"], 0.8), 1.4, true)
		draw_line(hinge, leaf, pal["wall_edge"], maxf(5.0, u * 0.12), true)
		draw_line(hinge, leaf, Color("#EADBBE"), maxf(3.0, u * 0.075), true)
		draw_circle(hinge, maxf(2.5, u * 0.05), Furniture.BRASS, true, -1.0, true)
