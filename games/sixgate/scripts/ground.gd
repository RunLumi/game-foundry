extends Control
## The courtyard itself, everything on the board that does not move: paving, walls, lawns,
## shrubs, beds and the middle. One morning light from the top left: walls have a sunlit top
## and a shaded foot and throw a shadow, lawns lie lower than their walls. Drawn once behind
## the board's marks and tokens and again only when the game's sides, the look or the size
## change. See DESIGN.md › Design thesis.

const R = preload("res://scripts/rules.gd")

var board = null
var _key := []
var _box := StyleBoxFlat.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	show_behind_parent = true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func refresh() -> void:
	var now := [board.cell, board.origin, board.host.pal, board.host.st["active"], _bands()]
	if now != _key:
		_key = now.duplicate(true)
		queue_redraw()


## The free strips above the board and below its sentence: [top, bottom] as [y, height].
func _bands() -> Array:
	var court: Control = board.host.court
	var status: Control = board.host.status
	if court == null or status == null:
		return []
	var under: float = status.position.y + status.size.y
	return [[-board.position.y, board.position.y], [under - board.position.y, court.size.y - under]]


## A flower border where the page is taller than the board needs. Never behind text.
func _borders(pal: Dictionary) -> void:
	for band in _bands():
		var room: float = band[1] - 14.0
		if room < 26.0:
			continue
		var r := minf(room * 0.5, 23.0)
		var y: float = band[0] + band[1] / 2.0 - r * 0.1
		var n := maxi(5, int(size.x / (r * 1.62)))
		for i in n:
			var no := i * 5 + int(band[0] > 0.0) * 3
			var small: float = r * [1.0, 0.8, 0.92, 0.74, 0.96][no % 5]
			var x := (i + 0.5) * size.x / n
			paint_shrub(self, Vector2(x, y + r - small), small, pal, no, i % 3 == (1 if band[0] < 0.0 else 0))


func _fill(rect: Rect2, colour: Color, radius: float, edge: Color = Color(0, 0, 0, 0), w: int = 0, cast: Color = Color(0, 0, 0, 0), reach: float = 0.0) -> void:
	_box.bg_color = colour
	_box.set_corner_radius_all(int(radius))
	_box.border_color = edge
	_box.set_border_width_all(w)
	_box.shadow_color = cast
	_box.shadow_size = int(reach)
	_box.shadow_offset = Vector2(reach, reach * 1.3) * 0.7
	draw_style_box(_box, rect)


func _draw() -> void:
	if board == null or board.host == null or board.host.st.is_empty():
		return
	var pal: Dictionary = board.host.pal
	var active: Array = board.host.st["active"]
	var cell: float = board.cell
	_borders(pal)
	var all := Rect2(board.origin, Vector2(board.GRID, board.GRID) * cell)
	_fill(Rect2(all.position + Vector2(0, cell * 0.16), all.size), pal["tile_edge"], cell * 0.5, Color(0, 0, 0, 0), 0, pal["cast"], cell * 0.3)
	_fill(all, pal["court"], cell * 0.5)
	for i in R.TRACK:
		var whose := R.STARTS.find(i)
		var mine: bool = whose >= 0 and active[whose]
		_tile(pal, board.cell_rect(R.TRACK_CELLS[i]).grow(-1.0), pal["side%d" % whose].lerp(pal["tile"], 0.12) if mine else pal["tile"], i, mine)
		if mine:
			board.paint_mark(self, board.cell_rect(R.TRACK_CELLS[i]).get_center(), cell * 0.3, whose, pal["mark%d" % whose])
		elif R.is_safe(i):
			board.paint_star(self, board.cell_rect(R.TRACK_CELLS[i]).get_center(), cell * 0.36, pal["star"])
	for s in R.SIDES:
		for p in range(R.LAST + 1, R.HOME):
			var fill: Color = pal["side%d" % s].lerp(pal["tile"], 0.45) if active[s] else pal["tile"]
			var at: Vector2 = board.px(board.place(s, p, 0))
			_tile(pal, Rect2(at - Vector2(cell, cell) / 2.0, Vector2(cell, cell)).grow(-1.0), fill, 60 + s * 7 + p, false)
	for s in R.SIDES:
		_yard(pal, s, active[s])
	_middle(pal, active)


## A worn paving stone: a shaded foot, a lit upper edge and a shade of its own.
func _tile(pal: Dictionary, r: Rect2, fill: Color, no: int, dark: bool) -> void:
	var cell: float = board.cell
	var radius := cell * 0.17
	var thick := maxf(1.0, cell * 0.07)
	_fill(r, pal["rim"] if dark else pal["tile_edge"], radius)
	var top := Rect2(r.position, r.size - Vector2(0, thick))
	# Its own shade, always the same for the same stone.
	var worn := float((no * 37 + 11) % 7) / 6.0
	_fill(top, fill.lerp(pal["court"], worn * 0.09), radius)
	draw_line(top.position + Vector2(radius, thick * 0.6), Vector2(top.end.x - radius, top.position.y + thick * 0.6), Color(pal["shine"], pal["shine"].a * 0.9), thick * 0.8, true)


