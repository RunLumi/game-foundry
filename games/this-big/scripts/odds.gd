extends RefCounted
## How likely a claim is for somebody who sees only their own dice. Exact, no trying out.


## The chance of each number of hits among independent dice with the given chances.
static func spread(chances: Array) -> Array:
	var out: Array = [1.0]
	for p in chances:
		var next: Array = []
		next.resize(out.size() + 1)
		next.fill(0.0)
		for i in out.size():
			next[i] += out[i] * (1.0 - float(p))
			next[i + 1] += out[i] * float(p)
		out = next
	return out


static func per_die(face: int, wild: bool) -> float:
	return 2.0 / 6.0 if wild and face != 1 else 1.0 / 6.0


static func own(dice: Array, face: int, wild: bool) -> int:
	return dice.filter(func(d: int) -> bool: return d == face or (wild and d == 1)).size()


static func hidden(n: int, face: int, wild: bool) -> Array:
	var c: Array = []
	c.resize(maxi(n, 0))
	c.fill(per_die(face, wild))
	return c


## The chance that at least `count` dice count for `face`.
static func holds(count: int, face: int, dice: Array, unseen: int, wild: bool) -> float:
	return at_least(spread(hidden(unseen, face, wild)), count - own(dice, face, wild))


static func at_least(s: Array, need: int) -> float:
	var sum := 0.0
	for i in range(maxi(need, 0), s.size()):
		sum += s[i]
	return minf(sum, 1.0)


static func exactly(s: Array, need: int) -> float:
	return s[need] if need >= 0 and need < s.size() else 0.0


## The largest count that is still right at least half the time.
static func likely(face: int, dice: Array, unseen: int, wild: bool) -> int:
	var s := spread(hidden(unseen, face, wild))
	var mine := own(dice, face, wild)
	var n := mine
	while n < mine + unseen and at_least(s, n + 1 - mine) >= 0.5:
		n += 1
	return n
