extends RefCounted
## The "?" sheet: the rules in four small pictures and a key of every mark on the screen. One tap closes it
## and gives focus back to the "?" button. No paragraph is longer than 25 words.

const HelpArt = preload("res://scripts/help_art.gd")
const I18n = preload("res://scripts/i18n.gd")

const STEPS := [
	["step_roll", "Roll both dice. Together they make a number."],
	["step_put", "Put down plates that add up to that number. 9 can be 9, or 4 + 5, or 1 + 2 + 6."],
	["step_one", "When 7 and all higher plates are down, you may roll with one die."],
	["step_end", "When nothing makes your number, the box is over. What still stands is counted. Fewer is better, none is best."],
]
const KEY := [
	["standing", "A plate that stands."],
	["chosen", "You have chosen this plate. It falls with your next roll."],
	["dim", "This plate does not help to make the number."],
	["down", "A plate that is down."],
	["ringed", "The hint means this plate."],
	["dial", "The forecast: how many points will stay up on average when you choose well. Tap it for more."],
	["slip", "Known rolls: the number to make now, and those to come."],
	["hint", "Hint: how many ways there are, then the best one, then it chooses for you."],
	["undo", "One roll back. Only with known rolls."],
	["games", "Alone, two people, larger boxes, and 150 boxes with known rolls."],
	["menu", "Settings, language, backup."],
]
const NOTES := [
	"The dice of a box are fixed before the first roll. Nothing you do changes them.",
	"The harbour master plays the same dice and always takes the best way, without knowing what comes next.",
	"There is no clock. A box stays as you leave it.",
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
