extends "res://scripts/page.gd"
## Arrival: the hand is over. Who is the fool, epaulettes if there are any, the station reached,
## and how the whole deck lay, so anyone can check the deal. A night platform under one lamp.
const I18n = preload("res://scripts/i18n.gd")
const PageArt = preload("res://scripts/page_art.gd")
const Words = preload("res://scripts/words.gd")
const Fonts = preload("res://scripts/fonts.gd")
const Look = preload("res://scripts/kit/skin.gd")

var host: Node
var picture: Control
var headline: Label
var detail: Label
var station: Label
var lay: Control
var next_btn: Button
var ask: PanelContainer


func setup(main: Node) -> void:
	host = main
	name = "ArrivalPage"
	build(Pal.NIGHT, Pal.NIGHT_FAR, Pal.LAMP)
	picture = PageArt.make("result", Vector2(0, 96), {}, Pal.CREAM_TEXT)
	picture.name = "ResultPicture"
	body.add_child(picture)
	station = Ui.title(body, "", 20, Pal.LAMP, HORIZONTAL_ALIGNMENT_CENTER)
	station.name = "StationLine"
	headline = Ui.title(body, "", 30, Pal.CREAM_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	headline.name = "Headline"
	detail = Ui.text(body, "", 17, Pal.CREAM_TEXT, 450, HORIZONTAL_ALIGNMENT_CENTER)
	detail.name = "Detail"
	next_btn = Ui.button(body, I18n.k("Next hand"), "night")
	next_btn.name = "NextHandButton"
	next_btn.custom_minimum_size.y = 56
	next_btn.pressed.connect(func() -> void: host.next_hand())
	ask = PanelContainer.new()
	ask.name = "NudgeAsk"
	ask.visible = false
	ask.add_theme_stylebox_override("panel", Look.box(Pal.PAPER, 10, Pal.INK, 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(14, 12, 14, 12)))
	body.add_child(ask)
	var av := Ui.column(ask, 8)
	Ui.text(av, I18n.k("May the conductor leave a note when your cards are waiting? One a day at most, never at night."), 16)
	var ar := Ui.row(av, 8)
	var yes := Ui.button(ar, I18n.k("Allow"), "go")
	yes.name = "NudgeAllow"
	yes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	yes.pressed.connect(func() -> void: host.answer_nudge(true))
	var no := Ui.button(ar, I18n.k("Not now"), "paper")
	no.name = "NudgeNotNow"
	no.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	no.pressed.connect(func() -> void: host.answer_nudge(false))
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Look.box(Pal.PAPER, 8, Pal.PAPER_SHADE, 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(12, 12, 12, 12)))
	body.add_child(panel)
	var pv := Ui.column(panel, 8)
	Ui.title(pv, I18n.k("How the deck lay"), 20)
	Ui.text(pv, I18n.k("First card to last. A dot marks your cards, a number the berth; the ringed card was turned up as trump."), 16, Pal.INK_SOFT)
	lay = PageArt.make("lay", Vector2(0, 240))
	lay.name = "DeckLay"
	pv.add_child(lay)
	lay.resized.connect(_size_lay)


func top_room() -> int:
	return 24


func _size_lay() -> void:
	lay.custom_minimum_size.y = PageArt.grid_height(lay.size.x, 36, true)


func paint(on: Control) -> void:
	# The platform: a low horizon, the edge stones, one lamp's pool of light.
	var w := on.size.x
	var y := 118.0 - scroll.scroll_vertical
	on.draw_rect(Rect2(0, y, w, 6), Pal.NIGHT_FAR)
	var x := 0.0
	while x < w:
		on.draw_rect(Rect2(x, y + 8.0, 26.0, 5.0), Color(Pal.RIM_DARK, 0.5))
		x += 34.0


func refresh() -> void:
	var s: Dictionary = host.game
	var d: Dictionary = host.data
	if s.is_empty() or s["phase"] != "over":
		return
	var fool: int = s["fool"]
	picture.set_data({"fool": fool, "epaulettes": bool(s.get("epaulettes", false))})
	headline.text = Words.ending(s)
	var n: int = d["stats"]["stations"]
	station.text = tr("Station %d") % n
	var lines: Array = []
	if fool == 0:
		lines.append(tr("The train waits here. No station is lost."))
	elif fool == -2:
		lines.append(tr("Nobody owes tea. The train moves on."))
	else:
		lines.append(tr("Not you. The train pulls out."))
	if bool(s.get("epaulettes", false)):
		lines.append(tr("Left with sixes: epaulettes on the shoulders."))
	detail.text = "\n".join(lines)
	lay.set_data({"order": s["deck_order"], "players": s["players"], "trump_card": s["trump_card"], "four": d["four_colour"]})
	# One picture: its name reads the deck out, first card to last.
	var names: Array = []
	for card: int in s["deck_order"]:
		names.append(Words.card_name(card))
	lay.accessibility_name = tr("How the deck lay") + ": " + ", ".join(names)
	ask.visible = host.may_ask_nudge()
	_size_lay()
