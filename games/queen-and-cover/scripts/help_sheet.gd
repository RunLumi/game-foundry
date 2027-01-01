extends RefCounted
## The "?" sheet: how to shoot, how to win, in drawn steps; the queen; what goes wrong; a key of every mark. One tap
## closes it and gives focus back. No paragraph is longer than 25 words.

const HelpArt = preload("res://scripts/help_art.gd")
const I18n = preload("res://scripts/i18n.gd")

const STEPS := [
	["step_slide", "Slide the striker along its line."],
	["step_aim", "Touch the board where it should go. The two arrows turn the line a little."],
	["step_shoot", "Set the strength and tap Shoot."],
	["step_goal", "Be the first to pocket your nine pieces. Each one you pocket gives you another stroke."],
]
const QUEEN := [
	["queen_free", "The queen: after your first piece you may pocket her."],
	["queen_cover", "Then cover her: your next stroke has to pocket one of your pieces. Without a cover she comes back."],
	["queen_last", "Nobody can finish before the queen is covered. Until then the last piece comes back and the turn is over."],
]
const TROUBLE := [
	["foul", "Striker in a pocket: what you just pocketed and one piece more come back, and your turn is over."],
	["other", "A piece of the other side stays down. If it was their last one, they win the board."],
]
const KEY := [
	["ghost", "Circle on the line: where the striker meets a piece. The arrow shows where the piece goes."],
	["track", "Line in the powder: where each piece went in the last stroke."],
	["plate", "A plate: pieces still on the board. A thick frame means it is their turn."],
	["hint", "Hint: sets a stroke and says what it does."],
	["back", "Take back your last stroke. Its lines stay in the powder."],
	["score", "Record."],
]
const NOTES := [
	"A board is worth one point for each piece the other side still has, and three for the queen if the winner covered her.",
	"Who begins has the cream pieces. That changes from board to board.",
	"Alone, all pieces are yours. Clear the board in as few strokes as you can.",
	"Two players pass the phone. The board turns round by itself.",
	"Nilu, Homi and Tara play with the same striker as you, and their hands are not perfectly steady.",
	"There is no clock. Your turn waits, also when you close the game.",
]

var sheets = null


func _init(s) -> void:
	sheets = s


func open() -> void:
	var host = sheets.host
	var v: VBoxContainer = sheets._sheet("HelpSheet", host.help_btn)
	sheets.help_root = v
	sheets.heading(v, "How to play", 26)
	for step in STEPS:
		_row(v, "help_step", step[0], Vector2(104, 84), I18n.t(step[1]))
	sheets.heading(v, "The queen")
	for row in QUEEN:
		_row(v, "help_queen", row[0], Vector2(104, 72), I18n.t(row[1]))
	sheets.heading(v, "What can go wrong")
	for row in TROUBLE:
		_row(v, "help_trouble", row[0], Vector2(104, 72), I18n.t(row[1]))
	sheets.heading(v, "Key")
	for row in KEY:
		_row(v, "help_key", row[0], Vector2(64, 54), I18n.t(row[1]))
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
