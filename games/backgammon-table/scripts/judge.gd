extends RefCounted
## The position judge: a small neural network that estimates how likely a side is to win.
## It was trained for this game by playing against itself (art/train/td.c); no outside games,
## data or code went into it. It judges a plain win; gammons are not weighed separately.
##
## value(me, opp) is the chance that `me` wins when the OTHER side throws next, which is the
## situation after every finished turn. It sees the board only, never the dice to come.

const Weights = preload("res://scripts/judge_weights.gd")
const NI := 199   # inputs: 98 for each side, both pip counts, contact
const NH := 48    # hidden units

static var _w := PackedFloat32Array()   # [input * NH + hidden]
static var _b := PackedFloat32Array()
static var _v := PackedFloat32Array()
static var _c := 0.0


## Unpacks the weights once. Call from the main thread before any worker asks.
static func load_weights() -> void:
	if not _v.is_empty():
		return
	var all := Marshalls.base64_to_raw(Weights.DATA).to_float32_array()
	assert(all.size() == NI * NH + 2 * NH + 1)
	_w = all.slice(0, NI * NH)
	_b = all.slice(NI * NH, NI * NH + NH)
	_c = all[NI * NH + 2 * NH]
	_v = all.slice(NI * NH + NH, NI * NH + 2 * NH)


## The chance (0..1) that `me` wins, with the other side to throw.
static func value(me: Array, opp: Array) -> float:
	if int(me[0]) == 15:
		return 1.0
	if int(opp[0]) == 15:
		return 0.0
	load_weights()
	var a := _b.duplicate()
	var pips_me := _add_side(a, me, 0)
	var pips_opp := _add_side(a, opp, 98)
	_add(a, 196, pips_me / 167.0)
	_add(a, 197, pips_opp / 167.0)
	if rear(me) + rear(opp) > 25:
		_add(a, 198, 1.0)
	var z := _c
	for j in NH:
		z += _v[j] / (1.0 + exp(-a[j]))
	return 1.0 / (1.0 + exp(-z))


static func rear(row: Array) -> int:
	for p in range(25, 0, -1):
		if int(row[p]) > 0:
			return p
	return 0


static func _add(a: PackedFloat32Array, input: int, x: float) -> void:
	var at := input * NH
	for j in NH:
		a[j] += _w[at + j] * x


## Adds one side's inputs to the hidden sums; returns its pip count.
static func _add_side(a: PackedFloat32Array, row: Array, base: int) -> float:
	var pips := 0
	for p in range(1, 25):
		var n: int = row[p]
		if n == 0:
			continue
		pips += p * n
		var i := base + (p - 1) * 4
		_add(a, i, 1.0)
		if n >= 2:
			_add(a, i + 1, 1.0)
		if n >= 3:
			_add(a, i + 2, 1.0)
		if n >= 4:
			_add(a, i + 3, (n - 3) * 0.5)
	if int(row[25]) > 0:
		pips += 25 * int(row[25])
		_add(a, base + 96, int(row[25]) * 0.5)
	if int(row[0]) > 0:
		_add(a, base + 97, int(row[0]) / 15.0)
	return float(pips)
