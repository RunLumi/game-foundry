extends Control
## The courtyard seen from above: four walled yards with a gate each, the tiled path, the
## home columns and the middle; the tokens; and every mark that says what a move would do.
## Drawn in one pass, with a Spot button over each token. Reads the host's state and never
## changes it. See DESIGN.md › The board shows the move.

const R = preload("res://scripts/rules.gd")
const Spot = preload("res://scripts/spot.gd")
const Palette = preload("res://scripts/palette.gd")

signal chosen(token: int)

const GRID := 15.0
const TARGET := 44.0
const MIN_CELL := 17.0
const MAX_CELL := 46.0
const YARD_AT: Array[Vector2] = [Vector2(2, 2), Vector2(4, 2), Vector2(2, 4), Vector2(4, 4)]
## Each yard's gate in the wall beside its start square: the hinge, then the latch.
const GATES := [[Vector2(1, 6), Vector2(2, 6)], [Vector2(9, 1), Vector2(9, 2)], [Vector2(14, 9), Vector2(13, 9)], [Vector2(6, 14), Vector2(6, 13)]]

var host = null
var cell := 24.0
var origin := Vector2.ZERO
var spots: Array = []  # Spot buttons, [side][token]
var previews: Array = []  # what each choice would do, while a person chooses
var tags := {}  # token -> 1, 2, 3: the number its card carries, when there are several choices
var pointed := -1  # the token whose preview is pointed at, or -1
var gate := [0.0, 0.0, 0.0, 0.0]  # how far each gate stands open, 0 to 1
var gate_goal := [0.0, 0.0, 0.0, 0.0]
var fx := {}  # the token in motion: {"side", "token", "pts", "t"}
var seq: Tween = null
var gate_tween: Tween = null
var _tile := StyleBoxFlat.new()


func setup(h) -> void:
	host = h
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(0, GRID * MIN_CELL)
	for s in R.SIDES:
		var row: Array = []
		for t in 4:
			var b := Spot.new()
			b.side = s
			b.token = t
			b.name = "Token_%d_%d" % [s, t]
			b.pressed.connect(func() -> void: chosen.emit(t))
			b.pointed.connect(func(on: bool) -> void: point_at(t if on else -1))
			add_child(b)
			row.append(b)
		spots.append(row)
	resized.connect(_place)
	_place()


func point_at(token: int) -> void:
	if pointed != token:
		pointed = token
		queue_redraw()


# ── geometry ────────────────────────────────────────────────────────────────
## Grid units to the screen. The grid of rules.gd is turned a quarter, so that side 0's
## yard is at the bottom left, under the thumb.
func px(v: Vector2) -> Vector2:
	return origin + Vector2(v.y, GRID - v.x) * cell


func cell_rect(c: Vector2i, w: int = 1, h: int = 1) -> Rect2:
	return Rect2(origin + Vector2(c.y, GRID - c.x - w) * cell, Vector2(h, w) * cell)


## The middle of a token's place, in grid units.
static func place(side: int, progress: int, slot: int) -> Vector2:
	if progress == R.YARD:
		return Vector2(R.YARD_CORNER[side]) + YARD_AT[slot % 4]
	return Vector2(R.cell_of(side, progress, slot)) + Vector2(0.5, 0.5)


func token_r() -> float:
	return cell * 0.4


func _place() -> void:
	if size.x <= 0.0 or spots.is_empty():
		return
	cell = clampf(floorf(minf(size.x, size.y) / GRID * 2.0) / 2.0, MIN_CELL, MAX_CELL)
	origin = ((size - Vector2(GRID, GRID) * cell) / 2.0).floor()
	_place_spots()
	queue_redraw()


## Where each token is drawn: tokens that share a place fan out a little.
func _layout(st: Dictionary) -> Dictionary:
	var groups := {}
	for s in R.SIDES:
		for t in st["pos"][s].size():
			var p: int = st["pos"][s][t]
			var at := place(s, p, t)
			var key := Vector2i((at * 2.0).round())
			if not groups.has(key):
				groups[key] = []
			groups[key].append([s, t, at])
	var out := {}
	for key in groups:
		var g: Array = groups[key]
		for i in g.size():
			var off := Vector2.ZERO
			if g.size() > 1:
				off = Vector2.from_angle(TAU * i / g.size() - PI / 2.0) * (0.2 if g.size() <= 4 else 0.26)
			out[Vector2i(g[i][0], g[i][1])] = {"at": g[i][2] + off, "scale": 1.0 if g.size() == 1 else 0.82}
	return out


