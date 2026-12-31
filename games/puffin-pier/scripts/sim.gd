extends RefCounted
## The table: one puck, two mallets, rails, posts and bars, in fixed steps of 1/120 s. Knows nothing of
## fingers, pictures or time of day: the same start and the same targets always give the same rally.
## Units: the table is 100 wide and 150 long. Side 0 is near (bottom), side 1 is far. See ../DESIGN.md.

const STEP := 1.0 / 120.0
const W := 100.0
const H := 150.0
const PUCK := 5.5
const MALLET := 8.5
const CORNER := 16.0  # rounded corners, so a puck never dies in one
const GOAL_HALF := 21.0
const MALLET_SPEED := 420.0  # nobody's mallet is faster, a finger or a bird
const DRAG := 0.16  # share of the speed lost each second
const RAIL_KEEP := 0.90  # share of the speed kept off a rail
const POST_KEEP := 0.96
const BELL_KEEP := 1.12
const HIT_KEEP := 0.82
const SLOW := 20.0  # under this speed the air carries the puck off the rails
const OFF_RAIL := 17.0
const AIR := 70.0
const IDLE := 360  # three seconds
const SERVE_AT := 34.0  # how far from the middle a served puck lies

## What happened in the last step, for sounds and drawing: [kind, where, strength 0..1].
## Kinds: hit0, hit1, rail, post, bell, goal0, goal1 (the side that SCORED).
var events: Array = []
var goals := [0, 0]
var puck := Vector2(W / 2.0, H / 2.0 + SERVE_AT)
var vel := Vector2.ZERO
var mallet := [Vector2(W / 2.0, H - 16.0), Vector2(W / 2.0, 16.0)]
var mallet_vel := [Vector2.ZERO, Vector2.ZERO]
var target := [Vector2(W / 2.0, H - 16.0), Vector2(W / 2.0, 16.0)]
var mallet_r := [MALLET, MALLET]
var goal_half := [GOAL_HALF, GOAL_HALF]  # of the goal each side defends
var posts: Array = []  # [Vector2 middle, radius, is a bell]
var bars: Array = []  # [Vector2, Vector2, radius]
var top_speed := 170.0
var served := 0  # the side the puck was given to, or -1 once it was hit
var ticks := 0
var idle := 0  # steps since a mallet last touched the puck


func setup(layout: Dictionary, speed: float) -> void:
	posts = layout.get("posts", [])
	bars = layout.get("bars", [])
	top_speed = speed
	goals = [0, 0]
	mallet = [Vector2(W / 2.0, H - 16.0), Vector2(W / 2.0, 16.0)]
	target = mallet.duplicate()
	mallet_vel = [Vector2.ZERO, Vector2.ZERO]
	serve(0)


## A helped side guards a smaller goal with a bigger mallet. 0 none, 1 some, 2 more.
func help(side: int, amount: int) -> void:
	mallet_r[side] = MALLET + 1.25 * amount
	goal_half[side] = GOAL_HALF - 3.5 * amount


## Lays the puck at rest on a side's half. It waits there as long as it takes.
func serve(side: int) -> void:
	served = side
	idle = 0
	vel = Vector2.ZERO
	puck = Vector2(W / 2.0, H / 2.0 + (SERVE_AT if side == 0 else -SERVE_AT))
	for s in 2:  # never under a mallet
		var gap: Vector2 = mallet[s] - puck
		var least: float = mallet_r[s] + PUCK + 1.0
		if gap.length() < least:
			mallet[s] = clamp_mallet(s, puck + (Vector2(0, 1) if s == 0 else Vector2(0, -1)) * least)
			target[s] = mallet[s]


func step() -> void:
	events.clear()
	ticks += 1
	idle += 1
	for s in 2:
		_move_mallet(s)
	vel *= 1.0 - DRAG * STEP
	_lift_off_rails()
	puck += vel * STEP
	for _pass in 3:
		_hit_rails()
		_hit_posts()
		for s in 2:
			_hit_mallet(s)
		if not events.is_empty() and str(events[-1][0]).begins_with("goal"):
			return
	_hit_rails()
	if vel.length() > top_speed:
		vel = vel.normalized() * top_speed


## Where a side's mallet may stand: its own half, off the rails and off every post. Where a post leaves
## no room at the middle line, the mallet goes beside it.
func clamp_mallet(side: int, p: Vector2) -> Vector2:
	var r: float = mallet_r[side]
	var lo := r if side == 1 else H / 2.0 + r
	var hi := H / 2.0 - r if side == 1 else H - r
	var q := Vector2(clampf(p.x, r, W - r), clampf(p.y, lo, hi))
	for _pass in 4:
		var was := q
		for post in posts:
			q = _beside(q, post[0], post[1] + r, lo, hi, r)
		for bar in bars:
			q = _beside(q, Geometry2D.get_closest_point_to_segment(q, bar[0], bar[1]), bar[2] + r, lo, hi, r)
		if q == was:
			break
	return q


