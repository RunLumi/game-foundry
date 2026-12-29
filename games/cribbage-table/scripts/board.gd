extends Control
## The maple board: four rows of thirty holes in groups of five, there and back, and one last hole
## for 121. You run on the upper track, the computer on the lower one. Each side has two pegs, as
## on a real board: the front one is the score, the back one the score before. Your pegs are round
## and the computer's square, so that color is never the only cue. Visual only: pegs glide and hop
## toward the goal the game reports, and nothing waits for them.

const COBALT := Color("#2D5DA8")
const CRANBERRY := Color("#A12F3F")
const MAPLE := Color("#E5BE86")
const MAPLE_DEEP := Color("#B98B52")
const HOLE := Color("#7A5230")
const GOLD := Color("#E8B04A")
const INK := Color("#2A1E17")
const GOAL := 121
const PER_ROW := 30
const ROWS := 4
const PAD_L := 26.0  # room for the start and the last hole
const PAD_R := 12.0
const PAD_Y := 7.0
const GROUP_GAP := 0.7  # of one step, after every five holes
const PEG_R := 5.5
const MAX_S := 1.0
const S_PER_HOLE := 0.05

var shown: Array = [0.0, 0.0]
var goal: Array = [0, 0]
var back: Array = [0, 0]
var moving: Array = [false, false]
var reduced := false
var owner_node: Node = null
var chip_font: Font
var chip_text := ""
var chip_player := 0
var chip_alpha := 0.0:
	set(v):
		chip_alpha = v
		queue_redraw()
var _tweens: Array = [null, null]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Moves player p's front peg to `target` holes and the back peg to `before`.
func set_goal(p: int, target: int, before: int, instant: bool = false) -> void:
	target = clampi(target, 0, GOAL)
	if before != back[p]:
		back[p] = clampi(before, 0, GOAL)
		queue_redraw()
	if target == goal[p] and not (instant and moving[p]):
		return
	goal[p] = target
	var old: Variant = _tweens[p]
	if old is Tween and (old as Tween).is_valid():
		(old as Tween).kill()
	if instant or reduced or not is_inside_tree():
		_arrive(p)
		return
	var from: float = shown[p]
	var tw := (owner_node if owner_node != null else self).create_tween()
	_tweens[p] = tw
	moving[p] = true
	tw.tween_method(_set_shown.bind(p), from, float(target), clampf(absf(target - from) * S_PER_HOLE, 0.12, MAX_S))
	tw.tween_callback(_arrive.bind(p))


func _set_shown(v: float, p: int) -> void:
	shown[p] = v
	queue_redraw()


func _arrive(p: int) -> void:
	moving[p] = false
	shown[p] = float(goal[p])
	queue_redraw()


## "+N" beside the peg that just scored; it fades in about a second. With Reduce motion the
## message line says it instead.
func flash_chip(p: int, text: String) -> void:
	if reduced or not is_inside_tree():
		return
	chip_player = p
	chip_text = text
	chip_alpha = 1.0
	var tw := (owner_node if owner_node != null else self).create_tween()
	tw.tween_property(self, "chip_alpha", 0.0, 1.1).set_delay(0.4)


## Where hole n (0 = before the first) of track t is.
func hole(n: int, t: int) -> Vector2:
	var step := (size.x - PAD_L - PAD_R) / (PER_ROW - 1 + GROUP_GAP * 5.0)
	var row_h := (size.y - PAD_Y * 2.0) / ROWS
	var gap := row_h * 0.21
	if n <= 0:
		return Vector2(PAD_L * 0.42, _row_y(0, row_h) + (gap if t == 1 else -gap))
	if n >= GOAL:
		return Vector2(PAD_L * 0.42, _row_y(ROWS - 1, row_h))
	var row := (n - 1) / PER_ROW
	var i := (n - 1) % PER_ROW
	if row % 2 == 1:
		i = PER_ROW - 1 - i
	return Vector2(PAD_L + step * (i + GROUP_GAP * floorf(i / 5.0)), _row_y(row, row_h) + (gap if t == 1 else -gap))


