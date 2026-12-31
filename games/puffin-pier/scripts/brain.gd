extends RefCounted
## A bird that plays. It sees the puck a moment late, walks no faster than its legs allow and aims with
## an honest error: those three numbers are the whole difference between the five opponents. It never
## reads the finger, never changes with the score, and its mallet obeys sim.gd like yours.
## Everything is worked out as if its own goal were at the bottom; side 1 is turned round.

const Sim = preload("res://scripts/sim.gd")

const THINK := 6  # decisions every 6 steps, 20 a second
const STRAY := 6.5  # even the best misjudges where a puck will arrive by this much
const REST := 100  # steps it waits before it serves

## Judging where a puck arrives has an error too: STRAY and a share of aim.
## late: how old its picture of the puck is, in steps. legs: speed in units a second at the middle pace.
## aim: the most it is off, in degrees. bank: how often it plays off the side rail. bold: how fast a puck
## it still dares to strike, as a share of the top speed. home: how far it stands from its goal line.
var skill := {"late": 20, "legs": 150.0, "aim": 10.0, "bank": 0.1, "bold": 0.5, "home": 20.0}
var side := 1
var _seen: Array = []  # [puck, vel] of the last steps
var _rng := RandomNumberGenerator.new()
var _goal := Vector2(50, 130)
var _speed := 0.0
var _off := 0.0  # this shot's error
var _banks := false
var _stray := 0.0
var _coming := false
var _rest := 0
var _held := 0  # how long it has been pushing at a puck that does not move
var _held_at := Vector2.ZERO
var _back_off := 0
var _round_by := 1.0  # which way round it goes


func setup(which: int, numbers: Dictionary, seed_no: int) -> void:
	side = which
	skill = numbers
	_rng.seed = seed_no
	_seen.clear()
	_rest = 0
	_held = 0
	_back_off = 0
	_new_shot()


func _new_shot() -> void:
	_off = deg_to_rad(_rng.randf_range(-1.0, 1.0) * float(skill["aim"]))
	_banks = _rng.randf() < float(skill["bank"])


## Its own view: own goal at the bottom.
func _turn(p: Vector2) -> Vector2:
	return p if side == 0 else Vector2(Sim.W - p.x, Sim.H - p.y)


## Call before every sim.step(): sets this side's target.
func think(sim: Sim) -> void:
	_seen.append([_turn(sim.puck), sim.vel if side == 0 else -sim.vel])
	while _seen.size() > int(skill["late"]) + 1:
		_seen.pop_front()
	var me := _turn(sim.mallet[side])
	if sim.served == side:
		_rest += 1
	else:
		_rest = 0
	_watch_for_pins(sim)
	if sim.ticks % THINK == 0:
		_decide(sim, me)
	if sim.served == side and _rest < REST:
		_speed = minf(_speed, float(skill["legs"]) * sim.top_speed / 170.0 * 0.35)  # an easy walk home
	# Walk at its own speed: the target is only ever one stride ahead.
	var stride := _speed * Sim.STEP
	sim.target[side] = _turn(_walk(sim, me, stride))


## One stride towards the goal, sliding round a post or a bar that stands in the way.
func _walk(sim: Sim, me: Vector2, stride: float) -> Vector2:
	var way := _goal - me
	if way.length() <= stride:
		return _goal
	way = way.normalized() * stride
	for turn in [0.0, 0.7, 1.3, 1.9]:
		var next := _turn(sim.clamp_mallet(side, _turn(me + way.rotated(turn * _round_by))))
		if next.distance_to(me) > stride * 0.7:
			return next
	_round_by = -_round_by
	return me + way


## A puck pinned against a rail or a bar cannot be played: step away and let the air bring it out.
func _watch_for_pins(sim: Sim) -> void:
	_back_off = maxi(0, _back_off - 1)
	var near: bool = sim.puck.distance_to(sim.mallet[side]) < float(sim.mallet_r[side]) + Sim.PUCK + 2.0
	if near and sim.puck.distance_to(_held_at) < 3.0:
		_held += 1
	else:
		_held = 0
		_held_at = sim.puck
	if _held > 70:
		_held = 0
		_back_off = 110


func _decide(sim: Sim, me: Vector2) -> void:
	var p: Vector2 = _seen[0][0]
	var v: Vector2 = _seen[0][1]
	var pace: float = sim.top_speed / 170.0
	var legs := float(skill["legs"]) * pace
	var home := Vector2(50.0 + (p.x - 50.0) * 0.35, Sim.H - float(skill["home"]))
	_speed = legs * 0.7
	var mine := p.y > Sim.H / 2.0 - 1.0
	var arriving := v.y > 12.0 and p.y < me.y
	if arriving != _coming:
		_coming = arriving
		if arriving:
			_stray = _rng.randf_range(-1.0, 1.0) * (STRAY + float(skill["aim"]) * 0.6)
	if sim.served == side and _rest < REST:
		_goal = Vector2(50.0, Sim.H - float(skill["home"]))
		return
	if _back_off > 0:
		_goal = Vector2(50.0, home.y)
		return
	if mine and (v.length() < sim.top_speed * float(skill["bold"]) or v.y < -4.0 or p.y > me.y - 4.0):
		if v.y < -30.0 and p.y < Sim.H / 2.0 + 12.0:
			_goal = home  # already on its way out
			return
		_strike(sim, me, p, v, legs)
		return
	if arriving:
		_goal = Vector2(_where(p, v, me.y) + _stray, me.y if p.y > Sim.H * 0.45 else home.y)
		_speed = legs
		return
	_goal = home


## Where the puck crosses the line y, bouncing off the side rails on the way.
static func _where(p: Vector2, v: Vector2, y: float) -> float:
	var t := (y - p.y) / maxf(v.y, 1.0)
	var span := Sim.W - 2.0 * Sim.PUCK
	var x := fposmod(p.x + v.x * minf(t, 4.0) - Sim.PUCK, 2.0 * span)
	return Sim.PUCK + (x if x <= span else 2.0 * span - x)


func _strike(sim: Sim, me: Vector2, p: Vector2, v: Vector2, legs: float) -> void:
	var ahead := p + v * 0.08
	var at := Vector2(50.0, 0.0)
	if _banks:  # the goal as seen in the side rail
		at.x = -50.0 if ahead.x < 50.0 else 150.0
	var way := (at - ahead).normalized().rotated(_off)
	var reach: float = sim.mallet_r[side] + Sim.PUCK
	if p.y > me.y - reach * 0.4:  # the puck is behind or beside: go round it, never through it
		var out := 1.0 if me.x > p.x else -1.0
		if not _can_stand(sim, Vector2(p.x + out * (reach + 2.0), p.y)):
			out = -out
		_goal = Vector2(p.x + out * (reach + 2.0), minf(p.y + reach + 1.0, Sim.H - 9.0))
		_speed = legs
		return
	var behind := _turn(sim.clamp_mallet(side, _turn(ahead - way * (reach + 5.0))))  # as near as it can stand
	if me.distance_to(behind) > 4.0 and (me - ahead).normalized().dot(-way) < 0.965:
		_goal = behind
		_speed = legs
		return
	_goal = ahead + way * 12.0
	_speed = legs * 1.25
	if me.distance_to(p) < reach + 3.0:
		_new_shot()


## Is this place, in its own view, on its half and clear of rails, posts and bars?
func _can_stand(sim: Sim, p: Vector2) -> bool:
	var there := _turn(p)
	return sim.clamp_mallet(side, there).distance_to(there) < 2.0