func _beside(q: Vector2, middle: Vector2, least: float, lo: float, hi: float, r: float) -> Vector2:
	if q.distance_to(middle) >= least:
		return q
	var out := _out_of(q, middle, least)
	out = Vector2(clampf(out.x, r, W - r), clampf(out.y, lo, hi))
	var dy := absf(out.y - middle.y)
	if out.distance_to(middle) < least - 0.001 and dy < least:
		var dx := sqrt(least * least - dy * dy) + 0.01
		var side := 1.0 if out.x >= middle.x else -1.0
		if middle.x + side * dx > W - r or middle.x + side * dx < r:
			side = -side
		out.x = middle.x + side * dx
	return out


static func _out_of(p: Vector2, middle: Vector2, least: float) -> Vector2:
	var d := p - middle
	if d.length() >= least:
		return p
	return middle + (d.normalized() if d.length() > 0.001 else Vector2(1, 0)) * least


func _move_mallet(s: int) -> void:
	var from: Vector2 = mallet[s]
	var to := clamp_mallet(s, target[s])
	var next := from
	for share in [1.0, 0.75, 0.5, 0.3, 0.15]:  # round a post it takes a shorter step, never a faster one
		var there := clamp_mallet(s, from.move_toward(to, MALLET_SPEED * STEP * share))
		if there.distance_to(from) <= MALLET_SPEED * STEP + 0.0001:
			next = there
			break
	mallet[s] = next
	mallet_vel[s] = (next - from) / STEP


## A puck at rest near a rail, a post or a bar drifts to where a mallet can get behind it.
## One that nobody has touched for three seconds is carried on to the open middle of its half.
func _lift_off_rails() -> void:
	if served < 0 and idle > IDLE and vel.length() < 14.0:
		var spot := Vector2(W / 2.0, H / 2.0 + (SERVE_AT if puck.y >= H / 2.0 else -SERVE_AT))
		if puck.distance_to(spot) > 12.0:
			vel += ((spot - puck).normalized() + Vector2(0.45 if puck.x >= W / 2.0 else -0.45, 0)) * 45.0 * STEP
	if vel.length() > SLOW:
		return
	var push := Vector2.ZERO
	push.x = maxf(0.0, OFF_RAIL - puck.x) - maxf(0.0, puck.x - (W - OFF_RAIL))
	push.y = maxf(0.0, OFF_RAIL - puck.y) - maxf(0.0, puck.y - (H - OFF_RAIL))
	for post in posts:
		push += _shy_of(post[0], post[1])
	for bar in bars:
		push += _shy_of(Geometry2D.get_closest_point_to_segment(puck, bar[0], bar[1]), bar[2])
	if push != Vector2.ZERO:
		vel += push / OFF_RAIL * AIR * STEP
		vel *= 1.0 - 1.2 * STEP


func _shy_of(middle: Vector2, r: float) -> Vector2:
	var d := puck - middle
	return d.normalized() * maxf(0.0, r + OFF_RAIL - d.length())


func _bounce(normal: Vector2, keep: float, kind: String) -> void:
	var into := -vel.dot(normal)
	if into <= 0.0:
		return
	vel += normal * into * (1.0 + keep)
	if into > 6.0:
		events.append([kind, puck - normal * PUCK, clampf(into / top_speed, 0.0, 1.0)])


## Which goal's mouth the puck is in front of, or -1.
func _mouth() -> int:
	for s in 2:
		var half: float = goal_half[s]
		if absf(puck.x - W / 2.0) < half and (puck.y > H - PUCK if s == 0 else puck.y < PUCK):
			return s
	return -1


func _hit_rails() -> void:
	var s := _mouth()
	if s >= 0:
		var line := H if s == 0 else 0.0
		for side in [-1.0, 1.0]:  # the two ends of the rail beside the goal
			var tip := Vector2(W / 2.0 + side * float(goal_half[s]), line)
			var d := puck - tip
			if d.length() < PUCK and d.length() > 0.001:
				puck = tip + d.normalized() * PUCK
				_bounce(d.normalized(), RAIL_KEEP, "rail")
		if (puck.y > H + PUCK) if s == 0 else (puck.y < -PUCK):
			goals[1 - s] += 1
			events.append(["goal%d" % (1 - s), Vector2(puck.x, line), 1.0])
		return
	# Rounded corners first, then the straight rails.
	var c := Vector2(clampf(puck.x, CORNER, W - CORNER), clampf(puck.y, CORNER, H - CORNER))
	var off := puck - c
	if off.x != 0.0 and off.y != 0.0:
		if off.length() > CORNER - PUCK:
			puck = c + off.normalized() * (CORNER - PUCK)
			_bounce(-off.normalized(), RAIL_KEEP, "rail")
		return
	if puck.x < PUCK:
		puck.x = PUCK
		_bounce(Vector2(1, 0), RAIL_KEEP, "rail")
	elif puck.x > W - PUCK:
		puck.x = W - PUCK
		_bounce(Vector2(-1, 0), RAIL_KEEP, "rail")
	if puck.y < PUCK:
		puck.y = PUCK
		_bounce(Vector2(0, 1), RAIL_KEEP, "rail")
	elif puck.y > H - PUCK:
		puck.y = H - PUCK
		_bounce(Vector2(0, -1), RAIL_KEEP, "rail")


