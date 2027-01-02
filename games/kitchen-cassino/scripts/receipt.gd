extends "res://scripts/screen.gd"
## The end of a hand: a receipt torn from the pad by the fridge. It prints line by line, one
## line per point, and each line shows the cards that earned it when tapped.

const Words = preload("res://scripts/words.gd")
const Paint = preload("res://scripts/paint.gd")
const CardArt = preload("res://scripts/card_art.gd")
const Rules = preload("res://scripts/rules.gd")

const MINI := Vector2(34, 48)
const LINE_MS := 0.09

var printing := false
## The line that is open to show its cards, or -1.
var open_line := -1

var _slow := false
var _room := 0.0
var _side: MarginContainer
var _stub: PanelContainer
var _scroll: ScrollContainer
var _column: VBoxContainer


func _init(owner_app: Control, slowly: bool) -> void:
	super(owner_app)
	_slow = slowly


static func line_name(line: Dictionary) -> String:
	match String(line["key"]):
		"cards":
			return I18n.t("Most cards")
		"spades":
			return I18n.t("Most spades")
		"big":
			return I18n.t("Ten of diamonds")
		"little":
			return I18n.t("Two of spades")
		"ace":
			return Words.card_name(int((line["cards"] as Array)[0]))
	return I18n.t("Sweep")


