extends RefCounted
## The end of a board, with what it was worth, and the record: matches against each of the regulars, and alone.

const Words = preload("res://scripts/words.gd")
const Save = preload("res://scripts/save.gd")
const BoardView = preload("res://scripts/board_view.gd")
const PlatesView = preload("res://scripts/plates_view.gd")
const Look = preload("res://scripts/kit/skin.gd")
const I18n = preload("res://scripts/i18n.gd")

var sheets = null


func _init(s) -> void:
	sheets = s


func open() -> void:
	var host = sheets.host
	var t = host.table
	if not t.over:
		return
	var v: VBoxContainer = sheets._sheet("BoardSheet", host.go_btn)
	Look.label(v, _title(), host.f_title, 26, sheets.pal["ink"])
	if host.is_alone():
		sheets.text(v, I18n.t("Strokes: %d") % t.strokes)
		sheets.text(v, I18n.t("Your best: %d") % host.data["best"])
	else:
		var n: int = t.left(1 - t.winner)
		_line(v, "cream" if t.is_cream(1 - t.winner) else "black", I18n.t("Pieces the other side still had: %d") % n, n)
		if t.queen_by == t.winner:
			_line(v, "queen", I18n.t("The queen, covered"), 3)
		_points(v)
	var next: Button
	if host.is_match_over():
		next = sheets.button(v, I18n.t("New match"), func() -> void:
			sheets.close_sheets()
			host.new_match(), true)
	else:
		next = sheets.button(v, I18n.t("Next board"), func() -> void:
			sheets.close_sheets()
			host.next_board(), true)
	next.name = "NextButton"
	sheets.button(v, I18n.t("Look at the board"), sheets.close_and_return).name = "CloseButton"
	sheets.focus_later(next, true)


func _title() -> String:
	var host = sheets.host
	if host.is_alone():
		return I18n.t("The board is clear.")
	var w: int = host.table.winner
	var mine: bool = host.rival() != "" and w == 0
	if host.is_match_over() and int(host.data["target"]) > 1:
		return I18n.t("You win the match.") if mine else I18n.t("%s wins the match.") % Words.name_of(host, w)
	return I18n.t("You win this board.") if mine else I18n.t("%s wins this board.") % Words.name_of(host, w)


func _line(v: Control, kind: String, line: String, worth: int) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.add_to_group("worth_row")
	v.add_child(row)
	var art := Control.new()
	art.custom_minimum_size = Vector2(36, 36)
	art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	art.draw.connect(func() -> void: BoardView.disc(art, art.size / 2.0, 14.0, kind))
	row.add_child(art)
	var l: Label = sheets.text(row, line)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_number(row, "+%d" % worth)


func _number(row: Control, value: String) -> void:
	var l: Label = Look.label(row, value, sheets.host.f_num, 22, sheets.pal["main"], HORIZONTAL_ALIGNMENT_RIGHT)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.text_direction = Control.TEXT_DIRECTION_LTR
	l.custom_minimum_size.x = 52
	l.size_flags_horizontal = Control.SIZE_SHRINK_END
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER


## The match so far, when it is longer than one board.
func _points(v: Control) -> void:
	var host = sheets.host
	if int(host.data["target"]) == 1:
		return
	sheets.text(v, I18n.t("The match ends at %d points.") % host.data["target"], 16)
	for side in 2:
		var row := HBoxContainer.new()
		v.add_child(row)
		var l: Label = sheets.text(row, Words.name_of(host, side))
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_number(row, str(host.data["points"][side]))


# ── the record ──────────────────────────────────────────────────────────────
func open_record() -> void:
	var host = sheets.host
	var v: VBoxContainer = sheets._sheet("RecordSheet", host.score_btn)
	sheets.heading(v, "Record", 26)
	for who in Save.RIVALS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		row.add_to_group("record_row")
		v.add_child(row)
		var face := TextureRect.new()
		var cut := AtlasTexture.new()
		cut.atlas = PlatesView.FACES
		var s := PlatesView.FACES.get_size().y
		cut.region = Rect2(Words.FACES[who] * s, 0, s, s)
		face.texture = cut
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.custom_minimum_size = Vector2(72, 72)
		face.accessibility_name = Words.NAMES[who]
		row.add_child(face)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(col)
		Look.label(col, Words.NAMES[who], host.f_ui_bold, 20, sheets.pal["ink"])
		sheets.text(col, I18n.t("Matches won: %d of %d") % host.data["record"][who])
	sheets.heading(v, "Alone")
	sheets.text(v, I18n.t("Fewest strokes: %d") % host.data["best"] if host.data["best"] > 0 else I18n.t("No board cleared yet."))
	var close: Button = sheets.button(v, I18n.t("Close"), sheets.close_and_return, true)
	close.name = "CloseButton"
	sheets.focus_later(close, true)
