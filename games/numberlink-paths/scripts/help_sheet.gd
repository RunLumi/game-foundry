extends RefCounted
## The "?" sheet: three small towns, the reason for the last hint, and every sign of the page.

const P = preload("res://scripts/palette.gd")
const Keys = preload("res://scripts/keys.gd")
const Icons = preload("res://scripts/icons.gd")
const Mini = preload("res://scripts/mini.gd")
const Strip = preload("res://scripts/strip.gd")
const Look = preload("res://scripts/fonts.gd")
const Town = preload("res://scripts/town.gd")
const Rules = preload("res://scripts/rules.gd")
const I18n = preload("res://scripts/i18n.gd")
const Boards = preload("res://scripts/boards.gd")

const STEPS := [
	["join", "Draw a track from each number to its twin."],
	["cross", "Two tracks may not cross. Draw over a track and it is cut."],
	["full", "The town is done when every square has a track."],
]
## Every sign the page can show, with its meaning.
const SIGNS := [
	["stop", "A stop. Each number has two"],
	["tram", "The end of a track. Draw on from here"],
	["ring", "The hint means this square"],
	["wrong", "This way does not work"],
	["bare", "This square has no track yet"],
	["apart", "Not joined yet"],
	["joined", "Joined"],
	["undo", "Takes back the last change"],
	["restart", "Starts the board again. Undo brings it back"],
	["hint", "A hint and its reason. Press twice and it makes the step"],
	["mark_done", "Board done"],
	["mark_begun", "Board begun"],
	["mark_open", "Open board"],
]


class Sign extends Control:
	var kind := ""

	func _draw() -> void:
		var c := size * 0.5
		match kind:
			"apart", "joined":
				Strip.paint(self, 2, kind == "joined", c, 16.0, Look.display())
			"mark_done", "mark_begun", "mark_open":
				Mini.mark(self, kind.trim_prefix("mark_"), c, 13.0)
			_:
				Icons.sign(self, kind, c, 15.0, P.TEXT)


static func fill(body: VBoxContainer, g: Control) -> void:
	for step in STEPS:
		_row(body, g, _picture(step[0]), I18n.t(step[1]))
	Keys.label(body, I18n.t("You can draw from both ends, slide back, or tap instead of drawing."), g.f_ui, 17)
	Keys.label(body, I18n.t("Why?"), g.f_ui_bold, 17, P.MUTED)
	var why: String = g.why_text()
	var line := Keys.label(body, why if why != "" else I18n.t("Press the light bulb first. Then the reason is here."), g.f_ui_bold, 17)
	line.name = "WhyLabel"
	Keys.label(body, I18n.t("On the page"), g.f_ui_bold, 17, P.MUTED)
	for entry in SIGNS:
		var art: Control = _square(entry[0]) if entry[0] in ["stop", "tram", "ring", "wrong", "bare"] else Sign.new()
		if art is Sign:
			art.kind = entry[0]
			art.custom_minimum_size = Vector2(72, 54)
		var row := _row(body, g, art, I18n.t(entry[1]))
		row.add_to_group("help_key")
		row.set_meta("kind", entry[0])


static func _row(body: VBoxContainer, g: Control, art: Control, text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.accessibility_name = text
	body.add_child(row)
	art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(art)
	Keys.label(row, text, g.f_ui, 17).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return row


## The first board of the game, drawn by the game's own town; it cannot be pressed.
static func _picture(what: String) -> Control:
	var level := Boards.make(Boards.START)
	var lines := Rules.blank(level)
	var whole := Boards.answer(level)
	if what == "full":
		lines = whole
	else:
		lines[0] = whole[0]
		if what == "cross":
			lines[1] = whole[1]
	return _town(level, lines, Vector2(118, 118), true)


## One or three squares that show a sign as the town draws it.
static func _square(kind: String) -> Control:
	var level := Boards.parse("3x1 0:11" if kind == "tram" else "1x1 0:")
	var lines := [[[0, 1], [2]]] if kind == "tram" else [[[], []]]
	var art := _town(level, lines, Vector2(132, 54) if kind == "tram" else Vector2(72, 54), false)
	match kind:
		"ring", "wrong", "bare":
			art.level = level.merged({"stops": [], "stop_at": {}}, true)
			art.lines = []
			art.set({"ring": "hint_cells", "wrong": "crossed", "bare": "bare"}[kind], [0])
	return art


static func _town(level: Dictionary, lines: Array, room: Vector2, plain: bool) -> Control:
	var art := Town.new()
	art.still = true
	art.picture = plain
	art.custom_minimum_size = room
	art.size = room
	art.open(level, lines)
	for cell in art.cells:
		cell.focus_mode = Control.FOCUS_NONE
		cell.accessibility_name = " "
		cell.visible = false
	return art
