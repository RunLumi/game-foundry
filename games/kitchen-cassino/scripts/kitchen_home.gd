extends "res://scripts/screen.gd"
## Home is the kitchen table seen from your chair. There is no column of buttons: the three
## relatives are three place settings, the deck starts or carries on a game, the receipt pad
## keeps score, the recipe card has the rules and the enamel mug opens the settings.

const Words = preload("res://scripts/words.gd")
const CardArt = preload("res://scripts/card_art.gd")
const Paint = preload("res://scripts/paint.gd")
const Peg = preload("res://scripts/peg.gd")
const Portraits = preload("res://scripts/portraits.gd")
const Rules = preload("res://scripts/rules.gd")

## The relative a "new game" note is asking about, or -1 when no note is out.
var asking := -1
var note: Control


func build() -> void:
	note = null
	var w := size.x
	var h := size.y
	var m := 8.0
	var four: bool = app.game.settings["four"]
	# The name of the game, on a strip of paper held down with tape.
	var name_text := I18n.t("Kitchen Table Cassino")
	var font := Tokens.title_font()
	var title_px := Tokens.px(26)
	var wide := w - 44.0
	var measured := font.get_multiline_string_size(name_text, HORIZONTAL_ALIGNMENT_CENTER, wide - 16.0, title_px)
	var title_h := maxf(48.0, measured.y + 14.0)
	var tape_w := minf(wide, measured.x + 44.0)
	var title := Control.new()
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(title, Rect2((w - tape_w) / 2.0, m, tape_w, title_h))
	title.draw.connect(func() -> void:
		Paint.paper(title, Rect2(Vector2.ZERO, title.size), Tokens.PAPER, true, true, 11)
		Paint.tape(title, Vector2(6, 6), 34, 13, -0.7)
		Paint.tape(title, Vector2(title.size.x - 6, title.size.y - 6), 34, 13, -0.7))
	var ground := Panel.new()
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ground.add_theme_stylebox_override("panel", Tokens.flat(Tokens.PAPER, 2, Color(0, 0, 0, 0), 0, 0, 0))
	place(ground, Rect2(8, 7, tape_w - 16.0, title_h - 14.0), title)
	var heading := Tokens.label(name_text, 26, Tokens.INK, font, HORIZONTAL_ALIGNMENT_CENTER)
	heading.name = "Title"
	place(heading, Rect2(8, 0, tape_w - 16.0, title_h), title)

	var bottom_h := clampf(h * 0.19, 112.0, 150.0)
	var seat_top := m + title_h + 8.0
	var seat_w := (w - m * 4.0) / 3.0
	seat_w = minf(seat_w, 150.0)
	var plate := seat_w * (0.36 if h < 620.0 else (0.41 if h < 760.0 else 0.45))
	var name_h := Tokens.px(16) * 2.0 + 10.0
	var seat_h := plate * 2.0 + name_h + 16.0
	var lift := 14.0 if h < 620.0 else 24.0
	var gap := (w - seat_w * 3.0) / 4.0
	# A tall phone has room to spare: part of it goes above the chairs.
	var spare := maxf(0.0, h - (m * 2.0 + title_h + 8.0 + lift + seat_h + 6.0 + 230.0 + Tokens.px(20) + 32.0 + bottom_h + 4.0))
	seat_top += spare * 0.4
	# Nan on your left, Uncle Ray across, Great-aunt Dot on your right.
	for i in 3:
		var y := seat_top + (0.0 if i == 1 else lift)
		_seat(i, Rect2(gap + i * (seat_w + gap), y, seat_w, seat_h), plate, name_h)

	var bottom_y := h - bottom_h - m
	var area_top := seat_top + lift + seat_h + 6.0
	var area_h := bottom_y - area_top - 4.0
	var caption_h := Tokens.px(20) + 18.0
	var card_h := clampf(area_h - caption_h - 14.0, 84.0, 230.0)
	var card := Vector2(card_h / 1.42, card_h)
	var deck_w := maxf(card.x + 74.0, 160.0)
	var deck_rect := Rect2((w - deck_w) / 2.0, area_top + maxf(0.0, (area_h - card_h - caption_h - 14.0) / 2.0),
		deck_w, card_h + caption_h + 14.0)
	_deck(deck_rect, card, caption_h, four)

	if app.game.game_open():
		var tag_w := minf((w - deck_w) / 2.0 - 4.0, 112.0)
		var tag_h := Tokens.px(16) * 2.6 + 30.0
		var again := _thing("NewGameTag", I18n.t("New game"),
			Rect2(w - tag_w - 4.0, deck_rect.get_center().y - tag_h / 2.0, maxf(52.0, tag_w), tag_h))
		again.draw.connect(func() -> void:
			Paint.paper(again, Rect2(Vector2.ZERO, again.size), Tokens.PAPER, false, true, 21)
			again.draw_circle(Vector2(again.size.x / 2.0, 8), 3.0, Tokens.ENAMEL_RED, true, -1.0, true))
		_caption(again, I18n.t("New game"), Rect2(4, 14, again.size.x - 8.0, again.size.y - 22.0), 16)
		again.pressed.connect(func() -> void: ask_new_game(int(app.game.settings["level"])))

	var third := (w - m * 4.0) / 3.0
	_pad(Rect2(m, bottom_y + 4.0, third, bottom_h - 4.0))
	_recipe(Rect2(m * 2.0 + third, bottom_y, third, bottom_h))
	_mug(Rect2(m * 3.0 + third * 2.0, bottom_y + 8.0, third, bottom_h - 8.0))

	if asking >= 0:
		_note(asking)


