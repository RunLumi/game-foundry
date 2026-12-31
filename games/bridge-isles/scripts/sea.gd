extends Control
## The board: islands, footbridges and buoys, drawn in one piece, with one invisible button per
## island on top for the keyboard and the screen reader. A finger drawn from an island builds toward
## its neighbor; a tap on the water between two islands does the same; holding the finger there sets
## a buoy. When everything is joined, people with parasols walk over all bridges. Shows a state;
## changes nothing in the game.

const P = preload("res://scripts/palette.gd")
const Icons = preload("res://scripts/icons.gd")
const Rules = preload("res://scripts/rules.gd")
const Logic = preload("res://scripts/logic.gd")
const Display = preload("res://scripts/display.gd")
const Motion = preload("res://scripts/motion.gd")

signal joined(edge: int)
signal buoyed(edge: int)
signal chosen(island: int)

## The four ways from an island and how a screen reader calls what lies there.
const WAYS := {
	Vector2i.UP: "Up: island %d, bridges %d.", Vector2i.RIGHT: "Right: island %d, bridges %d.",
	Vector2i.DOWN: "Down: island %d, bridges %d.", Vector2i.LEFT: "Left: island %d, bridges %d.",
}
const LEAST_SIDE := 30.0  # nine by eleven squares on the smallest phone
const MOST_SIDE := 84.0
const TOUCH := 44.0
const PULL := 0.45  # of a square: from here on a finger draws a bridge
const HOLD_S := 0.45
const BUILD_S := 0.22
const GREEN_S := 0.3
const WALK_S := 0.9

var level: Dictionary = {}
var entries: Array = []
var isles: Array[Button] = []
var font: Font
var still := false  # reduced motion: every change is shown at once
var solved := false
var show_dots := true  # where a bridge can still go
var small := false  # a picture in the "?" sheet
var selected := -1
var hint_cells: Array = []  # pairs the hint is about
var hint_area: Array = []  # islands the reason is about
var coach_edge := -1

var _side := 48.0
var _origin := Vector2.ZERO
var _ways: Array = []  # for every island {direction: pair}
var _room: Array = []
var _close := false  # islands side by side: smaller ones, so that the bridge between them shows
var _states: Array = []
var _planks: PackedFloat32Array = []  # bridges as shown, on the way to the real number
var _green: PackedFloat32Array = []
var _walkers: Array = []
var _walk := 0.0
var _time := 0.0
var _finger := Vector2.INF
var _from := -1
var _pull := -1
var _held := 0.0


func _init() -> void:
	resized.connect(_place)
	layout_direction = Control.LAYOUT_DIRECTION_LTR


## Opens a board: new buttons, everything at rest.
func open(new_level: Dictionary, new_entries: Array) -> void:
	level = new_level
	for old in isles:
		remove_child(old)
		old.queue_free()
	isles = []
	selected = -1
	_walkers = []
	_walk = 0.0
	_let_go()
	custom_minimum_size.y = LEAST_SIDE * level["rows"]
	_find_ways()
	for i in level["nodes"].size():
		var isle := Button.new()
		isle.name = "Island%d" % i
		isle.focus_mode = Control.FOCUS_ALL
		isle.mouse_filter = Control.MOUSE_FILTER_IGNORE  # the sea follows the finger itself
		for item in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			isle.add_theme_stylebox_override(item, StyleBoxEmpty.new())
		var ring := StyleBoxFlat.new()
		ring.bg_color = P.CLEAR
		ring.border_color = P.CREAM
		ring.set_border_width_all(3)
		ring.set_corner_radius_all(60)
		isle.add_theme_stylebox_override("focus", ring)
		isle.pressed.connect(choose.bind(i))
		add_child(isle)
		isles.append(isle)
	_link_keys()
	_planks.resize(level["edges"].size())
	_green.resize(isles.size())
	show_entries(new_entries)
	_settle()
	_place()


## Arrow keys go from an island to its neighbors, as a bridge would.
func _link_keys() -> void:
	var sides := {Vector2i.UP: SIDE_TOP, Vector2i.RIGHT: SIDE_RIGHT, Vector2i.DOWN: SIDE_BOTTOM, Vector2i.LEFT: SIDE_LEFT}
	for i in isles.size():
		for way in _ways[i]:
			var there := Rules.other_end(level, _ways[i][way], i)
			isles[i].set_focus_neighbor(sides[way], NodePath("../Island%d" % there))


func _find_ways() -> void:
	_ways = level["nodes"].map(func(_n: Array) -> Dictionary: return {})
	_close = false
	for e in level["edges"].size():
		var pair: Array = level["edges"][e]
		var a: Array = level["nodes"][pair[0]]
		var b: Array = level["nodes"][pair[1]]
		var way := Vector2i(signi(b[1] - a[1]), signi(b[0] - a[0]))
		_close = _close or absi(b[1] - a[1]) + absi(b[0] - a[0]) == 1
		_ways[pair[0]][way] = e
		_ways[pair[1]][-way] = e


