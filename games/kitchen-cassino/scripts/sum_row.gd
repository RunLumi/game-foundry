extends Control
## A move written with small cards: "8 takes 5 + 3" as three little cards, an equals sign and
## a plus, so it can be read without reading. Shrinks to the width it is given.

const Tokens = preload("res://scripts/theme.gd")
const Paint = preload("res://scripts/paint.gd")
const CardArt = preload("res://scripts/card_art.gd")
const Peg = preload("res://scripts/peg.gd")
const Rules = preload("res://scripts/rules.gd")
const Words = preload("res://scripts/words.gd")

const CHIP := Vector2(27, 34)
const MARK := 14.0

## Tokens in order: {"card": id}, {"peg": number} or {"mark": "="/"+"/"|"}; "|" is the rule
## between two groups that each make the number.
var items: Array = []
var four := false
## How large the little cards may be drawn (1 on the slip, more on the recipe card).
var grow := 1.0


func setup(tokens: Array, four_colour: bool) -> void:
	items = tokens
	four = four_colour
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()


## The tokens of a move record (scripts/game.gd describe()).
static func of_move(move: Dictionary) -> Array:
	var out: Array = []
	if move.is_empty():
		return out
	var kind := String(move["kind"])
	var parts: Array = []
	for part in move.get("parts", []):
		var group: Array = []
		if part.has("peg"):
			group.append({"peg": int(part["peg"])})
		else:
			for c in part["cards"]:
				if not group.is_empty():
					group.append({"mark": "+"})
				group.append({"card": int(c)})
		parts.append({"tokens": group, "plus": part.get("plus", false)})
	if kind == "take" or kind == "face":
		out.append({"card": int(move["card"])})
		out.append({"mark": "="})
		for i in parts.size():
			if i > 0:
				out.append({"mark": "|"})
			out.append_array(parts[i]["tokens"])
	elif kind == "trail":
		out.append({"card": int(move["card"])})
	else:
		for i in parts.size():
			if i > 0:
				out.append({"mark": "+" if parts[i]["plus"] else "|"})
			out.append_array(parts[i]["tokens"])
		out.append({"mark": "="})
		out.append({"peg": int(move["value"])})
	return out


func natural_width() -> float:
	var w := 0.0
	for t in items:
		w += (CHIP.x if t.has("card") else (22.0 if t.has("peg") else MARK)) + 2.0
	return maxf(w - 2.0, 0.0)


func _draw() -> void:
	if items.is_empty():
		return
	var wide := natural_width()
	var scale_by := minf(grow, minf(size.x / wide, size.y / CHIP.y))
	var origin := Vector2((size.x - wide * scale_by) / 2.0, (size.y - CHIP.y * scale_by) / 2.0)
	var base := Transform2D(0.0, origin).scaled_local(Vector2(scale_by, scale_by))
	var x := 0.0
	var font := Tokens.title_font()
	for t in items:
		draw_set_transform_matrix(base)
		if t.has("card"):
			var c := int(t["card"])
			var r := Rect2(Vector2(x, 0), CHIP)
			CardArt.stock(self, r, 1.0)
			var ink := CardArt.ink_of(c, four)
			var text := CardArt.rank_text(c)
			var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
			var squeeze := minf(1.0, (CHIP.x - 3.0) / w)
			draw_set_transform_matrix(base * Transform2D(0.0, Vector2(x + CHIP.x / 2.0, 16.0)).scaled_local(Vector2(squeeze, 1.0)))
			draw_string(font, Vector2(-w / 2.0, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, ink)
			draw_set_transform_matrix(base)
			Paint.draw_suit(self, Rules.suit(c), Vector2(x + CHIP.x / 2.0, 25.5), 12.0, ink)
			x += CHIP.x + 2.0
		elif t.has("peg"):
			Peg.draw(self, Rect2(x, 0, 22.0, CHIP.y), true, 0, false)
			var label := Words.num(int(t["peg"]))
			var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
			draw_string(font, Vector2(x + 11.0 - w / 2.0, 16.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Tokens.BURNT)
			x += 22.0 + 2.0
		else:
			var mid := Vector2(x + MARK / 2.0, CHIP.y / 2.0)
			match String(t["mark"]):
				"=":
					draw_line(mid + Vector2(-5, -3.5), mid + Vector2(5, -3.5), Tokens.INK, 2.4, true)
					draw_line(mid + Vector2(-5, 3.5), mid + Vector2(5, 3.5), Tokens.INK, 2.4, true)
				"+":
					draw_line(mid + Vector2(-5, 0), mid + Vector2(5, 0), Tokens.INK, 2.4, true)
					draw_line(mid + Vector2(0, -5), mid + Vector2(0, 5), Tokens.INK, 2.4, true)
				_:
					draw_line(mid + Vector2(0, -16), mid + Vector2(0, 16), Tokens.SPRING, 2.0, true)
			x += MARK + 2.0
	draw_set_transform_matrix(Transform2D.IDENTITY)