## A thing on the table that can be tapped. It is drawn by hand; the caption names it.
func _thing(node_name: String, said: String, rect: Rect2) -> Button:
	var b := Button.new()
	b.name = node_name
	Tokens.bare(b, said)
	place(b, rect)
	b.button_down.connect(func() -> void: b.position.y += 2.0)
	b.button_up.connect(func() -> void: b.position.y -= 2.0)
	b.focus_entered.connect(b.queue_redraw)
	b.focus_exited.connect(b.queue_redraw)
	b.draw.connect(func() -> void:
		if b.has_focus():
			var ring := StyleBoxFlat.new()
			ring.draw_center = false
			ring.border_color = Tokens.BUTTER
			ring.set_border_width_all(2)
			ring.set_corner_radius_all(10)
			b.draw_style_box(ring, Rect2(Vector2.ZERO, b.size)))
	return b


## A caption on its own slip of paper, inside a thing.
func _caption(parent: Control, text: String, rect: Rect2, size_px: int) -> Label:
	var back := Panel.new()
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_theme_stylebox_override("panel", Tokens.flat(Tokens.PAPER, 3, Color(0, 0, 0, 0), 0, 2, 0))
	place(back, rect, parent)
	var l := Tokens.label(text, size_px, Tokens.INK, Tokens.bold_font(), HORIZONTAL_ALIGNMENT_CENTER)
	l.clip_text = false
	place(l, rect, parent)
	return l


