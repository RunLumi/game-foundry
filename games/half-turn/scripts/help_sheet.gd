extends RefCounted
## The "?" sheet: the game in four drawn steps and a key of every mark on the screen. One tap closes it
## and gives focus back to the "?" button. No paragraph is longer than 25 words.

const HelpArt = preload("res://scripts/help_art.gd")
const I18n = preload("res://scripts/i18n.gd")

const STEPS := [
	["step_pin", "Tap a pin to choose it. Then tap an empty square, or pull your finger across several."],
	["step_twin", "Every square you lay brings its twin: the square half a turn round the pin."],
	["step_turn", "So each paper looks the same after half a turn. It must also stay in one piece."],
	["step_full", "Cover the whole board. Each paper keeps exactly one pin."],
]
const KEY := [
	["pin", "A pin. It can sit in a square, on a line or on a corner."],
	["chosen", "The chosen pin has a ring, and its paper is lighter."],
	["away", "Lines across a square: this piece has come away from its pin."],
	["swatch", "Beside the tools: the paper of the chosen pin."],
	["hint", "Hint: first a square, then its pin and why, then the paper itself."],
	["undo", "One step back."],
	["clear", "Take all paper down."],
	["boards", "All boards. You can begin anywhere."],
]
const NOTES := [
	"Tap a square of the chosen paper to take it away, with its twin.",
	"Every board can be covered in exactly one way. You never have to guess.",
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
	if not host.hint.is_empty() and host.said in ["only", "pin", "take"]:
		sheets.heading(v, "Why?")
		sheets.text(v, I18n.t(WHY[host.said]), 18).name = "WhyLine"
	for note in NOTES:
		sheets.text(v, I18n.t(note), 18)
	var close: Button = sheets.button(v, I18n.t("Close"), sheets.close_and_return, true)
	close.name = "CloseButton"
	sheets.focus_later(close, true)


## The last hint in one plain sentence.
const WHY := {
	"only": "For every other pin, the twin of that square is off the board, under a pin, or already taken.",
	"pin": "In the one way to cover this board, that square is part of this pin's paper.",
	"take": "In the one way to cover this board, that square is part of another pin's paper.",
}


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