func _place_spots() -> void:
	if host == null or host.st.is_empty():
		return
	var st: Dictionary = host.st
	var where := _layout(st)
	var side_px := clampf(cell * 1.5, TARGET, 64.0)
	var choosing: bool = host.can_choose()
	var legal := R.legal(st) if choosing else []
	for s in R.SIDES:
		for t in 4:
			var b: Spot = spots[s][t]
			var here: bool = t < st["pos"][s].size()
			b.visible = here
			if not here:
				continue
			b.size = Vector2(side_px, side_px)
			# A target at the rim of the board stays inside it and still covers its token.
			b.position = (px(where[Vector2i(s, t)]["at"]) - b.size / 2.0).clamp(Vector2.ZERO, (size - b.size).max(Vector2.ZERO))
			b.aim = px(where[Vector2i(s, t)]["at"]) - b.position
			b.reach = token_r() + 5.0
			b.ring = host.pal["ink"]
			var on: bool = choosing and s == st["turn"] and t in legal
			b.disabled = not on
			b.mouse_filter = Control.MOUSE_FILTER_STOP if on else Control.MOUSE_FILTER_IGNORE
			b.focus_mode = Control.FOCUS_ALL if on else Control.FOCUS_NONE
			b.z_index = 1 if on else 0
			b.accessibility_name = spoken(s, t)


# ── what is legal now ───────────────────────────────────────────────────────
func refresh() -> void:
	var st: Dictionary = host.st
	previews = []
	tags = {}
	if host.can_choose():
		for t in R.choices(st):
			previews.append(R.preview(st, t))
		if previews.size() > 1:
			for i in previews.size():
				tags[previews[i]["token"]] = i + 1
	if pointed >= 0 and not previews.any(func(p: Dictionary) -> bool: return p["token"] == pointed):
		pointed = -1
	for s in R.SIDES:
		gate_goal[s] = 1.0 if not R.is_over(st) and st["turn"] == s and int(st["sixes"]) > 0 else 0.0
	_swing_gates()
	_place_spots()
	queue_redraw()


