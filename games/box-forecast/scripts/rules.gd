extends RefCounted
## Shut the Box as plain arithmetic. A mask says which plates still stand: bit 0 is plate 1. Everything here is exact
## and nothing is random; the dice are in dice.gd.
##
## The forecast is the number of points that stay up on average when every choice from here on is the best one. "Best"
## means the lowest forecast; of two equal ones, the one that shuts the box more often.

const SIZES: Array[int] = [9, 10, 12]
const ONE_DIE_BELOW := 7  # one die may be taken when every plate from 7 up is down

static var _groups := {}  # size -> for each total 0..12 the masks whose plates add up to it
static var _tables := {}  # size -> {"left", "shut", "one"}, by mask


static func full(size: int) -> int:
	return (1 << size) - 1


static func points(mask: int) -> int:
	var total := 0
	var plate := 1
	while mask > 0:
		if mask & 1:
			total += plate
		mask >>= 1
		plate += 1
	return total


static func plates(mask: int) -> Array[int]:
	var out: Array[int] = []
	var plate := 1
	while mask > 0:
		if mask & 1:
			out.append(plate)
		mask >>= 1
		plate += 1
	return out


static func bit(plate: int) -> int:
	return 1 << (plate - 1)


static func groups(size: int, total: int) -> PackedInt32Array:
	if not _groups.has(size):
		var by_total: Array[PackedInt32Array] = []
		for _t in 13:
			by_total.append(PackedInt32Array())
		for mask in range(1, full(size) + 1):
			var sum := points(mask)
			if sum <= 12:
				by_total[sum].append(mask)
		_groups[size] = by_total
	return _groups[size][total] if total >= 0 and total <= 12 else PackedInt32Array()


## Every way to put down `total` from the plates that stand.
static func ways(size: int, mask: int, total: int) -> Array[int]:
	var out: Array[int] = []
	for g in groups(size, total):
		if g & mask == g:
			out.append(g)
	return out


static func can_take_one(mask: int) -> bool:
	return mask > 0 and mask < bit(ONE_DIE_BELOW)


## How many of the 36 throws (or 6 with one die) give this total.
static func chances(dice: int, total: int) -> int:
	if dice == 1:
		return 1 if total >= 1 and total <= 6 else 0
	return maxi(0, 6 - absi(total - 7)) if total >= 2 else 0


static func _table(size: int) -> Dictionary:
	if _tables.has(size):
		return _tables[size]
	var count := full(size) + 1
	var left := PackedFloat64Array()
	var shut := PackedFloat64Array()
	var one := PackedByteArray()
	left.resize(count)
	shut.resize(count)
	one.resize(count)
	shut[0] = 1.0
	for mask in range(1, count):  # a smaller mask never needs a larger one
		var up := float(points(mask))
		var low := PackedFloat64Array()  # by total: the forecast after the best way, or what stands now
		var hit := PackedFloat64Array()
		low.resize(13)
		hit.resize(13)
		for total in range(1, 13):
			var best := INF
			var luck := 0.0
			for g in groups(size, total):
				if g & mask == g:
					var e := left[mask ^ g]
					var p := shut[mask ^ g]
					if e < best - 1e-12 or (e < best + 1e-12 and p > luck):
						best = e
						luck = p
			low[total] = up if best == INF else best
			hit[total] = luck
		var e2 := 0.0
		var p2 := 0.0
		for total in range(2, 13):
			var c := chances(2, total) / 36.0
			e2 += c * low[total]
			p2 += c * hit[total]
		if can_take_one(mask):
			var e1 := 0.0
			var p1 := 0.0
			for total in range(1, 7):
				e1 += low[total] / 6.0
				p1 += hit[total] / 6.0
			if e1 < e2 - 1e-12 or (e1 < e2 + 1e-12 and p1 > p2):
				e2 = e1
				p2 = p1
				one[mask] = 1
		left[mask] = e2
		shut[mask] = p2
	_tables[size] = {"left": left, "shut": shut, "one": one}
	return _tables[size]


## Points that stay up on average from here, before the dice are thrown.
static func forecast(size: int, mask: int) -> float:
	return _table(size)["left"][mask]


## How often the box shuts from here, 0..1, with the same choices.
static func shut_chance(size: int, mask: int) -> float:
	return _table(size)["shut"][mask]


## The same, when this throw is made with a chosen number of dice.
static func forecast_with(size: int, mask: int, dice: int) -> float:
	var sum := 0.0
	for total in range(1, 13):
		var c := chances(dice, total)
		if c > 0:
			var g := best_way(size, mask, total)
			sum += c * (forecast(size, mask ^ g) if g > 0 else float(points(mask)))
	return sum / (6.0 if dice == 1 else 36.0)


static func best_dice(size: int, mask: int) -> int:
	return 1 if _table(size)["one"][mask] == 1 else 2


## The best plates to put down for this total; 0 when none fit.
static func best_way(size: int, mask: int, total: int) -> int:
	var t := _table(size)
	var best := 0
	for g in ways(size, mask, total):
		var d: float = INF if best == 0 else t["left"][mask ^ best] - t["left"][mask ^ g]
		if d > 1e-12 or (d > -1e-12 and t["shut"][mask ^ g] > t["shut"][mask ^ best]):
			best = g
	return best


## The ways that contain every plate of `picked`.
static func ways_with(size: int, mask: int, total: int, picked: int) -> Array[int]:
	return ways(size, mask, total).filter(func(g: int) -> bool: return g & picked == picked)


## All plates that are part of one of those ways.
static func fitting(size: int, mask: int, total: int, picked: int) -> int:
	var out := 0
	for g in ways_with(size, mask, total, picked):
		out |= g
	return out


# ── known rolls ─────────────────────────────────────────────────────────────
## In how many ways the box can be shut when the rolls are known, from roll `step` on.
static func routes(size: int, mask: int, rolls: Array, step: int, memo: Dictionary = {}) -> int:
	if step >= rolls.size():
		return 1 if mask == 0 else 0
	var key := mask * 64 + step
	if not memo.has(key):
		var sum := 0
		for g in ways(size, mask, int(rolls[step])):
			sum += routes(size, mask ^ g, rolls, step + 1, memo)
		memo[key] = sum
	return memo[key]


## The plates that leave the most ways to shut the box; 0 when it cannot be shut any more.
static func safe_way(size: int, mask: int, rolls: Array, step: int) -> int:
	var best := 0
	var most := 0
	if step < rolls.size():
		for g in ways(size, mask, int(rolls[step])):
			var n := routes(size, mask ^ g, rolls, step + 1)
			if n > most:
				most = n
				best = g
	return best
