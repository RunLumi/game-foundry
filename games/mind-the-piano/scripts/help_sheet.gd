extends RefCounted
## The "?" sheet: the rules in three illustrated steps, "Why?" for the last hint, and a key of every
## mark on the screen. One tap closes it and gives focus back to the "?" button. No paragraph is
## longer than 25 words.

const HelpArt = preload("res://scripts/help_art.gd")
const I18n = preload("res://scripts/i18n.gd")

const STEPS := [
	["step_door", "Get the piano to the door. That is the whole job."],
	["step_slide", "Furniture slides along free floor. It never turns and is never lifted over anything."],
	["step_corner", "One piece slid any distance is one move, round corners too."],
]
const KEY := [
	["dot", "Dot: the picked piece can stand here."],
	["picked", "Solid frame: the piece you picked."],
	["hint", "Dashed frame and arrow: the hint."],
	["mat", "Red felt: where the piano leaves."],
	["pillar", "Pillar: part of the house. It never moves."],
	["bar", "Sheet music: every cleared room prints its bar."],
]
const NOTES := [
	"Hint tells you the fewest moves to the door. Press it again to see the next one.",
	"Undo goes back as far as you like. No room can be spoiled.",
]

var sheets = null


func _init(s) -> void:
	sheets = s


func open() -> void:
	var host = sheets.host
	var why: String = host.hint_why
	var v: VBoxContainer = sheets._sheet("HelpSheet", host.help_btn)
	sheets.help_root = v
	if why != "":  # asked for just now, so it comes first
		sheets.heading(v, "Why?", 26)
		sheets.text(v, why).name = "WhyLabel"
	sheets.heading(v, "How to play", 26)
	for step in STEPS:
		_row(v, "help_step", step[0], Vector2(112, 84), I18n.t(step[1]))
	for note in NOTES:
		sheets.text(v, I18n.t(note), 18)
	sheets.heading(v, "Key")
	for row in KEY:
		_row(v, "help_key", row[0], Vector2(60, 48), I18n.t(row[1]))
	var close: Button = sheets.button(v, I18n.t("Close"), sheets.close_and_return, true)
	close.name = "CloseButton"
	sheets.focus_later(close, true)


func _row(parent: Control, group: String, kind: String, dims: Vector2, line: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.add_to_group(group)
	parent.add_child(row)
	var a := HelpArt.new()
	a.kind = kind
	a.pal = sheets.pal
	a.custom_minimum_size = dims
	a.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(a)
	var l: Label = sheets.text(row, line)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