func _swing_gates() -> void:
	if gate_goal == gate:
		return
	if gate_tween != null:
		gate_tween.kill()
		gate_tween = null
	if host.instant or host.motion.reduced_motion or not is_inside_tree():
		gate = gate_goal.duplicate()
		return
	var from := gate.duplicate()
	var to := gate_goal.duplicate()
	gate_tween = create_tween()
	gate_tween.tween_method(func(k: float) -> void:
		for s in R.SIDES:
			gate[s] = lerpf(from[s], to[s], k)
		queue_redraw(), 0.0, 1.0, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Where a token stands, in words.
func place_words(side: int, progress: int) -> String:
	if progress == R.YARD:
		return tr("in the yard")
	if progress == R.HOME:
		return tr("home")
	if progress == 0:
		return tr("on its start square")
	return tr("%d squares from home") % (R.HOME - progress)


func kind_words(kind: String) -> String:
	match kind:
		"home":
			return tr("goes home")
		"capture":
			return tr("captures")
		"enter":
			return tr("leaves the yard")
		"block":
			return tr("makes a block")
		"safe":
			return tr("lands safe")
	return tr("moves on")


## A token in words: whose it is, where it stands, and what moving it would do now.
func spoken(side: int, token: int) -> String:
	var st: Dictionary = host.st
	var parts: Array = [host.side_name(side), place_words(side, st["pos"][side][token])]
	if host.can_choose() and side == st["turn"]:
		var pv := R.preview(st, token)
		if not pv.is_empty():
			parts.append(kind_words(pv["kind"]))
			if host.hint_token == token:
				parts.append(tr("Hint"))
	return ", ".join(parts)


## The board in words, for screen readers.
func description() -> String:
	var st: Dictionary = host.st
	var parts: Array = []
	for s in R.SIDES:
		if st["active"][s]:
			var on_path := 0
			for p in st["pos"][s]:
				on_path += 1 if p >= 0 and p < R.HOME else 0
			parts.append("%s: %s" % [host.side_name(s), tr("%d home, %d in the yard, %d on the path.") % [R.home_count(st, s), st["pos"][s].count(R.YARD), on_path]])
	return " ".join(parts)


# ── motion ──────────────────────────────────────────────────────────────────
func stop() -> void:
	if seq != null:
		seq.kill()
		seq = null
	fx = {}
	queue_redraw()


## Shows a move that has already been made: the token hops along its path, then `done`.
func play_move(last: Dictionary, hop: float, done: Callable) -> void:
	stop()
	if hop <= 0.0 or host.instant or host.motion.reduced_motion or not is_inside_tree():
		done.call()
		return
	var side: int = last["side"]
	var pts: Array = [place(side, last["from"], last["token"])]
	var steps: Array = [0] if last["from"] == R.YARD else range(int(last["from"]) + 1, int(last["to"]) + 1)
	for p in steps:
		pts.append(place(side, p, last["token"]))
	fx = {"side": side, "token": last["token"], "pts": pts, "t": 0.0}
	seq = create_tween()
	seq.tween_method(func(k: float) -> void:
		fx["t"] = k
		queue_redraw(), 0.0, 1.0, hop * (pts.size() - 1))
	seq.tween_callback(func() -> void:
		fx = {}
		seq = null
		queue_redraw()
		done.call())


func _fx_point() -> Vector2:
	var pts: Array = fx["pts"]
	var f: float = fx["t"] * (pts.size() - 1)
	var i := mini(int(f), pts.size() - 2)
	var k := f - i
	var lift := Vector2(0.18 * sin(k * PI), 0.0)  # grid x is up on the screen
	return (pts[i] as Vector2).lerp(pts[i + 1], k) + lift


# ── drawing ─────────────────────────────────────────────────────────────────
func _box(rect: Rect2, fill: Color, radius: float, edge: Color = Color(0, 0, 0, 0), w: int = 0) -> void:
	_tile.bg_color = fill
	_tile.set_corner_radius_all(int(radius))
	_tile.border_color = edge
	_tile.set_border_width_all(w)
	_tile.anti_aliasing = true
	draw_style_box(_tile, rect)


func _draw() -> void:
	if host == null or host.st.is_empty():
		return
	var pal: Dictionary = host.pal
	var st: Dictionary = host.st
	_box(Rect2(origin, Vector2(GRID, GRID) * cell), pal["court"], cell * 0.5, pal["tile_edge"], 2)
	_tiles(pal, st)
	for s in R.SIDES:
		_yard(pal, st, s)
	_middle(pal, st)
	_trails(pal)
	_previews(pal, st)
	_tokens(pal, st)
	_badges(pal, st)
	_hint(pal, st)


func _tiles(pal: Dictionary, st: Dictionary) -> void:
	var inset := Vector2(1, 1)
	var radius := cell * 0.16
	for i in R.TRACK:
		var r := cell_rect(R.TRACK_CELLS[i]).grow(-1.0)
		var whose := R.STARTS.find(i)
		if whose >= 0 and st["active"][whose]:
			_box(r, side_colour(pal, whose).lerp(pal["tile"], 0.12), radius, pal["rim"], 1)
			paint_mark(self, r.get_center(), cell * 0.3, whose, pal["mark%d" % whose])
		else:
			_box(r, pal["tile"], radius, pal["tile_edge"], 1)
			if R.is_safe(i):
				paint_star(self, r.get_center(), cell * 0.36, pal["star"])
	for s in R.SIDES:
		for p in range(R.LAST + 1, R.HOME):
			var r := Rect2(px(place(s, p, 0)) - Vector2(cell, cell) / 2.0 + inset, Vector2(cell, cell) - inset * 2.0)
			var fill: Color = side_colour(pal, s).lerp(pal["tile"], 0.45) if st["active"][s] else pal["tile"]
			_box(r, fill, radius, pal["tile_edge"], 1)


func _yard(pal: Dictionary, st: Dictionary, s: int) -> void:
	var on: bool = st["active"][s]
	var r := cell_rect(R.YARD_CORNER[s], 6, 6).grow(-cell * 0.12)
	var wall: Color = side_colour(pal, s) if on else pal["guide"]
	_box(r, wall, cell * 0.7, pal["rim"], 1)
	var lawn := r.grow(-cell * 0.5)
	_box(lawn, pal["lawn"] if on else pal["court"], cell * 0.45, pal["rim"], 1)
	if not on:
		return
	# Shrubs in the corners of the lawn.
	for c in [Vector2(0.14, 0.14), Vector2(0.86, 0.14), Vector2(0.14, 0.86), Vector2(0.86, 0.86)]:
		var at: Vector2 = lawn.position + lawn.size * c
		draw_circle(at, cell * 0.3, pal["lawn_deep"], true, -1.0, true)
		draw_circle(at - Vector2(cell, cell) * 0.07, cell * 0.14, pal["lawn"].lerp(pal["lawn_deep"], 0.45), true, -1.0, true)
	for slot in 4:
		var bed := px(Vector2(R.YARD_CORNER[s]) + YARD_AT[slot])
		draw_circle(bed, cell * 0.58, pal["tile"], true, -1.0, true)
		draw_arc(bed, cell * 0.58, 0.0, TAU, 40, pal["tile_edge"], 1.5, true)
	# The gate: a gap in the wall, two posts and a leaf that swings into the yard.
	var hinge := px(GATES[s][0])
	var latch := px(GATES[s][1])
	var inward := (lawn.get_center() - (hinge + latch) / 2.0)
	inward = Vector2(signf(inward.x), 0.0) if absf((latch - hinge).x) < 1.0 else Vector2(0.0, signf(inward.y))
	var depth := cell * 0.66
	var gap := PackedVector2Array([hinge - inward * 2.0, latch - inward * 2.0, latch + inward * depth, hinge + inward * depth])
	draw_colored_polygon(gap, pal["tile"])
	var across := latch - hinge
	var swing: float = across.angle_to(inward) * 0.9 * float(gate[s])
	var tip := hinge + inward * depth * 0.5 + across.rotated(swing) * 0.94
	draw_line(hinge + inward * depth * 0.5, tip, pal["rim"], maxf(3.0, cell * 0.17), true)
	draw_line(hinge + inward * depth * 0.5, tip, wall.lerp(pal["tile"], 0.25), maxf(1.5, cell * 0.08), true)
	for post in [hinge, latch]:
		draw_circle(post + inward * depth * 0.5, maxf(3.0, cell * 0.16), pal["rim"], true, -1.0, true)


func _middle(pal: Dictionary, st: Dictionary) -> void:
	var c := px(Vector2(7.5, 7.5))
	var corners := [px(Vector2(6, 6)), px(Vector2(6, 9)), px(Vector2(9, 9)), px(Vector2(9, 6))]
	for s in R.SIDES:
		var mid := px(Vector2(R.HOME_CELLS[s]) + Vector2(0.5, 0.5))
		# The two corners of the middle square nearest this side's home column.
		var near: Array = corners.duplicate()
		near.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_squared_to(mid) < b.distance_squared_to(mid))
		var fill: Color = side_colour(pal, s).lerp(pal["tile"], 0.2) if st["active"][s] else pal["tile"]
		draw_colored_polygon(PackedVector2Array([near[0], near[1], c]), fill)
		draw_polyline(PackedVector2Array([near[0], c, near[1]]), pal["rim"], 1.0, true)
	draw_polyline(PackedVector2Array([corners[0], corners[1], corners[2], corners[3], corners[0]]), pal["rim"], 1.5, true)


