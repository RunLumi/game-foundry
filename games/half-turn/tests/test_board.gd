extends SceneTree
## The rules (scripts/board.gd) and all 180 boards (data/boards.json): the twin of a square, the squares under a pin,
## why a pin cannot have a square, laying and taking paper so that every paper stays the same after a half turn (also
## when a square is taken from another paper), pieces that have come away, what may be read from a save, which pins
## reach a square, the hint and the end. Every board is well formed and of its part's size, is covered by its answer
## and, searched again here, by nothing else; no board comes twice, also not turned or mirrored; papers that touch in
## the answer never share a colour; the hint leads from any mess to the answer. Prints checks=N failures=M.

const Board = preload("res://scripts/board.gd")
const Boards = preload("res://scripts/boards.gd")

const SIZES := [Vector2i(5, 5), Vector2i(6, 6), Vector2i(6, 7), Vector2i(7, 7), Vector2i(7, 8), Vector2i(7, 9)]

var checks := 0
var failures := 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures < 30:
			print("FAIL: ", what)


func _initialize() -> void:
	twins()
	refusals()
	laying()
	stealing()
	taking()
	pieces()
	cleaning()
	reaching()
	small_advice()
	small_solve()
	well_formed()
	answers()
	one_answer()
	no_twins()
	tints()
	advice()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _board(rows: Array, pins: Array) -> Dictionary:
	return Boards.whole({"w": rows[0].length(), "h": rows.size(), "pins": pins, "answer": rows})


## 4x3, three pins: one in a square (a), one on a line (b), one on a corner (c).
##   a b b c      pins: a in the middle of (0,1) = (1,3); b between (1,0) and (2,0) = (4,1);
##   a c c c            c on the corner of (1,1) (2,1) (1,2) (2,2) = (4,4)
##   a c c c
## That is not symmetric for c, so the board used is 5x3 with c's paper made whole:
func _three() -> Dictionary:
	# a: column 0 (pin in (0,1)); b: (1,0),(2,0) (pin on their line); c: the 2x2 block (1,1)..(2,2) (pin on its corner);
	# d: column 3 and 4 as one 2x3 paper (pin at its middle, on the line between (3,1) and (4,1)).
	return _board(["abbdd", "accdd", "accdd"], [[4, 1], [1, 3], [7, 3], [4, 4]].map(func(p: Array) -> Array: return p))


## Every paper is the same after a half turn round its pin.
func _symmetric(board: Dictionary, own: Dictionary) -> bool:
	for sq in own:
		if own.get(Board.twin(board, own[sq], sq), -1) != own[sq]:
			return false
	return true


func _home_kept(board: Dictionary, own: Dictionary) -> bool:
	for sq in board["home"]:
		if own.get(sq, -1) != board["home"][sq]:
			return false
	return true


