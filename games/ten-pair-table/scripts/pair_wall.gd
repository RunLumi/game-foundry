extends Control
## The pair wall: what a cleared board leaves behind. Every pair the player made is one brick
## of two halves with their dots, laid in running bond in the order it was made. Equal pairs
## are sage; pairs that make ten are saffron and carry a seam down the middle, so the kinds
## differ in shape as well as in colour. The bricks shrink to fit, never overflow, and settle
## one after another unless motion is reduced.

const Tile = preload("res://scripts/tile.gd")

const FACE := Color("#8DB39A")
const TEN := Color("#F0B13A")
const DOT := Color("#1B261F")
const MORTAR := Color("#2B2623")
const GAP := 3.0
const SETTLE_S := 0.7
const MAX_BRICK := Vector2(58, 30)

var pairs: Array = []  # [[digit, digit], ...] in the order played
var shown := 1.0:  # 0..1, the part of the wall that is laid
	set(v):
		shown = v
		queue_redraw()


func setup(list: Array, height: float, animate: bool, a11y: String) -> void:
	pairs = list
	custom_minimum_size = Vector2(0, height)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	accessibility_name = a11y
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	if animate and not pairs.is_empty():
		shown = 0.0
		tree_entered.connect(_settle, CONNECT_ONE_SHOT)


func _settle() -> void:
	create_tween().tween_property(self, "shown", 1.0, SETTLE_S)


## The digits of every pair in a game, read from its move list.
static func from_moves(R: GDScript, number: int, moves: Array) -> Array:
	var out: Array = []
	var st: Dictionary = R.deal(number)
	for m in moves:
		if int(m[0]) < 0:
			st = R.add_rows(st)
		else:
			out.append([st["cells"][m[0]], st["cells"][m[1]]])
			st = R.take(st, m[0], m[1])
		if st.is_empty():
			return out
	return out


## Columns and brick size for `n` bricks in `area`: the largest brick that lets all of them in.
static func plan(n: int, area: Vector2) -> Dictionary:
	var cols := 3
	while cols < 60:
		var w := minf((area.x - 12.0) / (cols + 0.5) - GAP, MAX_BRICK.x)
		var brick := Vector2(w, w * MAX_BRICK.y / MAX_BRICK.x)
		var rows := int(ceil(n / float(cols)))
		if rows * (brick.y + GAP) + 12.0 <= area.y:
			return {"cols": cols, "rows": rows, "brick": brick}
		cols += 1
	return {"cols": cols, "rows": int(ceil(n / float(cols))), "brick": Vector2(4, 2)}


func _draw() -> void:
	var back := StyleBoxFlat.new()
	back.bg_color = MORTAR
	back.set_corner_radius_all(10)
	draw_style_box(back, Rect2(Vector2.ZERO, size))
	if pairs.is_empty() or size.x < 40.0:
		return
	var fit := plan(pairs.size(), size)
	var cols: int = fit["cols"]
	var brick: Vector2 = fit["brick"]
	var step := brick + Vector2(GAP, GAP)
	var x0 := (size.x - (cols + 0.5) * step.x + GAP) / 2.0
	var y0 := (size.y + int(fit["rows"]) * step.y - GAP) / 2.0 - brick.y  # laid from the bottom up
	var laid := shown * pairs.size()
	for i in pairs.size():
		var t := clampf(laid - i, 0.0, 1.0)
		if t <= 0.0:
			break
		var row := i / cols
		var at := Vector2(x0 + (i % cols + (0.5 if row % 2 == 1 else 0.0)) * step.x, y0 - row * step.y - (1.0 - t) * 10.0)
		_brick(Rect2(at, brick), pairs[i][0], pairs[i][1], t)


func _brick(r: Rect2, a: int, b: int, alpha: float) -> void:
	var tens := a != b
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(TEN if tens else FACE, alpha)
	sb.set_corner_radius_all(int(minf(4.0, r.size.y * 0.2)))
	draw_style_box(sb, r)
	if tens:
		var x := r.position.x + r.size.x / 2.0
		draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), Color(MORTAR, alpha), maxf(1.0, r.size.y * 0.07))
	var pitch := r.size.y * 0.25
	for half in 2:
		var c := r.position + Vector2(r.size.x * (0.25 + 0.5 * half), r.size.y / 2.0)
		for d in Tile.DOTS.get([a, b][half], []):
			draw_circle(c + Vector2(d[0] - 1, d[1] - 1) * pitch, maxf(0.7, pitch * 0.34), Color(DOT, alpha))