func _tokens(pal: Dictionary, st: Dictionary) -> void:
	var where := _layout(st)
	var movable := {}
	for pv in previews:
		for t in R.legal(st):
			if st["pos"][st["turn"]][t] == pv["from"]:
				movable[t] = true
	for s in R.SIDES:
		for t in st["pos"][s].size():
			if not fx.is_empty() and fx["side"] == s and fx["token"] == t:
				continue
			var w: Dictionary = where[Vector2i(s, t)]
			var c := px(w["at"])
			var r: float = token_r() * w["scale"]
			if s == st["turn"] and movable.has(t):
				draw_arc(c, r + 4.0, 0.0, TAU, 40, pal["tile"], 5.0, true)
				draw_arc(c, r + 4.0, 0.0, TAU, 40, pal["ink"], 2.0, true)
			paint_token(self, c, r, s, pal)
	if not fx.is_empty():
		paint_token(self, px(_fx_point()), token_r() * 1.12, fx["side"], pal)


## What each choice would do: its path, a ring where it lands and a badge for what happens.
func _previews(pal: Dictionary, st: Dictionary) -> void:
	var side: int = st["turn"]
	for pv in previews:
		var strong: bool = pointed < 0 or pointed == pv["token"]
		var line := PackedVector2Array([px(place(side, pv["from"], pv["token"]))])
		for p in pv["path"]:
			line.append(px(place(side, p, 0)))
		var alpha := 1.0 if strong else 0.35
		draw_polyline(line, Color(pal["rim"], alpha), 5.0 if pointed == pv["token"] else 4.0, true)
		draw_polyline(line, Color(side_colour(pal, side).lerp(pal["tile"], 0.3), alpha), 3.0 if pointed == pv["token"] else 2.0, true)
		var land := line[line.size() - 1]
		draw_arc(land, cell * 0.44, 0.0, TAU, 40, Color(pal["rim"], alpha), 4.5, true)
		draw_arc(land, cell * 0.44, 0.0, TAU, 40, Color(side_colour(pal, side), alpha), 2.5, true)