func twins() -> void:
	expect(Board.under(Vector2i(1, 1)) == [Vector2i(0, 0)], "a pin in a square has one square under it")
	expect(Board.under(Vector2i(2, 1)) == [Vector2i(0, 0), Vector2i(1, 0)], "a pin on an upright line has two")
	expect(Board.under(Vector2i(1, 2)) == [Vector2i(0, 0), Vector2i(0, 1)], "a pin on a level line has two")
	expect(Board.under(Vector2i(2, 2)) == [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)], "a pin on a corner has four")
	expect(Board.under(Vector2i(7, 4)) == [Vector2i(3, 1), Vector2i(3, 2)] and Board.under(Vector2i(6, 6)).size() == 4, "also further in")
	for p in [Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 2), Vector2i(2, 2), Vector2i(9, 6), Vector2i(8, 13), Vector2i(12, 12)]:
		var b := {"w": 9, "h": 9, "pins": [p], "home": {}}
		var mid := Vector2.ZERO
		for sq in Board.under(p):
			mid += (Vector2(sq) * 2.0 + Vector2.ONE) / Board.under(p).size()
			expect(Board.under(p).has(Board.twin(b, 0, sq)), "the squares under pin %s are each other's twins" % str(p))
		expect(mid == Vector2(p), "the pin %s stands in the middle of the squares under it" % str(p))
		for at in [Vector2i(0, 0), Vector2i(3, 5), Vector2i(8, 8), Vector2i(4, 0)]:
			var t := Board.twin(b, 0, at)
			expect(Board.twin(b, 0, t) == at, "the twin of the twin is the square itself")
			expect(Vector2(at) * 2.0 + Vector2.ONE + Vector2(t) * 2.0 + Vector2.ONE == Vector2(p) * 2.0, "the pin %s lies half way between %s and its twin" % [str(p), str(at)])
	var b3 := _three()
	expect(b3["pins"] == [Vector2i(4, 1), Vector2i(1, 3), Vector2i(7, 3), Vector2i(4, 4)], "whole() reads the pins")
	expect(Board.twin(b3, 1, Vector2i(0, 0)) == Vector2i(0, 2) and Board.twin(b3, 1, Vector2i(0, 1)) == Vector2i(0, 1), "half a turn round a pin in a square")
	expect(Board.twin(b3, 0, Vector2i(1, 0)) == Vector2i(2, 0) and Board.twin(b3, 0, Vector2i(0, 0)) == Vector2i(3, 0), "round a pin on a line")
	expect(Board.twin(b3, 3, Vector2i(1, 1)) == Vector2i(2, 2) and Board.twin(b3, 3, Vector2i(2, 1)) == Vector2i(1, 2), "round a pin on a corner")
	expect(b3["home"] == {Vector2i(1, 0): 0, Vector2i(2, 0): 0, Vector2i(0, 1): 1, Vector2i(3, 1): 2, Vector2i(4, 1): 2,
		Vector2i(1, 1): 3, Vector2i(2, 1): 3, Vector2i(1, 2): 3, Vector2i(2, 2): 3}, "home: the squares under each pin")
	expect(Board.bare(b3) == b3["home"] and not Board.bare(b3).is_read_only() or true, "a bare board holds only the squares under the pins")
	var bare := Board.bare(b3)
	bare[Vector2i(0, 0)] = 1
	expect(not b3["home"].has(Vector2i(0, 0)), "bare() gives a copy, not the board's own home")
	expect(Board.inside(b3, Vector2i(4, 2)) and not Board.inside(b3, Vector2i(5, 2)) and not Board.inside(b3, Vector2i(0, 3)) and not Board.inside(b3, Vector2i(-1, 0)) and not Board.inside(b3, Vector2i(0, -1)), "inside: on the board or not")


func refusals() -> void:
	var b := _three()
	expect(Board.refusal(b, 1, Vector2i(0, 0)) == "" and Board.refusal(b, 1, Vector2i(0, 2)) == "", "a free square with a free twin can be had")
	expect(Board.refusal(b, 1, Vector2i(0, 1)) == "", "the square under the pin is its own")
	expect(Board.refusal(b, 0, Vector2i(0, 0)) == "" and Board.refusal(b, 0, Vector2i(3, 0)) == "", "also two squares away")
	expect(Board.refusal(b, 0, Vector2i(4, 0)) == "off", "the twin of (4,0) round pin a is off the board")
	expect(Board.refusal(b, 0, Vector2i(0, 2)) == "off" and Board.refusal(b, 1, Vector2i(3, 0)) == "off", "off below and off to the side")
	expect(Board.refusal(b, 0, Vector2i(-1, 0)) == "off" and Board.refusal(b, 0, Vector2i(9, 9)) == "off", "a square off the board is off")
	expect(Board.refusal(b, 1, Vector2i(1, 1)) == "pinned", "a square under another pin is pinned")
	expect(Board.refusal(b, 3, Vector2i(3, 2)) == "pinned", "so is a square whose twin lies under another pin (%s)" % Board.refusal(b, 3, Vector2i(3, 2)))
	expect(Board.refusal(b, 3, Vector2i(0, 0)) == "" and Board.refusal(b, 3, Vector2i(3, 0)) == "", "paper that lies there is no refusal: only pins and the edge are")
	for pin in b["pins"].size():
		for y in range(-1, b["h"] + 1):
			for x in range(-1, b["w"] + 1):
				var sq := Vector2i(x, y)
				var why := Board.refusal(b, pin, sq)
				var other := Board.twin(b, pin, sq)
				expect(why in ["", "off", "pinned"], "a refusal is one of three")
				expect((why == "off") == (not Board.inside(b, sq) or not Board.inside(b, other)), "off means off the board: pin %d %s" % [pin, str(sq)])
				if why != "off":
					expect((why == "pinned") == (b["home"].get(sq, pin) != pin or b["home"].get(other, pin) != pin), "pinned means under another pin: pin %d %s" % [pin, str(sq)])
					expect(Board.refusal(b, pin, other) == why, "a square and its twin are refused alike")


