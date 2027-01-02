extends Control
## The score sheet: a page of a ruled pad, written in ink. One column for each player (up to four) or
## one line for each (five to eight). It draws a race (match or pad); `rows` is how many turns to show,
## 0 for all of them. Everything it shows is also said in `accessibility_name`.

const P = preload("res://scripts/palette.gd")
const I18n = preload("res://scripts/i18n.gd")
const Display = preload("res://scripts/kit/display.gd")
const MARGIN := 12.0

var race: RefCounted
var names: Array = []
var rows := 2
var tight := false
var f_name: Font
var f_score: Font
var counting: Dictionary = {}  # seat -> the number shown while it runs up


func setup(font_name: Font, font_score: Font) -> void:
	f_name = font_name
	f_score = font_score
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func refresh(next: RefCounted, people: Array, how_many: int) -> void:
	race = next
	names = people
	rows = how_many
	custom_minimum_size.y = height()
	var said := PackedStringArray()
	for i in names.size():
		said.append("%s: %s" % [names[i], P.fmt(race.seats[i]["score"])])
	accessibility_name = ", ".join(said)
	queue_redraw()


func grow() -> float:
	return Display.LARGE_SCALE if Display.large_text else 1.0


func as_list() -> bool:
	return names.size() > 4


func line() -> float:
	return 25.0 * grow()


func _list_line() -> float:
	return line() + (3.0 if tight else 9.0)


func name_px() -> int:
	return int(17 * grow())


func total_px() -> int:
	return int((27 if names.size() < 4 else 23) * minf(grow(), 1.12))


## Turns as lines: [[entry or null for each seat], ...].
func lines() -> Array:
	var out: Array = []
	for e in race.log:
		if out.is_empty() or e[0] == 0 or out[-1][e[0]] != null:
			var row: Array = []
			row.resize(names.size())
			out.append(row)
		out[-1][e[0]] = e
	return out if rows == 0 else out.slice(-rows)


func height() -> float:
	if as_list():
		return 18.0 + names.size() * _list_line() + 8.0
	return 18.0 + line() + (maxi(1, lines().size()) if rows == 0 else rows) * line() + total_px() * 1.3 + 14.0


func _draw() -> void:
	if race == null:
		return
	var sheet := StyleBoxFlat.new()
	sheet.bg_color = P.PAPER
	sheet.set_corner_radius_all(5)
	sheet.shadow_color = P.SHADOW
	sheet.shadow_size = 7
	sheet.shadow_offset = Vector2(0, 4)
	draw_style_box(sheet, Rect2(Vector2.ZERO, size))
	# The glued edge and the holes of the perforation.
	draw_rect(Rect2(0, 2, size.x, 7), P.RED.lerp(P.PAPER, 0.08))
	for x in range(10, int(size.x) - 4, 12):
		draw_circle(Vector2(x, 13), 1.4, P.PAPER_LINE.darkened(0.25), true, -1.0, true)
	if as_list():
		_draw_list()
	else:
		_draw_columns()


func _write(f: Font, at: Vector2, text: String, width: float, px: int, color: Color, align: HorizontalAlignment) -> void:
	var fit := px
	while fit > 16 and f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fit).x > width:
		fit -= 1
	draw_string(f, at, text, align, width, fit, color)


func _entry(e: Variant) -> Array:
	if e == null:
		return ["", P.PAPER_INK]
	if e[1] == 0:
		return [P.mark_ltr() + "\u2212%s" % P.fmt(e[2]) if e[2] > 0 else "\u2014", P.RED]
	return [P.mark_ltr() + "+" + P.fmt(e[1]), P.PAPER_INK]


func _score(i: int) -> String:
	return P.fmt(int(counting.get(i, race.seats[i]["score"])))


