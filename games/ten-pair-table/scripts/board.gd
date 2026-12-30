extends RefCounted
## Ten Pair Table board: the tile grid inside a scrolling well. Rows grow as you add rows, so
## the well scrolls vertically while the buttons below stay put. Positions come from the well
## width, so the same code fits a phone, a tablet and a landscape window. The host owns all
## state; this only places tiles and marks.

const R = preload("res://scripts/rules.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Tile = preload("res://scripts/tile.gd")
const Sight = preload("res://scripts/sight.gd")

const GLIDE_S := 0.18
const PAD_Y := 8.0
const MAX_PITCH := 60.0

var host = null
var root: Control = null
var scroll: ScrollContainer = null
var content: Control = null
var slots: Control = null
var lines: Control = null
var tiles: Array = []
var pitch := 46.0
var cell_h := 52.0
var x0 := 0.0
var snap := true


class _Slots extends Control:
	var cells: Array = []
	var board = null

	func _draw() -> void:
		if board == null:
			return
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0, 0, 0, 0)
		sb.border_color = Color(board.host.EDGE, 0.55)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(9)
		sb.anti_aliasing = true
		for i in cells.size():
			if cells[i] == 0:
				var p: Vector2 = board.cell_pos(i)
				draw_style_box(sb, Rect2(p, Vector2(board.pitch, board.cell_h)).grow(-Tile.INSET - 1.0))
		# Room to grow: faint empty places below the last row, so a short board does not look broken.
		var faint := StyleBoxFlat.new()
		faint.bg_color = Color(board.host.ON_PAGE, 0.045)
		faint.set_corner_radius_all(9)
		faint.anti_aliasing = true
		var first := int(ceil(cells.size() / float(R.COLS))) * R.COLS
		var total := int(ceil((size.y - board.PAD_Y) / board.cell_h)) * R.COLS
		for i in range(first, total):
			var p2: Vector2 = board.cell_pos(i)
			draw_style_box(faint, Rect2(p2, Vector2(board.pitch, board.cell_h)).grow(-Tile.INSET - 1.0))


## Lines of sight, drawn over the tiles: a dashed line joins the hinted pair along its real
## path, and a solid line runs from the first tile to the one in the way of a refused pair.
class _Lines extends Control:
	const TRIM := 0.40  # of a cell, so a line never crosses a digit
	var board = null

	func _draw() -> void:
		if board == null:
			return
		var h = board.host
		var cells: Array = h.st["cells"]
		if h.hint_a >= 0 and h.hint_b >= 0:
			for seg in board.sight_lines(cells, h.hint_a, h.hint_b, TRIM):
				draw_line(seg[0], seg[1], Color(h.PAGE_DEEP, 0.85), 8.0, true)
				draw_dashed_line(seg[0], seg[1], h.ON_PAGE, 4.0, 8.0)
		if h.blocked_from >= 0 and not h.blocked.is_empty():
			var a: Vector2 = board.centre(h.blocked_from)
			var b: Vector2 = board.centre(h.blocked[0])
			var step: Vector2 = (b - a).normalized() * board.pitch * TRIM
			if a.distance_to(b) > step.length() * 2.0 + 2.0:
				draw_line(a + step, b - step, Color(h.PAGE_DEEP, 0.85), 8.0, true)
				draw_line(a + step, b - step, h.SAFFRON, 4.0, true)


func _init(h) -> void:
	host = h


func build() -> void:
	root.layout_direction = Control.LAYOUT_DIRECTION_LTR  # digits read left to right in every language
	var well := Panel.new()
	well.add_theme_stylebox_override("panel", Look.box(Color(host.PAGE_DEEP, 0.62), 0, Color(host.EDGE, 0.7), 1))
	well.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	well.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(well)
	scroll = ScrollContainer.new()
	scroll.name = "GridScroll"
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	var vb := scroll.get_v_scroll_bar()
	vb.add_theme_stylebox_override("scroll", Look.box(Color(0, 0, 0, 0), 0, Color(0, 0, 0, 0), 0, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(1, 0, 1, 0)))
	vb.add_theme_stylebox_override("grabber", Look.box(Color(host.SAFFRON, 0.75), 3, Color(0, 0, 0, 0), 0, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(1, 0, 1, 0)))
	vb.add_theme_stylebox_override("grabber_highlight", Look.box(host.SAFFRON, 3))
	vb.add_theme_stylebox_override("grabber_pressed", Look.box(host.SAFFRON, 3))
	root.add_child(scroll)
	content = Control.new()
	content.name = "GridContent"
	scroll.add_child(content)
	slots = _Slots.new()
	slots.board = self
	slots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slots.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.add_child(slots)
	lines = _Lines.new()
	lines.board = self
	lines.z_index = 4
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.add_child(lines)


func cell_pos(i: int) -> Vector2:
	return Vector2(x0 + (i % R.COLS) * pitch, PAD_Y + (i / R.COLS) * cell_h)


func centre(i: int) -> Vector2:
	return cell_pos(i) + Vector2(pitch, cell_h) / 2.0