func _seat(who: int, rect: Rect2, plate: float, name_h: float) -> void:
	var picked: bool = who == (app.game.opponent if app.game.game_open() else int(app.game.settings["level"]))
	var b := _thing("Seat%d" % who, Words.opponent(who), rect)
	b.accessibility_description = Words.level_name(who)
	b.set_meta("picked", picked)
	var c := Vector2(rect.size.x / 2.0, 14.0 + plate)
	b.draw.connect(func() -> void:
		# The place mat, woven, and the plate on it.
		var mat := Rect2(c.x - plate - 5.0, c.y - plate - 2.0, plate * 2.0 + 10.0, plate * 2.0 + 4.0)
		var mat_col := Color("#B9794F") if who == 0 else (Color("#8E9C6A") if who == 1 else Color("#A66A72"))
		Paint.paper(b, mat, mat_col)
		for k in int(mat.size.y / 5.0):
			b.draw_line(Vector2(mat.position.x + 3, mat.position.y + 3 + k * 5.0), Vector2(mat.end.x - 3, mat.position.y + 3 + k * 5.0), Color(1, 1, 1, 0.14), 1.0)
		if picked:
			# The cards dealt to them, peeping from under the plate.
			var back := Vector2(plate * 0.62, plate * 0.9)
			for k in 3:
				CardArt.draw_back(b, Rect2(c + Vector2(plate * 0.38 + k * 3.0, -plate * 0.15) - Vector2(0, back.y / 2.0), back), 1.0, -0.2 + k * 0.26)
			b.draw_set_transform_matrix(Transform2D.IDENTITY)
		b.draw_circle(c + Vector2(2, 3), plate, Color(0, 0, 0, 0.22), true, -1.0, true)
		b.draw_circle(c, plate, Tokens.CARD_WHITE, true, -1.0, true)
		b.draw_arc(c, plate * 0.9, 0.0, TAU, 48, Color(Tokens.ENAMEL_BLUE, 0.5), 1.5, true)
		Portraits.draw(b, who, c, plate * 0.8)
		if picked:
			b.draw_arc(c, plate + 3.0, 0.0, TAU, 56, Tokens.BUTTER, 5.0, true)
		# One, two or three pegs: how hard they play.
		var pw := 10.0
		for k in who + 1:
			Peg.draw(b, Rect2(c.x - (who + 1) * (pw + 3.0) / 2.0 + k * (pw + 3.0), 0.0, pw, 22.0), true, 0, false))
	_caption(b, Words.opponent(who), Rect2(1, rect.size.y - name_h, rect.size.x - 2.0, name_h), 16)
	b.pressed.connect(func() -> void: _pick(who))


func _pick(who: int) -> void:
	app.sound("tap")
	var current: int = app.game.opponent if app.game.game_open() else int(app.game.settings["level"])
	if who == current:
		return
	if app.game.game_open():
		ask_new_game(who)
		return
	app.game.settings["level"] = who
	app.game.save()
	rebuild()


func _deck(rect: Rect2, card: Vector2, caption_h: float, four: bool) -> void:
	var words := I18n.t("New game")
	if app.game.in_hand():
		words = I18n.t("Carry on")
	elif app.game.game_open():
		words = I18n.t("Next hand")
	var b := _thing("Deck", words, rect)
	var running: bool = app.game.in_hand()
	b.draw.connect(func() -> void:
		var at := Vector2((b.size.x - card.x) / 2.0, 6.0)
		for k in range(6, 0, -1):
			CardArt.draw_back(b, Rect2(at + Vector2(k * 1.6, k * 1.2), card), 1.0)
		if running:
			CardArt.draw_back(b, Rect2(at + Vector2(-26, 6), card), 3.0, -0.2)
			CardArt.draw_back(b, Rect2(at + Vector2(26, 6), card), 3.0, 0.2)
			CardArt.draw_back(b, Rect2(at, card), 3.0)
			b.draw_set_transform_matrix(Transform2D.IDENTITY)
			Peg.draw(b, Rect2(at.x + card.x / 2.0 - 16.0, 0.0, 32.0, minf(74.0, card.y * 0.6)), true, 0)
		else:
			# Big casino and little casino, the two cards worth fishing for.
			CardArt.draw_face(b, Rect2(at + Vector2(-card.x * 0.26, 2), card), Rules.LITTLE_CASINO, four, 3.0, -0.2)
			CardArt.draw_face(b, Rect2(at + Vector2(card.x * 0.26, 2), card), Rules.BIG_CASINO, four, 4.0, 0.14)
		b.draw_set_transform_matrix(Transform2D.IDENTITY))
	var cw := minf(b.size.x - 8.0, maxf(140.0, card.x + 40.0))
	var label := _caption(b, words, Rect2((rect.size.x - cw) / 2.0, card.y + 16.0, cw, caption_h - 4.0), 20)
	label.name = "DeckWords"
	b.pressed.connect(func() -> void:
		app.sound("page")
		app.pick_up())