func _draw_columns() -> void:
	var w := (size.x - MARGIN * 2.0) / names.size()
	var top := 18.0
	var shown := lines()
	var count := maxi(1, shown.size()) if rows == 0 else rows
	var y_total := top + line() * (count + 1)
	for k in count + 1:
		var y := top + line() * (k + 1)
		draw_line(Vector2(MARGIN, y), Vector2(size.x - MARGIN, y), P.PAPER_LINE, 1.0)
	for i in names.size():
		var x := MARGIN + w * i
		if i > 0:
			draw_line(Vector2(x, top + 2), Vector2(x, size.y - 8), P.RED.lerp(P.PAPER, 0.55), 1.0)
		var active: bool = race.seat == i and not race.over()
		var won: bool = race.winner == i
		if active or won:
			var tint := StyleBoxFlat.new()
			tint.bg_color = P.BRASS.lerp(P.PAPER, 0.45)
			tint.set_corner_radius_all(4)
			draw_style_box(tint, Rect2(x + 3, top, w - 6, size.y - top - 6))
			var tip := Vector2(x + 9, top + line() * 0.32)
			draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(0, 11) - Vector2(0, 5.5) + Vector2(8, 0), tip + Vector2(0, 11)]) if active
				else PackedVector2Array([tip + Vector2(0, 2), tip + Vector2(4, 11), tip + Vector2(9, 0), tip + Vector2(4, 6)]), P.PAPER_INK)
		_write(f_name, Vector2(x + 20, top + line() * 0.76), names[i], w - 38, name_px(), P.PAPER_INK, HORIZONTAL_ALIGNMENT_CENTER)
		_strikes(Vector2(x + w - 10, top + 9), race.seats[i]["strikes"])
		for k in shown.size():
			var e := _entry(shown[k][i])
			_write(f_score, Vector2(x + 6, top + line() * (k + 1.78)), e[0], w - 12, name_px(), e[1], HORIZONTAL_ALIGNMENT_CENTER)
		_write(f_score, Vector2(x + 6, y_total + total_px() * 1.02), _score(i), w - 12, total_px(), P.PAPER_INK, HORIZONTAL_ALIGNMENT_CENTER)
	draw_line(Vector2(MARGIN, y_total), Vector2(size.x - MARGIN, y_total), P.PAPER_INK, 1.5)


func _draw_list() -> void:
	var h := _list_line()
	var w := size.x - MARGIN * 2.0
	for i in names.size():
		var y := 18.0 + h * i
		if race.seat == i and not race.over() or race.winner == i:
			var tint := StyleBoxFlat.new()
			tint.bg_color = P.BRASS.lerp(P.PAPER, 0.45)
			tint.set_corner_radius_all(4)
			draw_style_box(tint, Rect2(MARGIN - 6, y + 1, w + 12, h - 2))
			draw_colored_polygon(PackedVector2Array([Vector2(MARGIN, y + h * 0.3), Vector2(MARGIN + 8, y + h * 0.5), Vector2(MARGIN, y + h * 0.7)]), P.PAPER_INK)
		draw_line(Vector2(MARGIN, y + h), Vector2(size.x - MARGIN, y + h), P.PAPER_LINE, 1.0)
		_write(f_name, Vector2(MARGIN + 14, y + h * 0.7), names[i], w * 0.46, name_px(), P.PAPER_INK, HORIZONTAL_ALIGNMENT_LEFT)
		_strikes(Vector2(MARGIN + w * 0.56, y + h * 0.5), race.seats[i]["strikes"])
		var last: Variant = null
		for e in race.log:
			if e[0] == i:
				last = e
		var said := _entry(last)
		_write(f_score, Vector2(MARGIN + w * 0.56, y + h * 0.7), said[0], w * 0.19, name_px(), said[1], HORIZONTAL_ALIGNMENT_RIGHT)
		_write(f_score, Vector2(MARGIN + w * 0.76, y + h * 0.72), _score(i), w * 0.24, name_px() + 3, P.PAPER_INK, HORIZONTAL_ALIGNMENT_RIGHT)


## Farkles in a row, only where the house punishes the third.
func _strikes(at: Vector2, n: int) -> void:
	if race.house["strikes"] == 0:
		return
	for k in n:
		var c := at - Vector2(k * 10.0, 0)
		draw_line(c + Vector2(-3, -3), c + Vector2(3, 3), P.RED, 2.0, true)
		draw_line(c + Vector2(3, -3), c + Vector2(-3, 3), P.RED, 2.0, true)