func _hit_posts() -> void:
	for post in posts:
		_off(post[0], post[1], BELL_KEEP if post[2] else POST_KEEP, "bell" if post[2] else "post")
	for bar in bars:
		_off(Geometry2D.get_closest_point_to_segment(puck, bar[0], bar[1]), bar[2], POST_KEEP, "post")


func _off(middle: Vector2, r: float, keep: float, kind: String) -> void:
	var d := puck - middle
	if d.length() >= r + PUCK:
		return
	var n := d.normalized() if d.length() > 0.001 else Vector2(0, 1)
	puck = middle + n * (r + PUCK)
	_bounce(n, keep, kind)


## The mallet is as good as infinitely heavy: the puck leaves it with the mallet's own speed on top.
func _hit_mallet(s: int) -> void:
	var m: Vector2 = mallet[s]
	var d := puck - m
	var least: float = mallet_r[s] + PUCK
	if d.length() >= least:
		return
	var n := d.normalized() if d.length() > 0.001 else (Vector2(0, -1) if s == 0 else Vector2(0, 1))
	puck = m + n * least
	served = -1
	idle = 0
	var into: float = (mallet_vel[s] - vel).dot(n)
	if into > 0.0:
		vel += n * into * (1.0 + HIT_KEEP)
		if into > 8.0:
			events.append(["hit%d" % s, m + n * float(mallet_r[s]), clampf(into / top_speed, 0.0, 1.0)])
	# Pinned against a rail or a post: the mallet gives way, the puck never leaves the table.
	var kept := inside(puck)
	if kept.distance_squared_to(puck) > 0.0001:
		puck = kept
		vel *= 0.6  # squeezed, it stores no speed for later
		var back := m - puck
		if back.length() < least:
			mallet[s] = clamp_mallet(s, puck + (back.normalized() if back.length() > 0.001 else -n) * least)


## The nearest point where the whole puck lies on the table and off every post.
func inside(p: Vector2) -> Vector2:
	if absf(p.x - W / 2.0) < GOAL_HALF - 3.5 * 2.0 and (p.y < PUCK or p.y > H - PUCK):
		return p  # in a goal's mouth
	var q := p
	for post in posts:
		q = _out_of(q, post[0], post[1] + PUCK)
	for bar in bars:
		q = _out_of(q, Geometry2D.get_closest_point_to_segment(q, bar[0], bar[1]), bar[2] + PUCK)
	var c := Vector2(clampf(q.x, CORNER, W - CORNER), clampf(q.y, CORNER, H - CORNER))
	var off := q - c
	if off.x != 0.0 and off.y != 0.0 and off.length() > CORNER - PUCK:
		return c + off.normalized() * (CORNER - PUCK)
	return Vector2(clampf(q.x, PUCK, W - PUCK), clampf(q.y, PUCK, H - PUCK))


## Everything needed to go on from here, as plain numbers.
func pack() -> Dictionary:
	return {"goals": goals.duplicate(), "served": served, "ticks": ticks, "idle": idle, "p": [puck.x, puck.y, vel.x, vel.y,
		mallet[0].x, mallet[0].y, mallet[1].x, mallet[1].y]}


## Takes a packed rally back. False, and nothing changed, when it is not one.
func unpack(raw: Variant, goals_to_win: int) -> bool:
	if not raw is Dictionary or not raw.get("p") is Array or (raw["p"] as Array).size() != 8:
		return false
	for v in raw["p"]:
		if not (v is float or v is int) or not is_finite(float(v)) or absf(float(v)) > 1000.0:
			return false
	var g: Variant = raw.get("goals")
	if not g is Array or (g as Array).size() != 2:
		return false
	for v in g:
		if not (v is float or v is int) or float(v) != floorf(float(v)) or float(v) < 0.0 or float(v) > goals_to_win:
			return false
	if int(g[0]) >= 7 and int(g[1]) >= 7:
		return false
	var p: Array = raw["p"]
	goals = [int(g[0]), int(g[1])]
	var who: Variant = raw.get("served")
	served = int(who) if (who is float or who is int) and int(who) in [-1, 0, 1] else -1
	var n: Variant = raw.get("ticks")
	ticks = int(n) if (n is float or n is int) and float(n) >= 0.0 and float(n) < 1e12 else 0
	var still: Variant = raw.get("idle")
	idle = int(still) if (still is float or still is int) and float(still) >= 0.0 and float(still) < 1e12 else 0
	vel = Vector2(p[2], p[3]).limit_length(top_speed)
	puck = inside(Vector2(p[0], clampf(p[1], PUCK, H - PUCK)))
	mallet = [clamp_mallet(0, Vector2(p[4], p[5])), clamp_mallet(1, Vector2(p[6], p[7]))]
	target = mallet.duplicate()
	mallet_vel = [Vector2.ZERO, Vector2.ZERO]
	return true