## Drawn over the tokens: the badge of each landing square, and each choice's number on its token.
func _badges(pal: Dictionary, st: Dictionary) -> void:
	var side: int = st["turn"]
	var where := _layout(st)
	for pv in previews:
		var land := px(place(side, pv["to"], 0))
		paint_badge(self, land + Vector2(cell, -cell) * 0.42, maxf(9.0, cell * 0.36), pv["kind"], pal)
		if tags.has(pv["token"]):
			var c := px(where[Vector2i(side, pv["token"])]["at"])
			paint_tag(self, c + Vector2(-cell, cell) * 0.4, maxf(9.0, cell * 0.36), tags[pv["token"]], host.f_num, pal)


## The other sides' moves since your last turn, so a fast computer can still be followed.
func _trails(pal: Dictionary) -> void:
	for tr_ in host.trails:
		var a := px(tr_["a"])
		var b := px(tr_["b"])
		var colour := side_colour(pal, tr_["side"])
		draw_arc(a, cell * 0.3, 0.0, TAU, 32, pal["rim"], 4.0, true)
		draw_arc(a, cell * 0.3, 0.0, TAU, 32, colour, 2.0, true)
		if a.distance_to(b) > cell * 0.9:
			var dir := (b - a).normalized()
			draw_dashed_line(a + dir * cell * 0.3, b - dir * cell * 0.5, pal["rim"], 4.0, 7.0, true, true)
			draw_dashed_line(a + dir * cell * 0.3, b - dir * cell * 0.5, colour, 2.0, 7.0, true, true)
		if tr_["captured"]:
			paint_badge(self, b + Vector2(cell, -cell) * 0.42, maxf(9.0, cell * 0.36), "capture", pal)


func _hint(pal: Dictionary, st: Dictionary) -> void:
	if host.hint_token < 0 or st["die"] == 0:
		return
	var pv := R.preview(st, host.hint_token)
	if pv.is_empty():
		return
	var where := _layout(st)
	var c := px(where[Vector2i(st["turn"], host.hint_token)]["at"])
	dashed_ring(self, c, token_r() + 7.0, pal["rim"], 5.0)
	dashed_ring(self, c, token_r() + 7.0, pal["hint"], 3.0)
	var land := px(place(st["turn"], pv["to"], 0))
	dashed_ring(self, land, cell * 0.5 + 3.0, pal["rim"], 5.0)
	dashed_ring(self, land, cell * 0.5 + 3.0, pal["hint"], 3.0)


# ── shared painters (also used by the chips, the tray, the help sheet and the result) ─
static func side_colour(pal: Dictionary, side: int) -> Color:
	return pal["side%d" % side]


## A turned wooden pawn seen from above: a dark foot, the coloured body with a lathe groove,
## and the side's own mark on its head. Two sides never differ by colour alone.
static func paint_token(ci: CanvasItem, c: Vector2, r: float, side: int, pal: Dictionary, alpha: float = 1.0) -> void:
	var body: Color = side_colour(pal, side)
	ci.draw_circle(c + Vector2(0, r * 0.2), r, Color(0, 0, 0, 0.3 * alpha), true, -1.0, true)
	ci.draw_circle(c, r, Color(pal["rim"], alpha), true, -1.0, true)
	ci.draw_circle(c, r - maxf(1.5, r * 0.12), Color(body, alpha), true, -1.0, true)
	ci.draw_arc(c, r * 0.68, 0.0, TAU, 32, Color(body.darkened(0.28), alpha), maxf(1.0, r * 0.1), true)
	ci.draw_arc(c, r * 0.8, deg_to_rad(200.0), deg_to_rad(255.0), 10, Color(1, 1, 1, 0.45 * alpha), maxf(1.0, r * 0.1), true)
	paint_mark(ci, c, r * 0.5, side, Color(pal["mark%d" % side], alpha))


