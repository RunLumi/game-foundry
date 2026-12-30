extends RefCounted
## The grid of squares. Cells are persistent Buttons laid out by hand inside `root`, so they can
## animate; they are rebuilt only when the board size changes. Cells are never smaller than 44 px
## at phone widths of 372 pt and up (see DESIGN.md for the limit below that). The two large boards
## do not fit a phone: their squares keep finger size and the board moves inside board_view.gd.

const R = preload("res://scripts/rules.gd")
const Pal = preload("res://scripts/palette.gd")
const Cell = preload("res://scripts/cell.gd")
const View = preload("res://scripts/board_view.gd")
const Display = preload("res://scripts/kit/display.gd")
const I18n = preload("res://scripts/i18n.gd")

const PAD := 3.0
const MIN_CELL := 38.0
const MAX_CELL := 66.0
const TOUCH := 44.0
const TOUCH_LARGE := 54.0      # squares of a large board with Larger text on
const ZOOM_MIN := 34.0
const ZOOM_MAX := 76.0
const WINDOW_MIN := 240.0      # least height of the window onto a large board

var host = null
var root: View = null
var frame: Panel = null
var cells: Array = []
var cols := 0
var rows := 0
var cs := TOUCH
var large := false             # may be larger than its window
var map_on := false            # the whole board as a map; a tap goes to that place
var zoom := 0.0                # the player's own size for squares, 0 until they pinch
var start_at := -1             # the square to begin at once the window has its size, -1 for the middle
var _window := Vector2.ZERO    # the window the board was last laid out for
var _before_map := Vector2.ZERO
var _origin := Vector2.ZERO    # the first square, inside the field
var _large_text := false
var _drawn := {}               # what each square shows, so only changed ones are written


func _init(h) -> void:
	host = h


func make_root() -> Control:
	root = View.new()
	root.board = self
	root.blocked = func() -> bool: return host.sheets != null and host.sheet_layer != null and host.sheets.is_open()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame = Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Pal.DUG
	sb.border_color = Pal.DUG_EDGE
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(14)
	sb.shadow_color = Pal.SHADOW
	sb.shadow_size = 10
	sb.shadow_offset = Vector2(0, 4)
	sb.anti_aliasing = true
	frame.add_theme_stylebox_override("panel", sb)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.field.add_child(frame)
	root.resized.connect(layout)
	return root


func rebuild(w: int, h: int) -> void:
	for c in cells:
		root.field.remove_child(c)
		c.queue_free()
	cells.clear()
	_drawn = {}
	cols = w
	rows = h
	large = w * h > 100
	map_on = false
	root.clip_contents = large
	for i in w * h:
		var c := Cell.new()
		c.setup(host.f_num)
		c.tapped.connect(host.tap_cell.bind(i))
		c.held.connect(host.hold_cell.bind(i))
		c.focus_entered.connect(_on_focus.bind(i))
		root.field.add_child(c)
		cells.append(c)
	root.custom_minimum_size.y = WINDOW_MIN if large else rows * TOUCH + PAD * 2.0
	_window = Vector2.ZERO
	root.halt()
	layout()


func layout() -> void:
	if cols == 0 or root == null:
		return
	if large:
		_layout_large()
		host.on_board_laid_out()
		return
	var aw := root.size.x - PAD * 2.0
	var ah := root.size.y - PAD * 2.0
	cs = clampf(floorf(minf(aw / cols, ah / rows)), MIN_CELL, MAX_CELL)
	root.field.size = root.size
	root.field.position = Vector2.ZERO
	_origin = Vector2(floorf((root.size.x - cs * cols) / 2.0), floorf(maxf(PAD, (root.size.y - cs * rows) / 2.0)))
	_put_cells()


func _put_cells() -> void:
	frame.position = _origin - Vector2(PAD, PAD)
	frame.size = Vector2(cs * cols + PAD * 2.0, cs * rows + PAD * 2.0)
	for i in cells.size():
		var c: Control = cells[i]
		c.custom_minimum_size = Vector2(cs, cs)
		c.position = _origin + Vector2((i % cols) * cs, (i / cols) * cs)
		c.size = Vector2(cs, cs)
	root.edges.queue_redraw()


## Squares keep finger size, or grow to fill a window the whole board fits in (a tablet). What was
## in the middle of the window stays there.
func _layout_large() -> void:
	_large_text = Display.large_text
	if root.size.x <= 0.0 or root.size.y <= 0.0:
		return
	var known := _window != Vector2.ZERO
	var middle: Vector2 = (_window / 2.0 - root.field.position) / root.field.size if known else Vector2(0.5, 0.5)
	_window = root.size
	var fit := _whole_px()
	if map_on:
		cs = fit
	elif fit >= TOUCH:
		cs = clampf(maxf(floorf(fit), zoom), TOUCH, ZOOM_MAX)
	else:
		cs = zoom if zoom > 0.0 else (TOUCH_LARGE if Display.large_text else TOUCH)
	_origin = Vector2(PAD, PAD)
	root.field.size = Vector2(cs * cols, cs * rows) + _origin * 2.0
	_put_cells()
	root.place(root.size / 2.0 - middle * root.field.size)
	if not known and start_at >= 0:
		root.place(root.size / 2.0 - _centre(start_at))


## The size of a square when the whole board is in the window.
func _whole_px() -> float:
	return maxf(4.0, minf((root.size.x - PAD * 2.0) / cols, (root.size.y - PAD * 2.0) / rows))


## Larger text also means larger squares on a large board.
func follow_text_size() -> void:
	if large and _large_text != Display.large_text:
		layout()


## Whether the board is larger than its window, so that the map is of use.
func needs_map() -> bool:
	return large and (map_on or root.can_move())