func show_entries(new_entries: Array) -> void:
	entries = new_entries.duplicate()
	_states = Rules.island_states(level, entries)
	_room = Logic.view(level, entries)[1]
	if solved and _walkers.is_empty():
		_walkers = _walk_plan()
		_walk = 0.0
	elif not solved:
		_walkers = []
	if still or not is_inside_tree():
		_settle()
	set_process(not _at_rest())
	queue_redraw()


## Who walks where: over every bridge, from the first island outwards, each a little later.
func _walk_plan() -> Array:
	var out: Array = []
	var seen := {0: 0}
	var used := {}
	var line: Array = [0]
	while not line.is_empty():
		var here: int = line.pop_front()
		for e in Rules.edges_at(level, here):
			var there := Rules.other_end(level, e, here)
			if Rules.BUILT[int(entries[e])] > 0 and not seen.has(there):
				seen[there] = seen[here] + 1
				line.append(there)
				out.append(_walker(e, here, seen[here]))
				used[e] = true
	for e in entries.size():  # the bridges that close a ring
		if Rules.BUILT[int(entries[e])] > 0 and not used.has(e):
			var pair: Array = level["edges"][e]
			var from: int = pair[0] if seen.get(pair[0], 0) <= seen.get(pair[1], 0) else pair[1]
			out.append(_walker(e, from, seen.get(from, 0)))
	return out


func _walker(edge: int, from: int, at: int) -> Dictionary:
	return {"edge": edge, "back": level["edges"][edge][0] != from, "at": at, "stop": 0.36 + fmod(edge * 0.37, 0.28)}


func _walk_gap() -> float:
	var deepest := 1
	for w in _walkers:
		deepest = maxi(deepest, w["at"])
	return minf(0.35, 2.4 / deepest)


func _walk_end() -> float:
	return 2.4 + 0.35 + WALK_S


func _settle() -> void:
	for e in entries.size():
		_planks[e] = Rules.BUILT[int(entries[e])]
	for i in _states.size():
		_green[i] = 1.0 if _states[i] == "done" else 0.0
	_walk = 99.0


func _at_rest() -> bool:
	if (coach_edge >= 0 and not still) or (_finger != Vector2.INF and _from < 0):
		return false
	if solved and _walk < _walk_end():
		return false
	for e in entries.size():
		if not is_equal_approx(_planks[e], Rules.BUILT[int(entries[e])]):
			return false
	for i in _states.size():
		if not is_equal_approx(_green[i], 1.0 if _states[i] == "done" else 0.0):
			return false
	return true


func _process(delta: float) -> void:
	_time += delta
	for e in entries.size():
		_planks[e] = move_toward(_planks[e], Rules.BUILT[int(entries[e])], delta / BUILD_S)
	for i in _states.size():
		_green[i] = move_toward(_green[i], 1.0 if _states[i] == "done" else 0.0, delta / GREEN_S)
	if solved:
		_walk += delta
	if _finger != Vector2.INF and _from < 0:
		_held += delta
		if _held >= HOLD_S:
			var edge := edge_at(_finger)
			_let_go()
			if edge >= 0:
				buoyed.emit(edge)
	queue_redraw()
	if _at_rest():
		set_process(false)


func set_coach(edge: int) -> void:
	coach_edge = edge
	set_process(not _at_rest())
	queue_redraw()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_VISIBILITY_CHANGED]:
		_let_go()


# ── the finger ──────────────────────────────────────────────────────────────
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if event.pressed:
			_finger = event.position
			_from = island_at(event.position)
			_pull = -1
			_held = 0.0
			if _from < 0:
				if edge_at(event.position) < 0:
					Motion.touch_ring(self, event.position, Color(P.CREAM, 0.5))
				set_process(true)
			queue_redraw()
		elif event.canceled:  # the system took the finger away: nothing happens
			_let_go()
			queue_redraw()
		elif _finger != Vector2.INF:
			_lift(event.position)
	elif event is InputEventMouseMotion and _finger != Vector2.INF:
		accept_event()
		if _from < 0:
			if event.position.distance_to(_finger) > _side * PULL:
				_let_go()  # a finger that wanders over open water means nothing
			return
		_pull = _way_of(event.position)
		queue_redraw()