func _row_y(row: int, row_h: float) -> float:
	return PAD_Y + row_h * (row + 0.5)


## A place between two holes, for a peg on its way.
func peg_point(pos: float, t: int) -> Vector2:
	var a := floori(pos)
	return hole(a, t).lerp(hole(a + 1, t), pos - a)


func _draw() -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = MAPLE
	sb.border_color = MAPLE_DEEP
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.shadow_color = Color(0, 0, 0, 0.4)
	sb.shadow_size = 5
	sb.shadow_offset = Vector2(0, 3)
	draw_style_box(sb, Rect2(Vector2.ZERO, size))
	for k in 7:  # faint grain, no picture needed
		var gy := 7.0 + k * (size.y - 14.0) / 6.0
		draw_line(Vector2(6, gy), Vector2(size.x - 6, gy + 1.5), Color(MAPLE_DEEP, 0.2), 1.0)
	var row_h := (size.y - PAD_Y * 2.0) / ROWS
	for row in ROWS - 1:  # a groove between the rows, open at the end where the track turns
		var y := PAD_Y + row_h * (row + 1)
		var x0 := PAD_L - 6.0 if row % 2 == 0 else PAD_L + 14.0
		var x1 := size.x - (22.0 if row % 2 == 0 else 8.0)
		draw_line(Vector2(x0, y), Vector2(x1, y), Color(MAPLE_DEEP, 0.55), 1.5, true)
	var r := clampf(row_h * 0.085, 1.9, 3.0)
	for t in 2:
		for n in range(1, GOAL):
			draw_circle(hole(n, t), r, HOLE, true, -1.0, true)
	var home := hole(GOAL, 0)
	draw_circle(home, r + 1.0, HOLE, true, -1.0, true)
	draw_arc(home, r + 5.0, 0.0, TAU, 28, INK, 2.0, true)
	for p in 2:
		if back[p] != goal[p]:
			_peg(hole(back[p], p), p, 0.78, true)
	for p in 2:
		var pt := peg_point(shown[p], p)
		if moving[p]:
			pt.y -= absf(sin(PI * fposmod(shown[p], 1.0))) * 6.0
		_peg(pt, p, 1.0, false)
	if chip_alpha > 0.01 and chip_text != "":
		_draw_chip()


## A peg from above: round for you, square for the computer. The back peg is hollow.
func _peg(at: Vector2, p: int, k: float, hollow: bool) -> void:
	draw_peg(self, at, p, PEG_R * k, hollow)


static func draw_peg(ci: CanvasItem, at: Vector2, p: int, r: float, hollow: bool = false) -> void:
	var col := COBALT if p == 0 else CRANBERRY
	var fill := MAPLE if hollow else col
	var rim := col if hollow else Color.WHITE
	if p == 0:
		if not hollow:
			ci.draw_circle(at + Vector2(1, 2), r, Color(0, 0, 0, 0.3), true, -1.0, true)
		ci.draw_circle(at, r, fill, true, -1.0, true)
		ci.draw_arc(at, r, 0.0, TAU, 24, rim, 1.6, true)
		return
	var sq := Rect2(at - Vector2(r, r) * 0.92, Vector2(r, r) * 1.84)
	if not hollow:
		ci.draw_rect(Rect2(sq.position + Vector2(1, 2), sq.size), Color(0, 0, 0, 0.3))
	ci.draw_rect(sq, fill)
	ci.draw_rect(sq, rim, false, 1.6)


func _draw_chip() -> void:
	var font := chip_font if chip_font != null else get_theme_default_font()
	var fs := 18
	var w := font.get_string_size(chip_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 14.0
	var pt := peg_point(shown[chip_player], chip_player)
	var at := Vector2(clampf(pt.x + 10.0, 4.0, size.x - w - 4.0), clampf(pt.y - 34.0, -14.0, size.y - 28.0))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(INK, chip_alpha * 0.94)
	sb.set_corner_radius_all(8)
	draw_style_box(sb, Rect2(at, Vector2(w, 26)))
	draw_string(font, at + Vector2(7, 19), chip_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(MAPLE, chip_alpha))