func build() -> void:
	var w := size.x
	var h := size.y
	var m := 8.0
	var foot_h := 60.0 if not Tokens.large else 72.0
	var verdict := verdict_text()
	var paper_w := minf(w - m * 2.0, 420.0)
	var stub_h := Tokens.px(20) * 1.35 * 2.0 + Tokens.px(16) * 1.35 + 16.0
	if verdict != "":
		stub_h += Tokens.title_font().get_multiline_string_size(verdict, HORIZONTAL_ALIGNMENT_CENTER, paper_w - 28.0, Tokens.px(20)).y + 4.0
	_scroll = ScrollContainer.new()
	_scroll.name = "ReceiptScroll"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	place(_scroll, Rect2(m, m, w - m * 2.0, h - foot_h - stub_h - m * 3.0))
	var paper := PanelContainer.new()
	paper.name = "Paper"
	paper.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	paper.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var style := Tokens.flat(Tokens.PAPER, 0, Color(0, 0, 0, 0), 0, 0, 0)
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.content_margin_top = 6.0
	style.content_margin_bottom = 2.0
	paper.add_theme_stylebox_override("panel", style)
	var side := MarginContainer.new()
	_side = side
	_room = h - foot_h - stub_h - m * 3.0
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for edge in ["margin_left", "margin_right"]:
		side.add_theme_constant_override(edge, int(clampf((w - 420.0) / 2.0, 2.0, 200.0)))
	_scroll.add_child(side)
	side.add_child(paper)
	_column = VBoxContainer.new()
	_column.layout_direction = I18n.direction()
	_column.add_theme_constant_override("separation", 0)
	paper.add_child(_column)

	var game = app.game
	var score: Dictionary = game.score()
	var them := Words.tag(game.level())
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	_column.add_child(head)
	var shop := Tokens.label(I18n.t("Kitchen Table"), 22, Tokens.INK, Tokens.title_font())
	shop.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(shop)
	var number := Tokens.label(I18n.t("Hand {n}").format({"n": game.hand_number()}), 16, Tokens.INK, null, HORIZONTAL_ALIGNMENT_RIGHT, false)
	number.name = "HandNumber"
	head.add_child(number)
	_rule()
	var left: Dictionary = game.residue()
	if not left.is_empty() and int(left["seat"]) >= 0:
		var marks := {"name": Words.opponent(game.level()), "n": (left["cards"] as Array).size()}
		_text(I18n.t("You took last and got the cards left: {n}.").format(marks) if int(left["seat"]) == 0
			else I18n.t("{name} took last and got the cards left: {n}.").format(marks), 16)
		_rule()
	var lines: Array = score["lines"]
	var printed: Array = []
	for i in lines.size():
		printed.append(_line(i, lines[i], them))
	# The stub under the lines: this hand and the game so far.
	var stub := PanelContainer.new()
	_stub = stub
	stub.name = "Stub"
	var stub_style := Tokens.flat(Tokens.PAPER, 0, Color(0, 0, 0, 0), 0, 0, 0)
	stub_style.content_margin_left = 14.0
	stub_style.content_margin_right = 14.0
	stub_style.content_margin_top = 8.0
	stub_style.content_margin_bottom = 6.0
	stub.add_theme_stylebox_override("panel", stub_style)
	place(stub, Rect2((w - paper_w) / 2.0, h - foot_h - stub_h - m * 2.0, paper_w, stub_h))
	# A perforation above it and the torn edge of the pad below.
	stub.draw.connect(func() -> void:
		var x := 4.0
		while x < stub.size.x - 4.0:
			stub.draw_line(Vector2(x, 2), Vector2(x + 6.0, 2), Tokens.SPRING, 1.5)
			x += 10.0
		var teeth := int(stub.size.x / 10.0)
		var step := stub.size.x / teeth
		for i in teeth:
			stub.draw_colored_polygon(PackedVector2Array([Vector2(i * step, stub.size.y - 0.5), Vector2((i + 1) * step, stub.size.y - 0.5),
				Vector2((i + 0.5) * step, stub.size.y + 6.0)]), Tokens.PAPER))
	var totals := VBoxContainer.new()
	totals.add_theme_constant_override("separation", 0)
	stub.add_child(totals)
	var grid := GridContainer.new()
	grid.name = "Totals"
	grid.columns = 3
	grid.add_theme_constant_override("v_separation", 0)
	totals.add_child(grid)
	var total: Array = score["total"]
	var points: Array = game.points()
	var rows := [["", I18n.t("You"), them],
		[I18n.t("This hand"), str(total[0]), str(total[1])],
		[I18n.t("Game to {t}").format({"t": game.target()}), str(points[0]), str(points[1])]]
	for r in rows.size():
		for c in 3:
			var cell := Tokens.label(rows[r][c], 16 if r == 0 or c == 0 else 20, Tokens.INK,
				Tokens.title_font() if c > 0 and r > 0 else Tokens.bold_font(),
				HORIZONTAL_ALIGNMENT_LEFT if c == 0 else HORIZONTAL_ALIGNMENT_RIGHT, c == 0)
			cell.name = "Total_%d_%d" % [r, c]
			if c == 0:
				cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			else:
				cell.custom_minimum_size.x = 56.0
			grid.add_child(cell)
	if verdict != "":
		var said := Tokens.label(verdict, 20, Tokens.INK, Tokens.title_font(), HORIZONTAL_ALIGNMENT_CENTER)
		said.name = "Verdict"
		totals.add_child(said)

	_footer(Rect2(m, h - foot_h - m, w - m * 2.0, foot_h))
	_side.minimum_size_changed.connect(_close_up)
	_close_up.call_deferred()
	if _slow:
		_slow = false
		_print(printed)
	else:
		_wait_for_review()


## Brings the stub up under the lines when they do not fill the room above it.
func _close_up() -> void:
	if not is_instance_valid(_scroll) or not is_instance_valid(_stub):
		return
	_scroll.size.y = minf(_room, _side.get_combined_minimum_size().y)
	_stub.position.y = _scroll.position.y + _scroll.size.y
	# Its words were first measured with no width; now that they are laid out it can be short.
	_stub.size.y = 0.0


func verdict_text() -> String:
	var winner := int(app.game.match_state.get("winner", -1))
	var points: Array = app.game.points()
	if winner == 0:
		return I18n.t("You win the game, {a} to {b}.").format({"a": points[0], "b": points[1]})
	if winner == 1:
		return I18n.t("{name} wins the game, {a} to {b}.").format({"name": Words.opponent(app.game.level()), "a": points[1], "b": points[0]})
	if maxi(points[0], points[1]) >= app.game.target():
		return I18n.t("Both reached {t} with the same score. One more hand.").format({"t": app.game.target()})
	return ""


