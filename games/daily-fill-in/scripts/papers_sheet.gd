extends RefCounted
## All papers: numbers or a language of words, the papers of the last weeks, and four books from small to large.

const Papers = preload("res://scripts/papers.gd")
const Words = preload("res://scripts/words.gd")
const Screen = preload("res://scripts/screen.gd")
const Fit = preload("res://scripts/fit.gd")
const I18n = preload("res://scripts/i18n.gd")

const DAYS := 13  # today and three lines; "Older papers" shows a year

var sheets = null


func _init(s) -> void:
	sheets = s


func open(which: String = "", size: int = 0, older: bool = false) -> void:
	var host = sheets.host
	var now := Papers.about(host.paper["id"])
	var picked := which != ""
	if not picked:
		which = host.data["set"]
	if size == 0:
		size = now["size"]
	var v: VBoxContainer = sheets._sheet("PapersSheet", host.papers_btn)
	sheets.heading(v, "All papers", 24)
	var row: Container = sheets.pairs(v)
	for s in Papers.SETS:
		var b: Button = sheets.button(row, I18n.t("Numbers") if s[0] == "num" else s[1], func() -> void: open(s[0], size), false, s[0] == which)
		b.custom_minimum_size.y = 48
		b.name = "Set_" + s[0]
	_days(v, which, size, older)
	sheets.heading(v, "Books")
	var tabs: GridContainer = sheets.pairs(v)
	var names: Array = Papers.SIZES.map(func(n: int) -> String: return I18n.t(Words.SIZE_NAMES[n]))
	if _widest(names, 16) + 22.0 > (_room() - 8.0) / 2.0:
		tabs.columns = 1
	for n in Papers.SIZES:
		var ids := Papers.book(which, n)
		_size(tabs, tabs.columns, n, ids, n == size, func() -> void: open(which, n))
	_grid(v, Papers.book(which, size), 5)
	sheets.text(v, I18n.t("Check mark: finished. With a dot: without a hint. Line: begun."), 16)
	var close: Button = sheets.button(v, I18n.t("Close"), sheets.close_and_return, true)
	close.name = "CloseButton"
	sheets.focus_later(v.find_child("Set_" + which, true, false), not picked)


## A book: its size in words, under it in squares, and how much of it is finished. Two lines that never wrap.
func _size(parent: Control, columns: int, n: int, ids: Array, on: bool, action: Callable) -> void:
	var host = sheets.host
	var b: Button = Screen.button(host, "%s\n%d×%d · %d/%d" % [I18n.t(Words.SIZE_NAMES[n]), n, n, _done(ids), ids.size()], "", 60)
	b.name = "Size_%d" % n
	b.accessibility_name = b.text.replace("\n", ", ")
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if on:
		Screen.dress(host, b, true)
		b.accessibility_name = I18n.t("%s, selected") % b.accessibility_name
		b.draw.connect(func() -> void: b.draw_rect(Rect2(Vector2(4, 4), b.size - Vector2(8, 11)), sheets.pal["on_main"], false, 2.0))  # not by color alone
	var room := (_room() - 8.0 * (columns - 1)) / columns - 22.0
	var px := 19
	while Fit.shown(px - 1) >= 16 and _widest(Array(b.text.split("\n")), px) > room:
		px -= 1
	Fit.font_px(b, px)
	b.custom_minimum_size.x = floorf(room + 20.0)  # both columns alike
	b.pressed.connect(func() -> void:
		host.motion.press(b)
		action.call())
	parent.add_child(b)


## What the sheet leaves for its content, without its frame and scroll bar.
func _room() -> float:
	return minf(sheets.host.get_viewport_rect().size.x - 20.0, 560.0) - 36.0 - 12.0


func _widest(texts: Array, px: int) -> float:
	return texts.map(func(t: String) -> float: return sheets.host.f_ui_bold.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, Fit.shown(px)).x).max()


func _days(v: Control, which: String, size: int, older: bool) -> void:
	var all := Papers.recent(which, Papers.today(), 365)
	var ids := all if older else all.slice(0, DAYS)
	if ids.is_empty():
		return
	sheets.heading(v, "One paper a day")
	var today: Button = sheets.button(v, I18n.t("Today's paper"), func() -> void: _go(ids[0]), true)
	today.name = "TodayButton"
	_mark_on(today, ids[0], sheets.pal["on_main"])
	_grid(v, ids.slice(1), 4)
	if ids.size() < all.size():
		sheets.button(v, I18n.t("Older papers"), func() -> void: open(which, size, true)).name = "OlderButton"


func _done(ids: Array) -> int:
	return ids.filter(func(id: String) -> bool: return sheets.host.data["done"].has(id)).size()


func _go(id: String) -> void:
	sheets.close_sheets()
	sheets.host.open_paper(id)


func _grid(v: Control, ids: Array, columns: int) -> void:
	if ids.is_empty():
		return
	var grid := GridContainer.new()
	var texts: Array = ids.map(func(id: String) -> String: return Words.day_name(Papers.about(id)["day"]) if Papers.about(id)["day"] > 0 else str(Papers.about(id)["n"]))
	while columns > 2 and columns * (_widest(texts, 18) + 22.0) + (columns - 1) * 6.0 > _room():
		columns -= 1
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	grid.layout_direction = Control.LAYOUT_DIRECTION_LTR
	v.add_child(grid)
	var host = sheets.host
	for id in ids:
		var a := Papers.about(id)
		var said: String = Words.day_name(a["day"]) if a["day"] > 0 else str(a["n"])
		var here: bool = id == host.paper["id"]
		var b: Button = Screen.button(host, said, said, 44)
		b.name = "Paper_" + id.replace(":", "_")
		b.custom_minimum_size.y = 48
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if here:
			Screen.dress(host, b, true)
			b.accessibility_name = I18n.t("%s, selected") % said
			b.draw.connect(func() -> void: b.draw_rect(Rect2(Vector2(4, 4), b.size - Vector2(8, 11)), sheets.pal["on_main"], false, 2.0))  # not by color alone
		for state in ["normal", "hover", "pressed"]:  # the number stands a little higher, the mark under it
			b.get_theme_stylebox(state).content_margin_bottom = 15
		_mark_on(b, id, sheets.pal["on_main"] if here else sheets.pal["ink"])
		b.pressed.connect(func() -> void:
			host.motion.press(b)
			_go(id))
		grid.add_child(b)


func _mark_on(b: Button, id: String, ink: Color) -> void:
	var host = sheets.host
	if host.data["pages"].has(id):
		b.accessibility_name += ", " + I18n.t("begun")
		b.draw.connect(func() -> void: b.draw_line(Vector2(b.size.x * 0.3, b.size.y - 8), Vector2(b.size.x * 0.7, b.size.y - 8), ink, 2.4, true))
	elif host.data["done"].has(id):
		var alone: bool = host.data["done"][id] == 2
		b.accessibility_name += ", " + (I18n.t("finished without a hint") if alone else I18n.t("finished"))
		b.draw.connect(func() -> void:
			var c := Vector2(b.size.x / 2.0 - (5.0 if alone else 0.0), b.size.y - 9.0)
			b.draw_polyline(PackedVector2Array([c + Vector2(-5, -1), c + Vector2(-1, 3), c + Vector2(6, -4)]), ink, 2.2, true)
			if alone:
				b.draw_circle(c + Vector2(13, 0), 2.3, ink, true, -1.0, true))
