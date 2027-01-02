extends RefCounted
## Where dice come from. Every die of a match is fixed when the match starts: it depends only on the
## match's seed, whose dice they are, the turn, the roll and the die's place. Scores, choices and a
## restart of the app cannot change it, and the same dice can be played again from another chair.
## Pure static functions. tests/test_dice.gd pins the stream: changing it changes saved matches.

const SEED_MAX := 0x7FFFFFFF  # seeds go through JSON, which keeps whole numbers this size exactly
const M1 := -4658895280553007687  # 0xBF58476D1CE4E5B9
const M2 := -7723592293110705685  # 0x94D049BB133111EB
const GOLDEN := -7046029254386353131  # 0x9E3779B97F4A7C15
const FAIR_LIMIT := 2147483646  # the largest multiple of six below 2^31


## SplitMix64's finisher. GDScript integers wrap at 64 bits and shift with the sign, so the sign
## bits are masked off after each shift.
static func mix(x: int) -> int:
	var z := x + GOLDEN
	z = (z ^ ((z >> 30) & 0x3FFFFFFFF)) * M1
	z = (z ^ ((z >> 27) & 0x1FFFFFFFFF)) * M2
	return z ^ ((z >> 31) & 0x1FFFFFFFF)


static func die(seed_no: int, stream: int, turn: int, roll: int, place: int) -> int:
	var z := mix(mix(mix(seed_no) + stream * 1000003 + turn * 10007) + roll * 101 + place)
	# Six does not divide 2^31: values above the limit are drawn again.
	while ((z >> 32) & 0x7FFFFFFF) >= FAIR_LIMIT:
		z = mix(z)
	return ((z >> 32) & 0x7FFFFFFF) % 6 + 1


static func roll(seed_no: int, stream: int, turn: int, roll_no: int, n: int) -> Array:
	var out: Array = []
	for i in n:
		out.append(die(seed_no, stream, turn, roll_no, i))
	return out


static func new_seed() -> int:
	return (Crypto.new().generate_random_bytes(4).decode_u32(0) & SEED_MAX) | 1
