extends RefCounted
## The "?" sheet: the rules in three small pictures and a key of every mark on the screen. One tap closes it
## and gives focus back to the "?" button. No paragraph is longer than 25 words.

const HelpArt = preload("res://scripts/help_art.gd")
const I18n = preload("res://scripts/i18n.gd")

## [picture, with words, with numbers]
const STEPS := [
	["step_list", "Every word of the list goes into the page once.", "Every number of the list goes into the page once."],
	["step_cross", "Words that cross share a square. Both must have the same letter there.", "Numbers that cross share a square. Both must have the same digit there."],
	["step_start", "One word is printed. Begin where others cross it.", "One number is printed. Begin where others cross it."],
]
const KEY := [
	["marker", "The place you have chosen. Tap the square again for the place that crosses it."],
	["pen", "Blue pen: yours. Black print: stays."],
	["tab", "Words by length. The strokes count what is left.", "Numbers by length. The strokes count what is left."],
	["used", "Used. Tap it to see where."],
	["ringed", "The hint means this place."],
	["hint", "Hint: first where to look and why, then which word.", "Hint: first where to look and why, then which number."],
	["rubber", "Rubs out the chosen word.", "Rubs out the chosen number."],
	["undo", "One step back."],
	["fits", "Shows only words that fit the chosen place.", "Shows only numbers that fit the chosen place."],
	["papers", "All papers: numbers, words in six languages, four sizes, one new paper a day."],
	["menu", "Settings, language, backup."],
]
const NOTES := [
	"Every paper has exactly one answer, and you never have to guess.",
	"There is no clock. A paper stays as you leave it.",
]

var sheets = null


func _init(s) -> void:
	sheets = s


func open() -> void:
	var host = sheets.host
	var v: VBoxContainer = sheets._sheet("HelpSheet", host.help_btn)
	sheets.help_root = v
	sheets.heading(v, "How to play", 24)
	for step in STEPS:
		if step[0] == "step_start" and host.paper["start"] < 0:
			continue  # the papers of 1.0 have printed letters, no printed word
		_row(v, "help_step", step[0], Vector2(104, 88), _line(step))
	sheets.heading(v, "Key")
	for row in KEY:
		_row(v, "help_key", row[0], Vector2(60, 48), _line(row))
	for note in NOTES:
		sheets.text(v, I18n.t(note), 18)
	var close: Button = sheets.button(v, I18n.t("Close"), sheets.close_and_return, true)
	close.name = "CloseButton"
	sheets.focus_later(close, true)


## The text for words or for numbers; most are the same.
func _line(row: Array) -> String:
	return I18n.t(row[-1] if sheets.host.numbers else row[1])


func _row(parent: Control, group: String, kind: String, dims: Vector2, line: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.add_to_group(group)
	parent.add_child(row)
	var a := HelpArt.new()
	a.kind = kind
	a.pal = sheets.pal
	a.host = sheets.host
	a.custom_minimum_size = dims
	a.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(a)
	var l: Label = sheets.text(row, line)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
