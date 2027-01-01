extends RefCounted
## All boards: six sizes with thirty boards each. Every board is open from the start. A board that is done shows
## a tick, and a small screen when the hint stood none up.

const Boards = preload("res://scripts/boards.gd")
const Art = preload("res://scripts/art.gd")
const Display = preload("res://scripts/kit/display.gd")
const Screen = preload("res://scripts/screen.gd")
const I18n = preload("res://scripts/i18n.gd")

var sheets = null


func _init(s) -> void:
	sheets = s


func open(part: int = -1) -> void:
	var host = sheets.host
	if part < 0:
		part = Boards.part_of(host.index)
	var v: VBoxContainer = sheets._sheet("BoardsSheet", host.boards_btn)
	sheets.heading(v, "All boards", 24)
	var parts: GridContainer = sheets.pairs(v)
	parts.columns = 1 if Display.large_text else 2
	for p in Boards.PARTS.size():
		var size_of: Dictionary = Boards.all()[p * Boards.EACH]
		var line := "%s %d×%d" % [I18n.t(Boards.PARTS[p]), size_of["w"], size_of["h"]]
		var b: Button = sheets.button(parts, ("%s  %d / %d" if Display.large_text else "%s\n%d / %d") % [line, _done_in(p), Boards.EACH], func() -> void: open(p), p == part)
		b.name = "Part_%d" % p
		b.accessibility_name = "%s, %d / %d" % [line, _done_in(p), Boards.EACH]
		if p == part:
			b.accessibility_name = I18n.t("%s, selected") % b.accessibility_name
	sheets.heading(v, Boards.PARTS[part])
	var grid := GridContainer.new()
	grid.name = "BoardGrid"
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	grid.layout_direction = Control.LAYOUT_DIRECTION_LTR
	v.add_child(grid)
	for k in Boards.EACH:
		_board(grid, part * Boards.EACH + k)
	sheets.text(v, I18n.t("Check mark: done. Small screen: done without a screen from the hint."), 16)
	var close: Button = sheets.button(v, I18n.t("Close"), sheets.close_and_return, true)
	close.name = "CloseButton"
	var here := grid.find_child("Board_%d" % host.index, false, false)
	sheets.focus_later(here if here != null else v.find_child("Part_%d" % part, true, false), true)


func _done_in(part: int) -> int:
	return range(Boards.EACH).filter(func(k: int) -> bool: return sheets.host.data["done"].has(str(part * Boards.EACH + k))).size()


func _board(grid: Control, i: int) -> void:
	var host = sheets.host
	var how: int = int(host.data["done"].get(str(i), 0))
	var n := str(Boards.number(i))
	var b: Button = Screen.button(host, n, n, 46)
	b.name = "Board_%d" % i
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
		host.open_board(i))
	grid.add_child(b)


func _mark(b: Button, how: int, ink: Color) -> void:
	var c := Vector2(b.size.x - 13, 13)
	if how == 2:
		Art.screen(b, Rect2(c - Vector2(8, 8), Vector2(16, 16)), sheets.pal["screen"], sheets.pal["lattice"])
	else:
		b.draw_polyline(PackedVector2Array([c + Vector2(-5, 0), c + Vector2(-1, 4), c + Vector2(6, -5)]), ink, 2.2, true)