## The line of sight between two tiles in pixels: one stretch, or one per row when it goes
## round the end of a row. `trim` (of a cell) keeps the ends off the tiles' digits.
func sight_lines(cells: Array, a: int, b: int, trim: float) -> Array:
	var out: Array = []
	var path := Sight.path(cells, a, b)
	for k in path.size():
		var p: Vector2 = path[k][0]
		var q: Vector2 = path[k][1]
		var step := (q - p).normalized() * trim
		if k == 0:
			p += step
		if k == path.size() - 1:
			q -= step
		if (path[k][1] - path[k][0]).dot(q - p) > 0.0:
			out.append([_pixel(p), _pixel(q)])
	return out


func _pixel(cell: Vector2) -> Vector2:
	return Vector2(x0 + (cell.x + 0.5) * pitch, PAD_Y + (cell.y + 0.5) * cell_h)


func tile_at(i: int) -> Tile:
	return tiles[i] if i >= 0 and i < tiles.size() else null


func _tile(i: int) -> Tile:
	while tiles.size() <= i:
		var t := Tile.new()
		t.setup(1, host.look)
		var idx := tiles.size()
		t.pressed.connect(func() -> void: host.tap_tile(idx))
		content.add_child(t)
		tiles.append(t)
	return tiles[i]


func _measure() -> void:
	var sbw: float = scroll.get_v_scroll_bar().get_combined_minimum_size().x
	var avail := maxf(100.0, root.size.x - sbw)
	pitch = minf(avail / R.COLS, MAX_PITCH)
	cell_h = maxf(roundf(pitch * 1.12), 50.0)
	x0 = (avail - pitch * R.COLS) / 2.0


## Positions every tile for host.st["cells"]; hidden tiles stand for cleared cells.
func place_all(animate: bool) -> void:
	if root == null or content == null or host.st.is_empty():
		return
	_measure()
	var cells: Array = host.st["cells"]
	var rows := int(ceil(cells.size() / float(R.COLS)))
	var sbw: float = scroll.get_v_scroll_bar().get_combined_minimum_size().x
	content.custom_minimum_size = Vector2(maxf(100.0, root.size.x - sbw), maxf(PAD_Y * 2.0 + rows * cell_h, root.size.y))
	slots.cells = cells
	slots.queue_redraw()
	lines.queue_redraw()
	# The bar shows only when there is something to scroll to; its place is always kept.
	scroll.get_v_scroll_bar().modulate.a = 1.0 if PAD_Y * 2.0 + rows * cell_h > root.size.y else 0.0
	for i in maxi(cells.size(), tiles.size()):
		if i >= cells.size() or cells[i] == 0:
			if i < tiles.size():
				tiles[i].visible = false
				tiles[i].lifted = false
				tiles[i].hinted = false
				tiles[i].in_way = false
			continue
		var t := _tile(i)
		t.visible = true
		t.value = cells[i]
		t.lifted = i == host.sel
		t.hinted = i == host.hint_a or i == host.hint_b
		t.in_way = not host.blocked.is_empty() and i == host.blocked[0]
		t.size = Vector2(pitch, cell_h)
		t.pivot_offset = t.size / 2.0
		t.queue_redraw()
		var target := cell_pos(i)
		if t.has_meta(&"glide") and t.get_meta(&"glide") is Tween:
			(t.get_meta(&"glide") as Tween).kill()
		if animate and not snap and t.position.distance_to(target) > 1.0 and t.is_inside_tree():
			var tw: Tween = host.create_tween()
			t.set_meta(&"glide", tw)
			tw.tween_property(t, "position", target, GLIDE_S).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		else:
			t.position = target
	snap = false


func scroll_to_end() -> void:
	(func() -> void:
		if is_instance_valid(scroll):
			scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)).call_deferred()


func show_tile(i: int) -> void:
	var t := tile_at(i)
	if t != null and t.visible:
		(func() -> void:
			if is_instance_valid(t) and t.is_inside_tree():
				scroll.ensure_control_visible(t)).call_deferred()


## A matched pair lifts, joins with a saffron line along its real path and fades. a and b are the
## old tile indexes; call it before the pair is taken off the board.
func vanish(a: int, b: int) -> void:
	if host.instant or host.reduced_motion or not host.is_inside_tree():
		return
	var ta := tile_at(a)
	var tb := tile_at(b)
	if ta == null or tb == null:
		return
	for seg in sight_lines(host.st["cells"], a, b, 0.0):
		var line := Line2D.new()
		line.width = 5.0
		line.default_color = host.SAFFRON
		line.add_point(seg[0])
		line.add_point(seg[1])
		line.z_index = 5
		content.add_child(line)
		var lt: Tween = host.create_tween()
		lt.tween_property(line, "modulate:a", 0.0, 0.34)
		lt.tween_callback(line.queue_free)
	for src in [ta, tb]:
		var g := Tile.new()
		g.setup(src.value, host.look)
		g.lifted = true
		g.mouse_filter = Control.MOUSE_FILTER_IGNORE
		g.focus_mode = Control.FOCUS_NONE
		g.position = src.position
		g.size = src.size
		g.pivot_offset = src.size / 2.0
		g.z_index = 6
		content.add_child(g)
		var tw: Tween = host.create_tween().set_parallel(true)
		tw.tween_property(g, "scale", Vector2(1.25, 1.25), 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(g, "modulate:a", 0.0, 0.3).set_delay(0.06)
		tw.chain().tween_callback(g.queue_free)
