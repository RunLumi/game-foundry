extends RefCounted
## The "?" sheet: the game in four drawn steps and a key of every mark on the screen. One tap closes it
## and gives focus back to the "?" button. No paragraph is longer than 25 words.

const HelpArt = preload("res://scripts/help_art.gd")
const I18n = preload("res://scripts/i18n.gd")

const STEPS := [
	["step_groups", "Lay groups of three or more: one number in different colors, or numbers in a row in one color."],
	["step_place", "Tap your tiles, then tap the table or a group. Or drag them there."],
	["step_borrow", "After your first play you may take groups apart and build new ones. In the end every group must be whole."],
	["step_out", "No play? Take a tile. The first with an empty hand wins the round."],
]
const KEY := [
	["marks", "Every color has its own mark: fish, sun, leaf and star."],
	["lemon", "The lemon stands for any tile. On the table it shows which one."],
	["fresh", "Yellow ring on the table: laid since your last turn."],
	["bad", "Dashed line: this group is not finished."],
	["chip", "Who plays with you, and how many tiles they still hold."],
	["sort", "Sort your tiles by number or by color."],
	["undo", "Take back one step of your turn."],
	["hint", "Hint: rings the tiles that can go. Press again to lay them."],
]
const NOTES := [
	"There is no clock. Your turn waits, also when you close the game.",
	"Your first play must add up to 30 from your own tiles. The menu can switch this off.",
	"A lemon left in your hand costs 30, any other tile its number.",
	"Every bag is mixed once, before the first turn. Nobody at the table sees it, or your tiles.",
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
