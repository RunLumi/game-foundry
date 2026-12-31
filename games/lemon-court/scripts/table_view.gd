extends Control
## The table: groups side by side, row under row, as large as fits; when even small tiles do not fit it
## scrolls. Tells main.gd what was tapped or dragged, and where a finger is. Tiles glide to new places.

const Tiles = preload("res://scripts/tiles.gd")
const Groups = preload("res://scripts/groups.gd")
const TileArt = preload("res://scripts/tile_art.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Display = preload("res://scripts/kit/display.gd")

signal tapped(id: int, group: int)  # id -1: no tile there; group -1: bare table
signal lifted(id: int, at: Vector2)
signal carried(at: Vector2)
signal dropped(at: Vector2)

const TALL := 1.25
const GAP := 11.0
const PAD := 10.0
const SLIP := 10.0

var pal: Dictionary = {}
var font: Font
var small: Font
var groups: Array = []
var chosen: Array = []
var fresh := {}  # laid by somebody since the player's last turn
var held: Array = []  # in the air: not drawn here
var bad := {}  # number of a group that is not finished -> true
var invite := ""  # words on the bare table
var still := false  # no gliding
var wide := 40.0
var offset := 0.0
var content := 0.0

var _spots := {}  # tile -> Rect2 where it belongs
var _now := {}  # tile -> Vector2 where it is drawn
var _frames: Array = []  # group -> Rect2
var _from := Vector2.ZERO
var _press := -1
var _down := false
var _moving := 0  # 1 scrolling, 2 carrying


func _init() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	resized.connect(relay)


func show_groups(list: Array) -> void:
	groups = list
	bad = {}
	for i in groups.size():
		if not Groups.is_good(groups[i]):
			bad[i] = true
	relay()


func least() -> float:
	return 40.0 if Display.large_text else 35.0


func relay() -> void:
	if size.x < 60.0:
		return
	wide = 52.0 if Display.large_text else 46.0
	while true:
		content = _lay(wide)
		if content <= size.y or wide - 1.0 < least():
			break
		wide -= 1.0
	offset = clampf(offset, 0.0, maxf(0.0, content - size.y))
	for id in _now.keys():
		if not _spots.has(id):
			_now.erase(id)
	set_process(true)
	queue_redraw()


## Puts the groups in rows; returns how tall they are together.
func _lay(w: float) -> float:
	_spots = {}
	_frames = []
	var room := size.x - 2.0 * PAD
	var rows: Array = [[]]
	var x := 0.0
	for i in groups.size():
		var step := minf(w, room / groups[i].size())
		var need: float = step * groups[i].size()
		if x > 0.0 and x + need > room:
			rows.append([])
			x = 0.0
		rows[-1].append([i, step, need])
		x += need + GAP
	var h := w * TALL
	var y := PAD
	_frames.resize(groups.size())
	for row in rows:
		var sum := -GAP
		for part in row:
			sum += part[2] + GAP
		x = PAD + (room - sum) / 2.0
		for part in row:
			_frames[part[0]] = Rect2(x, y, part[2], h)
			for k in groups[part[0]].size():
				_spots[groups[part[0]][k]] = Rect2(x + k * part[1], y, part[1] - 1.0, h)
			x += part[2] + GAP
		y += h + GAP
	return y - GAP + PAD


## Where a tile that is not here yet comes from (the hand or a player), in global coordinates.
func arrive(id: int, from: Vector2) -> void:
	_now[id] = from - global_position + Vector2(0, offset)


func _process(delta: float) -> void:
	var busy := false
	for id in _spots:
		var goal: Vector2 = _spots[id].position
		var at: Vector2 = _now.get(id, goal)
		if still or at.distance_to(goal) < 0.6:
			_now[id] = goal
		else:
			_now[id] = at.lerp(goal, 1.0 - exp(-14.0 * delta))
			busy = true
	queue_redraw()
	if not busy:
		set_process(false)


func at_rest() -> bool:
	return not is_processing()


## Down so far that the group can be seen.
func bring_into_view(group: int) -> void:
	if group >= 0 and group < _frames.size():
		var f: Rect2 = _frames[group]
		offset = clampf(offset, maxf(0.0, f.end.y + PAD - size.y), maxf(0.0, f.position.y - PAD)) if f.size.y < size.y else f.position.y
		queue_redraw()


func spot(id: int) -> Rect2:
	var r: Rect2 = _spots.get(id, Rect2())
	return Rect2(r.position + global_position - Vector2(0, offset), r.size)


func frame(group: int) -> Rect2:
	var r: Rect2 = _frames[group]
	return Rect2(r.position + global_position - Vector2(0, offset), r.size)


## The group at a point of the screen, with some room round it; -1 for the bare table.
func group_at(at: Vector2) -> int:
	var p := at - global_position + Vector2(0, offset)
	var best := -1
	var near := GAP / 2.0 + 1.0
	for i in _frames.size():
		var f: Rect2 = _frames[i]
		var d := p.distance_to(p.clamp(f.position, f.end))
		if d < near:
			near = d
			best = i
	return best


func tile_at(at: Vector2) -> int:
	var g := group_at(at)
	if g < 0:
		return -1
	var p := at - global_position + Vector2(0, offset)
	var best := -1
	var near := INF
	for id in groups[g]:
		var d := absf(p.x - _spots[id].get_center().x)
		if d < near:
			near = d
			best = id
	return best


func let_go() -> void:
	_down = false
	_moving = 0


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_down = true
				_moving = 0
				_from = e.global_position
				_press = tile_at(e.global_position)
			elif _down:
				_down = false
				if _moving == 2:
					dropped.emit(e.global_position)
				elif _moving == 0:
					tapped.emit(_press, group_at(e.global_position))
				_moving = 0
		elif e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_scroll(-40.0 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 40.0)
	elif e is InputEventMouseMotion and _down:
		if _moving == 0 and e.global_position.distance_to(_from) > SLIP:
			_moving = 2 if _press >= 0 else 1
			if _moving == 2:
				lifted.emit(_press, e.global_position)
		if _moving == 2:
			carried.emit(e.global_position)
		elif _moving == 1:
			_scroll(-e.relative.y)


func _scroll(by: float) -> void:
	offset = clampf(offset + by, 0.0, maxf(0.0, content - size.y))
	queue_redraw()


func _draw() -> void:
	if pal.is_empty() or font == null:
		return
	if groups.is_empty() and invite != "":
		var px := int(round(18 * Display.LARGE_SCALE)) if Display.large_text else 18
		var tall := small.get_multiline_string_size(invite, HORIZONTAL_ALIGNMENT_CENTER, size.x - 80.0, px).y
		var r := Rect2(28, (size.y - tall) / 2.0 - 16.0, size.x - 56.0, tall + 32.0)
		draw_style_box(Look.box(Color(pal["panel"], 0.90), 12, pal["guide"], 1), r)
		draw_multiline_string(small, Vector2(40, r.position.y + 16.0 + small.get_ascent(px)), invite, HORIZONTAL_ALIGNMENT_CENTER, size.x - 80.0, px, -1, pal["ink"])
	draw_set_transform(Vector2(0, -offset))
	for i in groups.size():
		var f: Rect2 = _frames[i]
		if bad.has(i):
			_dashes(f.grow(4.0), pal["mark"])
		var read := Groups.read(groups[i])
		for k in groups[i].size():
			var id: int = groups[i][k]
			if id in held:
				continue
			var s: Rect2 = _spots[id]
			var r := Rect2(_now.get(id, s.position), s.size)
			var ring := Color.TRANSPARENT
			if id in chosen:
				r.position.y -= 5.0
				ring = pal["mark"]
			elif fresh.has(id):
				ring = pal["lemon"]
			TileArt.draw(self, r, id, font, ring, read["as"][k] if Tiles.is_lemon(id) and not read.is_empty() else [])
	draw_set_transform(Vector2.ZERO)
	if content > size.y + 1.0:  # there is more: a bar shows where
		var part := size.y / content
		draw_style_box(Look.box(Color(pal["ink"], 0.45), 2), Rect2(size.x - 6.0, size.y * offset / content, 4.0, size.y * part))


func _dashes(r: Rect2, tint: Color) -> void:
	var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for i in 4:
		draw_dashed_line(corners[i], corners[(i + 1) % 4], tint, 2.5, 7.0)
