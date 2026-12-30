extends RefCounted
## The crossings shelf: sixty positions in six chapters of ten, a tick on each solved one, and a
## Next button that goes to the first unsolved. Opened from the menu; a crossing opens on the play screen.

const Problems = preload("res://scripts/problems.gd")
const Tick = preload("res://scripts/tick.gd")
const Screen = preload("res://scripts/screen.gd")
const Look = preload("res://scripts/kit/skin.gd")
const I18n = preload("res://scripts/i18n.gd")

const Words = preload("res://scripts/words.gd")

var sheets = null


func _init(s) -> void:
	sheets = s


func open() -> void:
	var host = sheets.host
	var v: VBoxContainer = sheets._sheet("PositionShelf", host.menu_btn)
	sheets.heading(v, "Crossings", 26)
	sheets.text(v, I18n.t("Sixty small endings in six chapters. In each, one first move works. Choose any order."), 16)
	var next: Button = sheets.button(v, I18n.t("Next"), func() -> void: host.open_position(_next_index(host)), true)
	next.name = "ShelfNext"
	for ch in Words.TITLES.size():
		sheets.heading(v, Words.TITLES[ch], 20)
		sheets.text(v, Words.goal(ch), 16)
		var grid := GridContainer.new()
		grid.columns = 5
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 8)
		v.add_child(grid)
		var idx := _of_chapter(ch)
		for k in idx.size():
			_tile(grid, host, idx[k], k + 1)
	var close: Button = sheets.button(v, I18n.t("Close"), func() -> void: sheets.open_menu("CrossingsButton"), true)
	close.name = "CloseButton"
	sheets.focus_later(next)


func _tile(grid: Control, host, i: int, number: int) -> void:
	var solved: bool = i in host.data["solved"]
	var b: Button = sheets.button(grid, str(number), func() -> void: host.open_position(i), false, false)
	b.custom_minimum_size = Vector2(50, 56)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.accessibility_name = I18n.t("Crossing %d, solved") % number if solved else I18n.t("Crossing %d") % number
	b.name = "Position%d" % i
	if solved:
		b.icon = Tick.texture(sheets.pal["on_leaf"])
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER  # above the number, so both fit a small tile
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.add_theme_constant_override("h_separation", 0)
		Screen.trim(b, true, sheets.pal)
		b.add_theme_stylebox_override("normal", _solid_box(sheets.pal["leaf"]))
		b.add_theme_stylebox_override("hover", _solid_box(sheets.pal["leaf"]))
		b.add_theme_color_override("font_color", sheets.pal["on_leaf"])


## The first crossing not yet solved, or the first one when all are.
func _next_index(host) -> int:
	for i in Problems.count():
		if not (i in host.data["solved"]):
			return i
	return 0


func _of_chapter(ch: int) -> Array:
	var out: Array = []
	for i in Problems.count():
		if Problems.chapter_of(i) == ch:
			out.append(i)
	return out


func _solid_box(fill: Color) -> StyleBoxFlat:
	return Look.box(fill, Screen.RADIUS, sheets.pal["ink"], 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(4, 4, 4, 4))