func _lift(at: Vector2) -> void:
	var from := _from
	var pull := _way_of(at) if from >= 0 else -1
	var edge := edge_at(at) if from < 0 else -1
	var stayed := from >= 0 and at.distance_to(point(from)) < _side * (PULL + 0.5)
	_let_go()
	if pull >= 0:
		selected = -1
		joined.emit(pull)
	elif edge >= 0:
		selected = -1
		joined.emit(edge)
	elif stayed:
		choose(from)
	queue_redraw()


func _let_go() -> void:
	_finger = Vector2.INF
	_from = -1
	_pull = -1
	_held = 0.0


## The pair a finger draws from its island: the stronger of the two directions, or -1.
func _way_of(at: Vector2) -> int:
	var pull := at - _finger
	if pull.length() < _side * PULL:
		return -1
	var way := Vector2i(int(signf(pull.x)), 0) if absf(pull.x) > absf(pull.y) else Vector2i(0, int(signf(pull.y)))
	return _ways[_from].get(way, -1)


## A tap on an island, or Enter: the first chooses it, the second joins it with its neighbor.
func choose(island: int) -> void:
	var edge := Rules.find_edge(level, selected, island) if selected >= 0 else -1
	if edge >= 0:
		selected = -1
		joined.emit(edge)
	else:
		selected = -1 if selected == island else island
		chosen.emit(selected)
	queue_redraw()


## The pair that leaves an island in one of the four ways, or -1.
func way_from(island: int, way: Vector2i) -> int:
	return _ways[island].get(way, -1)


func island_at(at: Vector2) -> int:
	var best := -1
	# Side by side on the small boards: the water between two islands needs its share.
	var near := maxf(TOUCH * 0.5, _side * (0.35 if _close else 0.64))
	for i in isles.size():
		var d := at.distance_to(point(i))
		if d < near:
			best = i
			near = d
	return best


## The pair whose water (or bridge) lies under a finger. A built bridge goes before open water; where
## two open ways cross, a finger on the crossing means neither.
func edge_at(at: Vector2) -> int:
	var best := -1
	var near := maxf(TOUCH * 0.5, _side * 0.45)
	var second := INF
	for e in entries.size():
		var pair: Array = level["edges"][e]
		var spot := Geometry2D.get_closest_point_to_segment(at, point(pair[0]), point(pair[1]))
		var d := at.distance_to(spot) + (0.0 if Rules.BUILT[int(entries[e])] > 0 or _room[e] > 0 else _side * 0.2)
		if d < near:
			second = near if best >= 0 else INF
			best = e
			near = d
		else:
			second = minf(second, d)
	if best >= 0 and Rules.BUILT[int(entries[best])] == 0 and second - near < _side * 0.08:
		return -1
	return best


# ── places ──────────────────────────────────────────────────────────────────
func _place() -> void:
	if level.is_empty():
		return
	var across := Vector2(level["cols"], level["rows"])
	_side = clampf(minf(size.x / across.x, size.y / across.y), 12.0 if small else LEAST_SIDE, MOST_SIDE)
	_origin = (size - across * _side) * 0.5
	var u := Vector2.ONE * maxf(TOUCH, _side)
	for i in isles.size():
		isles[i].size = u
		isles[i].position = point(i) - u * 0.5
	queue_redraw()


func point(island: int) -> Vector2:
	var spot: Array = level["nodes"][island]
	return _origin + (Vector2(spot[1], spot[0]) + Vector2(0.5, 0.5)) * _side


## The radius of the disc that carries the number.
func disc() -> float:
	return clampf(_side * (0.3 if _close else 0.4), 7.0 if small else 14.0, 27.0)


func number_px() -> int:
	return maxi(16, roundi(disc() * 1.22)) if not small else 12


## The middle of the board in screen coordinates, for the celebration.
func middle() -> Vector2:
	return global_position + size * 0.5


# ── drawing ─────────────────────────────────────────────────────────────────
func _draw() -> void:
	if level.is_empty():
		return
	var r := disc()
	var wide := clampf(_side * 0.82 / r, 1.75, 2.05)  # big islands on small boards keep off the text
	for layer in [[wide if r < 24.0 else 1.75, P.SHOAL], [1.5, P.SHALLOW]]:
		for i in isles.size():
			Icons.blob(self, Icons.shore(point(i), r * layer[0], i * 7 + 3, 0.16), layer[1])
	for i in isles.size():
		Icons.ring(self, Icons.shore(point(i), r * 1.38, i * 7 + 3, 0.1), Color(P.FOAM, 0.75), maxf(1.2, r * 0.07))
	_draw_hint_water(r)
	for e in entries.size():
		_draw_pair(e, r)
	_draw_pull(r)
	_draw_walkers(r)
	for i in isles.size():
		_draw_isle(i, r)