## The four marks: a ring, a bar, a dot and a diamond.
static func paint_mark(ci: CanvasItem, c: Vector2, r: float, side: int, ink: Color) -> void:
	match Palette.MARKS[side]:
		"ring":
			ci.draw_arc(c, r * 0.72, 0.0, TAU, 28, ink, maxf(1.6, r * 0.34), true)
		"bar":
			ci.draw_line(c - Vector2(r * 0.9, 0), c + Vector2(r * 0.9, 0), ink, maxf(2.0, r * 0.5), true)
		"dot":
			ci.draw_circle(c, r * 0.55, ink, true, -1.0, true)
		"diamond":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.8, 0), c + Vector2(0, r), c + Vector2(-r * 0.8, 0)]), ink)


## A small numbered tag: the same number on a token and on its card.
static func paint_tag(ci: CanvasItem, c: Vector2, r: float, number: int, font: Font, pal: Dictionary) -> void:
	ci.draw_circle(c, r + 1.5, pal["ink"], true, -1.0, true)
	ci.draw_circle(c, r, pal["ground"], true, -1.0, true)
	var text := str(number)
	var px_ := 16
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px_).x
	ci.draw_string(font, c + Vector2(-w / 2.0, (font.get_ascent(px_) - font.get_descent(px_)) / 2.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px_, pal["ink"])


static func paint_star(ci: CanvasItem, c: Vector2, r: float, colour: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		pts.append(c + Vector2.from_angle(-PI / 2.0 + TAU * i / 10.0) * (r if i % 2 == 0 else r * 0.45))
	ci.draw_colored_polygon(pts, colour)


static func dashed_ring(ci: CanvasItem, c: Vector2, r: float, colour: Color, w: float) -> void:
	for i in 10:
		var a := TAU * i / 10.0
		ci.draw_arc(c, r, a, a + TAU / 10.0 * 0.58, 8, colour, w, true)


## A round badge for what a move does: capture (a cross), safe (a star), home (a house),
## block (two bars), enter (an open gate) or a plain move (an arrow head).
static func paint_badge(ci: CanvasItem, c: Vector2, r: float, kind: String, pal: Dictionary) -> void:
	ci.draw_circle(c, r + 1.5, pal["tile"], true, -1.0, true)
	ci.draw_circle(c, r, pal["ink"], true, -1.0, true)
	var ink: Color = pal["ground"]
	var k := r * 0.52
	var w := maxf(2.0, r * 0.24)
	match kind:
		"capture":
			ci.draw_line(c - Vector2(k, k), c + Vector2(k, k), ink, w, true)
			ci.draw_line(c - Vector2(k, -k), c + Vector2(k, -k), ink, w, true)
		"safe":
			paint_star(ci, c, r * 0.72, ink)
		"home":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -k * 1.25), c + Vector2(k * 1.2, -k * 0.1), c + Vector2(-k * 1.2, -k * 0.1)]), ink)
			ci.draw_rect(Rect2(c + Vector2(-k * 0.8, -k * 0.1), Vector2(k * 1.6, k * 1.1)), ink)
		"block":
			ci.draw_line(c + Vector2(-k, -k * 0.5), c + Vector2(k, -k * 0.5), ink, w, true)
			ci.draw_line(c + Vector2(-k, k * 0.5), c + Vector2(k, k * 0.5), ink, w, true)
		"enter":
			# A gateway: two posts under an arch.
			var arch := PackedVector2Array([c + Vector2(-k, k)])
			for i in 9:
				arch.append(c + Vector2(-cos(PI * i / 8.0) * k, -sin(PI * i / 8.0) * k * 1.05 - k * 0.05))
			arch.append(c + Vector2(k, k))
			ci.draw_polyline(arch, ink, w, true)
		_:
			ci.draw_polyline(PackedVector2Array([c + Vector2(-k * 0.5, -k), c + Vector2(k * 0.6, 0), c + Vector2(-k * 0.5, k)]), ink, w, true)
