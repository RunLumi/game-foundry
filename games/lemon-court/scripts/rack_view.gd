extends Control
## The player's own tiles in two or three rows. Tap to choose, drag a tile out upwards, push the rack
## sideways when there are more tiles than fit.

const TileArt = preload("res://scripts/tile_art.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Display = preload("res://scripts/kit/display.gd")

signal picked(id: int)
signal lifted(id: int, at: Vector2)
signal carried(at: Vector2)
signal dropped(at: Vector2)
signal emptied()  # a tap beside the tiles

const GAP := 4.0
const PAD := 7.0
const SLIP := 9.0

var pal: Dictionary = {}
var font: Font
var ids: Array = []
var chosen: Array = []
var hinted: Array = []
var held: Array = []
var newest := -1
var active := true
var rows := 2
var offset := 0.0

var _from := Vector2.ZERO
var _press := -1
var _down := false
var _moving := 0


func _init() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP


static func tile_size() -> Vector2:
	return Vector2(51, 65) if Display.large_text else Vector2(45, 57)


static func height_for(row_count: int) -> float:
	return row_count * (tile_size().y + GAP) - GAP + 2.0 * PAD


static func columns_for(width: float) -> int:
	return int((width - 2.0 * PAD + GAP) / (tile_size().x + GAP))


func columns() -> int:
	return maxi(columns_for(size.x), ceili(ids.size() / float(rows)))


func content() -> float:
	return columns() * (tile_size().x + GAP) - GAP + 2.0 * PAD


func fill(list: Array) -> void:
	ids = list
	_scroll(0.0)


func rect_of(i: int) -> Rect2:
	var t := tile_size()
	var cols := columns()
	var side := maxf(0.0, (size.x - content()) / 2.0)
	return Rect2(Vector2(side + PAD - offset + (i % cols) * (t.x + GAP), PAD + (i / cols) * (t.y + GAP)), t)


func spot(id: int) -> Rect2:
	var r := rect_of(ids.find(id))
	return Rect2(r.position + global_position, r.size)


func tile_at(at: Vector2) -> int:
	for i in ids.size():
		if rect_of(i).grow(GAP / 2.0).has_point(at - global_position):
			return ids[i]
	return -1


## Pushes the rack so that a tile can be seen.
func bring_into_view(id: int) -> void:
	var i := ids.find(id)
	if i >= 0:
		var r := rect_of(i)
		_scroll(r.end.x + PAD - size.x if r.end.x + PAD > size.x else minf(0.0, r.position.x - PAD))


func _scroll(by: float) -> void:
	offset = clampf(offset + by, 0.0, maxf(0.0, content() - size.x))
	queue_redraw()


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
					if _press >= 0:
						picked.emit(_press)
					else:
						emptied.emit()
				_moving = 0
		elif e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_scroll(-40.0 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 40.0)
	elif e is InputEventMouseMotion and _down:
		var way: Vector2 = e.global_position - _from
		if _moving == 0 and way.length() > SLIP:
			var pushes := content() > size.x + 1.0 and absf(way.x) > absf(way.y)
			_moving = 1 if pushes or _press < 0 or not active else 2
			if _moving == 2:
				lifted.emit(_press, e.global_position)
		if _moving == 2:
			carried.emit(e.global_position)
		elif _moving == 1:
			_scroll(-e.relative.x)


func _draw() -> void:
	if pal.is_empty() or font == null:
		return
	draw_style_box(Look.box(pal["panel"], 12, pal["guide"], 1), Rect2(Vector2.ZERO, size))
	for i in ids.size():
		var id: int = ids[i]
		if id in held:
			continue
		var r := rect_of(i)
		if r.end.x < 0.0 or r.position.x > size.x:
			continue
		var ring := Color.TRANSPARENT
		if id in chosen:
			r.position.y -= 5.0
			ring = pal["mark"]
		elif id in hinted:
			ring = pal["lemon"].darkened(0.25) if pal["ground"].get_luminance() > 0.4 else pal["lemon"]
		elif id == newest:
			ring = pal["main"]
		TileArt.draw(self, r, id, font, ring)
	for right in [false, true]:  # more tiles that way
		if (offset > 1.0 and not right) or (right and offset < content() - size.x - 1.0):
			var x := size.x - 9.0 if right else 9.0
			var s := 5.0 if right else -5.0
			draw_circle(Vector2(x, size.y / 2.0), 9.0, pal["main"])
			draw_polyline(PackedVector2Array([Vector2(x - s * 0.5, size.y / 2.0 - 5), Vector2(x + s * 0.5, size.y / 2.0), Vector2(x - s * 0.5, size.y / 2.0 + 5)]), pal["on_main"], 2.0, true)
