extends RefCounted
## Paints the front of one house on any canvas: its walls, roofs, doors and bricked-up windows. The play screen
## (house_view.gd) and the street with all houses (house_thumb.gd) use the same painter, so a house looks the
## same in both. Every street is built its own way: thatch and timber in Cottage Lane, saw-tooth roofs in Mill
## Street, stone and steep gables in Chapel Row, mansards and awnings in Market Street, painted boards in Harbour
## Road, pale bands, battlements and a clock in Station Road. Only looks: the rules never read this.

const THATCH := 0
const SAW := 1
const STEEPLE := 2
const MANSARD := 3
const BOARDS := 4
const PARAPET := 5

var c: CanvasItem
var pal: Dictionary = {}  # Palette.of_street()
var style := 0
var index := 0
var w := 1
var h := 1
var tops: Array = []  # the row of the highest window in every column
var cell := 48.0
var origin := Vector2.ZERO
var fine := true  # false when the house is drawn small: no courses, no boards


static func tops_of(front: Dictionary) -> Array:
	var out: Array = []
	for x in int(front["w"]):
		var top := int(front["h"])
		for at in front["cells"]:
			if at.x == x:
				top = mini(top, at.y)
		out.append(top)
	return out


## The moon as one shape, so that no disc shows where the sky runs through it.
static func crescent(at: Vector2, r: float) -> PackedVector2Array:
	var bite := at + Vector2(r * 0.45, -r * 0.3)
	var br := r * 0.82
	var d := at.distance_to(bite)
	var toward := (bite - at).angle()
	var a := acos((r * r + d * d - br * br) / (2.0 * r * d))  # where the two circles cross, seen from each middle
	var b := acos((br * br + d * d - r * r) / (2.0 * br * d))
	var out := PackedVector2Array()
	for k in 25:
		out.append(at + Vector2.from_angle(toward + a + (TAU - 2.0 * a) * k / 24.0) * r)
	for k in range(1, 20):  # back along the bite, on its side away from `toward`
		out.append(bite + Vector2.from_angle(toward - (PI - b) - 2.0 * b * k / 20.0) * br)
	return out


## The outline of a bricked-up window: dark enough to be seen on every wall.
func blind_line() -> Color:
	return (pal["wall_line"] as Color).lerp(pal["frame"], 0.55)


func set_house(front: Dictionary, i: int, street: int) -> void:
	w = int(front["w"])
	h = int(front["h"])
	tops = tops_of(front)
	index = i
	style = street


## Where the walls meet the pavement.
func base() -> float:
	return origin.y + h * cell + cell * 0.1


## Runs of columns of the same height: each has one roof. [first column, last column].
func runs() -> Array:
	var out: Array = []
	var x0 := 0
	while x0 < w:
		var x1 := x0
		while x1 + 1 < w and tops[x1 + 1] == tops[x0]:
			x1 += 1
		out.append([x0, x1])
		x0 = x1 + 1
	return out


func _wall_rect(x: int) -> Rect2:
	var pad := cell * 0.15
	var left := origin.x + x * cell - (pad if x == 0 else 0.0)
	var right := origin.x + (x + 1) * cell + (pad if x == w - 1 else 0.0)
	var top: float = origin.y + float(tops[x]) * cell - cell * 0.12
	return Rect2(left, top, right - left, base() - top)


func walls() -> void:
	for x in w:
		c.draw_rect(_wall_rect(x), pal["wall"])
	if fine:
		match style:
			THATCH:
				_timber()
			STEEPLE:
				_stones()
			BOARDS:
				_lines(cell / 5.0, 1.5)
			MANSARD:
				_corner_stones()
			_:
				_bricks()
	if style == PARAPET:
		for x in w:
			var r := _wall_rect(x)
			for y in range(int(tops[x]) + 1, h):
				c.draw_rect(Rect2(r.position.x, origin.y + y * cell - cell * 0.035, r.size.x, maxf(1.0, cell * 0.05)), pal["band"])


func _bricks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77 + index * 13
	for _k in 5 * w:
		var x := rng.randi_range(0, w - 1)
		var top: float = origin.y + float(tops[x]) * cell
		var y := rng.randf_range(top, base() - 6.0)
		var xx := origin.x + x * cell + rng.randf_range(-0.05, 0.75) * cell
		c.draw_line(Vector2(xx, y), Vector2(xx + cell * 0.2, y), pal["wall_line"], 2.0)


