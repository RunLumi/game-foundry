extends RefCounted
## The house: six parts with thirty rooms each. Every room is open from the start. A room that is done shows a tick,
## and a sun when no mirror was placed by the hint.

const Rooms = preload("res://scripts/rooms.gd")
const Art = preload("res://scripts/art.gd")
const Palette = preload("res://scripts/palette.gd")
const Display = preload("res://scripts/kit/display.gd")
const Screen = preload("res://scripts/screen.gd")
const I18n = preload("res://scripts/i18n.gd")

var sheets = null


func _init(s) -> void:
	sheets = s


func open(part: int = -1) -> void:
	var host = sheets.host
	if part < 0:
		part = Rooms.part_of(host.index)
	var v: VBoxContainer = sheets._sheet("RoomsSheet", host.rooms_btn)
	sheets.heading(v, "All rooms", 24)
	var parts: GridContainer = sheets.pairs(v)
	parts.columns = 1 if Display.large_text else 2
	for p in Rooms.PARTS.size():
		var b: Button = sheets.button(parts, ("%s  %d / %d" if Display.large_text else "%s\n%d / %d") % [I18n.t(Rooms.PARTS[p]), _done_in(p), Rooms.EACH], func() -> void: open(p), p == part)
		b.name = "Part_%d" % p
		b.accessibility_name = "%s, %d / %d" % [I18n.t(Rooms.PARTS[p]), _done_in(p), Rooms.EACH]
		if p == part:
			b.accessibility_name = I18n.t("%s, selected") % b.accessibility_name
	sheets.heading(v, Rooms.PARTS[part])
	var grid := GridContainer.new()
	grid.name = "RoomGrid"
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	grid.layout_direction = Control.LAYOUT_DIRECTION_LTR
	v.add_child(grid)
	for k in Rooms.EACH:
		_room(grid, part * Rooms.EACH + k)
	sheets.text(v, I18n.t("Check mark: done. Sun: done without a mirror from the hint."), 16)
	var close: Button = sheets.button(v, I18n.t("Close"), sheets.close_and_return, true)
	close.name = "CloseButton"
	var here := grid.find_child("Room_%d" % host.index, false, false)
	sheets.focus_later(here if here != null else v.find_child("Part_%d" % part, true, false), true)


func _done_in(part: int) -> int:
	return range(Rooms.EACH).filter(func(k: int) -> bool: return sheets.host.data["done"].has(str(part * Rooms.EACH + k))).size()


func _room(grid: Control, i: int) -> void:
	var host = sheets.host
	var how: int = int(host.data["done"].get(str(i), 0))
	var n := str(Rooms.number(i))
	var b: Button = Screen.button(host, n, n, 46)
	b.name = "Room_%d" % i
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Screen.dress(host, b, i == host.index)
	if how > 0:
		b.accessibility_name = n + ", " + (I18n.t("done alone") if how == 2 else I18n.t("done"))
		b.draw.connect(_mark.bind(b, how, sheets.pal["on_main"] if i == host.index else sheets.pal["ink"]))
	if i == host.index:
		b.accessibility_name = I18n.t("%s, selected") % b.accessibility_name
	b.pressed.connect(func() -> void:
		host.motion.press(b)
		sheets.close_sheets()
		host.open_room(i))
	grid.add_child(b)


func _mark(b: Button, how: int, ink: Color) -> void:
	var c := Vector2(b.size.x - 13, 13)
	if how == 2:
		for k in 8:
			b.draw_line(c + Vector2.from_angle(TAU * k / 8.0) * 6.5, c + Vector2.from_angle(TAU * k / 8.0) * 9.5, ink, 1.8, true)
		b.draw_circle(c, 5.0, Color("#FFC94D"), true, -1.0, true)
		b.draw_arc(c, 5.0, 0, TAU, 20, ink, 1.5, true)
	else:
		b.draw_polyline(PackedVector2Array([c + Vector2(-5, 0), c + Vector2(-1, 4), c + Vector2(6, -5)]), ink, 2.2, true)
