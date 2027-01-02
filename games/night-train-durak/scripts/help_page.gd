extends "res://scripts/page.gd"
## The Conductor's card: three drawn steps, a key to every mark on the board, the reason for
## the last hint, and how this table plays where families differ. A cream card in a leather
## folder.
const I18n = preload("res://scripts/i18n.gd")
const PageArt = preload("res://scripts/page_art.gd")
const Words = preload("res://scripts/words.gd")
const Look = preload("res://scripts/kit/skin.gd")

#i18n>
const STEPS := [
	["step_attack", "Attack. Lead any card. Once it is beaten, anyone attacking may add a card of a rank already on the table."],
	["step_beat", "Defend. Beat each card with a higher one of its suit, or with any trump. Or take them all."],
	["step_sweep", "All beaten: the table is swept and the defender attacks next. Draw back to six. The last one holding cards is the fool."],
]
const HOUSE := [
	"36 cards, six to ace. The turned-up card names the trump and is drawn last.",
	"The lowest trump leads the first hand. After that, the player on the fool's right attacks the fool.",
	"A bout has six attack cards at most, never more than the defender held.",
	"Whoever takes loses the turn: the next player attacks.",
	"Transfer, if you switch it on: before beating anything, lay a card of the same rank and the attack moves on.",
	"There is no undo. Cards seen cannot be unseen.",
]
## The limit line while the switch "first bout: five cards at most" is on. It is the first bout of the hand that
## is meant, whether it is beaten or taken.
const LIMIT_FIVE := "A bout has six attack cards at most, never more than the defender held, and five in the first bout of a hand, beaten or taken."
const TO_TICKET := ["Ticket: rules and settings", "Ticket: rules and reminders"]
#<i18n
const LIMIT_LINE := 2

var host: Node
var why_text: Label
var why_cards: Control
var card: PanelContainer
var settings_btn: Button
var limit_text: Label
var mark_art: Array = []


func setup(main: Node) -> void:
	host = main
	name = "HelpPage"
	build(Pal.LEATHER_DARK, Pal.PAPER, Pal.INK)
	card = PanelContainer.new()
	card.add_theme_stylebox_override("panel", Look.box(Pal.PAPER, 10, Pal.INK, 1, Color(0, 0, 0, 0.35), 8, Vector2(0, 3), Vector4(16, 16, 16, 18)))
	body.add_child(card)
	var v := Ui.column(card, 10)
	Ui.title(v, I18n.k("Conductor's card"), 28)
	for i in STEPS.size():
		var art := PageArt.make(STEPS[i][0], Vector2(0, 72))
		art.name = "Step%d" % (i + 1)
		v.add_child(art)
		Ui.text(v, STEPS[i][1], 17)
	Ui.title(v, I18n.k("The marks"), 20)
	for mark in PageArt.MARKS:
		var r := Ui.row(v, 10)
		r.name = "Mark_" + str(mark[0])
		var art := PageArt.make("mark", Vector2(52, 46), {"id": mark[0]})
		art.accessibility_name = tr(mark[1])
		art.set_meta("words", mark[1])
		mark_art.append(art)
		r.add_child(art)
		Ui.text(r, mark[1], 16)
	Ui.title(v, I18n.k("Why?"), 20)
	why_cards = PageArt.make("cards", Vector2(0, 0))
	why_cards.name = "WhyCards"
	v.add_child(why_cards)
	why_text = Ui.text(v, "", 17)
	why_text.name = "WhyText"
	Ui.title(v, I18n.k("How this table plays"), 20)
	for i in HOUSE.size():
		var l := Ui.text(v, HOUSE[i], 16)
		if i == LIMIT_LINE:
			limit_text = l
			limit_text.name = "LimitText"
	settings_btn = Ui.button(v, TO_TICKET[0], "paper")
	settings_btn.name = "ToTicketButton"
	settings_btn.pressed.connect(func() -> void:
		close()
		host.open_page("ticket"))


func paint(on: Control) -> void:
	# The folder's stitching.
	var y := 6.0
	var x := 8.0
	while x < on.size.x - 8.0:
		on.draw_line(Vector2(x, y), Vector2(x + 7.0, y), Color(Pal.LAMP, 0.5), 1.5)
		on.draw_line(Vector2(x, on.size.y - y), Vector2(x + 7.0, on.size.y - y), Color(Pal.LAMP, 0.5), 1.5)
		x += 13.0


func refresh() -> void:
	# The limit is told as the switch on the Ticket stands; the marks are named by their own sentence.
	limit_text.text = LIMIT_FIVE if bool(host.data["opts"]["first_five"]) else HOUSE[LIMIT_LINE]
	settings_btn.text = TO_TICKET[1 if host.notes_available() else 0]
	for art: Control in mark_art:
		art.accessibility_name = tr(str(art.get_meta("words")))
	var hint: Dictionary = host.data["hint"]
	var four: bool = host.data["four_colour"]
	for node in card.find_children("*", "Control", true, false):
		if node.has_method("set_data") and node != why_cards:
			var d: Dictionary = node.data.duplicate()
			d["four"] = four
			node.set_data(d)
	if hint.is_empty():
		why_cards.custom_minimum_size.y = 0
		why_cards.set_data({"cards": []})
		why_text.text = I18n.k("Ask the lamp for a hint, and its reason will stand here.")
	else:
		var cards: Array = hint.get("cards", [])
		why_cards.custom_minimum_size.y = 72 if not cards.is_empty() else 0
		why_cards.set_data({"cards": cards, "four": four})
		why_text.text = Words.why(hint)
