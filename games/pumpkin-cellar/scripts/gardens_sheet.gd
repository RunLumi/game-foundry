extends RefCounted
## The farm: six parts with thirty gardens each. Every garden is open from the start. A garden that is done shows a
## tick, and a little pumpkin when it was done without the hint.

const Gardens = preload("res://scripts/gardens.gd")
const Screen = preload("res://scripts/screen.gd")
const I18n = preload("res://scripts/i18n.gd")

var sheets = null


func _init(s) -> void:
	sheets = s


func open(part: int = -1) -> void:
	var host = sheets.host
	if part < 0:
		part = Gardens.part_of(host.index)
	var v: VBoxContainer = sheets._sheet("GardensSheet", host.gardens_btn)
	sheets.heading(v, "All gardens", 24)
	for p in Gardens.PARTS.size():  # one below the other: the names are long in many languages
		var b: Button = sheets.button(v, "%s  %d / %d" % [I18n.t(Gardens.PARTS[p]), _done_in(p), Gardens.EACH], func() -> void: open(p), p == part)
		b.custom_minimum_size.y = 46
		b.name = "Part_%d" % p
		b.accessibility_name = "%s, %d / %d" % [I18n.t(Gardens.PARTS[p]), _done_in(p), Gardens.EACH]
		if p == part:
			b.accessibility_name = I18n.t("%s, selected") % b.accessibility_name
	sheets.heading(v, Gardens.PARTS[part])
	var grid := GridContainer.new()
	grid.name = "GardenGrid"
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	grid.layout_direction = Control.LAYOUT_DIRECTION_LTR
	v.add_child(grid)
	for k in Gardens.EACH:
		_garden(grid, part * Gardens.EACH + k)
	sheets.text(v, I18n.t("Check mark: done. Small pumpkin: done without the hint."), 16)
	var close: Button = sheets.button(v, I18n.t("Close"), sheets.close_and_return, true)
	close.name = "CloseButton"
	var here := grid.find_child("Garden_%d" % host.index, false, false)
	sheets.focus_later(here if here != null else v.find_child("Part_%d" % part, true, false), true)


func _done_in(part: int) -> int:
	return range(Gardens.EACH).filter(func(k: int) -> bool: return sheets.host.data["done"].has(str(part * Gardens.EACH + k))).size()


func _garden(grid: Control, i: int) -> void:
	var host = sheets.host
	var how: int = int(host.data["done"].get(str(i), 0))
	var n := str(Gardens.number(i))
	var b: Button = Screen.button(host, n, n, 46)
	b.name = "Garden_%d" % i
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Screen.dress(host, b, i == host.index)
	if how > 0:
		b.accessibility_name = n + ", " + (I18n.t("done alone") if how == 2 else I18n.t("done"))
		b.draw.connect(_mark.bind(b, how, sheets.pal["on_main"] if i == host.index else sheets.pal["ink"]))
	if i == host.index:
		b.draw.connect(func() -> void: b.draw_rect(Rect2(Vector2(5, 5), b.size - Vector2(10, 13)), sheets.pal["on_main"], false, 2.0))  # not by color alone
		b.accessibility_name = I18n.t("%s, selected") % b.accessibility_name
	b.pressed.connect(func() -> void:
		host.motion.press(b)
		sheets.close_sheets()
		host.open_garden(i))
	grid.add_child(b)


func _mark(b: Button, how: int, ink: Color) -> void:
	var c := Vector2(b.size.x - 13, 13)
	if how == 2:
		for x in [-3.6, 3.6, 0.0]:
			b.draw_set_transform(c + Vector2(x, 1), 0.0, Vector2(0.72, 1.0))
			b.draw_circle(Vector2.ZERO, 6.4, ink, true, -1.0, true)
			b.draw_circle(Vector2.ZERO, 5.0, Color("#F58A1F"), true, -1.0, true)
		b.draw_set_transform(Vector2.ZERO)
		b.draw_line(c + Vector2(0, -5), c + Vector2(2, -9), ink, 2.6, true)
	else:
		b.draw_polyline(PackedVector2Array([c + Vector2(-5, 0), c + Vector2(-1, 4), c + Vector2(6, -5)]), ink, 2.2, true)