func _pad(rect: Rect2) -> void:
	var b := _thing("ReceiptPad", I18n.t("Score"), rect)
	var caption_h := Tokens.px(16) + 12.0
	var pts: Array = app.game.points()
	var them := Words.tag(app.game.level())
	b.draw.connect(func() -> void:
		var pad := Rect2(8, 4, b.size.x - 16.0, b.size.y - caption_h - 8.0)
		for k in [6.0, 3.0]:
			Paint.paper(b, Rect2(pad.position + Vector2(k, k * 0.6), pad.size), Tokens.PAPER_SHADE, false, true, int(k))
		Paint.paper(b, pad, Tokens.PAPER, false, true, 9)
		b.draw_rect(Rect2(pad.position, Vector2(pad.size.x, 9)), Tokens.ENAMEL_RED))
	# What is written on the top sheet: the two scores, ruled like a receipt.
	var sheet := Panel.new()
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.add_theme_stylebox_override("panel", Tokens.flat(Tokens.PAPER, 0, Color(0, 0, 0, 0), 0, 0, 0))
	var writing := Rect2(10, 15, rect.size.x - 20.0, rect.size.y - caption_h - 26.0)
	place(sheet, writing, b)
	var row_h := writing.size.y / 2.0
	sheet.draw.connect(func() -> void:
		for k in 2:
			var y := (k + 1) * row_h - 1.0
			sheet.draw_line(Vector2(0, y), Vector2(sheet.size.x, y), Color(Tokens.SPRING, 0.7), 1.0))
	var font := Tokens.title_font()
	for k in 2:
		var number := Tokens.label(str(pts[k]), 18, Tokens.INK, font, HORIZONTAL_ALIGNMENT_RIGHT, false)
		number.name = "PadPoints%d" % k
		var number_w := ceilf(font.get_string_size(number.text, HORIZONTAL_ALIGNMENT_LEFT, -1, Tokens.px(18)).x) + 2.0
		place(number, Rect2(writing.size.x - number_w, k * row_h, number_w, row_h), sheet)
		var who := Tokens.label(I18n.t("You") if k == 0 else them, 16, Tokens.INK, font, HORIZONTAL_ALIGNMENT_LEFT, false)
		who.clip_text = true
		place(who, Rect2(0, k * row_h, writing.size.x - number_w - 3.0, row_h), sheet)
	_caption(b, I18n.t("Score"), Rect2(2, rect.size.y - caption_h, rect.size.x - 4.0, caption_h), 16)
	b.pressed.connect(func() -> void:
		app.sound("page")
		app.show_pad())


func _recipe(rect: Rect2) -> void:
	var b := _thing("RecipeCardProp", I18n.t("Rules"), rect)
	var caption_h := Tokens.px(16) + 12.0
	b.draw.connect(func() -> void:
		var card := Rect2(4, 8, b.size.x - 8.0, b.size.y - caption_h - 14.0)
		Paint.paper(b, card, Tokens.CARD_WHITE, false, false, 4)
		b.draw_line(card.position + Vector2(0, 14), card.position + Vector2(card.size.x, 14), Tokens.ENAMEL_RED, 1.5)
		var y := card.position.y + 24.0
		while y < card.end.y - 4.0:
			b.draw_line(Vector2(card.position.x, y), Vector2(card.end.x, y), Color(Tokens.ENAMEL_BLUE, 0.25), 1.0)
			y += 10.0
		# A doodle of the move: a card and a peg.
		var s := minf(card.size.y - 20.0, card.size.x * 0.5)
		Icons.draw(b, "build", Rect2(card.get_center() + Vector2(-s / 2.0, -s / 2.0 + 7.0), Vector2(s, s)))
		Paint.tape(b, Vector2(b.size.x / 2.0, 8), 34, 12, 0.08))
	_caption(b, I18n.t("Rules"), Rect2(2, rect.size.y - caption_h, rect.size.x - 4.0, caption_h), 16)
	b.pressed.connect(func() -> void:
		app.sound("page")
		app.open_recipe(0))


