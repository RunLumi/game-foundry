extends RefCounted
## Exact advice for the rest of a turn. Static, pure and deterministic: no sampling.
##
## The five dice are a multiset; a keep is a sub-multiset of it. Values are expected
## box values under the best policy for the rerolls still allowed, computed by exact
## averaging over all outcomes (each die is averaged one face at a time, which is
## exact because decisions only happen once all five dice are known).
##
## Box value = gain (with the extra-Yatzy bonus) minus a par (the points a box usually
## earns under good play), plus a small upper-bonus term while the 63 target is still
## open. With one box open the value is the plain gain.
##
## Everything that depends only on the card and style is cached for the last card.

const R = preload("res://scripts/rules.gd")

## Average points per box under near-optimal play (opportunity cost).
const PAR_CLASSIC := {
	"ones": 2.1, "twos": 5.3, "threes": 8.6, "fours": 12.2, "fives": 15.7, "sixes": 19.2,
	"three_kind": 21.7, "four_kind": 13.1, "full_house": 22.6, "small_straight": 29.5,
	"large_straight": 32.7, "yatzy": 16.9, "chance": 22.0,
}
const PAR_NORDIC := {
	"ones": 2.0, "twos": 5.0, "threes": 8.0, "fours": 12.0, "fives": 15.0, "sixes": 19.0,
	"one_pair": 11.0, "two_pairs": 18.0, "three_kind": 14.0, "four_kind": 13.0,
	"small_straight": 7.0, "large_straight": 10.0, "full_house": 18.0, "chance": 22.0,
	"yatzy": 17.0,
}
## Weight of (points - 3 * face) for upper boxes while the upper bonus is open.
const UPPER_WEIGHT := 1.0
## Values closer than this are ties.
const EPS := 0.000001
## Keep value meaning "stop and score now".
const STOP := 31
const MAX_K := 3
const N_MS := 462
const POW6 := [1, 6, 36, 216, 1296, 7776]

static var _built := false
static var _key_index := PackedInt32Array()
static var _ms_key := PackedInt32Array()
static var _ms_size := PackedInt32Array()
static var _ms_cnt := PackedInt32Array()
static var _ms_child := PackedInt32Array()
static var _hands := PackedInt32Array()
static var _order := PackedInt32Array()
static var _hand_dice: Array = []
static var _hand_subs: Array = []
static var _tables_by_style: Dictionary = {}
static var _sig := ""
static var _levels: Array = []


## Best box for these dice (as a box name) with its gain, the keep to make now and the
## likeliest non-zero final box if the dice are rerolled. See the file header for
## the value definition. Returns {} when dice are not five valid dice or no box is open.
static func advise(style: int, dice: Array, rolls_used: int, card: Dictionary) -> Dictionary:
	if dice.size() != 5 or not R.valid_dice(dice):
		return {}
	var k: int = clampi(3 - rolls_used, 0, MAX_K)
	_sync(style, card, k)
	var m0: int = _ms_index(dice)
	var base: Dictionary = _levels[0]
	var b: int = int(base["B"][m0])
	if b < 0:
		return {}
	var boxes: Array = _tables(style)["boxes"]
	var nb: int = boxes.size()
	var box: String = boxes[b]
	var out := {
		"keep": STOP,
		"box": box,
		"gain": R.gain(style, box, dice, card),
		"par": roundi(float(_tables(style)["par"][b])),
		"aim": "",
		"aim_pct": 0,
	}
	if k == 0:
		return out
	var lv: Dictionary = _levels[k]
	var act: int = int(lv["act"][m0])
	if act < 0:
		return out
	var z: PackedFloat64Array = lv["Z"]
	var best_p := 0.0
	var aim := ""
	for bi in range(nb):
		var p: float = z[act * nb + bi]
		if p > best_p + EPS:
			best_p = p
			aim = String(boxes[bi])
	out["keep"] = _mask_for(act, dice)
	out["aim"] = aim
	out["aim_pct"] = roundi(100.0 * best_p)
	return out


## Expected value of keeping `mask` (bit i = die i kept) with the rolls still allowed.
## STOP gives the value of scoring the dice now. Used by the tests and tuning.
static func keep_value(style: int, dice: Array, mask: int, rolls_used: int, card: Dictionary) -> float:
	if dice.size() != 5 or not R.valid_dice(dice):
		return 0.0
	var k: int = clampi(3 - rolls_used, 0, MAX_K)
	_sync(style, card, k)
	var m0: int = _ms_index(dice)
	if mask == STOP or k == 0:
		return float(_levels[0]["V0"][m0])
	var kk := 0
	for i in range(5):
		if ((mask >> i) & 1) == 1:
			kk += POW6[int(dice[i]) - 1]
	var lv: Dictionary = _levels[k]
	return float(lv["Y"][_key_index[kk]])


