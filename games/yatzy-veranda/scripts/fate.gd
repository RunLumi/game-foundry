extends RefCounted
## Where dice come from (DESIGN.md §Dice). Every die of a game is fixed when the game starts:
## it depends only on the game's seed, whose dice they are, the turn, the roll and the die's
## place on the tray. Scores, holds, undo and restarts cannot change it. Pure static functions.

const SEED_MAX := 0x7FFFFFFF  # seeds go through JSON, which keeps whole numbers this size exactly
const M1 := -4658895280553007687  # 0xBF58476D1CE4E5B9
const M2 := -7723592293110705685  # 0x94D049BB133111EB
const GOLDEN := -7046029254386353131  # 0x9E3779B97F4A7C15
const FAIR_LIMIT := 2147483646  # the largest multiple of six below 2^31


## SplitMix64's finisher. GDScript integers wrap at 64 bits and shift with the sign, so the
## sign bits are masked off after each shift.
static func mix(x: int) -> int:
	var z := x + GOLDEN
	z = (z ^ ((z >> 30) & 0x3FFFFFFFF)) * M1
	z = (z ^ ((z >> 27) & 0x1FFFFFFFFF)) * M2
	return z ^ ((z >> 31) & 0x1FFFFFFFF)


## One die, 1 to 6. `who` is 0 when both players share the dice.
static func die(seed_no: int, who: int, turn: int, roll: int, place: int) -> int:
	var z := mix(mix(seed_no) + who * 1000003 + turn * 10007 + roll * 101 + place)
	# Six does not divide 2^31, so the two values above the limit are drawn again.
	while ((z >> 32) & 0x7FFFFFFF) >= FAIR_LIMIT:
		z = mix(z)
	return ((z >> 32) & 0x7FFFFFFF) % 6 + 1


## The dice after a roll: kept dice stay, the others take their next value.
static func roll(seed_no: int, who: int, turn: int, rolls_used: int, dice: Array, kept: int) -> Array:
	var out: Array = []
	for i in 5:
		if dice.size() == 5 and ((kept >> i) & 1) == 1:
			out.append(int(dice[i]))
		else:
			out.append(die(seed_no, who, turn, rolls_used, i))
	return out


## The seed of Maren's own choice in a turn. It is no part of the dice.
static func choice_seed(seed_no: int, turn: int, rolls_used: int) -> int:
	return mix(seed_no * 31 + turn * 7 + rolls_used) & SEED_MAX


static func new_seed(rng: RandomNumberGenerator) -> int:
	return rng.randi_range(1, SEED_MAX)


## `counts` (six numbers) with these dice added.
static func counted(counts: Array, dice: Array, places: Array) -> Array:
	var out := counts.duplicate()
	for i in places:
		out[int(dice[i]) - 1] += 1
	return out
