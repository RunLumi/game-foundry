extends RefCounted
## Gives every region of a board its wash so that neighbours differ as much as possible, also for
## players who do not tell red from green. The same board always gets the same colors.

const P = preload("res://scripts/palette.gd")
const Rules = preload("res://scripts/rules.gd")
const TRIES := 120

static var _apart: Array = []


## Distance of two washes: the smaller of normal sight and deuteranopia (Machado 2009, severity 1).
static func distance(a: Color, b: Color) -> float:
	return minf(_lab(a.srgb_to_linear()).distance_to(_lab(b.srgb_to_linear())),
		_lab(_without_green(a.srgb_to_linear())).distance_to(_lab(_without_green(b.srgb_to_linear()))))


static func _without_green(c: Color) -> Color:
	return Color(0.367322 * c.r + 0.860646 * c.g - 0.227968 * c.b,
		0.280085 * c.r + 0.672501 * c.g + 0.047413 * c.b, -0.011820 * c.r + 0.042940 * c.g + 0.968881 * c.b)


## Oklab, from linear light.
static func _lab(c: Color) -> Vector3:
	var l := pow(maxf(0.0, 0.4122214708 * c.r + 0.5363325363 * c.g + 0.0514459929 * c.b), 1.0 / 3.0)
	var m := pow(maxf(0.0, 0.2119034982 * c.r + 0.6806995451 * c.g + 0.1073969566 * c.b), 1.0 / 3.0)
	var s := pow(maxf(0.0, 0.0883024619 * c.r + 0.2817188376 * c.g + 0.6299787005 * c.b), 1.0 / 3.0)
	return Vector3(0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
		1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s, 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s)


## Pairs of regions that share an edge.
static func borders(level: Dictionary) -> Array:
	var n := Rules.side(level)
	var seen := {}
	for i in n * n:
		for j in Rules.neighbors(i, n):
			var a := int(level["regions"][i])
			var b := int(level["regions"][j])
			if a < b:
				seen[Vector2i(a, b)] = true
	return seen.keys()


## Index into P.WASHES for every region.
static func washes(level: Dictionary) -> Array:
	if _apart.is_empty():
		for a in P.WASHES:
			_apart.append(P.WASHES.map(func(b: Color) -> float: return distance(a, b)))
	var n := Rules.side(level)
	var pairs := borders(level)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(level["regions"])
	var order: Array = range(P.WASHES.size())
	var best: Array = []
	var best_score := -1.0
	for attempt in TRIES:
		for i in range(order.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var held: int = order[i]
			order[i] = order[j]
			order[j] = held
		var nearest := INF
		var total := 0.0
		for pair in pairs:
			var d: float = _apart[order[pair.x]][order[pair.y]]
			nearest = minf(nearest, d)
			total += d
		var score := nearest * 1000.0 + total / maxi(1, pairs.size())
		if score > best_score:
			best_score = score
			best = order.slice(0, n)
	return best
