extends "res://tests/base.gd"
## Solvable agrees with a breadth-first search over the whole 3x3 graph (181,440 reachable states),
## checked on 300 random permutations.

const GOAL3 := [1, 2, 3, 4, 5, 6, 7, 8, 0]


func run() -> void:
	_solvable_bfs()


## Every state of the 3x3 puzzle that can be reached from the goal, as codes (9 digits in base 9).
func _reachable3() -> Dictionary:
	var pow := [1, 9, 81, 729, 6561, 59049, 531441, 4782969, 43046721]
	var start := _code(GOAL3)
	var seen := {start: true}
	var queue: Array = [start]
	var head := 0
	while head < queue.size():
		var code: int = queue[head]
		head += 1
		var gap := 0
		var rest := code
		for i in 9:
			if rest % 9 == 0:
				gap = i
			rest = rest / 9
		for j in _around3(gap):
			var tile: int = (code / pow[j]) % 9
			var next: int = code + tile * pow[gap] - tile * pow[j]
			if not seen.has(next):
				seen[next] = true
				queue.append(next)
	return seen


func _around3(cell: int) -> Array:
	var out: Array = []
	if cell % 3 > 0:
		out.append(cell - 1)
	if cell % 3 < 2:
		out.append(cell + 1)
	if cell >= 3:
		out.append(cell - 3)
	if cell < 6:
		out.append(cell + 3)
	return out


func _code(entries: Array) -> int:
	var code := 0
	for i in range(entries.size() - 1, -1, -1):
		code = code * 9 + int(entries[i])
	return code


func _solvable_bfs() -> void:
	var reach := _reachable3()
	expect(reach.size() == 181440, "the breadth-first search reaches 181,440 states (%d)" % reach.size())
	var rng := RandomNumberGenerator.new()
	rng.seed = 20270101
	var yes := 0
	var no := 0
	for trial in 300:
		var perm := range(9)
		for i in range(8, 0, -1):
			var j := rng.randi_range(0, i)
			var held: int = perm[i]
			perm[i] = perm[j]
			perm[j] = held
		var reachable: bool = reach.has(_code(perm))
		if reachable:
			yes += 1
		else:
			no += 1
		expect(Rules.solvable(3, perm, GOAL3) == reachable, "3x3 %s: solvable agrees with the search" % str(perm))
	expect(yes > 50 and no > 50, "the 300 samples hold both kinds (%d solvable, %d not)" % [yes, no])

