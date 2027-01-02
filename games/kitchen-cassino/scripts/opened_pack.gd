extends "res://scripts/screen.gd"
## The pack opened after a hand: all fifty-two cards, deal by deal in the order they lay,
## where each one went and who has it now, with the number that shuffled them and the mark
## shown before the first card.

const Words = preload("res://scripts/words.gd")
const Deal = preload("res://scripts/deal.gd")
const CardArt = preload("res://scripts/card_art.gd")

const GAP := 4.0

var _column: VBoxContainer


## [{"card", "deal", "to", "by"}] in pack order: "to" is who it was dealt to (-1 the table),
## "by" who holds it at the end (-1 nobody).
static func listing(state: Dictionary) -> Array:
	var order: Array = Deal.shuffle(int(state["seed"]))
	var plan: Array = Deal.plan(int(state["dealer"]))
	var taken: Array = state["taken"]
	var out: Array = []
	for i in order.size():
		var card := int(order[i])
		var by := -1
		for seat in 2:
			if (taken[seat] as Array).has(card):
				by = seat
		out.append({"card": card, "deal": int(plan[i]["deal"]), "to": int(plan[i]["to"]), "by": by})
	return out


func build() -> void:
	var w := size.x
	var h := size.y
	var m := 8.0
	var foot_h := 60.0 if not Tokens.large else 68.0
	var scroll := ScrollContainer.new()
	scroll.name = "PackScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	place(scroll, Rect2(m, foot_h + m * 2.0, w - m * 2.0, h - foot_h - m * 3.0))
	var paper := PanelContainer.new()
	paper.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := Tokens.flat(Tokens.PAPER, 4, Color(0, 0, 0, 0), 0, 0, 0)
	style.content_margin_left = 10.0
	style.content_margin_right = 10.0
	style.content_margin_top = 10.0
	style.content_margin_bottom = 14.0
	paper.add_theme_stylebox_override("panel", style)
	scroll.add_child(paper)
	_column = VBoxContainer.new()
	_column.add_theme_constant_override("separation", 4)
	paper.add_child(_column)

	var state: Dictionary = app.game.hand
	var them := Words.tag(app.game.level())
	_text(I18n.t("The pack"), 24, Tokens.title_font())
	_text(I18n.t("Mark {mark}").format({"mark": app.game.fingerprint()}), 20, Tokens.title_font()).name = "Mark"
	_text(I18n.t("Number {seed}").format({"seed": str(state["seed"])}), 16).name = "Seed"
	_text(I18n.t("The mark was shown before the first card. It is made from this number and this order."), 16)
	var legend := HBoxContainer.new()
	legend.alignment = BoxContainer.ALIGNMENT_CENTER
	legend.add_theme_constant_override("separation", 6)
	_column.add_child(legend)
	for seat in 2:
		var icon := Control.new()
		icon.custom_minimum_size = Vector2(14, 20)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.draw.connect(func() -> void:
			_triangle(icon, Vector2(7, 10), seat))
		legend.add_child(icon)
		var said := Tokens.label(I18n.t("You took it") if seat == 0 else I18n.t("{name} took it").format({"name": them}),
			16, Tokens.ENAMEL_RED if seat == 0 else Tokens.ENAMEL_BLUE, Tokens.bold_font(), HORIZONTAL_ALIGNMENT_LEFT, false)
		legend.add_child(said)

	var inner := w - m * 2.0 - 20.0
	var columns := 8 if inner >= 420.0 else (5 if Tokens.large and inner < 360.0 else 6)
	var cell_w := clampf(floorf((inner - GAP * (mini(columns, 6) - 1)) / mini(columns, 6)), 38.0, 54.0)
	var card := Vector2(cell_w, round(cell_w * 1.42))
	var four: bool = app.game.settings["four"]
	var all := listing(state)
	for deal_no in range(1, 7):
		var title := _text(I18n.t("Deal {n}").format({"n": deal_no}), 18, Tokens.bold_font())
		title.name = "Deal%d" % deal_no
		var grid := GridContainer.new()
		grid.name = "Cards%d" % deal_no
		grid.columns = columns
		grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		grid.add_theme_constant_override("h_separation", int(GAP))
		grid.add_theme_constant_override("v_separation", 6)
		_column.add_child(grid)
		for entry in all:
			if int(entry["deal"]) == deal_no:
				grid.add_child(_cell(entry, card, them, four))

	var back := Tokens.paper_button(I18n.t("Back to the receipt"), 18, Tokens.BUTTER)
	back.name = "BackButton"
	# At the top: at the foot it would lie where the receipt has "Next hand".
	place(back, Rect2(m, m, w - m * 2.0, foot_h))
	back.pressed.connect(func() -> void:
		app.sound("tap")
		app.show_receipt())


func _cell(entry: Dictionary, card: Vector2, them: String, four: bool) -> Control:
	var cell := VBoxContainer.new()
	cell.add_theme_constant_override("separation", 0)
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var face := Control.new()
	face.custom_minimum_size = card + Vector2(0, 0)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.accessibility_name = Words.card_name(int(entry["card"]))
	face.set_meta("card", int(entry["card"]))
	var by := int(entry["by"])
	face.draw.connect(func() -> void:
		CardArt.draw_face(face, Rect2(Vector2.ZERO, card), int(entry["card"]), four, 1.0))
	cell.add_child(face)
	var under := HBoxContainer.new()
	under.alignment = BoxContainer.ALIGNMENT_CENTER
	under.add_theme_constant_override("separation", 1)
	under.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.add_child(under)
	var to := int(entry["to"])
	var where := I18n.t("Table") if to < 0 else (I18n.t("You") if to == 0 else them)
	var label := Tokens.label(where, 16, Tokens.INK, null, HORIZONTAL_ALIGNMENT_CENTER, false)
	label.name = "Where"
	label.clip_text = true
	label.custom_minimum_size.x = card.x
	under.add_child(label)
	var mark := Control.new()
	mark.custom_minimum_size = Vector2(card.x, 12)
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.draw.connect(func() -> void:
		if by >= 0:
			_triangle(mark, Vector2(mark.size.x / 2.0, 6), by))
	cell.add_child(mark)
	return cell


## Up in red for yours, down in blue for theirs: the way the pegs stand.
func _triangle(ci: CanvasItem, c: Vector2, seat: int) -> void:
	var up := -1.0 if seat == 0 else 1.0
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, up * 6), c + Vector2(6, -up * 5), c + Vector2(-6, -up * 5)]),
		Tokens.ENAMEL_RED if seat == 0 else Tokens.ENAMEL_BLUE)


func _text(words: String, size_px: int, font: Font = null) -> Label:
	var l := Tokens.label(words, size_px, Tokens.INK, font, HORIZONTAL_ALIGNMENT_CENTER)
	_column.add_child(l)
	return l
