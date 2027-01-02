extends "res://scripts/screen.gd"
## The rules, written on a recipe card. Nothing scrolls past in sections: the card is turned
## over, one short face at a time: the three moves (take, build, lay down), then bigger builds,
## scoring, the marks on the table and a last face that says why the lamp marked what it
## marked. The card ends above the place of the move button, so a second tap on "Back to the
## table" cannot play a move.

const Words = preload("res://scripts/words.gd")
const Paint = preload("res://scripts/paint.gd")
const Peg = preload("res://scripts/peg.gd")
const CardArt = preload("res://scripts/card_art.gd")
const SumRow = preload("res://scripts/sum_row.gd")

const TAKE := 0
const BUILD := 1
const LAY := 2
const RAISE := 3
const SCORING := 4
const MARKS := 5
const WHY := 6
const FACES := 7
## Everything a player can see on the table that needs naming.
const KEYS := ["peg_mine", "peg_theirs", "peg_two", "glow", "sweep", "pack", "hint"]

var face := 0

## A short phone: smaller pictures and 16 px words, so every face still fits.
var _short := false
var _card: Control
var _column: VBoxContainer


func _init(owner_app: Control, start: int = 0) -> void:
	super(owner_app)
	mouse_filter = Control.MOUSE_FILTER_STOP
	face = clampi(start, 0, FACES - 1)


static func title_of(which: int) -> String:
	match which:
		TAKE:
			return I18n.t("Take")
		BUILD:
			return I18n.t("Build")
		LAY:
			return I18n.t("Lay down")
		RAISE:
			return I18n.t("Bigger builds")
		SCORING:
			return I18n.t("Scoring")
		MARKS:
			return I18n.t("The marks")
	return I18n.t("Why?")


func turn(by: int) -> void:
	var next := face + by
	if next < 0:
		return
	if next >= FACES:
		app.close_overlay()
		return
	face = next
	app.sound("page")
	rebuild()
	if not app.still() and _card != null:
		_card.pivot_offset = _card.size / 2.0
		_card.scale = Vector2(0.05, 1.0)
		_card.create_tween().tween_property(_card, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func build() -> void:
	_short = size.y < 620.0
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.09, 0.08, 0.86)
	place(dim, Rect2(Vector2.ZERO, size))
	var w := minf(size.x - 20.0, 440.0)
	# The strip where the play screen has its move buttons is left bare.
	var clear := (72.0 if Tokens.large else 64.0) + 16.0
	var h := minf(size.y - clear - 8.0, 660.0)
	_card = Panel.new()
	_card.name = "Card"
	_card.add_theme_stylebox_override("panel", Tokens.flat(Tokens.CARD_WHITE, 6, Color(0, 0, 0, 0), 0, 8, 0))
	place(_card, Rect2((size.x - w) / 2.0, maxf(8.0, (size.y - clear - h) / 2.0), w, h))
	var head := maxf(60.0, Tokens.px(24) * 1.5 + 20.0)
	_card.draw.connect(func() -> void:
		_card.draw_line(Vector2(0, head), Vector2(w, head), Tokens.ENAMEL_RED, 1.6)
		var y := head + 30.0
		while y < h - 76.0:
			_card.draw_line(Vector2(0, y), Vector2(w, y), Color(Tokens.ENAMEL_BLUE, 0.13), 1.0)
			y += 27.0
		Paint.tape(_card, Vector2(26, 4), 52, 15, -0.5))
	var title := Tokens.label(title_of(face), 24, Tokens.INK, Tokens.title_font(), HORIZONTAL_ALIGNMENT_CENTER)
	title.name = "FaceTitle"
	place(title, Rect2(58, 2, w - 116.0, head - 4.0), _card)
	var close := icon_button("close", I18n.t("Back to the table"), Rect2(w - 56.0, (head - 50.0) / 2.0, 50, 50), _card)
	close.name = "CloseRecipe"
	close.pressed.connect(func() -> void:
		app.sound("tap")
		app.close_overlay())

	var foot := 64.0 if not Tokens.large else 72.0
	var scroll := ScrollContainer.new()
	scroll.name = "FaceScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	place(scroll, Rect2(14, head + 6.0, w - 28.0, h - head - foot - 24.0), _card)
	_column = VBoxContainer.new()
	_column.layout_direction = I18n.direction()
	_column.name = "Face%d" % face
	_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_column.alignment = BoxContainer.ALIGNMENT_CENTER
	_column.add_theme_constant_override("separation", 4 if _short else 8)
	scroll.add_child(_column)
	match face:
		TAKE:
			_take()
		BUILD:
			_build_face()
		LAY:
			_lay()
		RAISE:
			_raise()
		SCORING:
			_scoring()
		MARKS:
			_marks()
		_:
			_why()

	var y := h - foot - 10.0
	if face > 0:
		var previous := icon_button("back", I18n.t("Turn back"), Rect2(12, y + (foot - 52.0) / 2.0, 52, 52), _card)
		previous.name = "TurnBack"
		previous.pressed.connect(turn.bind(-1))
	var last := face == FACES - 1
	var next := Tokens.paper_button(I18n.t("Back to the table") if last else I18n.t("Turn over"), 18, Tokens.BUTTER)
	next.name = "TurnOver"
	var nx := 120.0
	place(next, Rect2(nx, y, w - nx - 12.0, foot), _card)
	next.pressed.connect(turn.bind(1))
	var dots := Control.new()
	dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(dots, Rect2(68, y, 48, foot), _card)
	dots.draw.connect(func() -> void:
		for i in FACES:
			var c := Vector2(6.0 + (i % 4) * 12.0, dots.size.y / 2.0 - 7.0 + (i / 4) * 14.0)
			if i == face:
				dots.draw_circle(c, 5.0, Tokens.ENAMEL_RED, true, -1.0, true)
			else:
				dots.draw_arc(c, 4.0, 0.0, TAU, 12, Tokens.INK, 1.2, true))


