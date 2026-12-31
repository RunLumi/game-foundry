extends RefCounted
## The "?" sheet: the game in three drawn steps and a key of every mark on the screen. One tap closes it
## and gives focus back to the "?" button. No paragraph is longer than 25 words.

const HelpArt = preload("res://scripts/help_art.gd")
const I18n = preload("res://scripts/i18n.gd")

const STEPS := [
	["step_pick", "Tap a piece in the drawer, then tap its place. Or drag it there."],
	["step_back", "A piece that does not belong goes back to its drawer. Nothing gets lost."],
	["step_figures", "Some pieces are sawn as figures. They are easy to spot, and so is the hole they fit."],
]
const KEY := [
	["tab_rim", "Rim pieces: they have a straight side."],
	["tab_figures", "Figures."],
	["tab_tone", "The rest, from light to dark."],
	["marked", "Red outline: a chosen piece, or the place a hint has marked."],
	["star", "Star on a box: finished, one for each number of pieces."],
	["bar", "Brass bar on a box: begun, and how far."],
]
const NOTES := [
	"Every picture is sawn anew each time you start it, so no two games have the same pieces.",
	"Hint marks the place. Press it again and the piece is set for you, as often as you like.",
	"The menu can show the cut lines or a faint picture on the board, or hide the lid.",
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
