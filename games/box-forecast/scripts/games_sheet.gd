extends RefCounted
## All games: alone or two people, three sizes of box, and the boxes with known rolls. Each keeps its own open box.

const Boards = preload("res://scripts/boards.gd")
const Rules = preload("res://scripts/rules.gd")
const Screen = preload("res://scripts/screen.gd")
const I18n = preload("res://scripts/i18n.gd")

var sheets = null


func _init(s) -> void:
	sheets = s


func open(part: int = -1) -> void:
	var host = sheets.host
	var known: bool = host.mode == "known" or part >= 0
	if part < 0:
		part = Boards.part_of(host.data["board"])
	var v: VBoxContainer = sheets._sheet("GamesSheet", host.games_btn)
	sheets.heading(v, "All games", 24)
	sheets.heading(v, "Live dice")
	var who: Container = sheets.flow(v)
	sheets.button(who, I18n.t("On your own"), func() -> void: _go("alone", host.data["size"]), false, host.mode == "alone").name = "Mode_alone"
	sheets.button(who, I18n.t("Two people, one phone"), func() -> void: _go("two", host.data["size"]), false, host.mode == "two").name = "Mode_two"
	sheets.text(v, I18n.t("Size of the box"), 18)
	var sizes: Container = sheets.flow(v)
	for n in Rules.SIZES:
		var b: Button = sheets.button(sizes, "1–%d" % n, func() -> void: _go("alone" if host.mode == "known" else host.mode, n), false, host.data["size"] == n and host.mode != "known")
		b.name = "Size_%d" % n
	_log(v)
	sheets.heading(v, "Known rolls")
	sheets.text(v, I18n.t("You see every roll beforehand. Shut the whole box."), 18)
	for p in Boards.PARTS.size():  # one below the other: the names are long in many languages
		var b: Button = sheets.button(v, "%s  %d / %d" % [I18n.t(Boards.PARTS[p]), _done_in(p), Boards.EACH], func() -> void: open(p), false, p == part)
		b.custom_minimum_size.y = 46
		b.name = "Part_%d" % p
	var grid := GridContainer.new()
	grid.name = "BoardGrid"
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	grid.layout_direction = Control.LAYOUT_DIRECTION_LTR
	v.add_child(grid)
	for k in Boards.EACH:
		_board(grid, part * Boards.EACH + k)
	sheets.text(v, I18n.t("Check mark: done. With a dot below it: done without a hint."), 16)
	var close: Button = sheets.button(v, I18n.t("Close"), sheets.close_and_return, true)
	close.name = "CloseButton"
	sheets.focus_later(v.find_child("Part_%d" % part if known else "Mode_" + host.mode, true, false), not known)


func _go(mode: String, size: int) -> void:
	sheets.close_sheets()
	sheets.host.choose(mode, size)


## What was left so far in boxes of this size.
func _log(v: Control) -> void:
	var host = sheets.host
	var log: Variant = host.data["log"].get(str(host.data["size"]))
	if log == null:
		return
	var l: Label = sheets.text(v, I18n.t("Boxes: %d. Shut: %d. Fewest points: %d.") % [log[0], log[1], log[3]], 18)
	l.name = "LogLine"
	sheets.text(v, I18n.t("Left on average: you %s, the harbour master %s.") % [I18n.one_decimal(float(log[2]) / log[0]), I18n.one_decimal(float(log[4]) / log[0])], 18)


func _done_in(part: int) -> int:
	return range(Boards.EACH).filter(func(k: int) -> bool: return sheets.host.data["done"].has(str(part * Boards.EACH + k))).size()


func _board(grid: Control, i: int) -> void:
	var host = sheets.host
	var how: int = int(host.data["done"].get(str(i), 0))
	var here: bool = host.mode == "known" and i == host.data["board"]
	var n := str(Boards.number(i))
	var b: Button = Screen.button(host, n, n, 46)
	b.name = "Board_%d" % i
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Screen.dress(host, b, here)
	if how > 0:
		b.accessibility_name = n + ", " + (I18n.t("done alone") if how == 2 else I18n.t("done"))
		b.draw.connect(_mark.bind(b, how, sheets.pal["on_main"] if here else sheets.pal["ink"]))
	if here:
		b.draw.connect(func() -> void: b.draw_rect(Rect2(Vector2(5, 5), b.size - Vector2(10, 13)), sheets.pal["on_main"], false, 2.0))  # not by color alone
		b.accessibility_name = I18n.t("%s, selected") % b.accessibility_name
	b.pressed.connect(func() -> void:
		host.motion.press(b)
		sheets.close_sheets()
		host.open_board(i))
	grid.add_child(b)


func _mark(b: Button, how: int, ink: Color) -> void:
	var c := Vector2(b.size.x - 13, 14)
	b.draw_polyline(PackedVector2Array([c + Vector2(-5, 0), c + Vector2(-1, 4), c + Vector2(6, -5)]), ink, 2.4, true)
	if how == 2:
		b.draw_circle(c + Vector2(0, 10), 2.4, ink, true, -1.0, true)