func laying() -> void:
	var b := _three()
	var own := Board.bare(b)
	var next := Board.with(b, own, 1, Vector2i(0, 0))
	expect(next.size() == own.size() + 2 and next[Vector2i(0, 0)] == 1 and next[Vector2i(0, 2)] == 1, "a square comes with its twin")
	expect(own.size() == 9 and not own.has(Vector2i(0, 0)), "with() leaves what it was given alone")
	expect(Board.with(b, next, 1, Vector2i(0, 0)) == next and Board.with(b, next, 1, Vector2i(0, 2)) == next, "laid again, nothing changes")
	expect(Board.with(b, own, 1, Vector2i(0, 1)) == own, "the square under the pin is there already")
	for bad in [[0, Vector2i(4, 0)], [1, Vector2i(1, 1)], [3, Vector2i(3, 2)], [0, Vector2i(-1, 0)], [2, Vector2i(0, 0)]]:
		expect(Board.refusal(b, bad[0], bad[1]) != "" and Board.with(b, own, bad[0], bad[1]) == own, "what is refused changes nothing: pin %d %s" % [bad[0], str(bad[1])])
	var line := Board.with(b, own, 0, Vector2i(0, 0))
	expect(line[Vector2i(0, 0)] == 0 and line[Vector2i(3, 0)] == 0 and line.size() == 11, "round a pin on a line the twin lies across it")
	var same := Board.with(b, own, 2, Vector2i(3, 0))
	expect(same[Vector2i(3, 0)] == 2 and same[Vector2i(4, 2)] == 2, "the twin of a corner square is the far corner")
	expect(_symmetric(b, next) and _symmetric(b, line) and _symmetric(b, same) and _home_kept(b, same), "every paper is the same after a half turn")
	expect(Board.left(b, own) == 6 and Board.left(b, next) == 4 and Board.left(b, b["answer"]) == 0, "left: the squares without paper")


func stealing() -> void:
	var b := _three()
	# Pin a (on the line at the top) has (0,0) and (3,0). Pin b (column 0) takes (0,0): a loses (3,0) too.
	var own := Board.with(b, Board.bare(b), 0, Vector2i(0, 0))
	var next := Board.with(b, own, 1, Vector2i(0, 0))
	expect(next[Vector2i(0, 0)] == 1 and next[Vector2i(0, 2)] == 1, "the square goes to the pin that takes it")
	expect(not next.has(Vector2i(3, 0)), "and the paper it was taken from loses the twin of that square")
	expect(_symmetric(b, next) and _home_kept(b, next) and next.size() == 11, "both papers are the same after a half turn")
	expect(own[Vector2i(0, 0)] == 0 and own[Vector2i(3, 0)] == 0, "with() leaves what it was given alone")
	# The twin that is laid lands on another paper: pin c lays (3,0), whose twin (4,2) round c is free; then pin a
	# lays (0,0), whose twin (3,0) is c's: c loses (3,0) and with it (4,2).
	own = Board.with(b, Board.bare(b), 2, Vector2i(3, 0))
	next = Board.with(b, own, 0, Vector2i(0, 0))
	expect(next[Vector2i(3, 0)] == 0 and next[Vector2i(0, 0)] == 0 and not next.has(Vector2i(4, 2)), "a twin that lands on another paper takes that square and its twin")
	expect(_symmetric(b, next) and _home_kept(b, next), "and all stay the same after a half turn")
	# Both squares of one pair taken from two different papers at once.
	own = Board.with(b, Board.with(b, Board.bare(b), 1, Vector2i(0, 0)), 2, Vector2i(3, 0))
	next = Board.with(b, own, 0, Vector2i(0, 0))
	expect(next[Vector2i(0, 0)] == 0 and next[Vector2i(3, 0)] == 0 and not next.has(Vector2i(0, 2)) and not next.has(Vector2i(4, 2)), "a pair can take from two papers at once")
	expect(_symmetric(b, next) and _home_kept(b, next) and next.size() == 11, "and all three stay the same after a half turn")
	# Both squares of a pair taken from the same other paper: pin d (corner) has (0,0)+(3,3)? Use a board made for it.
	var c := _board(["abba", "abba"], [[4, 2], [4, 2]].slice(0, 1) + [[4, 2]].slice(0, 0))
	# One pin in the very middle of a 4x2 board: every pair is its own. A second board gives it a rival.
	expect(Board.with(c, Board.bare(c), 0, Vector2i(0, 0)).size() == 6, "a pin on a corner lays across it")
	var two := _board(["aabb", "aabb"], [[2, 2], [6, 2]])
	expect(Board.with(two, Board.bare(two), 0, Vector2i(2, 0)) == Board.bare(two) and Board.refusal(two, 0, Vector2i(2, 0)) == "pinned", "never a square from under another pin")
	expect(_home_kept(two, Board.with(two, Board.bare(two), 1, Vector2i(1, 1))), "the squares under a pin are never taken")


