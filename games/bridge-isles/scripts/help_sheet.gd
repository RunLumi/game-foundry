extends RefCounted
## The "?" sheet: three small seas, the reason for the last hint, and every sign of the page.

const P = preload("res://scripts/palette.gd")
const Keys = preload("res://scripts/keys.gd")
const Icons = preload("res://scripts/icons.gd")
const Trail = preload("res://scripts/trail.gd")
const Sea = preload("res://scripts/sea.gd")
const I18n = preload("res://scripts/i18n.gd")
const Rules = preload("res://scripts/rules.gd")

## The four islands of the icon: a true board and its solution.
const SAMPLE := {"cols": 3, "rows": 3, "nodes": [[0, 0], [0, 2], [2, 0], [2, 2]], "clues": [3, 3, 2, 2],
	"edges": [[0, 1], [0, 2], [1, 3], [2, 3]]}
const ANSWER := [2, 1, 1, 1]
## [what to draw, sentence]
const STEPS := [
	["draw", "Draw a finger from island to island for a bridge, again for a second one, once more to take both away."],
	["count", "The number says how many bridges an island gets. Bridges never cross."],
	["solution", "At the end one can walk from every island to every other."],
]
## Every sign the page can show, with its meaning.
const SIGNS := [
	["open", "An island that still needs bridges"],
	["done", "An island that has all its bridges"],
	["over", "Too many bridges"],
	["dots", "A bridge can still go here"],
	["none", "Your note: no bridge here. Hold a finger on the water to set it"],
	["one", "No second bridge here"],
	["ring", "The hint means this place"],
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
	var font: Font

	func _draw() -> void:
		var c := size * 0.5
		var left := Vector2(6, c.y)
		var right := Vector2(size.x - 6, c.y)
		match kind:
			"open", "done", "over":
				Icons.isle(self, c + Vector2(-4, 4), 17.0, 3, 1.0 if kind == "done" else 0.0)
				if kind == "over":
					for k in 10:
						draw_arc(c + Vector2(-4, 4), 23.0, TAU * k / 10.0, TAU * (k + 0.55) / 10.0, 6, P.WARN, 3.5, true)
				draw_string(font, c + Vector2(-9, 11), "2", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, P.CREAM if kind == "done" else P.INK)
			"dots":
				Icons.dots(self, left, right, P.MUTED, 2.0, 9.0)
			"none", "one":
				if kind == "one":
					Icons.bridge(self, left, right, 8.0)
				Icons.buoy(self, c, 12.0, 0 if kind == "none" else 1)
			"ring":
				draw_line(left, right, P.CREAM, 26.0)
				draw_line(left + Vector2(4, 0), right - Vector2(4, 0), P.SHOAL, 18.0)
			_:
				if kind.begins_with("mark_"):
					Trail.paint_mark(self, kind.trim_prefix("mark_"), c, 30.0)
				else:
					Icons.sign(self, kind, c, 15.0, P.CREAM)


static func fill(body: VBoxContainer, g: Control) -> void:
	for step in STEPS:
		_row(body, g, _picture(step[0], g), I18n.t(step[1]))
	Keys.label(body, I18n.t("Why?"), g.f_ui_bold, 17, P.MUTED)
	var why: String = g.why_text()
	var line := Keys.label(body, why if why != "" else I18n.t("Press the light bulb first. Then the reason is here."), g.f_ui_bold, 17)
	line.name = "WhyLabel"
	Keys.label(body, I18n.t("On the page"), g.f_ui_bold, 17, P.MUTED)
	for entry in SIGNS:
		var art := Sign.new()
		art.kind = entry[0]
		art.font = g.f_ui_bold
		art.custom_minimum_size = Vector2(80, 56)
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


## A small sea drawn by the game's own code; it cannot be pressed.
static func _picture(what: String, g: Control) -> Control:
	var entries := Rules.blank(SAMPLE)
	var art := Sea.new()
	match what:
		"draw":
			art.coach_edge = 0
		"count":
			entries = [2, 1, 0, 0]
		"solution":
			entries = ANSWER
			art.solved = true
	art.still = true
	art.small = true
	art.font = g.f_ui_bold
	art.show_dots = false
	art.clip_contents = true
	art.open(SAMPLE, entries)
	art.custom_minimum_size = Vector2(122, 122)
	for isle in art.isles:
		isle.focus_mode = Control.FOCUS_NONE
		isle.accessibility_name = " "
		isle.visible = false
	return art
