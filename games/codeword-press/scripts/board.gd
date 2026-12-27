extends Control
## The puzzle on the page: places the squares of a grid or of a saying in the room there is.

const R = preload("res://scripts/rules.gd")
const Cell = preload("res://scripts/cell.gd")
const I18n = preload("res://scripts/i18n.gd")
const GAP := 1.5
const MAX_CELL := 64.0
const TEXT_CELL := Vector2(50, 66)

signal tapped(square: int)

var f_letter: Font
var f_num: Font
var puzzle: Dictionary = {}
var cells: Array = []  # one per square; null where the puzzle has none


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout_direction = Control.LAYOUT_DIRECTION_LTR  # English words never mirror
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	resized.connect(place)



func open(p: Dictionary, as_text: bool) -> void:
	puzzle = p.merged({"text": as_text})
	for c in get_children():
		remove_child(c)
		c.queue_free()
	cells.clear()
	for q in p["codes"].size():
		var code: int = p["codes"][q]
		if code <= 0:
			cells.append(null)
			continue
		var c := Cell.new()
		c.code = code
		c.in_text = as_text
		c.f_letter = f_letter
		c.f_num = f_num
		c.pressed.connect(func() -> void: tapped.emit(q))
		add_child(c)
		cells.append(c)
	place()


func live() -> Array:
	return cells.filter(func(c: Variant) -> bool: return c != null)


func place() -> void:
	if puzzle.is_empty() or size.x <= 0.0:
		return
	var w: int = R.width(puzzle)
	var rows: int = puzzle["codes"].size() / w
	var fit := Vector2((size.x - GAP * (w - 1)) / w, (size.y - GAP * (rows - 1)) / rows)
	var cell := fit.min(TEXT_CELL)
	if not puzzle["text"]:
		cell = Vector2.ONE * minf(MAX_CELL if w > 5 else 84.0, minf(fit.x, fit.y))
	var whole := Vector2(cell.x * w + GAP * (w - 1), cell.y * rows + GAP * (rows - 1))
	var at := Vector2((size.x - whole.x) / 2.0, (size.y - whole.y) / 2.0)
	for q in cells.size():
		if cells[q] != null:
			var c: Control = cells[q]
			c.position = at + Vector2((q % w) * (cell.x + GAP), (q / w) * (cell.y + GAP))
			c.size = cell


func paint(a: Array, selected: int, lit_slot: int) -> void:
	var lit: Array = R.slots(puzzle)[lit_slot] if lit_slot >= 0 else []
	var w: int = R.width(puzzle)
	for q in cells.size():
		var c: Cell = cells[q]
		if c == null:
			continue
		c.paint(a[c.code], puzzle["givens"].has(c.code), c.code == selected, lit.has(q))
		var parts := [I18n.t("Number %d") % c.code, a[c.code] if a[c.code] != "" else I18n.t("empty"),
			I18n.t("row %d, square %d") % [q / w + 1, q % w + 1]]
		if c.given:
			parts.append(I18n.t("given"))
		if c.on:
			parts.append(I18n.t("chosen"))
		c.accessibility_name = ", ".join(parts)


## Squares that carry a number, in reading order.
func with_code(code: int) -> Array:
	return live().filter(func(c: Cell) -> bool: return c.code == code)


func slot_cells(k: int) -> Array:
	return R.slots(puzzle)[k].map(func(q: int) -> Control: return cells[q])
