extends Control
## The small drawings on the pages: the example beside each rule switch, the three steps of
## the Conductor's card, the key to the board's marks, the punched ticket's 36 cards and
## "how the deck lay". One control, told what to draw by `kind`.
const Pal = preload("res://scripts/palette.gd")
const Fonts = preload("res://scripts/fonts.gd")
const Icons = preload("res://scripts/icons.gd")
const Cards = preload("res://scripts/cards.gd")
const Display = preload("res://scripts/kit/display.gd")

#i18n>
## Every mark the board uses, with the sentence that explains it on the Conductor's card.
const MARKS := [
	["sword", "A sword: this player attacks."],
	["shield", "A shield: this player is attacked."],
	["count", "The number by a glass: the cards in that hand."],
	["empty_glass", "An empty glass: out of the hand, and safe."],
	["deck", "The deck lies across the trump card. The number is what is left to draw."],
	["trump", "One large suit mark: the deck is gone, and this suit is still trump."],
	["pile", "The beaten cards. Tap the pile for the punched ticket."],
	["raised", "A raised card may be played now."],
	["dimmed", "A dimmed card may not."],
	["place", "A dashed place: where your lead goes, or a card you pass on."],
	["lamp_on", "A lit lamp in the window: a station reached."],
	["tea", "A small glass on the table: a tea you owe the carriage."],
	["hint", "The lamp lifts a good card. Its reason is under Why?"],
	["last", "The two cards show the last bout once more."],
	["ticket", "The ticket: rules, players, display and language."],
	["punch", "A hole in the punched ticket: that card is beaten and gone."],
	["epaulette", "Epaulettes: the fool was left with sixes."],
]
#<i18n

var kind := ""
var data: Dictionary = {}
var ink := Pal.INK


static func make(what: String, min_size: Vector2, info: Dictionary = {}, line: Color = Pal.INK) -> Control:
	var c: Control = load("res://scripts/page_art.gd").new()
	c.kind = what
	c.data = info
	c.ink = line
	c.custom_minimum_size = min_size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func set_data(info: Dictionary) -> void:
	data = info
	queue_redraw()


