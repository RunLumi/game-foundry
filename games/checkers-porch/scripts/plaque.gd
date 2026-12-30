extends RefCounted
## A player's plaque: name and temperament, pieces on the board, and the count taken.
## On short screens (compact) it collapses to one line: "June · Gentle · Taken: 1".
const P = preload("res://scripts/palette.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Fit = preload("res://scripts/fit.gd")
const I18n = preload("res://scripts/i18n.gd")

var panel: PanelContainer
var title: Label
var sub: Label
var taken: Label


func build(page: Control, f_display: Font, f_ui: Font, f_ui_bold: Font) -> void:
	panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Look.box(P.HAINT_DEEP, 16, P.EDGE, 1, P.SHADOW, 10, Vector2(0, 4), Vector4(14, 7, 14, 7)))
	page.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	panel.add_child(row)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(left)
	title = Look.label(left, "", f_display, 24, P.IVORY)
	sub = Look.label(left, "", f_ui, 16, P.MIST)
	taken = Look.label(row, "", f_ui_bold, 16, P.LANTERN, HORIZONTAL_ALIGNMENT_RIGHT, false)
	taken.size_flags_horizontal = Control.SIZE_SHRINK_END
	for l in [title, sub, taken]:
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		# "June · …" starts with Latin letters; the line still runs the way the language does.
		l.text_direction = Control.TEXT_DIRECTION_INHERITED
	# No line of a plaque pushes the page off the screen, however wide the device's letters are.
	title.clip_text = true
	sub.clip_text = true
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL


## head is the name, detail the temperament or colour; on_board and taken_count feed the copy.
## Long languages step the text down, never under 16 px.
func show_text(head: String, detail: String, on_board: int, taken_count: int, compact: bool, wide: float) -> void:
	sub.visible = not compact
	var room := panel.get_theme_stylebox("panel") as StyleBoxFlat
	room.content_margin_top = 2.0 if compact else 7.0
	room.content_margin_bottom = 2.0 if compact else 7.0
	taken.visible = not compact
	var took := I18n.t("Taken: %d") % taken_count
	title.text = "%s · %s" % [head, detail]
	if compact:
		title.text += " · " + took
		Fit.text(title, title.text, 20, wide)
		if Fit.width(title, title.text) > wide:  # a wide script at 16 px: the count goes, the board shows it
			title.text = "%s · %s" % [head, detail]
			Fit.text(title, title.text, 20, wide)
		return
	sub.text = I18n.t("On the board: %d") % on_board
	taken.text = took
	Fit.text(taken, took, 16, wide * 0.45)
	var left := wide - Fit.width(taken, took) - 14.0
	Fit.text(sub, sub.text, 16, left)
	Fit.text(title, title.text, 22, left)
