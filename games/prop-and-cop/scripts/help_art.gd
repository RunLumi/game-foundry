extends Control
## The small drawings in the "?" sheet, made of the same cards, tickets and marks as the game.

const Cards = preload("res://scripts/cards.gd")
const Palette = preload("res://scripts/palette.gd")
const Ticket = preload("res://scripts/ticket.gd")
const TableView = preload("res://scripts/table_view.gd")
const ToolButton_ = preload("res://scripts/tool_button.gd")

var kind := ""
var pal: Dictionary = {}
var num_font: Font


func _card(x: float, y: float, w: float, c: int, glow: bool = false, dim: bool = false) -> void:
	Cards.draw(self, Rect2(x, y, w, w * Cards.RATIO), c, num_font, Palette.GOLD if glow else Color.TRANSPARENT, dim)


func _ticket(r: Rect2, tricks: int, travellers: int, open: bool, band: Color) -> void:
	draw_rect(Rect2(r.position + Vector2(2, 3), r.size), Color(0, 0, 0, 0.3))
	draw_rect(r, Palette.CARD)
	draw_rect(Rect2(r.position, Vector2(r.size.x, 5)), band)
	draw_rect(Rect2(r.position.x, r.end.y - 3, r.size.x, 3), band)
	draw_rect(r, Palette.NAVY, false, 1.5)
	var px := int(r.size.y * 0.56)
	var w := num_font.get_string_size(str(tricks), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var all := w + 6.0 + 16.0 * travellers + (22.0 if open else 0.0)
	var x := r.get_center().x - all / 2.0
	draw_string(num_font, Vector2(x, r.get_center().y + px * 0.38), str(tricks), HORIZONTAL_ALIGNMENT_LEFT, -1, px, band)
	for k in travellers:
		Ticket.traveller(self, Vector2(x + w + 13.0 + k * 16.0, r.get_center().y), band)
	if open:
		Ticket.eye(self, Vector2(x + w + 33.0, r.get_center().y), band)


func _draw() -> void:
	var red: Color = Palette.DAY["main"]
	var blue: Color = Palette.FOUR[1]
	var whole := Rect2(4, 6, size.x - 12, size.y - 14)
	match kind:
		"step_deal":
			for k in 3:
				Cards.back(self, Rect2(4 + k * 9, 10 + k * 2, 38, 59))
			_card(54, 12, 42, 31)
		"step_bid":
			_ticket(Rect2(4, 8, 62, 42), 5, 1, false, red)
			_ticket(Rect2(36, 34, 62, 42), 8, 2, false, Palette.DAY["rug"])
		"step_follow":
			_card(4, 12, 40, 35)
			_card(54, 12, 40, 29)
		"step_trick":
			for k in 4:
				_card(3 + k * 25, 22 if k != 2 else 8, 24, [33, 36, 1, 28][k], k == 2)
		"bid_prop":
			_ticket(whole, 8, 2, false, Palette.DAY["rug"])
		"bid_solo":
			_ticket(whole, 5, 1, false, red)
		"bid_misere":
			_ticket(whole, 0, 1, false, blue)
		"bid_abundance":
			_ticket(whole, 9, 1, false, red)
		"bid_open":
			_ticket(whole, 0, 1, true, blue)
		"bid_all":
			_ticket(whole, 13, 1, false, red)
		"label":
			draw_rect(Rect2(13, 3, 34, 46), Palette.CARD)
			draw_rect(Rect2(13, 3, 34, 46), pal["ink"], false, 2.0)
			draw_circle(Vector2(30, 9), 2.5, Palette.NAVY, true, -1.0, true)
			Cards.pip(self, 2, Vector2(30, 29), 25, Cards.ink(2))
		"star":
			TableView.star_at(self, size / 2.0, 14.0, pal["ink"])
		"dealer":
			Cards.back(self, Rect2(19, 9, 22, 34))
		"ring":
			_card(17, 7, 25, 50, true)
		_:
			ToolButton_.draw_kind(self, kind, size / 2.0, pal["ink"], Palette.GOLD, false)