func _draw() -> void:
	var four: bool = data.get("four", false)
	var h := size.y
	var cw := floorf(minf(46.0, (h - 6.0) / Cards.ASPECT))
	var ch := cw * Cards.ASPECT
	var y := (h - ch) * 0.5
	match kind:
		"rule_transfer":
			Cards.face(self, Rect2(4, y, cw, ch), 29, four)          # 8 of spades attacks
			Cards.face(self, Rect2(8 + cw, y, cw, ch), 20, four)     # 8 of hearts laid beside
			Icons.draw(self, "arrow", Rect2(16 + cw * 2, h * 0.5 - 14, 28, 28), Pal.GREEN_DARK)
			Icons.glass(self, Rect2(52 + cw * 2, h * 0.5 - 20, 26, 40), 0.85, ink)
			Icons.draw(self, "shield", Rect2(82 + cw * 2, h * 0.5 - 12, 24, 24), Pal.GREEN_DARK)
		"rule_neighbours":
			var marks := ["sword", "shield", "sword", ""]
			for i in 4:
				var x := 6.0 + i * 62.0
				Icons.glass(self, Rect2(x, h * 0.5 - 20, 26, 40), 0.85, ink)
				if marks[i] != "":
					Icons.draw(self, marks[i], Rect2(x + 30, h * 0.5 - 12, 24, 24), Pal.RED if marks[i] == "sword" else Pal.GREEN_DARK)
				else:
					draw_line(Vector2(x - 4, h * 0.5 + 22), Vector2(x + 34, h * 0.5 - 22), Pal.RED, 3.0, true)
		"rule_five":
			var mw := floorf(minf(cw, 36.0))
			for i in 6:
				var r := Rect2(4 + i * (mw + 6), (h - mw * 1.4) * 0.5, mw, mw * 1.4)
				if i < 5:
					Cards.back(self, r)
				else:
					Cards.place(self, r, ink)
					draw_line(r.position + Vector2(6, 6), r.end - Vector2(6, 6), Pal.RED, 3.0, true)
		"step_attack":
			for i in 3:
				Cards.face(self, Rect2(4 + i * cw * 0.55, y + (0.0 if i == 0 else 6.0), cw, ch), [2, 14, 33][i], four)
			Icons.draw(self, "arrow", Rect2(14 + cw * 2.1, h * 0.5 - 14, 28, 28), ink)
			Cards.face(self, Rect2(52 + cw * 2.1, y, cw, ch), 2, four)
		"step_beat":
			_pair(Rect2(6, y - 3, cw, ch), 19, 22, four)
			_pair(Rect2(40 + cw * 1.3, y - 3, cw, ch), 3, 27, four)
			Cards.pip(self, 3, Vector2(64 + cw * 2.7, h * 0.5), 22.0, Cards.ink(3, four))
		"step_sweep":
			_pair(Rect2(6, y - 3, cw * 0.9, ch * 0.9), 19, 22, four)
			_pair(Rect2(16 + cw * 1.2, y - 3, cw * 0.9, ch * 0.9), 1, 4, four)
			Icons.draw(self, "arrow", Rect2(30 + cw * 2.4, h * 0.5 - 14, 28, 28), ink)
			for i in 2:
				draw_set_transform(Vector2(84 + cw * 2.9, h * 0.5), [0.3, -0.15][i], Vector2.ONE)
				Cards.back(self, Rect2(-cw * 0.45, -ch * 0.45, cw * 0.9, ch * 0.9))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		"mark":
			_mark(str(data.get("id", "")), four)
		"punch":
			_grid(data.get("cards", range(36)), data.get("beaten", []), four, -1, 0)
		"lay":
			_grid(data.get("order", []), [], four, int(data.get("trump_card", -1)), int(data.get("players", 2)))
		"cards":
			var list: Array = data.get("cards", [])
			for i in list.size():
				Cards.face(self, Rect2(4 + i * (cw + 8), y, cw, ch), int(list[i]), four)
		"result":
			_result()


func _pair(r: Rect2, low: int, high: int, four: bool) -> void:
	Cards.face(self, r, low, four)
	Cards.face(self, Rect2(-r.size * 0.5, r.size), high, four, 1.0, Transform2D(0.12, r.position + Vector2(r.size.x * 0.72, r.size.y * 0.62)))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _mark(id: String, four: bool) -> void:
	var r := Rect2(Vector2.ZERO, size).grow(-4.0)
	var c := r.get_center()
	var mw := floorf(r.size.y / Cards.ASPECT)
	var card := Rect2(c.x - mw * 0.5, r.position.y, mw, r.size.y)
	var f := Fonts.display(600)
	match id:
		"sword":
			Icons.draw(self, "sword", r, Pal.RED)
		"shield":
			Icons.draw(self, "shield", r, Pal.GREEN_DARK)
		"count":
			Icons.glass(self, Rect2(r.position.x, r.position.y, r.size.y * 0.6, r.size.y), 0.85, ink)
			draw_string(f, Vector2(r.position.x + r.size.y * 0.72, r.end.y - 4.0), "5", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, ink)
		"empty_glass":
			Icons.glass(self, Rect2(c.x - r.size.y * 0.3, r.position.y, r.size.y * 0.6, r.size.y), 0.0, ink)
		"deck":
			Cards.face(self, Rect2(r.position.x + 2.0, r.position.y - 2.0, mw, r.size.y), 35, four, 0.0)
			draw_set_transform(Vector2(c.x + 2.0, c.y + 6.0), PI * 0.5, Vector2.ONE)
			Cards.back(self, Rect2(-mw * 0.5, -r.size.y * 0.5, mw, r.size.y), 0.5)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		"trump":
			Cards.pip(self, 3, c, r.size.y * 0.8, Cards.ink(3, four))
		"pile":
			for i in 2:
				draw_set_transform(c, [0.3, -0.15][i], Vector2.ONE)
				Cards.back(self, Rect2(-mw * 0.5, -r.size.y * 0.5, mw, r.size.y), 0.5)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		"raised":
			Cards.face(self, Rect2(c.x - mw * 1.05, r.position.y + 8.0, mw, r.size.y - 8.0), 12, four, 0.5)
			Cards.face(self, Rect2(c.x + mw * 0.05, r.position.y, mw, r.size.y - 8.0), 25, four, 0.5)
		"dimmed":
			Cards.face(self, card, 12, four, 0.5)
			draw_rect(card, Color(Pal.INK, 0.3))
		"place":
			Cards.place(self, card, ink)
		"lamp_on":
			Icons.draw(self, "lamp_on", r.grow(-6.0), ink)
		"tea":
			Icons.glass(self, Rect2(c.x - 9.0, c.y - 13.0, 18.0, 26.0), 0.85, ink)
		"hint":
			Icons.draw(self, "lamp", r, ink)
		_:
			Icons.draw(self, id, r, ink)


