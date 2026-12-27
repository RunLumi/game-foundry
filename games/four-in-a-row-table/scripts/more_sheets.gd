extends RefCounted
## Two sheets the menu opens: the puzzle list, and the players' names and disc colors.
## `s` is sheets.gd, which owns the sheet itself and its buttons.

const Display = preload("res://scripts/kit/display.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Disc = preload("res://scripts/disc.gd")
const I18n = preload("res://scripts/i18n.gd")
const Puzzles = preload("res://scripts/puzzles.gd")
const SaveFile = preload("res://scripts/save_file.gd")
const COLUMNS := 5

var s = null


func _init(sheets) -> void:
	s = sheets


# ── puzzles ─────────────────────────────────────────────────────────────────
func open_puzzles() -> void:
	var host = s.host
	s.help_return = host.menu_btn
	var v: VBoxContainer = s._sheet("puzzles")
	s._heading(v, I18n.t("Puzzles"), 28)
	s._text(v, I18n.t("Win within the moves shown, whatever the computer answers. Every puzzle can be solved."))
	Look.label(v, I18n.t("%d of %d solved") % [host.desk.solved.size(), Puzzles.count()], host.f_ui_bold, 18, s.INK)
	var next: int = host.desk.n if not host.desk.solved.has(host.desk.n) else host.desk.next_unsolved()
	var go: Button = s._button(v, I18n.t("Play puzzle %d") % next, host.desk.open.bind(next), true)
	go.name = "PlayPuzzleButton"
	s._focus_later(go)
	var grid: GridContainer = null
	var goal := 0
	for n in range(1, Puzzles.count() + 1):
		if Puzzles.goal(n) != goal:
			goal = Puzzles.goal(n)
			s._heading(v, I18n.t("Win in %d") % goal, 20)
			grid = GridContainer.new()
			grid.columns = COLUMNS - 1 if Display.large_text else COLUMNS
			grid.add_theme_constant_override("h_separation", 6)
			grid.add_theme_constant_override("v_separation", 6)
			v.add_child(grid)
		var b: Button = s._choice(grid, str(n), false, host.desk.open.bind(n))
		b.custom_minimum_size = Vector2(44, 52)
		if host.desk.solved.has(n):
			b.accessibility_name = I18n.t("Puzzle %d, solved") % n
			b.add_child(Tick.new(s.TEAL))
		else:
			b.accessibility_name = I18n.t("Puzzle %d") % n
	s._button(v, I18n.t("Back"), s.open_menu)


## A drawn check mark in the corner of a solved puzzle's button.
class Tick extends Control:
	var ink := Color.BLACK

	func _init(color: Color) -> void:
		ink = color
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		var o := Vector2(size.x - 17.0, 12.0)
		draw_polyline(PackedVector2Array([o, o + Vector2(4, 5), o + Vector2(11, -5)]), ink, 3.0, true)


# ── names and colors ────────────────────────────────────────────────────────
func open_players() -> void:
	var host = s.host
	s.help_return = host.menu_btn
	var v: VBoxContainer = s._sheet("players", true, 0.72, 520.0, 0.66, true)
	s._heading(v, I18n.t("Names and colors"), 28)
	s._text(v, I18n.t("Names show when two people play. They stay on this phone."))
	for who in [1, 2]:
		_name_row(v, who)
	for who in [1, 2]:
		_color_row(v, who)
	s._button(v, I18n.t("Done"), s._close_and_return, true).name = "DoneButton"


func _name_row(v: VBoxContainer, who: int) -> void:
	var host = s.host
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	row.add_child(s._tile(Disc.new(who, true), Vector2(60, 52)))
	var e := LineEdit.new()
	e.name = "Name%d" % who
	e.text = host.names[who - 1]
	e.placeholder_text = I18n.t("Player %d") % who
	e.accessibility_name = I18n.t("Name of player %d") % who
	e.max_length = SaveFile.NAME_MAX
	e.custom_minimum_size = Vector2(0, 52)
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	e.add_theme_font_override("font", host.f_ui_bold)
	e.add_theme_font_size_override("font_size", 20)
	e.add_theme_color_override("font_color", s.INK)
	e.add_theme_color_override("caret_color", s.INK)
	e.add_theme_color_override("font_placeholder_color", s.SOFT_INK)
	e.add_theme_stylebox_override("normal", Look.box(Color.WHITE, 12, Color("#8A7C58"), 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(12, 8, 12, 8)))
	e.add_theme_stylebox_override("focus", Look.focus_ring(s.INK, 12))
	e.text_changed.connect(func(t: String) -> void:
		host.names[who - 1] = SaveFile.clean_name(t)
		host.persist()
		host.render())
	e.text_submitted.connect(func(_t: String) -> void:
		e.release_focus())
	row.add_child(e)


func _color_row(v: VBoxContainer, who: int) -> void:
	var host = s.host
	var names: Array = Disc.SOLID_NAMES if who == 1 else Disc.RINGED_NAMES
	var row := HBoxContainer.new()
	row.name = "Colors%d" % who
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	for i in names.size():
		var chosen: bool = Disc.skin[who - 1] == i
		var b: Button = s._choice(row, "", chosen, func() -> void:
			Disc.skin[who - 1] = i
			host.persist()
			host.relocalize()
			host.sheets.more.open_players())
		b.accessibility_name = "%s%s" % [I18n.t(names[i]), I18n.t(", chosen") if chosen else ""]
		b.custom_minimum_size = Vector2(56, 60)
		var d := Disc.new(who, true)
		d.sample = i
		d.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
		b.add_child(d)
		if chosen:
			b.add_child(Tick.new(s.CREAM))
