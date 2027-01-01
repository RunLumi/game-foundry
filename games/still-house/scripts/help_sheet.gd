extends RefCounted
## The "?" sheet: the game in five drawn steps and a key of every mark on the screen. One tap closes it
## and gives focus back to the "?" button. No paragraph is longer than 25 words.

const HelpArt = preload("res://scripts/help_art.gd")
const I18n = preload("res://scripts/i18n.gd")

const STEPS := [
	["step_screen", "Tap a square to stand a screen there. Tap it again to take it away."],
	["step_wind", "Wind is open floor in a straight line through three rooms. A screen in its way stops it."],
	["step_room", "A room with a number holds exactly that many screens. A room without a number can hold any."],
	["step_apart", "Two screens never stand side by side. The game does not let them."],
	["step_floor", "The open floor stays in one piece: every square can be walked to."],
]
const KEY := [
	["wind", "A white streak: wind. It must be stopped."],
	["number_met", "A number on a dark disc: the room holds exactly that many."],
	["number_over", "A line under a number: the room holds too many."],
	["dot", "A faint dot: open floor beside a screen or in a full room. The game draws it."],
	["mark", "A ring: your own mark for a square you want to keep open."],
	["shut", "Lines across the floor: this part is shut in."],
	["switch", "Beside the tools: what a tap puts down, a screen or a mark."],
	["hint", "Hint: first where to look, then the square and why, then the screen itself."],
	["undo", "One step back."],
	["clear", "Clear the house."],
	["boards", "All boards. You can begin anywhere."],
]
const NOTES := [
	"Pull a finger across squares to mark or clear several at once.",
	"Every board has exactly one answer.",
	"There is no clock. Every board stays as you leave it.",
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
		_row(v, "help_step", step[0], Vector2(104, 88), I18n.t(step[1]))
	sheets.heading(v, "Key")
	for row in KEY:
		_row(v, "help_key", row[0], Vector2(60, 48), I18n.t(row[1]))
	if not host.hint.is_empty() and WHY.has(host.said):
		sheets.heading(v, "Why?")
		sheets.text(v, I18n.t(WHY[host.said]), 18).name = "WhyLine"
	for note in NOTES:
		sheets.text(v, I18n.t(note), 18)
	var close: Button = sheets.button(v, I18n.t("Close"), sheets.close_and_return, true)
	close.name = "CloseButton"
	sheets.focus_later(close, true)


## The last hint in one plain sentence.
const WHY := {
	"room": "Count the ways to stand this room's screens on its free squares, none side by side. Every one uses that square.",
	"wind": "The dots and marks along that line show floor that stays open. Only a screen on that square stops the wind.",
	"ahead": "Some squares near it cannot take a screen: one there would shut floor in or leave its room short. So a screen belongs here.",
	"answer": "The simple rules give nothing here. In the only answer, a screen stands on that square.",
	"take": "In the only answer, no screen stands on that square.",
	"unmark": "In the only answer, a screen stands on the square you marked as open.",
}


func _row(parent: Control, group: String, kind: String, dims: Vector2, line: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.add_to_group(group)
	parent.add_child(row)
	var a := HelpArt.new()
	a.kind = kind
	a.pal = sheets.pal
	a.font = sheets.host.f_num
	a.custom_minimum_size = dims
	a.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(a)
	var l: Label = sheets.text(row, line)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
