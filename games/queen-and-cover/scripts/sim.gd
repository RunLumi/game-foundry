extends RefCounted
## The board: a striker, nine cream and nine black pieces and the queen sliding on powdered wood. Knows nothing of
## rules, fingers or pictures: the same places and the same stroke always end the same way, however fast the device is.
## Units: the playing surface is 74 by 74, as many as a real board has centimetres. Side 0 sits at the bottom.

const SIZE := 74.0
const COIN := 2.1
const STRIKER := 2.75
const POCKET := 3.5  # radius; the hole touches both sides of its corner
const MASS := 2.3  # of the striker; a piece weighs 1
const FRICTION := 72.0  # speed lost each second, the same at every speed: dry powder
const RAIL_KEEP := 0.74
const COIN_KEEP := 0.93
const SLOWEST := 34.0  # speed of the softest stroke and of the hardest
const FASTEST := 255.0
const BASE := 61.5  # where side 0 puts the striker
const LEFT := 15.5
const RIGHT := 58.5
const FIRST_BLACK := 10
const QUEEN := 19
const COUNT := 20  # 0 striker, 1 to 9 cream, 10 to 18 black, 19 queen

var pos := PackedVector2Array()
var vel := PackedVector2Array()
var on := PackedByteArray()  # 1 while the disc lies on the board
var fell: Array = []  # discs that went down in this stroke, in order
var events: Array = []  # of the last step, for sounds: [hit | rail | pocket, where, strength 0..1]
var tracks: Array = []  # for each disc the places it passed, when `tracing`
var tracing := false
var touched := -1  # the first disc the striker met
var steps := 0


func _init() -> void:
	pos.resize(COUNT)
	vel.resize(COUNT)
	on.resize(COUNT)


static func pockets() -> Array:
	return [Vector2(POCKET, POCKET), Vector2(SIZE - POCKET, POCKET), Vector2(SIZE - POCKET, SIZE - POCKET), Vector2(POCKET, SIZE - POCKET)]


static func radius(i: int) -> float:
	return STRIKER if i == 0 else COIN


## The opening: the queen in the middle, six pieces round her and twelve round those, colours in turn.
func rack() -> void:
	on.fill(1)
	on[0] = 0
	var mid := Vector2(SIZE, SIZE) / 2.0
	var gap := COIN * 2.0 + 0.03
	pos[QUEEN] = mid
	var cream := 1
	var black := FIRST_BLACK
	for k in 18:
		var at: Vector2
		var is_cream: bool
		if k < 6:
			at = Vector2(0, gap).rotated(TAU * k / 6.0)
			is_cream = k % 2 == 0
		else:
			var j := k - 6
			at = Vector2(0, gap * (2.0 if j % 2 == 0 else sqrt(3.0))).rotated(TAU * j / 12.0)
			is_cream = j % 2 == 0
		if is_cream:
			pos[cream] = mid + at
			cream += 1
		else:
			pos[black] = mid + at
			black += 1
	vel.fill(Vector2.ZERO)


## Puts the striker down and sends it off. `angle` 0 points to the far side, `power` is 0..1.
func strike(at: Vector2, angle: float, power: float) -> void:
	fell.clear()
	events.clear()
	touched = -1
	steps = 0
	vel.fill(Vector2.ZERO)
	pos[0] = at
	on[0] = 1
	vel[0] = Vector2(0, -lerpf(SLOWEST, FASTEST, clampf(power, 0.0, 1.0))).rotated(angle)
	if tracing:
		tracks.clear()
		for i in COUNT:
			tracks.append(PackedVector2Array([pos[i]]))


func is_moving() -> bool:
	for i in COUNT:
		if on[i] == 1 and vel[i] != Vector2.ZERO:
			return true
	return false


## One step, as long as the fastest disc needs for less than half a piece. Returns its length in seconds.
func step() -> float:
	events.clear()
	steps += 1
	var moving: Array[int] = []
	var most := 0.0
	for i in COUNT:
		if on[i] == 1 and vel[i] != Vector2.ZERO:
			moving.append(i)
			most = maxf(most, vel[i].length_squared())
	if moving.is_empty():
		return 0.0
	var dt := clampf(0.85 / sqrt(most), 1.0 / 480.0, 1.0 / 90.0)
	for i in moving:
		var v := vel[i]
		var speed := v.length()
		var next := speed - FRICTION * dt
		pos[i] += v * dt
		vel[i] = Vector2.ZERO if next <= 0.4 else v * (next / speed)
	_meet(moving, dt)
	for i in COUNT:
		if on[i] == 1 and (vel[i] != Vector2.ZERO or i in moving):
			if not _falls(i):
				_rail(i)
	if tracing:
		for i in moving:
			if on[i] == 1 and (tracks[i][-1] as Vector2).distance_squared_to(pos[i]) > 1.0:
				tracks[i].append(pos[i])
	return dt


## Plays the stroke to its end at once.
func finish() -> void:
	var guard := 0
	while is_moving() and guard < 12000:
		step()
		guard += 1