func _text(words: String, size_px: int, font: Font = null) -> Label:
	var l := Tokens.label(words, size_px, Tokens.INK, font, HORIZONTAL_ALIGNMENT_CENTER)
	_column.add_child(l)
	return l


func _rule() -> void:
	var rule := Control.new()
	rule.custom_minimum_size.y = 8.0
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rule.draw.connect(func() -> void:
		var x := 0.0
		while x < rule.size.x:
			rule.draw_line(Vector2(x, 4), Vector2(minf(x + 6.0, rule.size.x), 4), Tokens.SPRING, 1.5)
			x += 10.0)
	_column.add_child(rule)


func _line(index: int, line: Dictionary, them: String) -> Control:
	var seat := int(line["seat"])
	var counts: Array = line.get("count", [0, 0])
	var title := line_name(line)
	if seat < 0 and line["key"] == "cards":
		title = I18n.t("Nobody gets the cards: {n} each.").format({"n": counts[0]})
	elif seat < 0 and line["key"] == "spades":
		title = I18n.t("Nobody gets the spades.")
	var who := "" if seat < 0 else (I18n.t("You") if seat == 0 else them)
	var b := Button.new()
	b.name = "Line%d" % index
	Tokens.bare(b, title)
	b.accessibility_name = I18n.t("{what}: {who}, {points}").format({"what": title, "who": who, "points": int(line["points"])}) if seat >= 0 else title
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	var pressed := Tokens.flat(Tokens.PAPER_SHADE, 4, Color(0, 0, 0, 0), 0, 0, 0)
	b.add_theme_stylebox_override("pressed", pressed)
	if index == open_line:
		for k in ["normal", "hover"]:
			b.add_theme_stylebox_override(k, pressed)
	var font := Tokens.ui_font()
	var who_w := 76.0 if Tokens.large else 64.0
	var points_w := 34.0
	var width := minf(size.x - 16.0, 420.0) - 32.0
	var title_w := width - (who_w + points_w if seat >= 0 else 0.0) - 26.0
	var tall := maxf(44.0, font.get_multiline_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, title_w - 4.0, Tokens.px(18)).y + 10.0)
	b.custom_minimum_size.y = tall
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override("separation", 4)
	b.add_child(row)
	var name_label := Tokens.label(title, 18)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	row.add_child(_cards_mark(index))
	if seat >= 0:
		var side := Tokens.label(who, 16, Tokens.ENAMEL_RED if seat == 0 else Tokens.ENAMEL_BLUE, Tokens.bold_font(), HORIZONTAL_ALIGNMENT_RIGHT, false)
		side.custom_minimum_size.x = who_w
		side.clip_text = true
		row.add_child(side)
		var points := Tokens.label(str(line["points"]), 22, Tokens.INK, Tokens.title_font(), HORIZONTAL_ALIGNMENT_RIGHT, false)
		points.custom_minimum_size.x = points_w
		row.add_child(points)
	_column.add_child(b)
	var detail := VBoxContainer.new()
	detail.name = "Detail%d" % index
	detail.visible = index == open_line
	_column.add_child(detail)
	if index == open_line:
		_fill_detail(detail, line)
	b.pressed.connect(func() -> void: toggle_line(index))
	return b


## Two little cards: this line opens onto the cards that earned it. The open line's are lifted.
func _cards_mark(index: int) -> Control:
	var mark := Control.new()
	mark.name = "CardsMark"
	mark.custom_minimum_size = Vector2(22, 22)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.draw.connect(func() -> void:
		var lift := 2.0 if open_line == index else 0.0
		for k in 2:
			var card := Rect2(2.0 + k * 7.0, 4.0 - k * lift, 11, 15)
			mark.draw_rect(card, Tokens.CARD_WHITE)
			mark.draw_rect(card, Tokens.SOFT_INK, false, 1.4)
		Paint.draw_suit(mark, 3, Vector2(14.5, 11.5 - lift), 7.0, Tokens.SOFT_INK))
	return mark


