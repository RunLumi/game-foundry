extends RefCounted
## The "?" sheet: the game in four drawn steps and a key of every mark on the screen. One tap closes it
## and gives focus back to the "?" button. No paragraph is longer than 25 words.

const HelpArt = preload("res://scripts/help_art.gd")
const I18n = preload("res://scripts/i18n.gd")

const STEPS := [
	["step_roll", "Everybody rolls under a mug. You see only your own dice."],
	["step_claim", "Say how many dice of one number are on the whole table. The next claim must be bigger."],
	["step_doubt", "Too big? Doubt it. The mugs go up and the dice are counted."],
	["step_lose", "Too few dice: whoever claimed loses one. Enough: whoever doubted does. The last one with dice wins."],
]
const KEY := [
	["fish", "The claim is the fish. Every mark on the board is one die on the table."],
	["ghost", "Dashed: the claim you are putting together."],
	["likely", "Tinted: with your dice in mind, a fish this big is right at least half the time."],
	["wild", "A one with a fish counts as every number. The menu can switch this off."],
	["ring", "Red ring: this die counts."],
	["mug", "How many dice are under a mug."],
	["hint", "Hint: how often a claim is right, and what to do."],
	["log", "Log book: whose fish were too big, and every die so far."],
]
const NOTES := [
	"Bigger means more dice, or as many of a higher number.",
	"Exactly: you say the claim is right to the die. If so, all others lose one. If not, you do.",
	"All dice are rolled before anybody speaks. The others know only their own, like you.",
	"There is no clock. Your turn waits, also when you close the game.",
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
