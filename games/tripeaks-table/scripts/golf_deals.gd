extends RefCounted
## The Golf deals, with the same functions as deals.gd. Fewer than half of all shuffles can be won,
## and many of those only by one narrow line. golf_wins.gd lists the most forgiving ones that can:
## deals 1 to 5,000 from easy to hard, then the daily deals (tools/build_golf_deals.py,
## tests/test_golf_deals.gd).

const R = preload("res://scripts/golf_rules.gd")
const Wins = preload("res://scripts/golf_wins.gd")
const NUMBERED := Wins.NUMBERED

static var _seeds: PackedInt32Array = []


## The shuffle behind deal n.
static func seed_of(n: int) -> int:
	if _seeds.is_empty():
		var bytes := Marshalls.base64_to_raw(Wins.SEEDS)
		for i in Wins.COUNT:
			_seeds.append(bytes.decode_u16(i * 2))
	return _seeds[posmod(n - 1, _seeds.size())]


static func start(n: int) -> Dictionary:
	return R.layout(seed_of(n))


static func winnable(n: int) -> bool:
	return n >= 1 and n <= Wins.COUNT


static func next_after(n: int) -> int:
	return n + 1 if n < NUMBERED else 1


static func previous_before(n: int) -> int:
	return clampi(n - 1, 1, NUMBERED)


## The deal of a day: the same for every player, never one of the numbered deals.
static func daily(day: int) -> int:
	return NUMBERED + 1 + posmod(day, Wins.COUNT - NUMBERED)
