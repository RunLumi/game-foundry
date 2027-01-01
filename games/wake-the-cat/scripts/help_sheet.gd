extends RefCounted
## The "?" sheet: the game in four drawn steps and a key of every mark on the screen. One tap closes it
## and gives focus back to the "?" button. No paragraph is longer than 25 words.

const HelpArt = preload("res://scripts/help_art.gd")
const I18n = preload("res://scripts/i18n.gd")

const STEPS := [
	["step_tap", "Tap a square in the light: a mirror. Tap again to turn it, and once more to take it back."],
	["step_cat", "Send the light to the cat. Every mirror is needed."],
	["step_flowers", "Flowers want light too. It goes right through them."],
	["step_baby", "The baby must stay in the dark."],
]
const KEY := [
	["window", "A window. The light comes in here."],
	["mirror", "Your mirror. Both sides reflect. You can pull it to another square."],
	["nailed", "A mirror with nails stays as it is."],
	["glass", "Glass lets the light through and turns it as well."],
	["furniture", "Furniture stops the light."],
	["hint", "Hint: where to look, then the square, then the mirror itself."],
	["undo", "One step back."],
	["clear", "Take all mirrors back."],
	["rooms", "The house, with all rooms. You can begin anywhere."],
]
const NOTES := [
	"Every room can be done in exactly one way. You never have to guess which way is meant.",
	"There is no clock. Every room stays as you leave it.",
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
