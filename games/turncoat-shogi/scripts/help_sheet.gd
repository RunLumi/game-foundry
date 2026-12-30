extends RefCounted
## The "?" sheet: the rules in three illustrated steps, "Why?" for the last hint, a key of every mark
## on the board, the eight pieces with their moves and their turned-over moves, with their Japanese characters, and rules notes.
## One tap closes it and gives focus back to the "?" button. No paragraph is longer
## than 25 words.

const HelpArt = preload("res://scripts/help_art.gd")
const I18n = preload("res://scripts/i18n.gd")
const Words = preload("res://scripts/words.gd")
const Look = preload("res://scripts/kit/skin.gd")

const STEPS := [
	["step_stitch", "Move by the stitches. A dot is one step; an arrow is as far as the way is clear."],
	["step_take", "Take a piece and its coat turns; it joins your pocket, ready to wear."],
	["step_turn", "In the far rows a piece may turn over and show its crimson lining."],
]
const KEY := [
	["own", "Camel coat: yours. It points up the board."],
	["theirs", "Charcoal coat: theirs. It points down the board."],
	["lining", "Crimson lining: the piece is turned over."],
	["dot", "Chalk dot: a square it can step to."],
	["arrow", "Chalk arrow: a line it can slide along."],
	["knight", "Two short ticks: where a knight jumps."],
	["target", "Dot on an empty square, brackets on a capture: where the piece can go."],
	["selected", "Lifted piece in a chalk ring: the piece you picked."],
	["last", "Corner marks on two squares: the last move, from and to."],
	["hint", "Dashed outline: the hint."],
	["check", "Dashed line and a ring: the piece that gives check, and the king."],
	["cover", "Cross on a square: a piece covers it, so the king cannot step there."],
	["pocket", "Stitched seam: your pocket, where taken pieces wait."],
]
## The pieces in the order they are explained, and how each is written in Japanese.
const PIECES := [[8, "王"], [5, "金"], [4, "銀"], [3, "桂"], [2, "香"], [7, "飛"], [6, "角"], [1, "歩"]]
const NOTES := [
	"Two unturned pawns of one side may not stand on the same file.",
	"A pawn may not be put down to give checkmate at once.",
	"The same position four times is a draw, unless one side gave check every time. That side loses.",
	"A game of 500 moves is a draw.",
	"No legal move at all is a loss, check or not.",
	"There is no entering-king rule.",
]

var sheets = null


func _init(s) -> void:
	sheets = s


func open() -> void:
	var host = sheets.host
	var v: VBoxContainer = sheets._sheet("HelpSheet", host.help_btn)
	sheets.help_root = v
	if host.hint_why != "":  # asked for just now, so it comes first
		sheets.heading(v, "Why?", 26)
		sheets.text(v, host.hint_why).name = "WhyLabel"
	sheets.heading(v, "How to play", 26)
	for step in STEPS:
		_step(v, step[0], I18n.t(step[1]))
	sheets.heading(v, "Key")
	for row in KEY:
		_key(v, row[0], I18n.t(row[1]))
	sheets.heading(v, "Pieces")
	for p in PIECES:
		_piece(v, p)
	sheets.heading(v, "Rules")
	for note in NOTES:
		sheets.text(v, I18n.t(note), 16)
	var close: Button = sheets.button(v, I18n.t("Close"), sheets.close_and_return, true)
	close.name = "CloseButton"
	sheets.focus_later(close, true)


func _step(v: Control, kind: String, line: String) -> void:
	var row := _row(v, "help_step")
	row.add_child(_art(kind, Vector2(104, 80)))
	var l: Label = sheets.text(row, line)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _key(v: Control, kind: String, line: String) -> void:
	var row := _row(v, "help_key")
	row.accessibility_name = line
	row.add_child(_art(kind, Vector2(48, 44)))
	var l: Label = sheets.text(row, line)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL


## One piece: its coat, its name in both scripts and its moves; a turning piece adds its lining
## and the moves it has then.
func _piece(v: Control, p: Array) -> void:
	var t := int(p[0])
	var row := _row(v, "help_piece")
	row.add_child(_art("piece", Vector2(56, 56), t))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	Look.label(col, "%s  %s" % [Words.kind(t), p[1]], sheets.host.f_ui_bold, 18, sheets.pal["ink"])
	sheets.text(col, Words.move_line(t), 16)
	if not t in [5, 8]:
		var lining := _row(col, "help_lining")
		lining.add_child(_art("piece", Vector2(56, 56), t + 8))
		var l: Label = sheets.text(lining, Words.move_line(t + 8), 16)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _row(parent: Control, group: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.add_to_group(group)
	parent.add_child(row)
	return row


## A drawing with the player's face, stitches and Japanese font.
func _art(kind: String, dims: Vector2, piece: int = 1) -> Control:
	var host = sheets.host
	var a := HelpArt.new()
	a.kind = kind
	a.v = piece
	a.pal = sheets.pal
	a.face = str(host.face)
	a.font = host.f_jp if a.face == "japanese" else null
	a.stitches = bool(host.stitches)
	a.custom_minimum_size = dims
	a.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return a
