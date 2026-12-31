extends RefCounted
## The "?" sheet: three small boards, the reason for the last hint, and every sign of the page.

const P = preload("res://scripts/palette.gd")
const Keys = preload("res://scripts/keys.gd")
const Icons = preload("res://scripts/icons.gd")
const Trail = preload("res://scripts/trail.gd")
const Plate = preload("res://scripts/plate.gd")
const I18n = preload("res://scripts/i18n.gd")
const Boards = preload("res://scripts/boards.gd")
const Rules = preload("res://scripts/rules.gd")

## A 5x5 board of the game (its fourth), so the first picture is a true solution.
const SAMPLE := 3
## [what to draw, sentence]
const STEPS := [
	["solution", "One queen in every row, every column and every color."],
	["touch", "Queens never touch, not even at a corner."],
	["stroke", "Tap once for a cross, twice for a queen. Draw a finger across squares to cross out several."],
]
## Every sign the page can show, with its meaning.
const SIGNS := [
	["crown", "A queen"],
	["cross", "Your note: no queen here"],
	["auto", "Ruled out by a queen (switch in the menu)"],
	["clash", "These two queens cannot both stay"],
	["ring", "The hint means this square"],
	["undo", "Takes back the last change"],
	["restart", "Starts the board again. Undo brings it back"],
	["hint", "A hint and its reason. Press twice and it makes the step"],
	["mark_done", "Board done"],
	["mark_here_open", "The board you are on"],
	["mark_begun", "Board begun"],
	["mark_open", "Open board"],
]


class Sign extends Control:
	var kind := ""

	func _draw() -> void:
		var c := size * 0.5
		var u := 44.0
		var box := Rect2(c - Vector2.ONE * u * 0.5, Vector2.ONE * u)
		if kind.begins_with("mark_"):
			Trail.paint_mark(self, kind.trim_prefix("mark_"), c, 28.0)
		elif kind == "clash":
			draw_rect(Rect2(0, c.y - 20, size.x, 40), P.WASHES[3])
			Icons.crown(self, Vector2(17, c.y), 40.0)
			Icons.crown(self, Vector2(size.x - 17, c.y), 40.0)
			Icons.clash(self, Vector2(12, c.y), Vector2(size.x - 12, c.y), 44.0)
		elif kind in ["crown", "cross", "auto", "ring"]:
			draw_rect(box, P.WASHES[{"crown": 1, "cross": 2, "auto": 4, "ring": 3}[kind]])
			match kind:
				"crown":
					Icons.crown(self, c, u)
				"cross":
					Icons.cross(self, c, u, P.INK)
				"auto":
					Icons.cross(self, c, u, Color(P.INK, 0.6), 0.085)
				"ring":
					draw_rect(box.grow(-2.5), P.INK, false, 6.0)
					draw_rect(box.grow(-2.5), P.CREAM, false, 3.0)
		else:
			Icons.sign(self, kind, c, 15.0, P.CREAM)


static func fill(body: VBoxContainer, g: Control) -> void:
	for step in STEPS:
		_row(body, g, _picture(step[0]), I18n.t(step[1]))
	Keys.label(body, I18n.t("Why?"), g.f_ui_bold, 17, P.MUTED)
	var why: String = g.why_text()
	var line := Keys.label(body, why if why != "" else I18n.t("Press the light bulb first. Then the reason is here."), g.f_ui_bold, 17)
	line.name = "WhyLabel"
	Keys.label(body, I18n.t("On the page"), g.f_ui_bold, 17, P.MUTED)
	for entry in SIGNS:
		var art := Sign.new()
		art.kind = entry[0]
		art.custom_minimum_size = Vector2(80, 54)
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


## A small board drawn by the game's own plate; it cannot be pressed.
static func _picture(what: String) -> Control:
	var level := Boards.make(SAMPLE)
	var n := Rules.side(level)
	var entries := Rules.blank(level)
	var art := Plate.new()
	match what:
		"solution":
			for i in Boards.queens(SAMPLE):
				entries[i] = Rules.QUEEN
		"touch":
			var pair := touching_pair(level)
			entries[pair[0]] = Rules.QUEEN
			entries[pair[1]] = Rules.QUEEN
		"stroke":
			for i in range(n, n * 2):
				entries[i] = Rules.CROSS
			art.hint_area = range(n, n * 2)
	art.still = true
	art.small = true
	art.clip_contents = true
	art.open(level, entries)
	art.custom_minimum_size = Vector2(118, 118)
	for cell in art.cells:
		cell.focus_mode = Control.FOCUS_NONE
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.accessibility_name = " "
		cell.visible = false
	return art


## Two squares that only the third rule keeps apart: they meet at a corner, on different colors.
static func touching_pair(level: Dictionary) -> Array:
	var n := Rules.side(level)
	for a in range(n + 1, n * n):
		for b in [a + n + 1, a + n - 1]:
			if b < n * n and Rules.clash_kind(level, a, b) == "touch":
				return [a, b]
	return [0, 0]