func _draw_pair(e: int, r: float) -> void:
	var a := point(level["edges"][e][0])
	var b := point(level["edges"][e][1])
	var along := (b - a).normalized()
	var planks := _planks[e]
	if planks > 0.0:
		_draw_bridges(a, b, planks, r)
	elif show_dots and not solved and _room[e] > 0:
		Icons.dots(self, a + along * r * 1.3, b - along * r * 1.3, P.CREAM if Display.high_contrast else P.MUTED, 1.5 if r < 18 else 2.0, 7.0 if r < 18 else 9.0)
	var value := int(entries[e])
	if value >= Rules.CLOSED and not solved:
		Icons.buoy(self, a.lerp(b, 0.5), maxf(8.0, r * 0.62), Rules.LIMIT[value])


## One bridge in the middle; on the way to the second it splits in two, side by side.
func _draw_bridges(a: Vector2, b: Vector2, planks: float, r: float) -> void:
	var width := r * 0.42
	if planks <= 1.0:
		Icons.bridge(self, a, b, width, planks)
		return
	var apart := (b - a).normalized().orthogonal() * r * 0.44 * (planks - 1.0)
	for way in [-1.0, 1.0]:
		Icons.bridge(self, a + apart * way, b + apart * way, lerpf(width, r * 0.34, planks - 1.0))


func _draw_isle(i: int, r: float) -> void:
	var c := point(i)
	var t := _green[i]
	Icons.isle(self, c, r, i * 7 + 3, t * (1.0 + 0.5 * sin(t * PI) * 0.4))
	var over: bool = _states[i] == "over"
	if over:
		for k in 10:
			draw_arc(c, r * 1.32, TAU * k / 10.0, TAU * (k + 0.55) / 10.0, 6, P.INK, 6.0, true)
			draw_arc(c, r * 1.32, TAU * k / 10.0, TAU * (k + 0.55) / 10.0, 6, P.WARN, 3.5, true)
	if i == selected or hint_area.has(i):
		draw_arc(c, r * 1.34, 0.0, TAU, 40, P.INK, 6.0, true)
		draw_arc(c, r * 1.34, 0.0, TAU, 40, P.CREAM, 3.5, true)
	if font == null:
		return
	var px := number_px()
	var text := str(level["clues"][i])
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var down := (font.get_ascent(px) - font.get_descent(px)) * 0.5
	draw_string(font, c + Vector2(-width * 0.5, down), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, P.CREAM if t > 0.5 else P.INK)


## The water between two islands that the hint means.
func _draw_hint_water(r: float) -> void:
	for e in hint_cells:
		var a := point(level["edges"][e][0])
		var b := point(level["edges"][e][1])
		draw_line(a, b, P.INK, r * 1.5 + 5.0, true)
		draw_line(a, b, P.CREAM, r * 1.5, true)
		draw_line(a, b, P.SHOAL, r * 1.5 - 7.0, true)


## The bridge under the finger, or the one the pointer of board 1 suggests.
func _draw_pull(r: float) -> void:
	var edge := _pull
	var from := _from
	var share := 1.0
	if edge < 0 and coach_edge >= 0:
		edge = coach_edge
		from = level["edges"][edge][0]
		share = 1.0 if still else clampf(fmod(_time, 1.7) / 0.9, 0.05, 1.0)
	if edge < 0:
		return
	var a := point(from)
	var b := point(Rules.other_end(level, edge, from))
	if _pull >= 0:
		draw_line(a, b, Color(P.CREAM, 0.85), r * 0.8, true)
		return
	var tip := a.lerp(b, share)
	draw_line(a, tip, Color(P.CREAM, 0.8), r * 0.5, true)
	draw_circle(tip, r * 0.62, P.INK, true, -1.0, true)
	draw_circle(tip, r * 0.5, P.CREAM, true, -1.0, true)


func _draw_walkers(r: float) -> void:
	if not solved:
		return
	var gap := _walk_gap()
	for k in _walkers.size():
		var w: Dictionary = _walkers[k]
		var t := clampf((_walk - w["at"] * gap) / WALK_S, 0.0, 1.0)
		if t <= 0.0:
			continue
		var pair: Array = level["edges"][w["edge"]]
		var a := point(pair[1] if w["back"] else pair[0])
		var b := point(pair[0] if w["back"] else pair[1])
		var shift := Vector2.ZERO
		if Rules.BUILT[int(entries[w["edge"]])] == 2:
			shift = (b - a).normalized().orthogonal() * r * 0.44
		var share: float = w["stop"] * (1.0 - (1.0 - t) * (1.0 - t))
		var room := r * 1.5 / maxf(1.0, a.distance_to(b))  # nobody stands under an island
		Icons.parasol(self, a.lerp(b, clampf(share, minf(room, 0.5) * t, 1.0 - room)) + shift, maxf(5.0, r * 0.5), P.PARASOLS[k % 4], k + t * 2.0)