func show_map(on: bool) -> void:
	if not large or map_on == on:
		return
	root.halt()
	if on:
		_before_map = root.field.position
	map_on = on
	layout()
	if not on:
		root.place(_before_map)


## Where a board begins: at square `i`, or in the middle.
func home(i: int = -1) -> void:
	start_at = i
	map_on = false
	root.halt()
	_window = Vector2.ZERO
	layout()


## Leaves the map with square `i` in the middle of the window.
func go_to(i: int) -> void:
	show_map(false)
	root.halt()
	root.place(root.size / 2.0 - _centre(i))


func _centre(i: int) -> Vector2:
	return _origin + Vector2(i % cols + 0.5, i / cols + 0.5) * cs


## Moves the board just enough to show square `i` and its neighbours.
func bring_into_view(i: int) -> void:
	if large and not map_on and i >= 0 and i < cells.size():
		root.show_rect(Rect2(_centre(i) - Vector2(cs, cs) / 2.0, Vector2(cs, cs)), cs)


## Pinch: `factor` around the point `at` of the window. Not on the map, and not on a board that fits.
func zoom_by(factor: float, at: Vector2) -> void:
	if not large or map_on or is_nan(factor):
		return
	var px := clampf(cs * clampf(factor, 0.5, 2.0), ZOOM_MIN, ZOOM_MAX)
	if absf(px - cs) < 0.05:
		return
	var under := (at - root.field.position - _origin) / cs
	zoom = px
	layout()
	root.place(at - _origin - under * cs)


## The player's size for the squares is kept from now on.
func pinch_done() -> void:
	host.persist()


## The finger moves the board: the square it started on takes no tap.
func cancel_press() -> void:
	host.on_board_moved()
	for c in cells:
		if c.is_pressed() or c.hold_progress() > 0.0:
			c.cancel_press()


## With arrow keys or a switch the focus can leave the window; the board follows it. Never for a
## finger: the square would move away under it.
func _on_focus(i: int) -> void:
	if large and not root.is_pressed():
		bring_into_view(i)


## The squares of `list` that can be seen now. Moving hundreds that cannot be seen costs time.
func in_view(list: Array) -> Array:
	if not large:
		return list
	var window := Rect2(Vector2.ZERO, root.size)
	return list.filter(func(i: int) -> bool:
		return window.intersects(Rect2(root.field.position + cells[i].position, cells[i].size)))


func cell(i: int) -> Control:
	return cells[i] if i >= 0 and i < cells.size() else null


## Distance rank for reveal animations: how far each square is from `origin` on the grid.
func by_distance(list: Array, origin: int) -> Array:
	var ox := origin % cols
	var oy := origin / cols
	var out := list.duplicate()
	out.sort_custom(func(a: int, b: int) -> bool:
		var da := maxi(absi(a % cols - ox), absi(a / cols - oy))
		var db := maxi(absi(b % cols - ox), absi(b / cols - oy))
		return da < db if da != db else a < b)
	return out


func kind_of(st: Dictionary, i: int, cnt: Array, mine_at: Dictionary) -> String:
	var v: int = st["cells"][i]
	var lost: bool = st["phase"] == "lost"
	var mine := mine_at.has(i)
	if v == R.OPEN:
		if mine:
			return "boom"
		return "num" if int(cnt[i]) > 0 else "open"
	if v == R.FLAG:
		return ("wrong" if not mine else "flag") if lost else "flag"
	return "mine" if lost and mine else "hidden"


func describe(kind: String, n: int, i: int) -> String:
	var row := i / cols + 1
	var col := i % cols + 1
	match kind:
		"hidden":
			return I18n.t("Row %d, column %d, hidden square") % [row, col]
		"flag":
			return I18n.t("Row %d, column %d, flag") % [row, col]
		"num":
			if n == 1:
				return I18n.t("Row %d, column %d, 1 mine nearby") % [row, col]
			return I18n.t("Row %d, column %d, %d mines nearby") % [row, col, n]
		"open":
			return I18n.t("Row %d, column %d, empty, no mines nearby") % [row, col]
		"mine":
			return I18n.t("Row %d, column %d, mine") % [row, col]
		"cleared":
			return I18n.t("Row %d, column %d, mine, cleared") % [row, col]
		"boom":
			return I18n.t("Row %d, column %d, mine you dug") % [row, col]
	return I18n.t("Row %d, column %d, flag on a square with no mine") % [row, col]


func update(st: Dictionary, hint_cell: int, anchors: Array) -> void:
	if cells.size() != R.size(st):
		return
	# On a board that moves, a hold that would dig waits for the finger to lift: it may yet drag.
	var wait: bool = host.flag_mode and large and root.can_move()
	var cnt := R.counts(st)
	var words := TranslationServer.get_locale()
	var mine_at := {}
	for m in st["mines"]:
		mine_at[m] = true
	for i in cells.size():
		var c: Control = cells[i]
		c.hold_on_release = wait
		var k := kind_of(st, i, cnt, mine_at)
		var n: int = maxi(0, int(cnt[i]))
		# A mine on a won board is a cleared mine: it blooms (state-derived, so a new board clears it).
		var bloomed: bool = st["phase"] == "won" and mine_at.has(i)
		var shown := [k, n, i == hint_cell, anchors.has(i), bloomed, Display.high_contrast, words]
		if _drawn.get(i) == shown:
			continue
		_drawn[i] = shown
		c.kind = k
		c.num = n if k == "num" else 0
		c.lit = i == hint_cell
		c.clue = anchors.has(i)
		c.high_contrast = Display.high_contrast
		c.bloom = bloomed
		c.accessibility_name = describe("cleared" if bloomed else k, n, i)
		c.tooltip_text = ""
