extends Control
## One phrase of music on a strip of paper: five lines, a clef, the melody of data/score.json. The
## notes are printed up to `shown` beats; before a room is cleared the lines are empty. The row of ten
## small marks at the foot shows which phrases of this piece are printed.

const Look = preload("res://scripts/kit/skin.gd")
const PATH := "res://data/score.json"
const LETTERS := {"C": 0, "D": 1, "E": 2, "F": 3, "G": 4, "A": 5, "B": 6}
const BOTTOM := 30  # the step of E4, the lowest line: 7 * 4 + 2
const ALL := 1000.0  # `shown` for a phrase printed in full

static var _score: Array = []

var pal: Dictionary = {}
var music_font: Font = null
var piece := 0
var phrase := 0
var shown := 0.0
var marks: Array = []  # ten bools, or [] for none
var clef := true


static func score() -> Array:
	if _score.is_empty():
		var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if raw is Array:
			_score = raw
		else:
			push_error("The score cannot be read")
	return _score


## Beats a phrase lasts, and seconds until its last note has sounded.
static func beats(p: int, i: int) -> float:
	return float(score()[p]["phrases"][i]["beats"])


static func seconds(p: int, i: int) -> float:
	return beats(p, i) * 60.0 / float(score()[p]["bpm"])


## An eighth note is one beat in Für Elise; elsewhere a quarter is.
static func quarters(p: int) -> float:
	return 0.5 if p == 3 else 1.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout_direction = Control.LAYOUT_DIRECTION_LTR  # music reads from left to right everywhere


func show_phrase(p: int, i: int, upto: float) -> void:
	piece = p
	phrase = i
	shown = upto
	queue_redraw()


func _draw() -> void:
	if pal.is_empty():
		return
	var paper := StyleBoxFlat.new()
	paper.bg_color = pal["paper"]
	paper.set_corner_radius_all(3)
	paper.shadow_color = Color(0, 0, 0, 0.18)
	paper.shadow_size = 3
	paper.shadow_offset = Vector2(0, 2)
	draw_style_box(paper, Rect2(Vector2.ZERO, size))
	var foot := 9.0 if not marks.is_empty() else 0.0
	# Twenty steps fit: from a line under middle C to the high E.
	var step := (size.y - foot - 6.0) / 19.0
	var low := size.y - foot - 3.0 - step * 4.0  # y of the lowest line
	for k in 5:
		var y := low - k * 2.0 * step
		draw_line(Vector2(8, y), Vector2(size.x - 8, y), pal["stave"], 1.0)
	var left := 14.0
	if clef and music_font != null:
		var px := int(step * 8.2)
		draw_string(music_font, Vector2(12, low - step * 2.0), String.chr(0x1D11E), HORIZONTAL_ALIGNMENT_LEFT, -1, px, pal["note"])
		left = 14.0 + step * 6.5
	_sharps(left, low, step)
	left += step * 2.2 * int(score()[piece]["sharps"])
	_notes(Rect2(left + step * 1.5, 0, size.x - left - step * 1.5 - 14.0, 0), low, step)
	for k in marks.size():
		var c := Vector2(size.x / 2.0 + (k - 4.5) * 15.0, size.y - 7.0)
		if marks[k]:
			draw_circle(c, 3.6, pal["leaf"] if Look.contrast(pal["leaf"], pal["paper"]) >= 3.0 else pal["note"], true, -1.0, true)
		else:
			draw_arc(c, 3.0, 0, TAU, 16, pal["stave"], 1.2, true)
		if k == phrase:
			draw_line(c + Vector2(-4.5, 6.0), c + Vector2(4.5, 6.0), pal["note"], 1.6)



## The key signature: F sharp, then C sharp.
func _sharps(x: float, low: float, step: float) -> void:
	if music_font == null:
		return
	for k in int(score()[piece]["sharps"]):
		_sharp(Vector2(x + k * step * 2.0, low - step * (8 if k == 0 else 5)), step)


func _sharp(at: Vector2, step: float) -> void:
	var c: Color = pal["note"]
	for dx in [-0.38, 0.38]:
		draw_line(at + Vector2(dx, -1.7) * step, at + Vector2(dx, 1.7) * step, c, maxf(1.0, step * 0.20), true)
	for dy in [-0.62, 0.62]:
		draw_line(at + Vector2(-0.85, dy + 0.22) * step, at + Vector2(0.85, dy - 0.22) * step, c, maxf(1.2, step * 0.42), true)


static func step_of(n: String) -> int:
	return int(n[-1]) * 7 + int(LETTERS[n[0]])


