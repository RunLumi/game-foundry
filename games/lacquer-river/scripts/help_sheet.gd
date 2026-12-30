extends RefCounted
## The "?" sheet: the rules in three illustrated steps, "Why?" for the last hint, a key of every mark
## on the board, the seven pieces with their moves and their Chinese characters, and rules notes.
## One tap closes it and gives focus back to the "?" button. No paragraph is longer than 25 words.

const HelpArt = preload("res://scripts/help_art.gd")
const I18n = preload("res://scripts/i18n.gd")
const Words = preload("res://scripts/words.gd")
const Look = preload("res://scripts/kit/skin.gd")

const STEPS := [
	["step_points", "Pieces stand where lines cross. Tap one, then tap a dot. Trap their general to win."],
	["step_leg", "A horse first steps straight. If a piece stands there, on its leg, it cannot go that way."],
	["step_cannon", "A cannon takes by jumping over exactly one piece, yours or theirs."],
]
const KEY := [
	["own", "Red with petals: your pieces."],
	["theirs", "Black with two rings: their pieces."],
	["target", "Dot on an empty point, arcs round a piece: where you can go."],
	["selected", "Ring: the piece you picked."],
	["leg", "Bar on a piece: it blocks a horse or an elephant. Hollow dots are the points lost."],
	["screen", "Arc: the cannon jumps from here to there."],
	["last", "Four ticks: the last move, from and to."],
	["hint", "Dashed ring: the hint."],
	["check", "Dashed line and a ring: the piece that gives check, and the general."],
	["cover", "Cross: a piece covers this point, so the general cannot step there."],
	["river", "In the river: the pieces taken so far."],
]
## The pieces in the order they are explained, with their characters: red, then black.
const PIECES := [[1, "帥 將"], [2, "仕 士"], [3, "相 象"], [4, "傌 馬"], [5, "俥 車"], [6, "炮 砲"], [7, "兵 卒"]]
const NOTES := [
	"This game is xiangqi, also called Chinese chess.",
	"The two generals may never face each other on an open line.",
	"No legal move at all is a loss, check or not.",
	"The same position three times is a draw, unless one side gave check every time. That side loses.",
	"60 moves by each side without taking a piece is a draw. So is a game of 400 moves.",
	"Some tournaments forbid chasing a piece for ever. This game does not judge that.",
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
	row.add_child(_art(kind, Vector2(56, 44)))
	var l: Label = sheets.text(row, line)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL


## One piece: its disc, its name with both characters, and its moves.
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


func _row(parent: Control, group: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.add_to_group(group)
	parent.add_child(row)
	return row


## A drawing with the player's choice of face.
func _art(kind: String, dims: Vector2, piece: int = 1) -> Control:
	var host = sheets.host
	var a := HelpArt.new()
	a.kind = kind
	a.v = piece
	a.pal = sheets.pal
	a.face = str(host.face)
	a.font = host.f_face()
	a.custom_minimum_size = dims
	a.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return a
