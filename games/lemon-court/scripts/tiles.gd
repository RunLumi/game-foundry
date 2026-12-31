extends RefCounted
## The 106 tiles, as numbers 0 to 105. 0 to 51 are the numbers 1 to 13 in four colours, 52 to 103 the same
## again, 104 and 105 the two lemons (jokers). A group on the table is an Array of such numbers.

const COUNT := 106
const LEMON := 104  # this one and the next
const COLORS := 4
const TOP := 13


static func is_lemon(id: int) -> bool:
	return id >= LEMON


static func color(id: int) -> int:
	return -1 if id >= LEMON else (id % 52) / TOP


static func number(id: int) -> int:
	return 0 if id >= LEMON else id % TOP + 1


static func make(col: int, num: int, copy: int = 0) -> int:
	return copy * 52 + col * TOP + num - 1


## What a tile costs in the hand when somebody else goes out.
static func cost(id: int) -> int:
	return 30 if id >= LEMON else number(id)


static func total(ids: Array) -> int:
	var sum := 0
	for id in ids:
		sum += cost(id)
	return sum


## A copy sorted for the rack: by colour then number ("runs"), or by number then colour ("sets"). Lemons last.
static func sorted(ids: Array, by_number: bool) -> Array:
	var out := ids.duplicate()
	out.sort_custom(func(a: int, b: int) -> bool: return _key(a, by_number) < _key(b, by_number))
	return out


static func _key(id: int, by_number: bool) -> int:
	if id >= LEMON:
		return 100000 + id
	return (number(id) * 10 + color(id) if by_number else color(id) * 100 + number(id)) * 200 + id


## All tiles in chance order. Every round is mixed once, before anybody has a tile.
static func mixed(seed_no: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_no
	var out: Array = range(COUNT)
	for i in range(COUNT - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var keep: int = out[i]
		out[i] = out[j]
		out[j] = keep
	return out