func _notes(area: Rect2, low: float, step: float) -> void:
	var ph: Dictionary = score()[piece]["phrases"][phrase]
	var q := quarters(piece)
	var in_key := ["F", "C"].slice(0, int(score()[piece]["sharps"]))
	var list: Array = (ph["notes"] as Array).filter(func(n: Array) -> bool: return n[2] != "")
	var width := area.size.x / maxf(1.0, (ph["notes"] as Array).size())
	var xs := {}
	for k in (ph["notes"] as Array).size():
		xs[float(ph["notes"][k][0])] = area.position.x + (k + 0.5) * width
	var bar := float(score()[piece]["beats"])
	var group: Array = []
	for k in list.size():
		var n: Array = list[k]
		if float(n[0]) >= shown:
			break
		var at := Vector2(xs[float(n[0])], low - (step_of(n[2]) - BOTTOM) * step)
		var len_q := float(n[1]) * q
		if String(n[2]).contains("#") != in_key.has(String(n[2])[0]) and String(n[2]).contains("#"):
			_sharp(at - Vector2(step * 2.3, 0), step)
		_ledgers(at, low, step)
		_head(at, step, len_q)
		if len_q < 1.0:
			var cell := floorf(float(n[0]) / (1.0 if q == 1.0 else bar))
			if not group.is_empty() and (group[-1]["cell"] != cell or absf(group[-1]["end"] - float(n[0])) > 0.01):
				_beam(group, low, step)
				group = []
			group.append({"at": at, "len": len_q, "cell": cell, "end": float(n[0]) + float(n[1])})
		else:
			_beam(group, low, step)
			group = []
			if len_q < 4.0:
				var up := at.y > low - 4.0 * step
				_stem(at, step, up, at.y - step * 6.2 if up else at.y + step * 6.2)
	_beam(group, low, step)


func _ledgers(at: Vector2, low: float, step: float) -> void:
	var y := low + 2.0 * step
	while y <= at.y + 0.1:
		draw_line(Vector2(at.x - step * 1.9, y), Vector2(at.x + step * 1.9, y), pal["note"], 1.0)
		y += 2.0 * step
	y = low - 10.0 * step
	while y >= at.y - 0.1:
		draw_line(Vector2(at.x - step * 1.9, y), Vector2(at.x + step * 1.9, y), pal["note"], 1.0)
		y -= 2.0 * step


func _head(at: Vector2, step: float, len_q: float) -> void:
	var pts := PackedVector2Array()
	for i in 20:
		var a := TAU * i / 20.0
		pts.append(at + (Vector2(cos(a) * 1.28, sin(a) * 0.88) * step).rotated(-0.35))
	if len_q >= 2.0:
		pts.append(pts[0])
		draw_polyline(pts, pal["note"], maxf(1.4, step * 0.42), true)
	else:
		draw_colored_polygon(pts, pal["note"])
	if absf(len_q - 1.5) < 0.01 or absf(len_q - 3.0) < 0.01 or absf(len_q - 0.75) < 0.01:
		draw_circle(at + Vector2(step * 2.2, -step * 0.5), maxf(1.2, step * 0.34), pal["note"], true, -1.0, true)


func _stem(at: Vector2, step: float, up: bool, to_y: float) -> void:
	var x := at.x + step * (1.12 if up else -1.12)
	draw_line(Vector2(x, at.y), Vector2(x, to_y), pal["note"], maxf(1.0, step * 0.26), true)


## Eighths and sixteenths of one beat, joined; a single one gets a flag.
func _beam(group: Array, low: float, step: float) -> void:
	if group.is_empty():
		return
	var mid := 0.0
	for g in group:
		mid += g["at"].y
	mid /= group.size()
	var up := mid > low - 4.0 * step
	var dir := -1.0 if up else 1.0
	var ends: Array = []
	if group.size() == 1:
		var at: Vector2 = group[0]["at"]
		var tip := at.y + dir * step * 6.2
		_stem(at, step, up, tip)
		var x := at.x + step * (1.12 if up else -1.12)
		for k in (1 if group[0]["len"] > 0.26 else 2):
			var y := tip - dir * k * step * 1.6
			draw_line(Vector2(x, y), Vector2(x + step * 1.7, y - dir * step * 1.9), pal["note"], maxf(1.4, step * 0.5), true)
		return
	var a: Vector2 = group[0]["at"]
	var z: Vector2 = group[-1]["at"]
	var slope := clampf((z.y - a.y) / maxf(1.0, z.x - a.x), -0.18, 0.18)
	var base := INF if up else -INF  # the beam clears every head by a normal stem
	for g in group:
		var y0: float = g["at"].y + dir * step * 5.4 - slope * (g["at"].x - a.x)
		base = minf(base, y0) if up else maxf(base, y0)
	var dx := step * (1.12 if up else -1.12)
	for g in group:
		var y: float = base + slope * (g["at"].x - a.x)
		_stem(g["at"], step, up, y)
		ends.append(Vector2(g["at"].x + dx, y))
	draw_line(ends[0], ends[-1], pal["note"], maxf(2.0, step * 0.95), true)
	for k in range(1, group.size()):
		if group[k]["len"] <= 0.26 and group[k - 1]["len"] <= 0.26:
			draw_line(ends[k - 1] - Vector2(0, dir * step * 1.5), ends[k] - Vector2(0, dir * step * 1.5), pal["note"], maxf(2.0, step * 0.95), true)