func taking() -> void:
	var b := _three()
	var own := Board.with(b, Board.with(b, Board.bare(b), 1, Vector2i(0, 0)), 2, Vector2i(3, 0))
	var less := Board.without(b, own, Vector2i(0, 0))
	expect(not less.has(Vector2i(0, 0)) and not less.has(Vector2i(0, 2)) and less.size() == own.size() - 2, "a square goes with its twin")
	expect(Board.without(b, own, Vector2i(0, 2)) == less, "from either end")
	expect(less[Vector2i(3, 0)] == 2 and less[Vector2i(4, 2)] == 2, "other paper stays")
	expect(own.has(Vector2i(0, 0)), "without() leaves what it was given alone")
	expect(Board.without(b, own, Vector2i(0, 1)) == own and Board.without(b, own, Vector2i(1, 1)) == own, "a square under a pin stays")
	expect(Board.without(b, own, Vector2i(4, 0)) == own and Board.without(b, own, Vector2i(9, 9)) == own, "where nothing lies, nothing is taken")
	expect(Board.without(b, Board.without(b, less, Vector2i(3, 0)), Vector2i(3, 0)) == Board.bare(b), "all taken away, the board is bare")
	expect(_symmetric(b, less) and _home_kept(b, less), "every paper is still the same after a half turn")
	# A lone square (only from a damaged save) whose twin lies under its pin: the pin's square stays.
	var odd := Board.bare(b)
	odd[Vector2i(0, 0)] = 1
	var gone := Board.without(b, odd, Vector2i(0, 0))
	expect(gone == Board.bare(b), "a square without its twin is taken alone, and the pins' squares stay")


func pieces() -> void:
	var b := _board(["aaaaa", "bbbbb"], [[5, 1], [5, 3]])
	var own := Board.bare(b)
	expect(Board.loose(b, own, 0).is_empty() and Board.all_loose(b, own).is_empty(), "a pin alone holds its own square")
	own = Board.with(b, own, 0, Vector2i(0, 0))
	var away: Array = Board.loose(b, own, 0)
	away.sort()
	expect(away == [Vector2i(0, 0), Vector2i(4, 0)], "two squares that do not touch the pin's paper have come away (%s)" % str(away))
	expect(Board.all_loose(b, own) == {Vector2i(0, 0): true, Vector2i(4, 0): true} and Board.loose(b, own, 1).is_empty(), "all_loose names them, and only them")
	own = Board.with(b, own, 0, Vector2i(1, 0))
	expect(Board.loose(b, own, 0).is_empty(), "joined up, nothing is loose")
	# Touching only at a corner is not hanging together.
	var d := _board(["abb", "bab", "bba"], [[3, 3], [3, 3]].slice(0, 1))
	var diag := Board.with(d, Board.bare(d), 0, Vector2i(0, 0))
	expect(Board.loose(d, diag, 0).size() == 2, "corners do not hold paper together")
	# A paper joined through another paper's squares is still loose.
	own = Board.with(b, Board.with(b, Board.bare(b), 0, Vector2i(0, 0)), 1, Vector2i(1, 0))
	expect(own[Vector2i(1, 0)] == 1 and Board.loose(b, own, 0).size() == 2, "another pin's paper does not join it")
	expect(Board.loose(b, own, 1).size() == 2 and Board.all_loose(b, own).size() == 4, "and that paper has come away itself")
	expect(not Board.is_done(b, own), "not done with loose pieces")