func _yard(pal: Dictionary, s: int, on: bool) -> void:
	var cell: float = board.cell
	var r: Rect2 = board.yard_rect(s)
	var wall: Color = pal["side%d" % s] if on else pal["guide"]
	var foot := cell * 0.17
	var top := Rect2(r.position, r.size - Vector2(0, foot))
	_fill(r, wall.darkened(0.42), cell * 0.7, pal["rim"], 1, pal["cast"], cell * 0.26)
	_fill(top, wall, cell * 0.7)
	# The lit upper edge of the wall.
	_fill(top.grow(-1.0), Color(0, 0, 0, 0), cell * 0.66, Color(pal["shine"], pal["shine"].a * 0.55), maxi(1, int(cell * 0.07)))
	_fill(top.grow(-maxf(2.0, cell * 0.11)), wall, cell * 0.6)
	var lawn: Rect2 = board.lawn_rect(s)
	_fill(lawn.grow(1.0), pal["rim"], cell * 0.46)
	if not on:
		_fill(lawn, pal["court"], cell * 0.45)
		return
	# The lawn lies lower: the wall's shadow falls on its top and left side.
	_fill(lawn, pal["lawn"].lerp(pal["lawn_deep"], 0.75), cell * 0.45)
	var sunny := Rect2(lawn.position + Vector2(cell * 0.13, cell * 0.2), lawn.size - Vector2(cell * 0.13, cell * 0.2))
	_fill(sunny, pal["lawn"], cell * 0.42)
	# Mown bands, kept clear of the round corners.
	var band := sunny.size.x / 7.0
	for i in [1, 3, 5]:
		draw_rect(Rect2(sunny.position + Vector2(band * i, 1.0), Vector2(band, sunny.size.y - 2.0)), Color(pal["lawn_deep"], 0.17))
	for c in [Vector2(0.14, 0.14), Vector2(0.86, 0.14), Vector2(0.14, 0.86), Vector2(0.86, 0.86)]:
		paint_shrub(self, lawn.position + lawn.size * c, cell * 0.36, pal, s * 4 + int(c.x * 2.0) + int(c.y * 4.0))
	for slot in 4:
		var bed: Vector2 = board.px(Vector2(R.YARD_CORNER[s]) + board.YARD_AT[slot])
		draw_circle(bed + Vector2(cell, cell * 1.3) * 0.09, cell * 0.6, pal["cast"], true, -1.0, true)
		draw_circle(bed, cell * 0.6, pal["tile_edge"], true, -1.0, true)
		draw_circle(bed - Vector2(0, cell * 0.04), cell * 0.56, pal["tile"], true, -1.0, true)
		draw_arc(bed - Vector2(0, cell * 0.04), cell * 0.47, 0.0, TAU, 40, Color(pal["tile_edge"], 0.45), 1.0, true)


func _middle(pal: Dictionary, active: Array) -> void:
	var cell: float = board.cell
	var c: Vector2 = board.px(Vector2(7.5, 7.5))
	var corners := [board.px(Vector2(6, 6)), board.px(Vector2(6, 9)), board.px(Vector2(9, 9)), board.px(Vector2(9, 6))]
	var square := Rect2(c - Vector2(1.5, 1.5) * cell, Vector2(3, 3) * cell)
	_fill(square, pal["rim"], 3.0, Color(0, 0, 0, 0), 0, pal["cast"], cell * 0.2)
	for s in R.SIDES:
		var mid: Vector2 = board.px(Vector2(R.HOME_CELLS[s]) + Vector2(0.5, 0.5))
		# The two corners of the middle square nearest this side's home column.
		var near: Array = corners.duplicate()
		near.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_squared_to(mid) < b.distance_squared_to(mid))
		var fill: Color = pal["side%d" % s].lerp(pal["tile"], 0.2) if active[s] else pal["tile"]
		var lit := fill.lerp(pal["tile"], 0.22)
		# Four roof faces: each is lighter at the ridge in the middle.
		draw_polygon(PackedVector2Array([near[0], near[1], c]), PackedColorArray([fill, fill, lit]))
		draw_polyline(PackedVector2Array([near[0], c, near[1]]), pal["rim"], 1.0, true)
	draw_polyline(PackedVector2Array([corners[0], corners[1], corners[2], corners[3], corners[0]]), pal["rim"], 1.5, true)


## A clipped shrub from above: a shadow, a dark body and small lit leaves, the same every time.
static func paint_shrub(ci: CanvasItem, at: Vector2, r: float, pal: Dictionary, no: int, flowers: bool = false) -> void:
	ci.draw_circle(at + Vector2(r, r * 1.3) * 0.25, r, pal["cast"], true, -1.0, true)
	var deep: Color = pal["leafage"]
	for i in 8:
		ci.draw_circle(at + Vector2.from_angle(TAU * i / 8.0 + no) * r * 0.7, r * 0.36, deep, true, -1.0, true)
	ci.draw_circle(at, r * 0.8, deep, true, -1.0, true)
	for i in 11:
		var a := TAU * i * 0.381966 + no * 0.7
		var d := r * 0.8 * sqrt((i + 0.5) / 11.0)
		var p := Vector2.from_angle(a) * d
		# Leaves toward the light are paler.
		var light := clampf(0.5 - (p.x + p.y) / (r * 2.2), 0.0, 1.0)
		ci.draw_circle(at + p, r * 0.2, deep.lerp(pal["leaf_lit"], light), true, -1.0, true)
	if flowers:
		for i in 5:
			var f := at + Vector2.from_angle(TAU * i / 5.0 + no * 1.3) * r * 0.5
			ci.draw_circle(f + Vector2(r, r) * 0.05, r * 0.17, pal["cast"], true, -1.0, true)
			for k in 4:  # four petals round a pale heart
				ci.draw_circle(f + Vector2.from_angle(TAU * k / 4.0 + i) * r * 0.09, r * 0.095, pal["bloom"], true, -1.0, true)
			ci.draw_circle(f, r * 0.045, pal["lawn"], true, -1.0, true)