func _mug(rect: Rect2) -> void:
	var b := _thing("Mug", I18n.t("Settings"), rect)
	var caption_h := Tokens.px(16) + 12.0
	b.draw.connect(func() -> void:
		var r := minf((b.size.x - 30.0) / 2.0, (b.size.y - caption_h - 10.0) / 2.0)
		var c := Vector2(b.size.x / 2.0 - 7.0, 4.0 + r)
		b.draw_circle(c + Vector2(3, 5), r, Color(0, 0, 0, 0.25), true, -1.0, true)
		b.draw_arc(c + Vector2(r + 3.0, 0), r * 0.42, -PI * 0.62, PI * 0.62, 20, Tokens.CARD_WHITE, 9.0, true)
		b.draw_arc(c + Vector2(r + 3.0, 0), r * 0.42 + 4.0, -PI * 0.6, PI * 0.6, 20, Tokens.ENAMEL_BLUE, 2.0, true)
		b.draw_circle(c, r, Tokens.CARD_WHITE, true, -1.0, true)
		b.draw_arc(c, r - 2.0, 0.0, TAU, 48, Tokens.ENAMEL_BLUE, 4.0, true)
		b.draw_circle(c, r * 0.72, Color("#53321D"), true, -1.0, true)
		b.draw_arc(c, r * 0.52, PI * 1.05, PI * 1.55, 16, Color(1, 1, 1, 0.3), 3.0, true)
		# Chips in the enamel.
		b.draw_circle(c + Vector2(-r * 0.62, r * 0.62), 2.2, Tokens.INK, true, -1.0, true)
		b.draw_circle(c + Vector2(r * 0.2, -r * 0.9), 1.4, Tokens.INK, true, -1.0, true))
	_caption(b, I18n.t("Settings"), Rect2(2, rect.size.y - caption_h, rect.size.x - 4.0, caption_h), 16)
	b.pressed.connect(func() -> void:
		app.sound("tap")
		app.open_drawer())


func ask_new_game(who: int) -> void:
	asking = who
	app.hold()
	rebuild()


## Back closes the note first.
func dismiss() -> bool:
	if asking < 0:
		return false
	asking = -1
	app.hold()
	rebuild()
	return true


func _note(who: int) -> void:
	# A dim cloth over the table, so nothing under the note can be touched.
	for child in get_children():
		if child is Button:
			(child as Button).disabled = true
			(child as Button).mouse_filter = Control.MOUSE_FILTER_IGNORE
			(child as Button).focus_mode = Control.FOCUS_NONE
	var dim := ColorRect.new()
	dim.color = Color(0.06, 0.1, 0.09, 0.72)
	place(dim, Rect2(Vector2.ZERO, size))
	note = Control.new()
	note.name = "Note"
	var w := minf(size.x - 32.0, 330.0)
	var question := I18n.t("Start a new game with {name}? The score goes back to zero.").format({"name": Words.opponent(who)})
	var question_h := Tokens.ui_font().get_multiline_string_size(question, HORIZONTAL_ALIGNMENT_CENTER, w - 40.0, Tokens.px(18)).y + 12.0
	var total := question_h + 2.0 * 60.0 + 44.0
	place(note, Rect2((size.x - w) / 2.0, (size.y - total) / 2.0, w, total))
	note.draw.connect(func() -> void:
		Paint.paper(note, Rect2(Vector2.ZERO, note.size), Tokens.PAPER, true, true, 5)
		Paint.tape(note, Vector2(note.size.x / 2.0, 4), 70, 16, -0.05))
	var back := Panel.new()
	back.add_theme_stylebox_override("panel", Tokens.flat(Tokens.PAPER, 2, Color(0, 0, 0, 0), 0, 0, 0))
	place(back, Rect2(4, 10, w - 8.0, total - 20.0), note)
	place(Tokens.label(question, 18, Tokens.INK, null, HORIZONTAL_ALIGNMENT_CENTER), Rect2(20, 18, w - 40.0, question_h), note)
	var yes := Tokens.paper_button(I18n.t("Yes, deal"), 18, Tokens.ENAMEL_RED, Tokens.PAPER)
	yes.name = "NoteYes"
	place(yes, Rect2(24, question_h + 24.0, w - 48.0, 56), note)
	var no := Tokens.paper_button(I18n.t("Keep playing"), 18)
	no.name = "NoteNo"
	place(no, Rect2(24, question_h + 88.0, w - 48.0, 56), note)
	yes.pressed.connect(func() -> void:
		asking = -1
		app.game.settings["level"] = who
		app.deal(true))
	no.pressed.connect(func() -> void:
		app.sound("tap")
		dismiss())
