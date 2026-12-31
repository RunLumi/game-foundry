extends "res://tests/base.gd"
## The rules without a screen: entries, bridges and buoys, crossings, degrees, groups, completion
## and the number a tap or a hold gives a pair.


func run() -> void:
	_entries()
	_crossings()
	_degrees_and_states()
	_groups_and_completion()
	_taps_and_buoys()
	_levels()


func _entries() -> void:
	var level := Boards.make(0)
	var n: int = level["edges"].size()
	var blank := Rules.blank(level)
	expect(blank.size() == n and blank.all(func(v: int) -> bool: return v == 0), "blank: every pair empty")
	expect(Rules.valid_entries(level, blank), "a blank board is valid")
	for v in [0, 1, 2, 3, 4, 5]:
		var all := []
		all.resize(n)
		all.fill(v)
		expect(Rules.valid_entries(level, all), "entry %d is valid" % v)
	for bad in [6, -1, 2.5, "1", null, NAN]:
		var one := blank.duplicate()
		one[0] = bad
		expect(not Rules.valid_entries(level, one), "entry %s is refused" % str(bad))
	expect(not Rules.valid_entries(level, blank.slice(1)), "a list of the wrong length is refused")
	expect(not Rules.valid_entries(level, null), "no list is refused")
	expect(Rules.BUILT == [0, 1, 2, 0, 1, 0] and Rules.LIMIT == [2, 2, 2, 0, 1, 1], "bridges and limits of the six entries")
	expect(Rules.built([0, 1, 2, 3, 4, 5]) == [0, 1, 2, 0, 1, 0], "built() reads the bridges")
	expect(Rules.limits([0, 1, 2, 3, 4, 5]) == [2, 2, 2, 0, 1, 1], "limits() reads the buoys")
	expect(Rules.entry(0) == 0 and Rules.entry(1) == 1 and Rules.entry(2) == 2, "entry(): bridges without buoy")
	expect(Rules.entry(1, 0) == 3 and Rules.entry(1, 1) == 4 and Rules.entry(0, 1) == 5, "entry(): buoys")
	for v in 6:
		expect(Rules.entry(Rules.BUILT[v], Rules.LIMIT[v]) == v, "entry %d comes back from its bridges and limit" % v)


func _crossings() -> void:
	# Two bridges cross: the vertical from square (0,2) to (3,2), the horizontal from (1,0) to (1,3).
	var level := hand(4, "..2.2..2" + "...." + "..2.")
	expect(level["edges"] == [[0, 3], [1, 2]], "the crossing board has its two pairs")
	expect(Rules.edge_crosses(level, 0, 1) and Rules.edge_crosses(level, 1, 0), "the two pairs cross, in either order")
	expect(Rules.crossings(level) == [[1], [0]], "every pair lists the pair it crosses")
	expect(Rules.in_the_way(level, [0, 1], 0) == 1, "a new bridge there is in the way of a built one")
	expect(Rules.in_the_way(level, [1, 0], 0) == -1, "nothing is in the way while the other pair is empty")
	expect(Rules.in_the_way(level, [1, 1], 1) == 0, "the second pair is in the way of the first")
	expect(Rules.uncrossed(level, [1, 1]) == [1, 0], "an old save's second crossing bridge is dropped")
	expect(Rules.uncrossed(level, [2, 1]) == [2, 0], "and the first is kept")
	expect(Rules.uncrossed(level, [0, 2]) == [0, 2], "a bridge with nothing in the way stays")
	var row := hand(5, "2.2.2")
	expect(not Rules.edge_crosses(row, 0, 1), "pairs that share an island do not cross")


func _degrees_and_states() -> void:
	var level := hand(4, "..2.2..2" + "...." + "..2.")
	expect(Rules.degrees(level, [2, 1]) == [2, 1, 1, 2], "degrees: every end gets the bridges of its pair")
	var pair := hand(3, "1.2")
	expect(Rules.island_states(pair, [2]) == ["over", "done"], "one island over its number")
	expect(Rules.island_states(pair, [1]) == ["done", "open"], "one bridge finishes the 1 and leaves the 2 open")
	expect(Rules.island_states(pair, [0]) == ["open", "open"], "no bridge leaves both open")
	expect(Rules.other_end(pair, 0, 0) == 1 and Rules.other_end(pair, 0, 1) == 0, "other_end gives the far island")
	expect(Rules.find_edge(pair, 1, 0) == 0 and Rules.find_edge(pair, 0, 0) == -1, "find_edge finds a pair in either order")
	expect(Rules.edges_at(pair, 1) == [0], "edges_at lists the pairs of an island")