## Value of scoring these dice now: the best legal box value (no rerolls).
## Computed directly from the rules; the same formula as the cached table.
static func hand_value(style: int, dice: Array, card: Dictionary) -> float:
	var t: Dictionary = _tables(style)
	var boxes: Array = t["boxes"]
	var par: PackedFloat64Array = t["par"]
	var face: PackedInt32Array = t["face"]
	var open: int = boxes.size() - R.filled_count(style, card)
	var upper_on: bool = _upper_open(card)
	var best := 0.0
	var found := false
	for box in R.legal_boxes(style, dice, card):
		var bi: int = boxes.find(box)
		var v: float = _value(bi, R.score(style, String(box), dice, card), R.gain(style, String(box), dice, card),
				open, upper_on, par, face)
		if not found or v > best:
			best = v
			found = true
	return best


static func _value(bi: int, pts: int, gain: int, open: int, upper_on: bool,
		par: PackedFloat64Array, face: PackedInt32Array) -> float:
	var v := float(gain)
	if open > 1:
		v -= par[bi]
		if face[bi] > 0 and upper_on:
			v += UPPER_WEIGHT * float(pts - 3 * face[bi])
	return v


## The upper term applies while the bonus is neither earned nor out of reach.
static func _upper_open(card: Dictionary) -> bool:
	var s: int = R.upper_sum(card)
	if s >= R.UPPER_TARGET:
		return false
	var reach := s
	for f in range(6):
		if not card.has(R.FACES[f]):
			reach += 5 * (f + 1)
	return reach >= R.UPPER_TARGET


## Level 0: stop values, best box and its gain for every five-dice hand.
static func _level0(style: int, card: Dictionary) -> Dictionary:
	var t: Dictionary = _tables(style)
	var nb: int = t["nb"]
	var boxes: Array = t["boxes"]
	var pts: PackedInt32Array = t["pts"]
	var par: PackedFloat64Array = t["par"]
	var face: PackedInt32Array = t["face"]
	var five: PackedInt32Array = t["five"]
	var open: int = nb - R.filled_count(style, card)
	var upper_on: bool = _upper_open(card)
	var v0 := PackedFloat64Array()
	v0.resize(N_MS)
	v0.fill(0.0)
	var bidx := PackedInt32Array()
	bidx.resize(N_MS)
	bidx.fill(-1)
	var gain := PackedInt32Array()
	gain.resize(N_MS)
	gain.fill(0)
	var q := PackedFloat64Array()
	q.resize(N_MS * nb)
	q.fill(0.0)
	for m in _hands:
		var dice: Array = _hand_dice[m]
		var best := -INF
		var pick := -1
		var pick_gain := 0
		if five[m] == 1 and style == R.CLASSIC and R.extra_yatzy(style, dice, card):
			for box in R.legal_boxes(style, dice, card):
				var bi: int = boxes.find(box)
				var g: int = R.gain(style, String(box), dice, card)
				var v: float = _value(bi, R.score(style, String(box), dice, card), g, open, upper_on, par, face)
				if v > best:
					best = v
					pick = bi
					pick_gain = g
		else:
			for bi in range(nb):
				if card.has(boxes[bi]):
					continue
				var p: int = pts[m * nb + bi]
				var v: float = _value(bi, p, p, open, upper_on, par, face)
				if v > best:
					best = v
					pick = bi
					pick_gain = p
		if pick >= 0:
			v0[m] = best
			bidx[m] = pick
			gain[m] = pick_gain
			if pick_gain > 0:
				q[m * nb + pick] = 1.0
	return {"A": v0, "V0": v0, "Q": q, "B": bidx, "G": gain}


## One more roll: Y[K] is the expected stop-or-continue value after keeping K with the
## new rolls; Z[K] is the distribution of the final (box, scores > 0) under the policy.
static func _next_level(style: int, prev: Dictionary, base: Dictionary) -> Dictionary:
	var nb: int = _tables(style)["nb"]
	var v0: PackedFloat64Array = base["V0"]
	var bidx: PackedInt32Array = base["B"]
	var gain: PackedInt32Array = base["G"]
	var prev_a: PackedFloat64Array = prev["A"]
	var prev_q: PackedFloat64Array = prev["Q"]
	var y := PackedFloat64Array()
	y.resize(N_MS)
	y.fill(0.0)
	var z := PackedFloat64Array()
	z.resize(N_MS * nb)
	z.fill(0.0)
	for m in _hands:
		y[m] = prev_a[m]
		for bi in range(nb):
			z[m * nb + bi] = prev_q[m * nb + bi]
	for m in _order:
		var sy := 0.0
		for f in range(6):
			sy += y[_ms_child[m * 6 + f]]
		y[m] = sy / 6.0
		for bi in range(nb):
			var sz := 0.0
			for f in range(6):
				sz += z[_ms_child[m * 6 + f] * nb + bi]
			z[m * nb + bi] = sz / 6.0
	var a := PackedFloat64Array()
	a.resize(N_MS)
	a.fill(0.0)
	var q := PackedFloat64Array()
	q.resize(N_MS * nb)
	q.fill(0.0)
	var act := PackedInt32Array()
	act.resize(N_MS)
	act.fill(-1)
	for m in _hands:
		var subs: PackedInt32Array = _hand_subs[m]
		var best: float = v0[m]
		var pick := -1
		for key in subs:
			var yk: float = y[key]
			if yk > best + EPS:
				best = yk
				pick = key
			elif pick >= 0 and absf(yk - best) <= EPS and _ms_size[key] > _ms_size[pick]:
				pick = key
		a[m] = best
		act[m] = pick
		if pick < 0:
			if bidx[m] >= 0 and gain[m] > 0:
				q[m * nb + bidx[m]] = 1.0
		else:
			for bi in range(nb):
				q[m * nb + bi] = z[pick * nb + bi]
	return {"A": a, "Q": q, "Y": y, "Z": z, "act": act}