func _say(words: String, size_px: int = 18, font: Font = null) -> Label:
	var l := Tokens.label(words, 16 if _short else size_px, Tokens.INK, font, HORIZONTAL_ALIGNMENT_CENTER)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_column.add_child(l)
	return l


func _row(items: Array, height: float = 66.0) -> Control:
	if _short:
		height = minf(height, 42.0)
	var row := SumRow.new()
	row.grow = height / 34.0
	row.custom_minimum_size.y = height
	row.setup(items, app.game.settings["four"])
	_column.add_child(row)
	return row


func _take() -> void:
	# An eight takes a five and a three.
	_row([{"card": 46}, {"mark": "="}, {"card": 17}, {"mark": "+"}, {"card": 2}]).name = "DrawTake"
	_say(I18n.t("A card takes table cards with its number, or cards that add up to it."))
	_row([{"card": 12}, {"mark": "="}, {"card": 25}], 58.0)
	_say(I18n.t("A picture card takes one card of its own rank."))
	_say(I18n.t("A take that leaves the table empty is a sweep."))


func _build_face() -> void:
	# Three and four pegged as seven, with a seven kept in the hand.
	_row([{"card": 15}, {"mark": "+"}, {"card": 42}, {"mark": "="}, {"peg": 7}]).name = "DrawBuild"
	_say(I18n.t("Peg cards together to take on a later turn. You must still hold a card of that number."))
	_say(I18n.t("Anyone holding that number may take the build, you or the computer."))
	_say(I18n.t("Our choice: one build of each number on the table."), 16, Tokens.bold_font())
	_say(I18n.t("Our choice: a build belongs to whoever last changed it."), 16, Tokens.bold_font())


## Raising a build, and the second group that fixes its number for good.
func _raise() -> void:
	_row([{"peg": 7}, {"mark": "+"}, {"card": 1}, {"mark": "="}, {"peg": 9}], 58.0).name = "DrawRaise"
	_say(I18n.t("A build with one peg can be raised: add a card from your hand, up to 10. Either player may do it."))
	_say(I18n.t("You cannot raise it to a number that already has a peg."))
	# An eight, then a five and a three: two groups of eight, two pegs.
	_row([{"card": 33}, {"mark": "|"}, {"card": 17}, {"mark": "+"}, {"card": 2}, {"mark": "="}, {"peg": 8}, {"peg": 8}], 58.0).name = "DrawTwo"
	_say(I18n.t("A second group that makes the same number, added at once or later, gives a build two pegs. Then its number can never change."))


func _lay() -> void:
	var picture := Control.new()
	picture.name = "DrawLay"
	picture.custom_minimum_size.y = 84.0
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.draw.connect(func() -> void:
		Icons.draw(picture, "lay", Rect2(picture.size.x / 2.0 - 42.0, 0, 84, 84)))
	_column.add_child(picture)
	_say(I18n.t("Or lay one card face up on the table."))
	_say(I18n.t("While you have a build, you cannot just lay a card down."))
	_say(I18n.t("When both hands are empty, four more cards each."))
	_say(I18n.t("At the very end, whoever took last gets the cards left over. That is not a sweep."))