## Discs that touch push each other, the one that touched first before the others. Several passes carry a blow through
## a cluster.
func _meet(moving: Array[int], dt: float) -> void:
	for turn in 3:
		var met := false
		for i in COUNT:
			if on[i] == 0 or (vel[i] == Vector2.ZERO and not i in moving):
				continue
			for _again in 3:
				var first := -1
				var ago := -1.0
				for j in COUNT:
					if j == i or on[j] == 0:
						continue
					var least := (STRIKER if i == 0 else COIN) + (STRIKER if j == 0 else COIN)
					var d := pos[j] - pos[i]
					if d.length_squared() >= least * least:
						continue
					var t := _since(d, vel[i] - vel[j], least, dt)
					if t > ago:
						ago = t
						first = j
				if first < 0:
					break
				met = true
				_push(i, first, ago)
		if not met:
			return


## How long ago two discs that overlap by now touched, at most one step.
static func _since(d: Vector2, closing: Vector2, least: float, dt: float) -> float:
	var v2 := closing.length_squared()
	var along := d.dot(closing)
	if v2 < 100.0:
		return 0.0
	# |d + closing * t| = least, for the smallest t that is not negative
	var root := sqrt(maxf(0.0, along * along + v2 * (least * least - d.length_squared())))
	var t := (root - along) / v2  # also right when the step has gone past the closest point of a glancing touch
	return t if t >= 0.0 and t <= dt else 0.0


func _push(i: int, j: int, ago: float) -> void:
	# Back to the moment of the touch, so that the blow goes where the aiming line says; then on with the new speeds.
	pos[i] -= vel[i] * ago
	pos[j] -= vel[j] * ago
	var d := pos[j] - pos[i]
	var gap := d.length()
	var least := radius(i) + radius(j)
	var n := d / gap if gap > 0.0001 else Vector2(0, -1)
	var mi := MASS if i == 0 else 1.0
	var mj := MASS if j == 0 else 1.0
	var into := (vel[i] - vel[j]).dot(n)
	var over := maxf(0.0, least - gap) + 0.0005
	pos[i] -= n * over * mj / (mi + mj)
	pos[j] += n * over * mi / (mi + mj)
	if into <= 0.0:
		pos[i] += vel[i] * ago
		pos[j] += vel[j] * ago
		return
	if touched < 0 and (i == 0 or j == 0):
		touched = maxi(i, j)
	var p := (1.0 + COIN_KEEP) * into / (1.0 / mi + 1.0 / mj)
	vel[i] -= n * (p / mi)
	vel[j] += n * (p / mj)
	pos[i] += vel[i] * ago
	pos[j] += vel[j] * ago
	if into > 4.0:
		events.append(["hit", pos[i] + n * radius(i), clampf(into / FASTEST, 0.0, 1.0)])


func _falls(i: int) -> bool:
	var p := pos[i]
	if p.x > POCKET * 2.0 and p.x < SIZE - POCKET * 2.0:
		return false
	var hole := Vector2(POCKET if p.x < SIZE / 2.0 else SIZE - POCKET, POCKET if p.y < SIZE / 2.0 else SIZE - POCKET)
	if p.distance_squared_to(hole) >= POCKET * POCKET:
		return false
	on[i] = 0
	vel[i] = Vector2.ZERO
	pos[i] = hole
	fell.append(i)
	events.append(["pocket", hole, 1.0])
	if tracing:
		tracks[i].append(hole)
	return true


func _rail(i: int) -> void:
	var r := radius(i)
	var p := pos[i]
	var v := vel[i]
	var hard := 0.0
	if p.x < r:
		p.x = r + (r - p.x) * RAIL_KEEP  # where it is by now, after turning round at the rail
		if v.x < 0.0:
			hard = -v.x
			v.x = -v.x * RAIL_KEEP
	elif p.x > SIZE - r:
		p.x = SIZE - r - (p.x - SIZE + r) * RAIL_KEEP
		if v.x > 0.0:
			hard = v.x
			v.x = -v.x * RAIL_KEEP
	if p.y < r:
		p.y = r + (r - p.y) * RAIL_KEEP  # where it is by now, after turning round at the rail
		if v.y < 0.0:
			hard = maxf(hard, -v.y)
			v.y = -v.y * RAIL_KEEP
	elif p.y > SIZE - r:
		p.y = SIZE - r - (p.y - SIZE + r) * RAIL_KEEP
		if v.y > 0.0:
			hard = maxf(hard, v.y)
			v.y = -v.y * RAIL_KEEP
	pos[i] = p
	vel[i] = v
	if hard > 4.0:
		events.append(["rail", p, clampf(hard / FASTEST, 0.0, 1.0)])


## Is there room for a disc of this size here, off every other disc?
func is_free(at: Vector2, r: float, but: int = -1) -> bool:
	for i in range(1, COUNT):
		if on[i] == 1 and i != but and pos[i].distance_to(at) < r + COIN + 0.01:
			return false
	return true


## A piece comes back to the middle, or as near to it as there is room.
func bring_back(i: int) -> void:
	var mid := Vector2(SIZE, SIZE) / 2.0
	var spot := mid
	var k := 0
	while not is_free(spot, COIN, i) and k < 4000:
		k += 1
		spot = mid + Vector2(0, 0.14 * sqrt(float(k)) * 1.7).rotated(k * 2.39996)
	pos[i] = spot
	vel[i] = Vector2.ZERO
	on[i] = 1


func copy_from(other) -> void:
	pos = other.pos.duplicate()
	on = other.on.duplicate()
	vel.fill(Vector2.ZERO)
	fell.clear()