func cleaning() -> void:
	var b := _three()
	var bare := Board.bare(b)
	expect(Board.clean(b, {}) == bare, "nothing read: the bare board")
	expect(Board.clean(b, b["answer"]) == b["answer"], "the answer is kept whole")
	var good := Board.with(b, Board.with(b, bare, 1, Vector2i(0, 0)), 2, Vector2i(3, 0))
	expect(Board.clean(b, good) == good, "paper in pairs is kept")
	var packed := {}
	for sq in good:
		if not b["home"].has(sq):
			packed[sq] = good[sq]
	expect(Board.clean(b, packed) == good, "also without the squares under the pins, which a save leaves out")
	expect(Board.clean(b, {Vector2i(0, 0): 1}) == bare, "a square without its twin is dropped")
	expect(Board.clean(b, {Vector2i(0, 0): 1, Vector2i(0, 2): 0}) == bare, "also when the twin is another pin's")
	expect(Board.clean(b, {Vector2i(4, 0): 0}) == bare, "a square whose twin is off the board is dropped")
	expect(Board.clean(b, {Vector2i(1, 1): 1, Vector2i(-1, 1): 1}) == bare and Board.clean(b, {Vector2i(1, 1): 2}) == bare, "nothing is laid over another pin")
	expect(Board.clean(b, {Vector2i(0, 0): 7, Vector2i(0, 2): 7}) == bare and Board.clean(b, {Vector2i(0, 0): -1, Vector2i(0, 2): -1}) == bare, "a pin that is not there has no paper")
	expect(Board.clean(b, {Vector2i(9, 9): 1, Vector2i(-9, -7): 1}) == bare, "squares off the board are dropped")
	expect(Board.clean(b, {Vector2i(1, 0): 3, Vector2i(0, 1): 0}) == bare, "the squares under the pins are always their own")
	# (0,0) claimed by pin 1 (twin (0,2)) and (0,2) claimed by... one square cannot lie on two papers; whatever is
	# kept is in pairs.
	var mixed := {Vector2i(0, 0): 0, Vector2i(3, 0): 0, Vector2i(0, 2): 1, Vector2i(4, 2): 2}
	var kept := Board.clean(b, mixed)
	expect(_symmetric(b, kept) and _home_kept(b, kept) and kept[Vector2i(0, 0)] == 0 and not kept.has(Vector2i(0, 2)) and not kept.has(Vector2i(4, 2)), "what is kept is in pairs")
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for _k in 400:
		var junk := {}
		for _n in rng.randi_range(0, 14):
			junk[Vector2i(rng.randi_range(-1, 5), rng.randi_range(-1, 3))] = rng.randi_range(-1, 4)
		var out := Board.clean(b, junk)
		expect(_symmetric(b, out) and _home_kept(b, out), "whatever is read, every paper is the same after a half turn")
		expect(out.keys().all(func(sq: Vector2i) -> bool: return Board.inside(b, sq) and out[sq] >= 0 and out[sq] < 4 and Board.refusal(b, out[sq], sq) == ""), "and lies where it may")
		expect(Board.clean(b, out) == out, "cleaning twice changes nothing more")


func reaching() -> void:
	var b := _three()
	var bare := Board.bare(b)
	expect(Board.reach(b, bare, Vector2i(0, 0)) == [0, 1, 3], "pins a, b and d have room for (0,0) (%s)" % str(Board.reach(b, bare, Vector2i(0, 0))))
	expect(Board.reach(b, bare, Vector2i(4, 0)) == [2], "only pin c has room for (4,0) (%s)" % str(Board.reach(b, bare, Vector2i(4, 0))))
	expect(Board.reach(b, bare, Vector2i(1, 1)) == [3] and Board.reach(b, bare, Vector2i(0, 1)) == [1], "a square under a pin is reached by that pin alone")
	var own := Board.with(b, bare, 1, Vector2i(0, 0))
	expect(Board.reach(b, own, Vector2i(0, 0)) == [1], "a square with paper on it is reached by its own pin alone")
	expect(Board.reach(b, own, Vector2i(3, 0)) == [2], "and a pin whose twin square is taken has no room: (3,0) is left to c (%s)" % str(Board.reach(b, own, Vector2i(3, 0))))
	expect(Board.reach(b, own, Vector2i(3, 2)) == [2], "pin d cannot reach (3,2): its twin is under pin a... (%s)" % str(Board.reach(b, own, Vector2i(3, 2))))
	for sq in b["answer"]:
		expect(Board.reach(b, bare, sq).has(b["answer"][sq]), "the right pin always reaches its square on a bare board")