func _scoring() -> void:
	var rows := [["stack", I18n.t("Most cards"), "3"], ["spade", I18n.t("Most spades"), "1"],
		["big", I18n.t("Ten of diamonds"), "2"], ["little", I18n.t("Two of spades"), "1"],
		["ace", I18n.t("Each ace"), "1"], ["sweep", I18n.t("Each sweep"), "1"]]
	var four: bool = app.game.settings["four"]
	for entry in rows:
		if entry[0] == "sweep" and not app.game.settings["sweeps"]:
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		_column.add_child(row)
		var picture := Control.new()
		var k_size := 0.76 if _short else 1.0
		picture.custom_minimum_size = Vector2(36, 42) * k_size
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var kind: String = entry[0]
		picture.draw.connect(func() -> void:
			var r := Rect2(Vector2(4, 1) * k_size, Vector2(28, 39) * k_size)
			match kind:
				"stack":
					for k in [6, 3, 0]:
						CardArt.draw_back(picture, Rect2(r.position + Vector2(k - 3, k * 0.5 - 1), r.size - Vector2(2, 4)), 1.0)
				"spade":
					Paint.draw_suit(picture, 3, Vector2(18, 21) * k_size, 30.0 * k_size, Tokens.INK)
				"big":
					CardArt.draw_face(picture, r, 22, four, 1.0)
				"little":
					CardArt.draw_face(picture, r, 40, four, 1.0)
				"ace":
					CardArt.draw_face(picture, r, 26, four, 1.0)
				"sweep":
					CardArt.draw_back(picture, Rect2(r.position + Vector2(4, 0), r.size - Vector2(8, 4)), 1.0)
					picture.draw_set_transform_matrix(Transform2D.IDENTITY)
					var band := Rect2(0, 18.0 * k_size, 36.0 * k_size, 8.0 * k_size)
					picture.draw_rect(band, Tokens.CARD_WHITE)
					picture.draw_rect(band, Tokens.INK, false, 1.2)
			picture.draw_set_transform_matrix(Transform2D.IDENTITY))
		row.add_child(picture)
		var words := Tokens.label(entry[1], 16 if _short else 18)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(words)
		var points := Tokens.label(entry[2], 22, Tokens.INK, Tokens.title_font(), HORIZONTAL_ALIGNMENT_RIGHT, false)
		points.custom_minimum_size.x = 30.0
		row.add_child(points)
	var target: int = app.game.target()
	_say(I18n.t("First to {t} wins. A tie for cards or spades scores nothing.").format({"t": target}), 16)
	_say(I18n.t("If both reach {t} together, the higher score wins. If equal, one more hand.").format({"t": target}), 16)


func _marks() -> void:
	var texts := {
		"peg_mine": I18n.t("Your build, and the number that takes it."),
		"peg_theirs": I18n.t("The computer's build."),
		"peg_two": I18n.t("Two pegs: its number never changes."),
		"glow": I18n.t("Yellow: the cards the button will use."),
		"sweep": I18n.t("A card sideways on a pile: a sweep."),
		"pack": I18n.t("Cards left to deal."),
		"hint": I18n.t("A hint."),
	}
	_column.add_theme_constant_override("separation", 1 if _short else 4)
	var four: bool = app.game.settings["four"]
	for key in KEYS:
		var row := HBoxContainer.new()
		row.name = "Key_" + key
		row.add_theme_constant_override("separation", 10)
		_column.add_child(row)
		var picture := Control.new()
		picture.custom_minimum_size = Vector2(40, 46)
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var kind: String = key
		picture.draw.connect(func() -> void:
			match kind:
				"peg_mine":
					Peg.draw(picture, Rect2(9, 1, 22, 43), true, 7)
				"peg_theirs":
					Peg.draw(picture, Rect2(9, 1, 22, 43), false, 7)
				"peg_two":
					Peg.draw(picture, Rect2(1, 1, 18, 36), true, 8)
					Peg.draw(picture, Rect2(21, 10, 18, 34), true, 0)
				"glow":
					CardArt.glow(picture, Rect2(8, 5, 24, 36), 3, 4)
					CardArt.draw_face(picture, Rect2(8, 5, 24, 36), 17, four, 0.0)
				"sweep":
					CardArt.draw_back(picture, Rect2(9, 3, 24, 36), 1.0)
					picture.draw_set_transform_matrix(Transform2D.IDENTITY)
					picture.draw_rect(Rect2(2, 17, 38, 8), Tokens.CARD_WHITE)
					picture.draw_rect(Rect2(2, 17, 38, 8), Tokens.INK, false, 1.2)
				"pack":
					Icons.draw(picture, "pack", Rect2(0, 3, 40, 40))
				"hint":
					Icons.draw(picture, "hint", Rect2(0, 3, 40, 40))
			picture.draw_set_transform_matrix(Transform2D.IDENTITY))
		row.add_child(picture)
		var words := Tokens.label(texts[key], 16)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(words)


func _why() -> void:
	var hint: Dictionary = app.last_hint
	var fresh: bool = not hint.is_empty() and app.game.in_hand() and hint["seed"] == app.game.hand["seed"] \
		and hint["at"] == (app.game.hand["log"] as Array).size()
	if not fresh:
		var lamp := Control.new()
		lamp.custom_minimum_size.y = 84.0
		lamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lamp.draw.connect(func() -> void:
			Icons.draw(lamp, "hint", Rect2(lamp.size.x / 2.0 - 40.0, 0, 80, 80)))
		_column.add_child(lamp)
		_say(I18n.t("Tap the lamp for a hint, then turn to this side.")).name = "NoHint"
		return
	var move: Dictionary = app.game.describe(app.game.hand, hint["action"])
	_row(SumRow.of_move(move), 76.0).name = "WhySum"
	_say(Words.action_label(app.game.hand, hint["action"]), 20, Tokens.title_font()).name = "WhyMove"
	_say(Words.reason(String(hint["reason"]))).name = "WhyReason"
