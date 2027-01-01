extends RefCounted
## The "?" sheet: the game in four small pictures and a key of every mark on the screen. One tap closes it
## and gives focus back to the "?" button. No paragraph is longer than 25 words.

const HelpArt = preload("res://scripts/help_art.gd")
const I18n = preload("res://scripts/i18n.gd")

const STEPS := [
	["step_pull", "Drag a pumpkin to where you want it. Or tap it, then tap a dot."],
	["step_push", "The badger walks round it by itself. It can only push, never pull, and only one pumpkin at a time."],
	["step_hole", "Roll every pumpkin into a hole. It does not matter which one goes where."],
	["step_stuck", "In a corner without a hole a pumpkin is stuck. Undo as often as you like."],
]
const KEY := [
	["pumpkin", "A pumpkin that is still outside."],
	["home", "A pumpkin in the cellar. It can be rolled out again."],
	["hole", "A hole. There is one for every pumpkin."],
	["dot", "The chosen pumpkin can go here."],
	["ring", "The hint means this pumpkin or this square."],
	["hint", "Hint: which pumpkin, then where to, then the badger does it."],
	["undo", "One step back."],
	["over", "The garden as it was at the beginning."],
	["gardens", "All gardens. You can begin anywhere."],
	["menu", "Settings, language, backup."],
]
const NOTES := [
	"Every garden can be done. Two programs have solved each one.",
	"The hint also knows when a garden cannot be finished any more, and takes you back to where it could.",
	"There is no clock. Every garden stays as you leave it.",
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