func _timber() -> void:
	var beam := maxf(2.0, cell * 0.06)
	for x in w:
		var r := _wall_rect(x)
		c.draw_rect(Rect2(r.position.x, r.position.y, beam, r.size.y), pal["wall_line"])
		if x == w - 1:
			c.draw_rect(Rect2(r.end.x - beam, r.position.y, beam, r.size.y), pal["wall_line"])
		for y in range(int(tops[x]) + 1, h):
			c.draw_rect(Rect2(r.position.x, origin.y + y * cell - beam * 0.5, r.size.x, beam), pal["wall_line"])


func _stones() -> void:
	var course := cell / 3.0
	for x in w:
		var r := _wall_rect(x)
		var k := 0
		var y := base() - course
		while y > r.position.y + 2.0:
			c.draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), pal["wall_line"], 1.0)
			var sx := r.position.x + cell * (0.3 if k % 2 == 0 else 0.7)
			c.draw_line(Vector2(sx, y), Vector2(sx, minf(y + course, base())), pal["wall_line"], 1.0)
			k += 1
			y -= course


func _lines(every: float, thick: float) -> void:
	for x in w:
		var r := _wall_rect(x)
		var y := base() - every
		while y > r.position.y + 2.0:
			c.draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), pal["wall_line"], thick)
			y -= every


func _corner_stones() -> void:
	for side in [0, w - 1]:
		var r := _wall_rect(side)
		var long := true
		var y := base() - cell * 0.2
		while y > r.position.y + 2.0:
			var wide := cell * (0.13 if long else 0.08)
			c.draw_rect(Rect2(r.position.x if side == 0 else r.end.x - wide, y, wide, cell * 0.16), pal["band"])
			long = not long
			y -= cell * 0.2


func roofs() -> void:
	var highest := h
	for t in tops:
		highest = mini(highest, int(t))
	var clock_done := false
	for run in runs():
		var over := cell * 0.22
		var x0 := int(run[0])
		var x1 := int(run[1])
		var y: float = origin.y + float(tops[x0]) * cell - cell * 0.12
		var l := origin.x + x0 * cell - (over if x0 == 0 else over * 0.4)
		var r := origin.x + (x1 + 1) * cell + (over if x1 == w - 1 else over * 0.4)
		match style:
			THATCH:
				_thatch(l, r, y)
			SAW:
				_saw(l, r, y, x1 - x0 + 1)
			STEEPLE:
				_gables(l, r, y, maxi(1, roundi((x1 - x0 + 1) / 2.0)), 0.36)
			MANSARD:
				_mansard(l, r, y)
			BOARDS:
				_gables(l, r, y, 1, 0.4)
			_:
				_parapet(l, r, y, int(tops[x0]) == highest and not clock_done)
				clock_done = clock_done or int(tops[x0]) == highest


func _poly(points: Array, colour: Color) -> void:
	c.draw_colored_polygon(PackedVector2Array(points), colour)


func _thatch(l: float, r: float, y: float) -> void:
	var rise := cell * 0.42
	var points: Array = []
	for k in 9:  # a soft shoulder up, a soft shoulder down
		var a := PI * 0.5 * k / 8.0
		points.append(Vector2(l + cell * 0.42 * (1.0 - cos(a)), y + cell * 0.06 - (rise + cell * 0.06) * sin(a)))
	for k in range(8, -1, -1):
		var a := PI * 0.5 * k / 8.0
		points.append(Vector2(r - cell * 0.42 * (1.0 - cos(a)), y + cell * 0.06 - (rise + cell * 0.06) * sin(a)))
	_poly(points, pal["roof"])
	if fine:
		var x := l + cell * 0.45
		while x < r - cell * 0.4:
			c.draw_line(Vector2(x, y - rise * 0.55), Vector2(x - cell * 0.05, y - rise * 0.05), pal["roof_line"], 1.5)
			x += cell * 0.17
	c.draw_rect(Rect2(l + cell * 0.36, y - rise, maxf(1.0, r - l - cell * 0.72), maxf(1.5, cell * 0.07)), pal["roof_line"])


