extends RefCounted
## Where the builds and loose cards lie. Pure arithmetic: loose cards in the order they were
## laid, then the builds nearest your hand, in rows. The cards are as large as the room
## allows; a very full table lets each row cover the foot of the one above, which keeps every
## index in sight, and the builds are in the last row, where nothing covers their owner tags.

const BuildView = preload("res://scripts/build_view.gd")

const RATIO := 1.42
const GAP := 6.0
const SIZES := [92, 86, 80, 76, 72, 68, 64, 60, 56, 52, 48]
const SMALLEST := 44
## The least height of a covered row that still shows.
const STRIP := 44.0
## And when even the smallest cards cannot keep that: the index alone stays in sight.
const TIGHT := 30.0


static func card_size(width: int) -> Vector2:
	return Vector2(width, round(width * RATIO))


## {"card": size of one card, "rects": one Rect2 per build then per loose card (the order of
## the arguments, not the order they are drawn in: draw loose cards first)}.
## No table card is wider than `largest` (the cards in the hand).
static func arrange(build_counts: Array, loose: int, area: Vector2, largest: float = 92.0) -> Dictionary:
	var widths: Array = SIZES.filter(func(width: int) -> bool: return width <= maxf(largest, SIZES[-1]))
	widths.append(SMALLEST)
	var out := {}
	for width in widths:
		var card := card_size(width)
		var rows := _rows(build_counts, loose, card, area.x)
		var total := _height(rows)
		if total <= area.y:
			return _builds_first(_place(rows, card, area, 0.0), loose)
		if width == SIZES[-1] or width == SMALLEST:
			var over := (total - area.y) / maxf(rows.size() - 1, 1)
			var shortest := INF
			for i in rows.size() - 1:
				shortest = minf(shortest, float(rows[i]["h"]) + GAP - over)
			if shortest >= STRIP or width == SMALLEST:
				var strip := STRIP if shortest >= STRIP else TIGHT
				var least := INF
				for i in rows.size() - 1:
					least = minf(least, float(rows[i]["h"]) + GAP - strip)
				return _builds_first(_place(rows, card, area, minf(over, least) if least < INF else 0.0), loose)
	return out


static func _builds_first(placed: Dictionary, loose: int) -> Dictionary:
	var rects: Array = placed["rects"]
	placed["rects"] = rects.slice(loose) + rects.slice(0, loose)
	return placed


static func _rows(build_counts: Array, loose: int, card: Vector2, wide: float) -> Array:
	var sizes: Array = []
	for i in loose:
		sizes.append(card)
	for n in build_counts:
		sizes.append(BuildView.size_for(int(n), card))
	var rows: Array = []
	var row := {"items": [], "w": 0.0, "h": 0.0}
	for s in sizes:
		var extra: float = s.x + (GAP if not row["items"].is_empty() else 0.0)
		if not row["items"].is_empty() and float(row["w"]) + extra > wide:
			rows.append(row)
			row = {"items": [], "w": 0.0, "h": 0.0}
			extra = s.x
		row["items"].append(s)
		row["w"] = float(row["w"]) + extra
		row["h"] = maxf(row["h"], s.y)
	if not row["items"].is_empty():
		rows.append(row)
	return rows


static func _height(rows: Array) -> float:
	var total := 0.0
	for row in rows:
		total += float(row["h"])
	return total + GAP * maxi(rows.size() - 1, 0)


static func _place(rows: Array, card: Vector2, area: Vector2, covered: float) -> Dictionary:
	var rects: Array = []
	var total := _height(rows) - covered * maxi(rows.size() - 1, 0)
	var y := maxf(0.0, (area.y - total) / 2.0)
	for row in rows:
		var x := maxf(0.0, (area.x - float(row["w"])) / 2.0)
		for s in row["items"]:
			rects.append(Rect2(Vector2(x, y), s))
			x += s.x + GAP
		y += float(row["h"]) + GAP - covered
	return {"card": card, "rects": rects}
