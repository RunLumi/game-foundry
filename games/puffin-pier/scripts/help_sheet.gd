extends RefCounted
## The "?" sheet: the game in three drawn steps and a key of every mark on the screen. One tap closes it
## and gives focus back to the "?" button. No paragraph is longer than 25 words.

const HelpArt = preload("res://scripts/help_art.gd")
const I18n = preload("res://scripts/i18n.gd")

const STEPS := [
	["step_touch", "Put a finger on the table. Your puffin stands just ahead of it and follows."],
	["step_score", "Knock the puck into the far goal. Guard your own."],
	["step_lift", "Lift your finger and everything waits, for as long as you like."],
]
const KEY := [
	["lamps", "Lamps on the rail: one for each goal."],
	["chalk", "Chalk line: how the last goal went in. Replay shows it slowly."],
	["ring", "Dashed ring: put a finger here to go on."],
	["post", "Post or beam: the puck bounces off."],
	["bell", "Bell: the puck leaves it faster."],
	["string", "Lamps above the table: the ones you have won, with a visitor each."],
]
const NOTES := [
	"The birds see the puck a little late and aim a little off. The score never changes how they play.",
	"Two players: one phone between you, a finger each. A helping hand in the menu evens things out.",
	"With a keyboard: hold the arrow keys to move, or the space bar to stand still.",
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
	for note in NOTES:
		sheets.text(v, I18n.t(note), 18)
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