## Cards in rows of nine: the punched ticket (beaten ones get a hole) or the dealt order (the
## first 6 x players are the hands, tagged by seat; the trump card is ringed).
func _grid(cards: Array, beaten: Array, four: bool, trump_card: int, players: int) -> void:
	if cards.is_empty():
		return
	var gap := 4.0
	var mw := floorf((size.x - gap * 8.0) / 9.0)
	var mh := floorf(mw * 1.3)
	var tag := 14.0 if players > 0 else 0.0
	var f := Fonts.display(600)
	for i in cards.size():
		var card: int = cards[i]
		var r := Rect2((i % 9) * (mw + gap), (i / 9) * (mh + gap + tag), mw, mh)
		Cards.face(self, r, card, four, 0.0)
		if beaten.has(card):
			# The hole goes through the pip; the rank above it stays readable.
			var hole := Vector2(r.get_center().x, r.position.y + r.size.y * 0.75)
			draw_rect(Rect2(r.position.x + 1.0, r.position.y + r.size.y * 0.53, r.size.x - 2.0, r.size.y * 0.45), Pal.CARD)
			draw_circle(hole, mw * 0.22, Pal.NIGHT if not Display.high_contrast else Color.BLACK, true, -1.0, true)
			draw_arc(hole, mw * 0.22, 0.0, TAU, 24, Pal.CARD_EDGE, 1.5, true)
		if card == trump_card:
			draw_rect(r.grow(1.5), Pal.LAMP, false, 3.0)
		if players > 0 and i < players * 6:
			var who := i % players
			var text := "•" if who == 0 else str([0, 12, 7, 23][who])
			var tw := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			draw_string(f, Vector2(r.get_center().x - tw * 0.5, r.end.y + 12.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ink)


static func grid_height(width: float, count: int, tagged: bool) -> float:
	var mw := floorf((width - 32.0) / 9.0)
	var rows := int(ceil(count / 9.0))
	return rows * (floorf(mw * 1.3) + 4.0 + (14.0 if tagged else 0.0))


## The Arrival page's picture: a tea glass when you are the fool, epaulettes when there are
## some, otherwise the platform lamp.
func _result() -> void:
	var c := size * 0.5
	if bool(data.get("epaulettes", false)):
		Icons.draw(self, "epaulette", Rect2(c.x - 84.0, c.y - 30.0, 60.0, 60.0), ink)
		for k in 2:
			Cards.face(self, Rect2(c.x + 4.0 + k * 40.0, c.y - 28.0, 36.0, 50.0), [0, 27][k], false)
		return
	if int(data.get("fool", -1)) == 0:
		Icons.glass(self, Rect2(c.x - 18.0, c.y - 28.0, 36.0, 56.0), 0.85, ink)
		return
	draw_circle(c, 34.0, Color(Pal.LAMP, 0.25), true, -1.0, true)
	draw_circle(c, 18.0, Pal.LAMP, true, -1.0, true)
	draw_line(c + Vector2(0, 18), c + Vector2(0, size.y * 0.5), ink, 3.0)