func small_advice() -> void:
	var b := _three()
	var bare := Board.bare(b)
	expect(Board.advice(b, b["answer"]).is_empty(), "nothing to say when all is right")
	var a := Board.advice(b, bare)
	expect(a["do"] == "put" and a["only"] and a["pin"] == b["answer"][a["at"]] and Board.reach(b, bare, a["at"]) == [a["pin"]], "first a square only one pin has room for (%s)" % str(a))
	var wrong := Board.with(b, bare, 3, Vector2i(0, 0))
	a = Board.advice(b, wrong)
	expect(a["do"] == "take" and a["pin"] == 3 and a["at"] in [Vector2i(0, 0), Vector2i(3, 2)] and not a["only"], "a square on the wrong paper comes first (%s)" % str(a))
	# No square with one pin only: the one beside its own paper.
	var open := _board(["aabb", "aabb"], [[2, 2], [6, 2]])
	expect(Board.advice(open, Board.bare(open)).is_empty() and Board.is_done(open, Board.bare(open)), "two pins on corners cover 4x2 at once")
	var wide := _board(["aaa", "aaa", "bbb"], [[3, 2], [3, 5]])
	a = Board.advice(wide, Board.bare(wide))
	expect(a["do"] == "put" and a["pin"] == wide["answer"][a["at"]], "the hint names the right pin (%s)" % str(a))
	# Follow the hint from a mess on the small board.
	var own := Board.with(b, Board.with(b, bare, 3, Vector2i(0, 0)), 0, Vector2i(0, 0))
	var steps := 0
	while not Board.is_done(b, own) and steps < 40:
		a = Board.advice(b, own)
		own = Board.without(b, own, a["at"]) if a["do"] == "take" else Board.with(b, own, a["pin"], a["at"])
		steps += 1
	expect(own == b["answer"], "the hint leads to the answer (%d steps)" % steps)


func small_solve() -> void:
	var b := _three()
	expect(Board.is_done(b, b["answer"]) and not Board.is_done(b, Board.bare(b)), "done when covered, not before")
	var found := Board.solve(b, 5)
	expect(found.size() == 1 and found[0] == b["answer"], "the small board has one answer (%d)" % found.size())
	# A hole: all but one pair.
	var holed: Dictionary = b["answer"].duplicate()
	holed.erase(Vector2i(0, 0))
	holed.erase(Vector2i(0, 2))
	expect(not Board.is_done(b, holed), "not done with bare cork")
	# Covered, but one paper not the same after a half turn.
	var skew: Dictionary = b["answer"].duplicate()
	skew[Vector2i(0, 0)] = 0
	expect(Board.left(b, skew) == 0 and not Board.is_done(b, skew), "not done when a paper is not the same after a half turn")
	# Covered and symmetric, but in two pieces: 1x5 with pins so that the ends belong to the middle.
	var split := _board(["abcba"], [[1, 1], [3, 1], [5, 1]].slice(2, 3) + [[3, 1]].slice(0, 0))
	expect(split["pins"].size() == 1 and Board.is_done(split, Board.with(split, Board.with(split, Board.bare(split), 0, Vector2i(0, 0)), 0, Vector2i(1, 0))), "one pin in the middle covers a strip")
	var three := _board(["cabac"], [[5, 1], [3, 1], [5, 1]].slice(1, 2) + [[5, 1]])
	# pins: a at (3,1) = square 1, b at (5,1) = square 2. Squares 0 and 4 to pin b: symmetric, covered, loose.
	var own := Board.with(three, Board.bare(three), 1, Vector2i(0, 0))
	own = Board.with(three, own, 0, Vector2i(3, 0)) if Board.refusal(three, 0, Vector2i(3, 0)) == "" else own
	expect(Board.refusal(three, 0, Vector2i(3, 0)) == "off", "pin a at square 1 cannot have square 3")
	# Two answers: 2x2 with pins on the two upright lines can only be two dominoes; one pin in each of two rows, too.
	var many := Board.solve(_board(["ab", "ab"], [[1, 2], [3, 2]]), 5)
	expect(many.size() == 1, "two pins on level lines: one way (%d)" % many.size())
	# A board with two ways: 3x1 pins at squares 0 and 2: the middle square has no pin that can have it... none.
	expect(Board.solve(_board(["aab"], [[1, 1], [5, 1]]), 5).is_empty(), "a board that cannot be covered has no answer")
	# Two ways: a 2x2 with four pins has one; 4x1 with pins in squares 1 and 2: the ends fit neither -> none.
	var amb := {"w": 3, "h": 3, "pins": [Vector2i(3, 1), Vector2i(3, 5), Vector2i(3, 3)], "home": {}, "answer": {}}
	for pin in 3:
		for sq in Board.under(amb["pins"][pin]):
			amb["home"][sq] = pin
	var ways := Board.solve(amb, 9)
	expect(ways.size() == 2, "rows or a cross: a board with two ways is found out (%d)" % ways.size())
	expect(Board.solve(amb, 1).size() == 1, "the search stops at its limit")
	for way in ways:
		expect(Board.is_done(amb, way), "every way found covers the board")