func _groups_and_completion() -> void:
	var row := hand(5, "1.2.1")
	expect(Rules.group(row, [1, 1], 0).size() == 3 and Rules.connected(row, [1, 1]), "a chain of three is one group")
	expect(not Rules.connected(row, [1, 0]), "a chain with a gap is two groups")
	var pairs := hand(7, "1.1.1.1")
	expect(Rules.group(pairs, [1, 0, 1], 0).size() == 2, "two pairs apart: the first group has two islands")
	expect(Rules.complete(row, [1, 1]), "the right totals and one group complete the board")
	expect(not Rules.complete(pairs, [1, 0, 1]), "right totals but two groups is NOT complete")
	expect(not Rules.complete(row, [1, 0]), "a missing bridge is not complete")
	expect(not Rules.complete(row, [2, 0]), "too many bridges on one island is not complete")
	var cross := hand(4, "..2.2..2" + "...." + "..2.")
	expect(not Rules.complete(cross, [2, 2]) and not Rules.complete(cross, [2, 1]), "a crossing board is never complete")


func _taps_and_buoys() -> void:
	var pair := hand(3, "2.2")
	expect(Rules.next_value(pair, [0], 0) == 1, "a tap on empty water builds one bridge")
	expect(Rules.next_value(pair, [1], 0) == 2, "a second tap builds a second bridge between two 2s")
	expect(Rules.next_value(pair, [2], 0) == 0, "a third tap takes both away")
	expect(Rules.next_value(pair, [3], 0) == 1, "a tap on water with a buoy lifts the buoy and builds")
	expect(Rules.next_value(pair, [4], 0) == 0, "a tap on a bridge with a buoy takes it away")
	expect(Rules.next_value(pair, [5], 0) == 4, "a tap on a buoy that allows one builds one")
	var one := hand(3, "1.2")
	expect(Rules.next_value(one, [1], 0) == 0, "with an island showing 1 the second bridge is left out")
	expect(Rules.with_buoy(0) == 3 and Rules.with_buoy(3) == 0, "a buoy on empty water comes and goes")
	expect(Rules.with_buoy(1) == 4 and Rules.with_buoy(4) == 1, "a buoy on one bridge comes and goes, the bridge stays")
	expect(Rules.with_buoy(5) == 0, "a buoy that allows one comes off")
	# Known design fault: the entries have no value for two bridges with a buoy, so a hold on a
	# double bridge must not take the bridges away. Expected to fail until the game keeps them.
	expect(Rules.with_buoy(2) == 2, "a hold on a double bridge changes nothing")


func _levels() -> void:
	expect(Rules.valid_level(Boards.make(0)), "board 1 is a valid level")
	var base := {"cols": 3, "rows": 3, "nodes": [[0, 0], [0, 1], [0, 2], [2, 0], [2, 2]], "clues": [1, 1, 1, 1, 1], "edges": [[0, 1], [0, 2], [0, 3], [3, 4]]}
	expect(not Rules.valid_level(base), "a pair with an island between them is refused")
	var diagonal := base.duplicate(true)
	diagonal["nodes"] = [[0, 0], [1, 1], [0, 2], [2, 0], [2, 2]]
	diagonal["edges"] = [[0, 1]]
	expect(not Rules.valid_level(diagonal), "a diagonal pair is refused")
	var clue := {"cols": 5, "rows": 1, "nodes": [[0, 0], [0, 1], [0, 2], [0, 3], [0, 4]], "clues": [0, 1, 1, 1, 1], "edges": [[0, 1], [1, 2], [2, 3], [3, 4]]}
	expect(not Rules.valid_level(clue), "a clue of 0 is refused")
	clue["clues"] = [9, 1, 1, 1, 1]
	expect(not Rules.valid_level(clue), "a clue above 8 is refused")
	var few := {"cols": 3, "rows": 1, "nodes": [[0, 0], [0, 1], [0, 2]], "clues": [1, 1, 1], "edges": [[0, 1], [1, 2]]}
	expect(not Rules.valid_level(few), "fewer than five islands is refused")
	var twice := clue.duplicate(true)
	twice["clues"] = [1, 1, 1, 1, 1]
	twice["nodes"][1] = [0, 0]
	expect(not Rules.valid_level(twice), "two islands on one square are refused")
	var backwards := clue.duplicate(true)
	backwards["clues"] = [1, 1, 1, 1, 1]
	backwards["edges"] = [[1, 0], [1, 2], [2, 3], [3, 4]]
	expect(not Rules.valid_level(backwards), "a pair must name its lower island first")
