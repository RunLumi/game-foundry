extends RefCounted
## The dice of a box are fixed when the box is opened: throw number i of a seed is always the same pair, whatever was
## put down before. So nothing the player does can change them, the harbour master can play the same dice, and a box can
## be played again. With one die, the first of the pair counts.

const GOLDEN := -7046029254386353131  # 0x9E3779B97F4A7C15


## SplitMix64, the last step: spreads every bit of `x` over the whole number.
static func _mix(x: int) -> int:
	x = (x ^ ((x >> 30) & 0x3FFFFFFFF)) * -4658895280553007687
	x = (x ^ ((x >> 27) & 0x1FFFFFFFFF)) * -7723592293110705685
	return x ^ ((x >> 31) & 0x1FFFFFFFF)


## Two fair dice. Three bits make a number from 0 to 7; 6 and 7 are thrown away, so each side has the same chance.
static func pair(seed_value: int, throw: int) -> Array[int]:
	var out: Array[int] = []
	var round_no := 0
	while out.size() < 2:
		var bits := _mix(_mix(seed_value) + GOLDEN * (throw * 64 + round_no + 1))
		for k in 20:
			var v := (bits >> (k * 3)) & 7
			if v < 6 and out.size() < 2:
				out.append(v + 1)
		round_no += 1
	return out


static func total(seed_value: int, throw: int, dice: int) -> int:
	var p := pair(seed_value, throw)
	return p[0] if dice == 1 else p[0] + p[1]


static func new_seed() -> int:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	return rng.randi_range(1, 0x7FFFFFFF)  # survives a trip through JSON