## Makes the level cache match this card and holds levels 0..k.
static func _sync(style: int, card: Dictionary, k: int) -> void:
	_build()
	var sig := "%d|%s" % [style, str(card)]
	if sig != _sig or _levels.is_empty():
		_sig = sig
		_levels = [_level0(style, card)]
	while _levels.size() <= k:
		var prev: Dictionary = _levels[_levels.size() - 1]
		_levels.append(_next_level(style, prev, _levels[0]))


static func _mask_for(act: int, dice: Array) -> int:
	var need: Array = []
	for f in range(7):
		need.append(_ms_cnt[act * 7 + f])
	var mask := 0
	for i in range(5):
		var f: int = int(dice[i])
		if int(need[f]) > 0:
			need[f] = int(need[f]) - 1
			mask |= 1 << i
	return mask


static func _ms_index(dice: Array) -> int:
	_build()
	var kk := 0
	for d in dice:
		kk += POW6[int(d) - 1]
	return _key_index[kk]


static func _tables(style: int) -> Dictionary:
	if _tables_by_style.has(style):
		return _tables_by_style[style]
	_build()
	var boxes: Array = R.boxes(style)
	var nb: int = boxes.size()
	var pars: Dictionary = PAR_NORDIC if style == R.NORDIC else PAR_CLASSIC
	var par := PackedFloat64Array()
	par.resize(nb)
	var face := PackedInt32Array()
	face.resize(nb)
	for bi in range(nb):
		var box: String = boxes[bi]
		par[bi] = float(pars[box])
		face[bi] = R.face_of(box)
	var pts := PackedInt32Array()
	pts.resize(N_MS * nb)
	pts.fill(0)
	var five := PackedInt32Array()
	five.resize(N_MS)
	five.fill(0)
	for m in _hands:
		var dice: Array = _hand_dice[m]
		if _is_five_alike(m):
			five[m] = 1
		for bi in range(nb):
			pts[m * nb + bi] = R.score(style, String(boxes[bi]), dice, {})
	var t := {"boxes": boxes, "nb": nb, "par": par, "face": face, "pts": pts, "five": five}
	_tables_by_style[style] = t
	return t


static func _is_five_alike(m: int) -> bool:
	for f in range(1, 7):
		if _ms_cnt[m * 7 + f] == 5:
			return true
	return false


## Builds the multiset index once: all sub-multisets of five dice (462), the hands (252),
## their proper sub-multisets, and the child index of each multiset plus one die.
static func _build() -> void:
	if _built:
		return
	_built = true
	_key_index = PackedInt32Array()
	_key_index.resize(46656)
	_key_index.fill(-1)
	_ms_key = PackedInt32Array()
	_ms_key.resize(N_MS)
	_ms_size = PackedInt32Array()
	_ms_size.resize(N_MS)
	_ms_cnt = PackedInt32Array()
	_ms_cnt.resize(N_MS * 7)
	_ms_cnt.fill(0)
	_ms_child = PackedInt32Array()
	_ms_child.resize(N_MS * 6)
	_ms_child.fill(-1)
	var n := 0
	for key in range(46656):
		var rest := key
		var total := 0
		var digits: Array = []
		for f in range(6):
			var c: int = rest % 6
			digits.append(c)
			total += c
			rest = rest / 6
		if total > 5:
			continue
		_key_index[key] = n
		_ms_key[n] = key
		_ms_size[n] = total
		for f in range(6):
			_ms_cnt[n * 7 + f + 1] = int(digits[f])
		n += 1
	_hands = PackedInt32Array()
	_hand_dice = []
	_hand_subs = []
	for m in range(N_MS):
		_hand_dice.append([])
		_hand_subs.append(PackedInt32Array())
		var key: int = _ms_key[m]
		for f in range(6):
			if _ms_size[m] < 5:
				_ms_child[m * 6 + f] = _key_index[key + POW6[f]]
		if _ms_size[m] == 5:
			_hands.append(m)
			var dice: Array = []
			for f in range(1, 7):
				for c in range(_ms_cnt[m * 7 + f]):
					dice.append(f)
			_hand_dice[m] = dice
			var seen := {}
			var subs := PackedInt32Array()
			for mask in range(STOP):
				var kk := 0
				for i in range(5):
					if ((mask >> i) & 1) == 1:
						kk += POW6[int(dice[i]) - 1]
				var ki: int = _key_index[kk]
				if not seen.has(ki):
					seen[ki] = true
					subs.append(ki)
			_hand_subs[m] = subs
	_order = PackedInt32Array()
	for size in range(4, -1, -1):
		for m in range(N_MS):
			if _ms_size[m] == size:
				_order.append(m)
