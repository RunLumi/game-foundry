extends Control
## The table: who sits there with what they said last, their mugs with the number of dice under them, the claim as
## a fish on a measuring board as long as all the dice, and the player's own dice. Drawn only; every move
## is made with the buttons below. State is never waited for: `lift` and `length` run after it.

const Palette = preload("res://scripts/palette.gd")
const Seat = preload("res://scripts/seat.gd")
const Art = preload("res://scripts/art.gd")
const Look = preload("res://scripts/kit/skin.gd")

const INSET := 10.0

var pal: Dictionary = {}
var font: Font  # numbers
var small: Font  # names
var px := 18  # the size of names as it is drawn
var who: Array = []
var game  # round.gd
var ghost := 0  # the length of the claim the player is choosing; 0: none
var likely := 0  # the largest size that is right half the time, for the player; 0: not shown
var likely_face := 0
var lift := 0.0  # the mugs: 0 down, 1 up
var length := 0.0  # the fish as it is drawn, in dice
var ring_all := 1.0  # how many of the matching dice have been counted, 0 to 1
var faces := {}
var _run: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for w in Seat.WHO:
		faces[w] = load("res://assets/%s.png" % w)


## Shows the round as it is. `moving`: mugs and fish go there; else they are there.
func show_round(r, names: Array, moving: bool) -> void:
	game = r
	who = names
	var c: Array = r.claim()
	var to_lift := 1.0 if r.is_open() else 0.0
	var to_length: float = 0.0 if c.is_empty() else float(r.result["actual"]) if r.is_open() else float(c[0])
	if _run != null and _run.is_valid():
		if moving and is_equal_approx(_goal.x, to_lift) and is_equal_approx(_goal.y, to_length):
			queue_redraw()
			return  # already on its way
		_run.kill()
	_goal = Vector2(to_lift, to_length)
	if not moving or not is_inside_tree() or (is_equal_approx(lift, to_lift) and is_equal_approx(length, to_length)):
		lift = to_lift
		length = to_length
		ring_all = 1.0
		queue_redraw()
		return
	_run = create_tween()
	if to_lift > lift:  # the mugs go up, the dice are counted, then the fish shrinks or grows to what is there
		ring_all = 0.0
		_run.tween_method(_set_lift, lift, 1.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN_OUT)
		_run.tween_method(_set_ring, 0.0, 1.0, 0.9)
		_run.tween_method(_set_length, length, to_length, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		lift = to_lift
		_run.tween_method(_set_length, length, to_length, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


var _goal := Vector2(-1, -1)


func _set_lift(v: float) -> void:
	lift = clampf(v, 0.0, 1.0)
	queue_redraw()


func _set_ring(v: float) -> void:
	ring_all = v
	queue_redraw()


func _set_length(v: float) -> void:
	length = maxf(v, 0.0)
	queue_redraw()


# ── where things are ────────────────────────────────────────────────────────
func _k() -> float:
	return clampf(size.y / 300.0, 1.0, 1.45)


func people_height() -> float:
	return maxf(46.0, px * 2.35) * minf(_k(), 1.25)


## The side of a die under the mugs of the others: two rows of three at most.
func other_die() -> float:
	return minf(28.0 * _k(), (column() - 14.0) / 3.0 - 3.0)


func column() -> float:
	return (size.x - 2.0 * INSET - 8.0 * (who.size() - 1)) / maxf(1.0, who.size())


func my_die() -> float:
	return minf(48.0 * minf(_k(), 1.3), (size.x - 2.0 * INSET - 4.0 * 8.0) / 5.0)


func mug_rect(i: int) -> Rect2:
	var h := other_die() * 2.0 + 10.0
	var w := minf(column(), h * 1.55)
	return Rect2(INSET + i * (column() + 8.0) + (column() - w) / 2.0, people_height() + 4.0, w, h)


## The place of a die of seat `i + 1`, of `n`.
func other_spot(i: int, k: int, n: int) -> Rect2:
	var s := other_die()
	var m := mug_rect(i)
	var top := 3 if n > 3 else n
	var row := 0 if k < top else 1
	var here := top if row == 0 else n - top
	var x := m.get_center().x - (here * (s + 3.0) - 3.0) / 2.0 + (k - (0 if row == 0 else top)) * (s + 3.0)
	return Rect2(x, m.position.y + 4.0 + row * (s + 4.0) + (0.0 if n > 3 else s * 0.5), s, s)


func my_spot(k: int, n: int) -> Rect2:
	var s := my_die()
	return Rect2((size.x - n * (s + 8.0) + 8.0) / 2.0 + k * (s + 8.0), size.y - s - 3.0, s, s)


## The measuring board, between the mugs and the player's dice.
func board() -> Rect2:
	var top := mug_rect(0).end.y + 8.0
	return Rect2(INSET, top, size.x - 2.0 * INSET, size.y - my_die() - 12.0 - top)


func _x(n: float) -> float:
	var b := board()
	return b.position.x + 10.0 + (b.size.x - 20.0) * n / maxf(1.0, game.total())


# ── drawing ─────────────────────────────────────────────────────────────────
func _draw() -> void:
	if game == null or pal.is_empty() or font == null:
		return
	for i in who.size():
		_person(i)
	_board()
	_dice_under_mugs()
	var mine: Array = game.dice(0)
	for k in mine.size():
		Art.die(self, my_spot(k, mine.size()), mine[k], game.wild, _ring(mine[k], 0, k))


## Dice that count for the claim (or, while choosing, for the player's own number) get a ring.
func _ring(value: int, seat: int, k: int) -> Color:
	var face: int = game.claim()[1] if game.is_open() else likely_face if seat == 0 else 0
	if face == 0 or not game.counts(value, face, game.wild):
		return Color.TRANSPARENT
	if game.is_open() and float(seat * 5 + k) / (game.seats * 5) >= ring_all:
		return Color.TRANSPARENT
	return pal["fish"]


func _person(i: int) -> void:
	var out: bool = game.rolled[i + 1] == 0
	var h := people_height()
	var x := INSET + i * (column() + 8.0)
	var d := minf(h - 4.0, column() * 0.46)
	var c := Vector2(x + d / 2.0 + 1.0, h / 2.0 + 1.0)
	var dim := Color(1, 1, 1, 0.4) if out else Color.WHITE
	draw_texture_rect(faces[who[i]], Rect2(c - Vector2(d, d) / 2.0, Vector2(d, d)), false, dim)
	var on_turn: bool = game.turn == i + 1 and not game.is_open()
	draw_arc(c, d / 2.0, 0, TAU, 48, pal["mark"] if on_turn else pal["ink"], 4.0 if on_turn else 1.5, true)
	var tx := x + d + 7.0
	draw_string(small, Vector2(tx, h * 0.5 - px * 0.18), Seat.NAMES[who[i]], HORIZONTAL_ALIGNMENT_LEFT, -1, px, pal["soft"] if out else pal["ink"])
	var said: Array = []
	for c2 in game.claims:
		if c2[0] == i + 1:
			said = c2
	if said.is_empty():
		return
	var s := px * 1.15
	var text := "%d×" % said[1]
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var y := h * 0.5 + px * 0.05
	draw_string(font, Vector2(tx, y + s * 0.82), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, pal["ink"], TextServer.JUSTIFICATION_NONE, TextServer.DIRECTION_LTR)
	Art.die(self, Rect2(tx + w + 3.0, y, s, s), said[2], game.wild)


func _dice_under_mugs() -> void:
	for i in who.size():
		var n: int = game.rolled[i + 1]
		if n == 0:
			continue
		var m := mug_rect(i)
		if lift > 0.0:
			var d: Array = game.dice(i + 1)
			for k in n:
				Art.die(self, other_spot(i, k, n), d[k], game.wild, _ring(d[k], i + 1, k))
		Art.mug(self, m, lift, Palette.PIP if pal == Palette.DAY else Color("#0C1F1B"))
		if lift < 0.35:
			var big := int(m.size.y * 0.52)
			var w := font.get_string_size(str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, big).x
			draw_string(font, Vector2(m.get_center().x - w / 2.0, m.get_center().y + big * 0.36), str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, big, Color(Palette.PIP, 1.0 - lift * 2.8), TextServer.JUSTIFICATION_NONE, TextServer.DIRECTION_LTR)


## The board has a mark for every die on the table. The tinted part is as big as a fish probably is.
func _board() -> void:
	var b := board()
	draw_style_box(Look.box(pal["panel"], 6, pal["ink"], 2), b)
	var n: int = game.total()
	var foot := minf(px * 1.35, b.size.y * 0.26)
	var line := b.end.y - foot
	if likely > 0:
		draw_rect(Rect2(_x(0), b.position.y + 4.0, _x(likely) - _x(0), line - b.position.y - 4.0), pal["sea"])
	_waves(b, line)
	for k in n + 1:
		var big := k % 5 == 0
		draw_line(Vector2(_x(k), line), Vector2(_x(k), line + (9.0 if big else 5.0)), pal["ink"], 2.0 if big else 1.2, true)
		if big and k > 0:
			var npx := maxi(int(px * 0.9), 16)
			var w := font.get_string_size(str(k), HORIZONTAL_ALIGNMENT_LEFT, -1, npx).x
			draw_string(font, Vector2(minf(_x(k) - w - 3.0, b.end.x - w - 3.0), b.end.y - 4.0), str(k), HORIZONTAL_ALIGNMENT_LEFT, -1, npx, pal["soft"], TextServer.JUSTIFICATION_NONE, TextServer.DIRECTION_LTR)
	draw_line(Vector2(_x(0), line), Vector2(_x(n), line), pal["ink"], 2.0, true)
	var room := line - b.position.y - 8.0
	var label := clampf(room * 0.30, 24.0, 58.0)
	var tall := minf(room - label - 8.0, 150.0)
	if ghost > 0 and not game.is_open():
		Art.fish(self, _on_board(line, _x(ghost) - _x(0), tall), _x(ghost) - _x(0), tall, Color.TRANSPARENT, pal["mark"], pal["panel"], 1.0)
	if length > 0.05:
		Art.fish(self, _on_board(line, _x(length) - _x(0), tall), _x(length) - _x(0), tall, pal["fish"], pal["ink"] if pal == Palette.DAY else Color("#0C1F1B"), Palette.DIE, 0.0)
	_label(Rect2(b.position.x + 8.0, b.position.y + 5.0, b.size.x - 16.0, label))


## A quiet sea in the empty part of a tall board.
func _waves(b: Rect2, line: float) -> void:
	var y := b.position.y + 74.0
	var row := 0
	while y < line - 24.0:
		var x := _x(0) + 14.0 + (row % 2) * 46.0
		while x < b.end.x - 46.0:
			var stroke := PackedVector2Array()
			for k in 9:
				stroke.append(Vector2(x + k * 4.0, y + sin(k * 0.785) * 3.0))
			draw_polyline(stroke, Color(pal["guide"], 0.28), 2.0, true)
			x += 92.0
		y += 30.0
		row += 1


## Every fish lies on the ruler, whatever its height.
func _on_board(line: float, long: float, tall: float) -> Vector2:
	return Vector2(_x(0), line - Art.height(long, tall) / 2.0 - 5.0)


## "7 × [die]" over the fish; with the mugs up, a claim that was not exact is struck out and the count stands beside it.
func _label(r: Rect2) -> void:
	var c: Array = game.claim()
	if c.is_empty():
		return
	var big := int(r.size.y * 0.86)
	var counted: bool = game.is_open() and ring_all >= 1.0 and game.result["actual"] != c[0]
	var old := "%d" % c[0] if counted else ""
	var text := "%d ×" % (game.result["actual"] if counted else c[0])
	var w0 := font.get_string_size(old, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x + (14.0 if counted else 0.0)
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x
	var x := r.get_center().x - (w0 + w + 6.0 + r.size.y) / 2.0
	var y := r.position.y + r.size.y * 0.82
	if counted:
		draw_string(font, Vector2(x, y), old, HORIZONTAL_ALIGNMENT_LEFT, -1, big, pal["soft"], TextServer.JUSTIFICATION_NONE, TextServer.DIRECTION_LTR)
		draw_line(Vector2(x - 3.0, y - big * 0.18), Vector2(x + w0 - 11.0, y - big * 0.50), pal["mark"], 4.0, true)
	draw_string(font, Vector2(x + w0, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, big, pal["ink"], TextServer.JUSTIFICATION_NONE, TextServer.DIRECTION_LTR)
	Art.die(self, Rect2(x + w0 + w + 6.0, r.position.y, r.size.y, r.size.y), c[1], game.wild)
