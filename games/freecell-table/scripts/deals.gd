extends RefCounted
## The numbered deals on offer: 9,999 of them. Each was won by the search that gives the hints,
## within its limits on a phone, and played through with the table's rules
## (tools/prove_deals.gd). Of the 19 left out, 8932 cannot be won: its search ran out of
## positions. The other 18 can, but too hard for the helper to find a way from the start.

const LAST := 10018
const LEFT_OUT := [390, 509, 594, 3017, 3051, 3315, 3656, 4012, 4743, 4890, 5511, 5848, 6368, 6707, 7201, 7265, 8932, 9112, 9650]


static func winnable(n: int) -> bool:
	return n >= 1 and n <= LAST and not LEFT_OUT.has(n)


## The next deal on offer; after the last one the numbers start again.
static func next_after(n: int) -> int:
	var k := n + 1
	while not winnable(k):
		k = 1 if k < 1 or k >= LAST else k + 1
	return k


## The one before, or 0 when there is none.
static func before(n: int) -> int:
	var k := mini(n - 1, LAST)
	while k > 0 and not winnable(k):
		k -= 1
	return maxi(k, 0)
