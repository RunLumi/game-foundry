extends "res://scripts/page.gd"
## The punched ticket: all 36 cards on one sheet, every beaten card punched out, for anyone
## who would rather not carry the discard pile in their head.
const I18n = preload("res://scripts/i18n.gd")
const PageArt = preload("res://scripts/page_art.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Words = preload("res://scripts/words.gd")

var host: Node
var grid: Control
var count: Label
var sheet: PanelContainer


func setup(main: Node) -> void:
	host = main
	name = "PunchedPage"
	build(Pal.NIGHT, Pal.PAPER, Pal.INK)
	sheet = PanelContainer.new()
	var box := Look.box(Pal.PAPER, 4, Pal.PAPER_SHADE, 2, Color(0, 0, 0, 0.4), 6, Vector2(0, 3), Vector4(14, 14, 14, 16))
	sheet.add_theme_stylebox_override("panel", box)
	body.add_child(sheet)
	var v := Ui.column(sheet, 10)
	Ui.title(v, I18n.k("Punched ticket"), 26)
	count = Ui.text(v, "", 17)
	count.name = "PunchCount"
	grid = PageArt.make("punch", Vector2(0, 200))
	grid.name = "PunchGrid"
	v.add_child(grid)
	Ui.text(v, I18n.k("A hole means beaten and out of the game. Cards picked up are still in play."), 16, Pal.INK_SOFT)
	grid.resized.connect(_size_grid)


func _size_grid() -> void:
	grid.custom_minimum_size.y = PageArt.grid_height(grid.size.x, 36, false)


func refresh() -> void:
	var s: Dictionary = host.game
	var beaten: Array = s.get("discard", [])
	var cards: Array = []
	for suit in [0, 1, 2, 3]:
		for rank in 9:
			cards.append(suit * 9 + rank)
	grid.set_data({"cards": cards, "beaten": beaten, "four": host.data["four_colour"]})
	count.text = tr("%d of 36 cards are beaten") % beaten.size()
	# The sheet is one picture: its name says which cards are punched out.
	var names: Array = []
	for card: int in cards:
		if beaten.has(card):
			names.append(Words.card_name(card))
	grid.accessibility_name = count.text + (": " + ", ".join(names) if not names.is_empty() else "")
	_size_grid()