func _saw(l: float, r: float, y: float, teeth: int) -> void:
	var step := (r - l) / teeth
	for k in teeth:
		var x := l + k * step
		_poly([Vector2(x, y), Vector2(x, y - cell * 0.4), Vector2(x + step, y)], pal["roof"])
		if fine:
			_poly([Vector2(x + step * 0.12, y - cell * 0.06), Vector2(x + step * 0.12, y - cell * 0.27), Vector2(x + step * 0.56, y - cell * 0.06)], pal["roof_line"])
	c.draw_rect(Rect2(l, y - 1.0, r - l, maxf(1.5, cell * 0.09)), pal["roof"])


func _gables(l: float, r: float, y: float, many: int, high: float) -> void:
	var step := (r - l) / many
	for k in many:
		var x := l + k * step
		var top := Vector2(x + step * 0.5, y - cell * high)
		_poly([Vector2(x, y + cell * 0.03), top, Vector2(x + step, y + cell * 0.03)], pal["roof"])
		if style == BOARDS:
			var edge := maxf(1.5, cell * 0.06)
			c.draw_line(Vector2(x, y), top, pal["band"], edge, true)
			c.draw_line(top, Vector2(x + step, y), pal["band"], edge, true)
		else:
			c.draw_circle(top, maxf(1.2, cell * 0.05), pal["band"])
			if fine:
				c.draw_circle(Vector2(top.x, y - cell * 0.11), cell * 0.065, pal["band"])


func _mansard(l: float, r: float, y: float) -> void:
	var rise := cell * 0.38
	_poly([Vector2(l, y), Vector2(l + cell * 0.2, y - rise), Vector2(r - cell * 0.2, y - rise), Vector2(r, y)], pal["roof"])
	c.draw_rect(Rect2(l + cell * 0.16, y - rise - cell * 0.03, maxf(1.0, r - l - cell * 0.32), maxf(1.5, cell * 0.06)), pal["roof_line"])
	# the striped awning under the eaves
	var many := maxi(2, roundi((r - l) / (cell * 0.22)))
	var step := (r - l) / many
	for k in many:
		var colour: Color = pal["band"] if k % 2 == 0 else pal["roof_line"]
		c.draw_rect(Rect2(l + k * step, y - 1.0, step, maxf(1.5, cell * 0.08)), colour)
		if fine:
			c.draw_circle(Vector2(l + (k + 0.5) * step, y + cell * 0.07), step * 0.5, colour)


func _parapet(l: float, r: float, y: float, with_clock: bool) -> void:
	var low := cell * 0.16
	c.draw_rect(Rect2(l, y - low, r - l, low + cell * 0.03), pal["roof"])
	var many := maxi(3, roundi((r - l) / (cell * 0.34)) | 1)
	var step := (r - l) / many
	for k in range(0, many, 2):
		c.draw_rect(Rect2(l + k * step, y - low - cell * 0.12, step, cell * 0.13), pal["roof"])
	c.draw_rect(Rect2(l, y - cell * 0.02, r - l, maxf(1.0, cell * 0.05)), pal["band"])
	if with_clock:
		var at := Vector2((l + r) * 0.5, y - cell * 0.22)
		c.draw_circle(at, cell * 0.19, pal["roof"])
		c.draw_circle(at, cell * 0.145, pal["band"])
		if fine:
			c.draw_line(at, at + Vector2(0, -cell * 0.1), pal["roof"], 2.0)
			c.draw_line(at, at + Vector2(cell * 0.07, cell * 0.03), pal["roof"], 2.0)


## Squares of wall without a window: [square, is it a door, is it the first door].
func blanks(front: Dictionary) -> Array:
	var out: Array = []
	var numbered := false
	for y in h:
		for x in w:
			if y >= int(tops[x]) and not front["at"].has(Vector2i(x, y)):
				var door := y == h - 1
				out.append([Vector2i(x, y), door, door and not numbered])
				numbered = numbered or door
	return out


func square(at: Vector2i) -> Rect2:
	return Rect2(origin + Vector2(at) * cell, Vector2(cell, cell))