## The cards that earned a line, drawn under it.
func toggle_line(index: int) -> void:
	app.sound("tap")
	var lines: Array = app.game.score()["lines"]
	open_line = -1 if open_line == index else index
	for i in lines.size():
		var detail := _column.get_node("Detail%d" % i) as VBoxContainer
		var button := _column.get_node("Line%d" % i) as Button
		for child in detail.get_children():
			detail.remove_child(child)
			child.queue_free()
		detail.visible = i == open_line
		if i == open_line:
			_fill_detail(detail, lines[i])
		var fill: StyleBox = Tokens.flat(Tokens.PAPER_SHADE, 4, Color(0, 0, 0, 0), 0, 0, 0) if i == open_line else StyleBoxEmpty.new()
		for k in ["normal", "hover"]:
			button.add_theme_stylebox_override(k, fill)
		(button.find_child("CardsMark", true, false) as Control).queue_redraw()


func _fill_detail(detail: VBoxContainer, line: Dictionary) -> void:
	var counts: Array = line.get("count", [0, 0])
	if line["key"] in ["cards", "spades"]:
		var said := Tokens.label(I18n.t("You {a}, {name} {b}").format({"a": counts[0], "b": counts[1], "name": Words.tag(app.game.level())}),
			16, Tokens.INK, Tokens.bold_font(), HORIZONTAL_ALIGNMENT_CENTER)
		said.name = "Counts"
		detail.add_child(said)
	var cards: Array = line.get("cards", [])
	if cards.is_empty():
		return
	var flow := HFlowContainer.new()
	flow.name = "Cards"
	flow.alignment = FlowContainer.ALIGNMENT_CENTER
	flow.add_theme_constant_override("h_separation", 4)
	flow.add_theme_constant_override("v_separation", 4)
	detail.add_child(flow)
	var four: bool = app.game.settings["four"]
	for c in cards:
		var view := Control.new()
		view.custom_minimum_size = MINI
		view.mouse_filter = Control.MOUSE_FILTER_IGNORE
		view.accessibility_name = Words.card_name(int(c))
		view.draw.connect(func() -> void:
			CardArt.draw_face(view, Rect2(Vector2.ZERO, MINI), int(c), four, 1.0))
		flow.add_child(view)


func _footer(rect: Rect2) -> void:
	var home := icon_button("home", I18n.t("Home"), Rect2(rect.position.x, rect.position.y + (rect.size.y - 56.0) / 2.0, 56, 56))
	home.name = "HomeButton"
	home.pressed.connect(func() -> void:
		app.sound("tap")
		app.show_home())
	var left := rect.position.x + 64.0
	var wide := (rect.size.x - 64.0 - 8.0) / 2.0
	var pack := Tokens.paper_button(I18n.t("Open the pack"), 18)
	pack.name = "OpenPack"
	place(pack, Rect2(left, rect.position.y, wide, rect.size.y))
	pack.pressed.connect(func() -> void:
		app.sound("page")
		app.show_pack())
	var over: bool = not app.game.game_open()
	var next := Tokens.paper_button(I18n.t("New game") if over else I18n.t("Next hand"), 18, Tokens.BUTTER)
	next.name = "NextHand"
	place(next, Rect2(left + wide + 8.0, rect.position.y, wide, rect.size.y))
	next.pressed.connect(func() -> void:
		app.sound("page")
		app.deal(over))


func _print(lines: Array) -> void:
	printing = true
	for line in lines:
		(line as Control).modulate.a = 0.0
	for line in lines:
		await get_tree().create_timer(LINE_MS).timeout
		if not is_inside_tree() or app.screen != self:
			return
		if is_instance_valid(line):
			(line as Control).modulate.a = 1.0
			_scroll.ensure_control_visible(line)
			app.sound("tap")
	printing = false
	if int(app.game.match_state.get("winner", -1)) >= 0:
		app.sound("solve")
	_wait_for_review()


## A review is only asked for at rest, after the receipt has been on screen a while.
func _wait_for_review() -> void:
	if app.instant or not is_inside_tree():
		return
	await get_tree().create_timer(3.0).timeout
	if is_inside_tree() and app.screen == self:
		app.maybe_review()
