extends Control
## How often each face came up. Six groups, one per face: a plain bone bar for you and an
## ebony bar with pale hatching for the computer (they differ by pattern as well as colour). A dashed line marks one in six. Each group ends in a drawn die.

const INK := Color("#2A1A12")
const BONE := Color("#EADFC8")
const EBONY := Color("#1D1109")
const RING := Color("#E9DCC3")
const Die = preload("res://scripts/kit/die_face.gd")

const IDEAL_FRAC := 0.6  ## one in six, as a share of the bar space
const CAP_RATIO := 1.6  ## shares above this many times one in six are clamped
const HATCH_GAP := 4.0
const DASH := 5.0
const GAP := 4.0

var mine: Array = [0, 0, 0, 0, 0, 0]
var theirs: Array = [0, 0, 0, 0, 0, 0]
var font: Font = null
var px := 14


func setup(my_counts: Array, their_counts: Array, f: Font, text_px: int) -> void:
	mine = _six(my_counts)
	theirs = _six(their_counts)
	font = f
	px = maxi(text_px, 8)
	custom_minimum_size = Vector2(0, 150)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	queue_redraw()


## Share of each count in its total. All zeros when there are no dice.
static func shares(counts: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var total := 0.0
	for c in counts:
		total += maxf(0.0, float(c))
	for c in counts:
		out.append(0.0 if total <= 0.0 else maxf(0.0, float(c)) / total)
	return out


## Bar height as a share of the bar space: one in six is IDEAL_FRAC, clamped at CAP_RATIO.
static func bar_frac(count: int, total: int) -> float:
	if total <= 0 or count <= 0:
		return 0.0
	var ratio := float(count) / float(total) * 6.0
	return minf(ratio, CAP_RATIO) * IDEAL_FRAC


static func _six(list: Array) -> Array:
	var out: Array = []
	for i in 6:
		out.append(maxi(int(list[i]) if i < list.size() else 0, 0))
	return out


static func _sum(list: Array) -> int:
	var t := 0
	for v in list:
		t += int(v)
	return t


func _draw() -> void:
	if size.x < 60.0 or size.y < float(px) * 4.0:
		return
	var gw := size.x / 6.0
	var ds := clampf(gw * 0.56, 12.0, 30.0)
	var base_y := size.y - ds - GAP * 2.0
	var top := float(px) + 10.0
	var space := base_y - top
	var bw := clampf(gw * 0.3, 6.0, 22.0)
	var my_total := _sum(mine)
	var their_total := _sum(theirs)
	var two := their_total > 0
	for i in 6:
		var cx := gw * (float(i) + 0.5)
		if my_total > 0:
			var mh := bar_frac(int(mine[i]), my_total) * space
			var mx := (cx - bw - 1.0) if two else (cx - bw * 0.5)
			_bar(Rect2(mx, base_y - mh, bw, mh), false)
		if two:
			var th := bar_frac(int(theirs[i]), their_total) * space
			_bar(Rect2(cx + 1.0, base_y - th, bw, th), true)
	var ref_y := base_y - IDEAL_FRAC * space
	_dashed(Vector2(0.0, ref_y), Vector2(size.x, ref_y))
	for i in 6:
		var cx2 := gw * (float(i) + 0.5)
		if my_total > 0:
			var mh2 := bar_frac(int(mine[i]), my_total) * space
			var mx2 := (cx2 - bw - 1.0) if two else (cx2 - bw * 0.5)
			_count_label(mx2, bw, base_y - mh2, int(mine[i]))
		if two:
			var th2 := bar_frac(int(theirs[i]), their_total) * space
			_count_label(cx2 + 1.0, bw, base_y - th2, int(theirs[i]))
		_die(Vector2(cx2 - ds * 0.5, size.y - ds), ds, i + 1)


func _bar(r: Rect2, hatched: bool) -> void:
	if r.size.y < 0.5:
		return
	if hatched:
		draw_rect(r, EBONY)
		# 45 degree lines, each clipped to the bar by hand: point (a + s, h - s) inside 0..w
		var w := r.size.x
		var hgt := r.size.y
		var a := -hgt
		while a < w:
			var s0 := maxf(0.0, -a)
			var s1 := minf(hgt, w - a)
			if s1 > s0:
				draw_line(r.position + Vector2(a + s0, hgt - s0), r.position + Vector2(a + s1, hgt - s1), RING, 1.2, true)
			a += HATCH_GAP
	else:
		draw_rect(r, BONE)
	draw_rect(r, INK, false, 1.5)


func _dashed(a: Vector2, b: Vector2) -> void:
	var length := a.distance_to(b)
	if length <= 0.0:
		return
	var d := (b - a) / length
	var t := 0.0
	while t < length:
		var e := minf(t + DASH, length)
		draw_line(a + d * t, a + d * e, INK, 1.2, true)
		t += DASH + GAP


func _count_label(x: float, w: float, bar_top: float, value: int) -> void:
	if font == null:
		return
	var txt := str(value)
	var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	if tw > w + 6.0:
		return
	draw_string(font, Vector2(x - 3.0, bar_top - 4.0), txt, HORIZONTAL_ALIGNMENT_CENTER, w + 6.0, px, INK)


## A drawn die face (same pips as the kit die), top-left at c.
func _die(c: Vector2, ds: float, face: int) -> void:
	var r := Rect2(c, Vector2(ds, ds))
	var sb := StyleBoxFlat.new()
	sb.bg_color = BONE
	sb.set_corner_radius_all(int(ds * 0.22))
	draw_style_box(sb, r)
	draw_rect(r, INK, false, 1.5)
	for p: Vector2 in Die.PIPS[face]:
		draw_circle(r.position + p * ds, ds * 0.085, INK)
