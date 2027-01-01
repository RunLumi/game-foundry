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
	the_end()
	searching()
	well_formed()
	answers()
	one_answer()
	first_ten()
	room_to_play()
	no_twins()
	tints()
	advice()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _board(rows: Array, pins: Array) -> Dictionary:
	return Boards.whole({"w": rows[0].length(), "h": rows.size(), "pins": pins, "answer": rows})


## Five wide, three high, a pin of every kind:
##   b a a c c     a (pin 0) on the line between (1,0) and (2,0); b (pin 1) in the square (0,1);
##   b d d c c     c (pin 2) on the line between (3,1) and (4,1); d (pin 3) on the corner of four squares.
##   b d d c c
func _three() -> Dictionary:
	return _board(["baacc", "bddcc", "bddcc"], [[4, 1], [1, 3], [8, 3], [4, 4]])


func _sq(x: int, y: int) -> Vector2i:
	return Vector2i(x, y)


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
	expect(Board.under(Vector2i(1, 1)) == [_sq(0, 0)], "a pin in a square has one square under it")
	expect(Board.under(Vector2i(2, 1)) == [_sq(0, 0), _sq(1, 0)], "a pin on an upright line has two")
	expect(Board.under(Vector2i(1, 2)) == [_sq(0, 0), _sq(0, 1)], "a pin on a level line has two")
	expect(Board.under(Vector2i(2, 2)) == [_sq(0, 0), _sq(1, 0), _sq(0, 1), _sq(1, 1)], "a pin on a corner has four")
	expect(Board.under(Vector2i(7, 4)) == [_sq(3, 1), _sq(3, 2)] and Board.under(Vector2i(6, 6)).size() == 4, "also further in")
	for p in [Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 2), Vector2i(2, 2), Vector2i(9, 6), Vector2i(8, 13), Vector2i(12, 12)]:
		var b := {"w": 9, "h": 9, "pins": [p], "home": {}}
		var mid := Vector2.ZERO
		for sq in Board.under(p):
			mid += (Vector2(sq) * 2.0 + Vector2.ONE) / Board.under(p).size()
			expect(Board.under(p).has(Board.twin(b, 0, sq)), "the squares under pin %s are each other's twins" % str(p))
		expect(mid == Vector2(p), "the pin %s stands in the middle of the squares under it" % str(p))
		for at in [_sq(0, 0), _sq(3, 5), _sq(8, 8), _sq(4, 0)]:
			var t := Board.twin(b, 0, at)
			expect(Board.twin(b, 0, t) == at, "the twin of the twin is the square itself")
			expect(at * 2 + Vector2i.ONE + t * 2 + Vector2i.ONE == p * 2, "the pin %s lies half way between %s and its twin" % [str(p), str(at)])
	var b3 := _three()
	expect(b3["w"] == 5 and b3["h"] == 3 and b3["pins"] == [Vector2i(4, 1), Vector2i(1, 3), Vector2i(8, 3), Vector2i(4, 4)], "whole() reads the size and the pins")
	expect(b3["answer"].size() == 15 and b3["answer"][_sq(0, 0)] == 1 and b3["answer"][_sq(4, 2)] == 2 and b3["answer"][_sq(2, 1)] == 3, "and the answer, a for the first pin")
	expect(Board.twin(b3, 1, _sq(0, 0)) == _sq(0, 2) and Board.twin(b3, 1, _sq(0, 1)) == _sq(0, 1), "half a turn round a pin in a square")
	expect(Board.twin(b3, 0, _sq(1, 0)) == _sq(2, 0) and Board.twin(b3, 0, _sq(0, 0)) == _sq(3, 0), "round a pin on a line")
	expect(Board.twin(b3, 3, _sq(1, 1)) == _sq(2, 2) and Board.twin(b3, 3, _sq(2, 1)) == _sq(1, 2), "round a pin on a corner")
	expect(b3["home"] == {_sq(1, 0): 0, _sq(2, 0): 0, _sq(0, 1): 1, _sq(3, 1): 2, _sq(4, 1): 2,
		_sq(1, 1): 3, _sq(2, 1): 3, _sq(1, 2): 3, _sq(2, 2): 3}, "home: the squares under each pin")
	var bare := Board.bare(b3)
	expect(bare == b3["home"], "a bare board holds only the squares under the pins")
	bare[_sq(0, 0)] = 1
	expect(not b3["home"].has(_sq(0, 0)), "bare() gives a copy, not the board's own home")
	expect(Board.inside(b3, _sq(4, 2)) and Board.inside(b3, _sq(0, 0)) and not Board.inside(b3, _sq(5, 2)) and not Board.inside(b3, _sq(0, 3))
		and not Board.inside(b3, _sq(-1, 0)) and not Board.inside(b3, _sq(0, -1)), "inside: on the board or not")


func refusals() -> void:
	var b := _three()
	expect(Board.refusal(b, 1, _sq(0, 0)) == "" and Board.refusal(b, 1, _sq(0, 2)) == "", "a square with room for its twin can be had")
	expect(Board.refusal(b, 1, _sq(0, 1)) == "" and Board.refusal(b, 3, _sq(2, 2)) == "", "the squares under the pin are its own")
	expect(Board.refusal(b, 0, _sq(0, 0)) == "" and Board.refusal(b, 0, _sq(3, 0)) == "", "also two squares away")
	expect(Board.refusal(b, 0, _sq(4, 0)) == "off", "the twin of (4,0) round pin a would be off the board")
	expect(Board.refusal(b, 0, _sq(0, 2)) == "off" and Board.refusal(b, 1, _sq(3, 0)) == "off", "off above and off to the side")
	expect(Board.refusal(b, 0, _sq(-1, 0)) == "off" and Board.refusal(b, 0, _sq(9, 9)) == "off", "a square off the board is off")
	expect(Board.refusal(b, 3, _sq(0, 1)) == "pinned", "a square under another pin is pinned")
	expect(Board.refusal(b, 3, _sq(3, 2)) == "pinned", "so is a square whose twin lies under another pin")
	expect(Board.refusal(b, 1, _sq(1, 1)) == "off", "off the board is said before pinned")
	for pin in b["pins"].size():
		for y in range(-1, b["h"] + 1):
			for x in range(-1, b["w"] + 1):
				var sq := _sq(x, y)
				var why := Board.refusal(b, pin, sq)
				var other := Board.twin(b, pin, sq)
				expect(why in ["", "off", "pinned"], "a refusal is one of three")
				expect((why == "off") == (not Board.inside(b, sq) or not Board.inside(b, other)), "off means off the board: pin %d %s" % [pin, str(sq)])
				if why != "off":
					expect((why == "pinned") == (b["home"].get(sq, pin) != pin or b["home"].get(other, pin) != pin), "pinned means under another pin: pin %d %s" % [pin, str(sq)])
				expect(Board.refusal(b, pin, other) == why, "a square and its twin are refused alike: pin %d %s" % [pin, str(sq)])


func laying() -> void:
	var b := _three()
	var own := Board.bare(b)
	var next := Board.with(b, own, 1, _sq(0, 0))
	expect(next.size() == own.size() + 2 and next[_sq(0, 0)] == 1 and next[_sq(0, 2)] == 1, "a square comes with its twin")
	expect(own.size() == 9 and not own.has(_sq(0, 0)), "with() leaves what it was given alone")
	expect(Board.with(b, next, 1, _sq(0, 0)) == next and Board.with(b, next, 1, _sq(0, 2)) == next, "laid again, nothing changes")
	expect(Board.with(b, own, 1, _sq(0, 1)) == own, "the square under the pin is there already")
	for bad in [[0, _sq(4, 0)], [3, _sq(0, 1)], [3, _sq(3, 2)], [0, _sq(-1, 0)], [2, _sq(0, 0)], [1, _sq(1, 1)]]:
		expect(Board.refusal(b, bad[0], bad[1]) != "" and Board.with(b, own, bad[0], bad[1]) == own, "what is refused changes nothing: pin %d %s" % [bad[0], str(bad[1])])
	var line := Board.with(b, own, 0, _sq(0, 0))
	expect(line[_sq(0, 0)] == 0 and line[_sq(3, 0)] == 0 and line.size() == 11, "round a pin on a line the twin lies across it")
	var far := Board.with(b, own, 2, _sq(3, 0))
	expect(far[_sq(3, 0)] == 2 and far[_sq(4, 2)] == 2 and far.size() == 11, "the twin of a corner square is the far corner")
	expect(_symmetric(b, next) and _symmetric(b, line) and _symmetric(b, far) and _home_kept(b, far), "every paper is the same after a half turn")
	expect(Board.left(b, own) == 6 and Board.left(b, next) == 4 and Board.left(b, b["answer"]) == 0, "left: the squares without paper")


func stealing() -> void:
	var b := _three()
	# Pin a has (0,0) and (3,0). Pin b takes (0,0): a loses (3,0) as well.
	var own := Board.with(b, Board.bare(b), 0, _sq(0, 0))
	var next := Board.with(b, own, 1, _sq(0, 0))
	expect(next[_sq(0, 0)] == 1 and next[_sq(0, 2)] == 1, "the square goes to the pin that takes it")
	expect(not next.has(_sq(3, 0)), "and the paper it was taken from loses the twin of that square")
	expect(_symmetric(b, next) and _home_kept(b, next) and next.size() == 11, "both papers are the same after a half turn")
	expect(own[_sq(0, 0)] == 0 and own[_sq(3, 0)] == 0, "with() leaves what it was given alone")
	# The twin lands on another paper: pin c has (3,0) and (4,2). Pin a lays (0,0), whose twin is (3,0).
	own = Board.with(b, Board.bare(b), 2, _sq(3, 0))
	next = Board.with(b, own, 0, _sq(0, 0))
	expect(next[_sq(3, 0)] == 0 and next[_sq(0, 0)] == 0 and not next.has(_sq(4, 2)), "a twin that lands on another paper takes that square, and its twin goes")
	expect(_symmetric(b, next) and _home_kept(b, next) and next.size() == 11, "and all stay the same after a half turn")
	# One pair takes from two papers at once.
	own = Board.with(b, Board.with(b, Board.bare(b), 1, _sq(0, 0)), 2, _sq(3, 0))
	expect(own.size() == 13, "two papers lie there")
	next = Board.with(b, own, 0, _sq(0, 0))
	expect(next[_sq(0, 0)] == 0 and next[_sq(3, 0)] == 0 and not next.has(_sq(0, 2)) and not next.has(_sq(4, 2)), "a pair can take from two papers at once")
	expect(_symmetric(b, next) and _home_kept(b, next) and next.size() == 11, "and all three stay the same after a half turn")
	# Both squares of a pair from one other paper: the middle pin of a 3x3 board has the four corners; the pin above
	# it takes the two upper ones, and the two lower ones go.
	var rows := _board(["aaa", "bbb", "ccc"], [[3, 1], [3, 3], [3, 5]])
	own = Board.with(rows, Board.with(rows, Board.bare(rows), 1, _sq(0, 0)), 1, _sq(2, 0))
	expect(own.size() == 7 and own[_sq(0, 2)] == 1, "the middle pin holds four corners")
	next = Board.with(rows, own, 0, _sq(0, 0))
	expect(next[_sq(0, 0)] == 0 and next[_sq(2, 0)] == 0 and not next.has(_sq(0, 2)) and not next.has(_sq(2, 2)) and next.size() == 5, "both squares of a pair from one paper: both of its twins go")
	expect(_symmetric(rows, next) and _home_kept(rows, next), "and all stay the same after a half turn")
	# Whatever is laid in whatever order, on every real board.
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var stolen := 0
	for i in range(0, Boards.count(), 9):
		var board: Dictionary = Boards.all()[i]
		own = Board.bare(board)
		for _k in 300:
			var pin := rng.randi_range(0, board["pins"].size() - 1)
			var at := _sq(rng.randi_range(0, board["w"] - 1), rng.randi_range(0, board["h"] - 1))
			var before := own
			if rng.randf() < 0.8:
				own = Board.with(board, own, pin, at)
				if Board.refusal(board, pin, at) == "":
					expect(own[at] == pin and own[Board.twin(board, pin, at)] == pin, "board %d: what is laid lies there" % i)
					if before.get(at, pin) != pin or before.get(Board.twin(board, pin, at), pin) != pin:
						stolen += 1
				else:
					expect(own == before, "board %d: what is refused changes nothing" % i)
			else:
				own = Board.without(board, own, at)
				expect(board["home"].has(at) or not own.has(at), "board %d: what is taken is gone" % i)
			expect(_symmetric(board, own) and _home_kept(board, own), "board %d: every paper is the same after a half turn, whatever is laid or taken" % i)
			expect(own.size() <= board["w"] * board["h"] and Board.clean(board, own) == own, "board %d: only what may lie there" % i)
	expect(stolen > 50, "squares were taken from other papers on the way (%d)" % stolen)


func taking() -> void:
	var b := _three()
	var own := Board.with(b, Board.with(b, Board.bare(b), 1, _sq(0, 0)), 2, _sq(3, 0))
	var less := Board.without(b, own, _sq(0, 0))
	expect(not less.has(_sq(0, 0)) and not less.has(_sq(0, 2)) and less.size() == own.size() - 2, "a square goes with its twin")
	expect(Board.without(b, own, _sq(0, 2)) == less, "from either end")
	expect(less[_sq(3, 0)] == 2 and less[_sq(4, 2)] == 2, "other paper stays")
	expect(own.has(_sq(0, 0)) and own.has(_sq(0, 2)), "without() leaves what it was given alone")
	expect(Board.without(b, own, _sq(0, 1)) == own and Board.without(b, own, _sq(1, 1)) == own, "a square under a pin stays")
	expect(Board.without(b, own, _sq(4, 0)) == own and Board.without(b, own, _sq(9, 9)) == own, "where nothing lies, nothing is taken")
	expect(Board.without(b, less, _sq(3, 0)) == Board.bare(b), "all taken away, the board is bare")
	expect(_symmetric(b, less) and _home_kept(b, less), "every paper is still the same after a half turn")
	# Only a damaged save could hold these: a square alone, and a square whose twin lies under another pin.
	var odd := Board.bare(b)
	odd[_sq(0, 0)] = 1
	expect(Board.without(b, odd, _sq(0, 0)) == Board.bare(b), "a square without its twin is taken alone")
	odd = Board.bare(b)
	odd[_sq(3, 2)] = 3
	expect(Board.without(b, odd, _sq(3, 2)) == Board.bare(b), "and never with a square from under a pin")


func pieces() -> void:
	var b := _board(["aaaaa", "bbbbb"], [[5, 1], [5, 3]])
	var own := Board.bare(b)
	expect(Board.loose(b, own, 0).is_empty() and Board.all_loose(b, own).is_empty(), "a pin holds its own square")
	own = Board.with(b, own, 0, _sq(0, 0))
	var away: Array = Board.loose(b, own, 0)
	away.sort()
	expect(away == [_sq(0, 0), _sq(4, 0)], "two squares that do not touch the pin's paper have come away (%s)" % str(away))
	expect(Board.all_loose(b, own) == {_sq(0, 0): true, _sq(4, 0): true} and Board.loose(b, own, 1).is_empty(), "all_loose names them, and only them")
	own = Board.with(b, own, 0, _sq(1, 0))
	expect(Board.loose(b, own, 0).is_empty() and Board.all_loose(b, own).is_empty(), "joined up, nothing is loose")
	expect(Board.loose(b, Board.without(b, own, _sq(1, 0)), 0).size() == 2, "the join taken away, they are loose again")
	# Touching only at a corner is not hanging together.
	var one := _board(["aaa", "aaa", "aaa"], [[3, 3]])
	var diag := Board.with(one, Board.bare(one), 0, _sq(0, 0))
	expect(Board.loose(one, diag, 0).size() == 2, "corners do not hold paper together")
	expect(Board.loose(one, Board.with(one, diag, 0, _sq(0, 1)), 0).is_empty(), "sides do")
	# Another pin's paper does not join it up.
	var rows := _board(["aaa", "bbb", "ccc"], [[3, 1], [3, 3], [3, 5]])
	own = Board.with(rows, Board.bare(rows), 1, _sq(0, 0))
	expect(own[_sq(1, 0)] == 0 and Board.loose(rows, own, 1).size() == 2 and Board.loose(rows, own, 0).is_empty(), "beside another pin's paper is still away from its own")
	var both := Board.with(b, Board.with(b, Board.bare(b), 0, _sq(0, 0)), 1, _sq(0, 1))
	expect(Board.all_loose(b, both) == {_sq(0, 0): true, _sq(4, 0): true, _sq(0, 1): true, _sq(4, 1): true}, "all_loose: every pin's loose squares together")
	var c := _three()
	expect(Board.loose(c, c["answer"], 3).is_empty() and Board.all_loose(c, c["answer"]).is_empty(), "nothing is loose in an answer")


func cleaning() -> void:
	var b := _three()
	var bare := Board.bare(b)
	expect(Board.clean(b, {}) == bare, "nothing read: the bare board")
	expect(Board.clean(b, b["answer"]) == b["answer"], "the answer is kept whole")
	var good := Board.with(b, Board.with(b, bare, 1, _sq(0, 0)), 2, _sq(3, 0))
	expect(Board.clean(b, good) == good, "paper in pairs is kept")
	var packed := {}
	for sq in good:
		if not b["home"].has(sq):
			packed[sq] = good[sq]
	expect(packed.size() == 4 and Board.clean(b, packed) == good, "also without the squares under the pins, which a save leaves out")
	expect(Board.clean(b, {_sq(0, 0): 1}) == bare, "a square without its twin is dropped")
	expect(Board.clean(b, {_sq(0, 0): 1, _sq(0, 2): 0}) == bare, "also when the twin is another pin's")
	expect(Board.clean(b, {_sq(4, 0): 0}) == bare, "a square whose twin is off the board is dropped")
	expect(Board.clean(b, {_sq(0, 1): 3, _sq(3, 2): 3}) == bare and Board.clean(b, {_sq(1, 1): 2}) == bare, "nothing is laid over another pin")
	expect(Board.clean(b, {_sq(0, 0): 7, _sq(0, 2): 7}) == bare and Board.clean(b, {_sq(0, 0): -1, _sq(0, 2): -1}) == bare, "a pin that is not there has no paper")
	expect(Board.clean(b, {_sq(9, 9): 1, _sq(-9, -7): 1}) == bare, "squares off the board are dropped")
	expect(Board.clean(b, {_sq(1, 0): 3, _sq(0, 1): 0}) == bare, "the squares under the pins are always their own")
	var mixed := {_sq(0, 0): 0, _sq(3, 0): 0, _sq(0, 2): 1, _sq(4, 2): 2}
	var kept := Board.clean(b, mixed)
	expect(kept.size() == 11 and kept[_sq(0, 0)] == 0 and kept[_sq(3, 0)] == 0 and not kept.has(_sq(0, 2)) and not kept.has(_sq(4, 2)), "what is kept is in pairs")
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var some := 0
	for _k in 600:
		var junk := {}
		for _n in rng.randi_range(0, 14):
			var pin := rng.randi_range(-1, 4)
			var sq := _sq(rng.randi_range(-1, 5), rng.randi_range(-1, 3))
			junk[sq] = pin
			if rng.randf() < 0.6 and pin >= 0 and pin < 4:
				junk[Board.twin(b, pin, sq)] = pin
		var out := Board.clean(b, junk)
		some += int(out.size() > bare.size())
		expect(_symmetric(b, out) and _home_kept(b, out), "whatever is read, every paper is the same after a half turn")
		expect(out.keys().all(func(sq: Vector2i) -> bool: return Board.inside(b, sq) and out[sq] >= 0 and out[sq] < 4 and Board.refusal(b, out[sq], sq) == ""), "and lies where it may")
		expect(out.keys().all(func(sq: Vector2i) -> bool: return b["home"].has(sq) or junk.get(sq, -9) == out[sq]), "and nothing is there that was not read")
		expect(Board.clean(b, out) == out, "cleaning twice changes nothing more")
	expect(some > 50, "some of it was kept (%d)" % some)


func reaching() -> void:
	var b := _three()
	var bare := Board.bare(b)
	expect(Board.reach(b, bare, _sq(0, 0)) == [0, 1], "pins a and b have room for (0,0) (%s)" % str(Board.reach(b, bare, _sq(0, 0))))
	expect(Board.reach(b, bare, _sq(4, 0)) == [2], "only pin c has room for (4,0) (%s)" % str(Board.reach(b, bare, _sq(4, 0))))
	expect(Board.reach(b, bare, _sq(1, 1)) == [3] and Board.reach(b, bare, _sq(0, 1)) == [1], "a square under a pin is reached by that pin alone")
	expect(Board.reach(b, bare, _sq(3, 2)) == [2], "pin d cannot reach (3,2): the twin lies under pin b (%s)" % str(Board.reach(b, bare, _sq(3, 2))))
	var own := Board.with(b, bare, 1, _sq(0, 0))
	expect(Board.reach(b, own, _sq(0, 0)) == [1], "a square with paper on it is reached by its own pin alone")
	expect(Board.reach(b, own, _sq(3, 0)) == [2], "a pin whose twin square is taken has no room: (3,0) is left to c (%s)" % str(Board.reach(b, own, _sq(3, 0))))
	own = Board.with(b, bare, 0, _sq(0, 0))
	expect(Board.reach(b, own, _sq(0, 2)).is_empty() and Board.reach(b, own, _sq(4, 2)).is_empty(), "no pin has room where the twins are taken")
	expect(Board.reach(b, bare, _sq(7, 7)).is_empty(), "nothing reaches a square off the board")
	for sq in b["answer"]:
		expect(Board.reach(b, bare, sq).has(b["answer"][sq]), "the right pin reaches its square on a bare board")
		expect(Board.reach(b, b["answer"], sq) == [b["answer"][sq]], "and it alone when all is laid")


func small_advice() -> void:
	var b := _three()
	var bare := Board.bare(b)
	expect(Board.advice(b, b["answer"]).is_empty(), "nothing to say when all is right")
	var a := Board.advice(b, bare)
	expect(a == {"do": "put", "at": _sq(4, 0), "pin": 2, "only": true}, "first a square that only one pin has room for (%s)" % str(a))
	var wrong := Board.with(b, bare, 0, _sq(0, 0))
	a = Board.advice(b, wrong)
	expect(a["do"] == "take" and a["pin"] == 0 and a["at"] in [_sq(0, 0), _sq(3, 0)] and not a["only"], "a square on the wrong paper comes first (%s)" % str(a))
	expect(Board.advice(b, Board.without(b, wrong, a["at"]))["do"] == "put", "once it is gone the hint lays paper again")
	# The first square in reading order is passed over for one that only one pin can have.
	var rows := _board(["aaa", "bbb", "ccc"], [[3, 1], [3, 3], [3, 5]])
	a = Board.advice(rows, Board.bare(rows))
	expect(Board.reach(rows, Board.bare(rows), _sq(0, 0)) == [0, 1] and a == {"do": "put", "at": _sq(0, 1), "pin": 1, "only": true}, "a square left to one pin comes before one that two can have (%s)" % str(a))
	var open := _board(["aabb", "aabb"], [[2, 2], [6, 2]])
	expect(Board.advice(open, Board.bare(open)).is_empty(), "nothing to say on a board that its pins cover")
	var own := Board.with(b, Board.with(b, bare, 0, _sq(0, 0)), 2, _sq(4, 0))
	var steps := 0
	while not Board.is_done(b, own) and steps < 40:
		a = Board.advice(b, own)
		own = Board.without(b, own, a["at"]) if a["do"] == "take" else Board.with(b, own, a["pin"], a["at"])
		steps += 1
	expect(own == b["answer"] and steps <= 4, "the hint leads to the answer (%d steps)" % steps)


func the_end() -> void:
	var b := _three()
	expect(Board.is_done(b, b["answer"]) and not Board.is_done(b, Board.bare(b)), "done when covered, not before")
	var holed: Dictionary = b["answer"].duplicate()
	holed.erase(_sq(0, 0))
	holed.erase(_sq(0, 2))
	expect(not Board.is_done(b, holed) and Board.left(b, holed) == 2, "not done with bare cork")
	var skew: Dictionary = b["answer"].duplicate()
	skew[_sq(0, 0)] = 0
	expect(Board.left(b, skew) == 0 and Board.all_loose(b, skew).is_empty() and not Board.is_done(b, skew), "not done when a paper is not the same after a half turn")
	# Covered, every paper the same after a half turn, but one in three pieces.
	var strip := _board(["babcb"], [[3, 1], [5, 1], [7, 1]])
	var own := Board.with(strip, Board.bare(strip), 1, _sq(0, 0))
	expect(Board.left(strip, own) == 0 and _symmetric(strip, own) and Board.loose(strip, own, 1).size() == 2, "a strip covered by a paper in pieces")
	expect(not Board.is_done(strip, own), "is not done: every paper must be in one piece")
	var open := _board(["aabb", "aabb"], [[2, 2], [6, 2]])
	expect(Board.is_done(open, Board.bare(open)), "two pins on corners cover a board of 4 by 2 by themselves")


func searching() -> void:
	var b := _three()
	var found := Board.solve(b, 5)
	expect(found.size() == 1 and found[0] == b["answer"], "the small board has one answer (%d)" % found.size())
	expect(Board.solve(_board(["babcb"], [[3, 1], [5, 1], [7, 1]]), 5).is_empty(), "a board whose only cover is in pieces has none")
	expect(Board.solve(_board(["aab"], [[1, 1], [5, 1]]), 5).is_empty(), "a board with a square no pin reaches has none")
	var rows := _board(["aaa", "bbb", "ccc"], [[3, 1], [3, 3], [3, 5]])
	var ways := Board.solve(rows, 9)
	expect(ways.size() == 2 and ways[0] != ways[1] and ways.has(rows["answer"]), "three rows, or a cross round the middle pin: two ways are both found (%d)" % ways.size())
	for way in ways:
		expect(Board.is_done(rows, way), "every way found covers the board")
	expect(Board.solve(rows, 1).size() == 1 and Board.solve(rows, 2).size() == 2, "the search stops at its limit")
	var one := _board(["aaa", "aaa", "aaa"], [[3, 3]])
	found = Board.solve(one, 5)
	expect(found.size() == 1 and found[0] == one["answer"], "one pin, one paper")
	expect(Board.solve(_board(["aabb", "aabb"], [[2, 2], [6, 2]]), 5).size() == 1, "a board its pins cover has that one answer")


# The 180 boards.
func well_formed() -> void:
	expect(Boards.count() == 180 and Boards.EACH == 30 and Boards.PARTS.size() == 6 and SIZES.size() == 6, "180 boards, six parts of thirty (%d)" % Boards.count())
	expect(Boards.part_of(0) == 0 and Boards.part_of(29) == 0 and Boards.part_of(30) == 1 and Boards.part_of(179) == 5, "part_of: thirty to a part")
	expect(Boards.number(0) == 1 and Boards.number(29) == 30 and Boards.number(30) == 1 and Boards.number(179) == 30, "number: 1 to 30 in each part")
	var raw: Array = JSON.parse_string(FileAccess.get_file_as_string(Boards.PATH))
	expect(raw.size() == Boards.count(), "boards.json holds them all")
	for i in Boards.count():
		var b: Dictionary = Boards.all()[i]
		var want: Vector2i = SIZES[Boards.part_of(i)]
		var n: int = b["pins"].size()
		expect(b["w"] is int and b["h"] is int and Vector2i(b["w"], b["h"]) == want, "board %d is %d by %d (%s by %s)" % [i, want.x, want.y, str(b["w"]), str(b["h"])])
		expect(b["w"] <= Board.MOST and b["h"] <= Board.MOST, "board %d is no larger than a board may be" % i)
		expect(n >= 1 and n <= 26, "board %d has pins, and a letter for each (%d)" % [i, n])
		var rows: Array = raw[i]["answer"]
		expect(rows.size() == b["h"] and rows.all(func(row: String) -> bool: return row.length() == b["w"]), "board %d has full rows" % i)
		var letters := "".join(rows)
		var used := {}
		for k in letters.length():
			used[letters.unicode_at(k) - 97] = true
			expect(letters.unicode_at(k) >= 97 and letters.unicode_at(k) < 97 + n, "board %d: every letter names a pin" % i)
		expect(used.size() == n, "board %d: every pin has paper (%d of %d)" % [i, used.size(), n])
		expect(raw[i]["pins"].size() == n and raw[i]["pins"].all(func(p: Array) -> bool: return p.size() == 2 and float(p[0]) == floorf(p[0]) and float(p[1]) == floorf(p[1])), "board %d: pins stand at whole half squares" % i)
		var squares := 0
		for k in n:
			var p: Vector2i = b["pins"][k]
			expect(p.x >= 1 and p.x <= 2 * b["w"] - 1 and p.y >= 1 and p.y <= 2 * b["h"] - 1, "board %d: pin %d stands on the board %s" % [i, k, str(p)])
			if k > 0:
				var q: Vector2i = b["pins"][k - 1]
				expect(q.y < p.y or (q.y == p.y and q.x < p.x), "board %d: pins in order from the top, none twice (%s then %s)" % [i, str(q), str(p)])
			squares += Board.under(p).size()
			expect(Board.under(p).all(func(sq: Vector2i) -> bool: return Board.inside(b, sq) and b["home"].get(sq) == k), "board %d: the squares under pin %d are its own" % [i, k])
		expect(b["home"].size() == squares, "board %d: no square lies under two pins" % i)
		expect(b["answer"].size() == b["w"] * b["h"], "board %d: the answer names every square" % i)
		expect(b["tint"].size() == n, "board %d: a paper for every pin" % i)


func answers() -> void:
	for i in Boards.count():
		var b: Dictionary = Boards.all()[i]
		var right: Dictionary = b["answer"]
		var bare := Board.bare(b)
		expect(Board.is_done(b, right), "board %d is covered by its answer" % i)
		expect(_symmetric(b, right) and Board.all_loose(b, right).is_empty() and Board.left(b, right) == 0, "board %d: every paper the same after a half turn and in one piece" % i)
		expect(_home_kept(b, right), "board %d: every pin lies under its own paper" % i)
		expect(not Board.is_done(b, bare) and Board.left(b, bare) >= 2, "board %d is not done at the start (%d left)" % [i, Board.left(b, bare)])
		expect(Board.clean(b, right) == right, "board %d: the answer is what a save may hold" % i)
		expect(Board.advice(b, right).is_empty() and not Board.advice(b, bare).is_empty(), "board %d: the hint has something to say until all is right" % i)
		var laid := bare
		for sq in right:
			var pin: int = right[sq]
			expect(Board.refusal(b, pin, sq) == "", "board %d: %s is not refused to its pin" % [i, str(sq)])
			expect(Board.reach(b, bare, sq).has(pin), "board %d: %s is reached by its pin" % [i, str(sq)])
			laid = Board.with(b, laid, pin, sq)
			if not b["home"].has(sq):
				var less := Board.without(b, right, sq)
				expect(less.size() == right.size() - 2 and not Board.is_done(b, less), "board %d needs the paper at %s" % [i, str(sq)])
		expect(laid == right, "board %d: laid square by square, the answer lies there" % i)
		# A square given to another pin that has room for it never leaves the board done.
		var turned := 0
		for sq in right:
			for pin in Board.reach(b, bare, sq):
				if pin != right[sq] and turned < 12:
					turned += 1
					expect(not Board.is_done(b, Board.with(b, right, pin, sq)), "board %d: %s on pin %d is not an answer" % [i, str(sq), pin])


## Written apart from the tool that made the boards: the search in board.gd finds the stored answer and no other.
func one_answer() -> void:
	var began := Time.get_ticks_msec()
	var slowest := 0
	var which := -1
	for i in Boards.count():
		var b: Dictionary = Boards.all()[i]
		var t := Time.get_ticks_msec()
		var all := Board.solve(b, 2)
		expect(all.size() == 1 and all[0] == b["answer"], "board %d has one answer, the stored one (%d found)" % [i, all.size()])
		if Time.get_ticks_msec() - t > slowest:
			slowest = Time.get_ticks_msec() - t
			which = i
	var took := Time.get_ticks_msec() - began
	print("boards searched again: %d in %d ms (slowest: board %d, %d ms)" % [Boards.count(), took, which, slowest])
	expect(took < 60000, "the search is quick enough to run on every board (%d ms)" % took)


## The first ten boards of every size need one rule only: lay a square when a single pin has room for it and its
## twin. No thought about papers in one piece, no trying out.
func first_ten() -> void:
	var not_so: Array = []
	for part in Boards.PARTS.size():
		for k in 10:
			var i := part * Boards.EACH + k
			var b: Dictionary = Boards.all()[i]
			var own := Board.bare(b)
			var moved := true
			while moved:
				moved = false
				for sq in b["answer"]:
					if not own.has(sq):
						var pins := Board.reach(b, own, sq)
						if pins.size() == 1:
							own = Board.with(b, own, pins[0], sq)
							moved = true
			var done: bool = Board.is_done(b, own) and own == b["answer"]
			if not done:
				not_so.append("%d (%d left)" % [i, Board.left(b, own)])
			expect(done, "board %d, one of the first ten of its size, is finished by the squares that only one pin has room for (%d left)" % [i, Board.left(b, own)])
	print("first ten of each size not finished by the one-pin rule: %s" % (", ".join(not_so) if not not_so.is_empty() else "none"))


## A board begins mostly bare: at least 45 of 100 squares are not under a pin.
func room_to_play() -> void:
	var least := 1.0
	var which := -1
	var under_half := 0
	for i in Boards.count():
		var b: Dictionary = Boards.all()[i]
		var bare := float(Board.left(b, Board.bare(b))) / float(b["w"] * b["h"])
		if bare < least:
			least = bare
			which = i
		under_half += int(bare < 0.5)
		expect(bare >= 0.45, "board %d: %d of 100 squares are bare at the start, need 45" % [i, int(bare * 100.0)])
	print("bare squares at the start: at least %.1f %% (board %d); %d boards under 50 %%" % [least * 100.0, which, under_half])


## A board and its turned and mirrored copies share one name. A board is its size and its pins.
func _name(b: Dictionary) -> String:
	var best := ""
	for t in 8:
		var size := Vector2i(b["w"], b["h"])
		var out: Array = []
		for pin in b["pins"]:
			var p: Vector2i = pin
			if t & 2:
				p.x = 2 * b["w"] - p.x
			if t & 4:
				p.y = 2 * b["h"] - p.y
			if t & 1:
				p = Vector2i(p.y, p.x)
			out.append("%02d,%02d" % [p.x, p.y])
		if t & 1:
			size = Vector2i(size.y, size.x)
		out.sort()
		var text := "%dx%d " % [size.x, size.y] + " ".join(out)
		if best == "" or text < best:
			best = text
	return best


func no_twins() -> void:
	var a := _board(["aab", "aab"], [[2, 2], [5, 2]])
	var mirrored := _board(["abb", "abb"], [[1, 2], [4, 2]])
	var turned := _board(["aa", "aa", "bb"], [[2, 2], [2, 5]])
	var other := _board(["aab", "aab"], [[2, 2], [5, 1]])
	expect(_name(a) == _name(mirrored) and _name(a) == _name(turned) and _name(a) != _name(other), "a board is known again when it is turned or mirrored")
	var seen := {}
	var plain := {}
	for i in Boards.count():
		var b: Dictionary = Boards.all()[i]
		var n := _name(b)
		expect(not seen.has(n), "board %d is board %s again, turned or mirrored" % [i, str(seen.get(n))])
		seen[n] = i
		var same := "%dx%d %s" % [b["w"], b["h"], str(b["pins"])]
		expect(not plain.has(same), "board %d is board %s again" % [i, str(plain.get(same))])
		plain[same] = i
	expect(seen.size() == Boards.count(), "%d boards, each its own (%d)" % [Boards.count(), seen.size()])


## Papers that touch along a side in the answer are of different colours; six colours are enough for that.
func tints() -> void:
	var same := 0
	var boards_with := 0
	var most := 0
	for i in Boards.count():
		var b: Dictionary = Boards.all()[i]
		var here := {}
		expect(b["tint"].all(func(t: int) -> bool: return t >= 0 and t < Board.PAPERS), "board %d: every paper is one of the six" % i)
		for sq in b["answer"]:
			for d in [Vector2i(1, 0), Vector2i(0, 1)]:
				var p: int = b["answer"][sq]
				var q: int = b["answer"].get(sq + d, p)
				if p != q and b["tint"][p] == b["tint"][q]:
					here[[mini(p, q), maxi(p, q)]] = true
		same += here.size()
		boards_with += int(not here.is_empty())
		var used := {}
		for t in b["tint"]:
			used[t] = true
		most = maxi(most, used.size())
		expect(here.is_empty(), "board %d: papers that touch differ (pins %s share a colour)" % [i, str(here.keys())])
	print("touching papers of one colour: %d pairs on %d boards; at most %d colours on a board" % [same, boards_with, most])
	expect(Board.PAPERS == 6 and most <= 6, "six papers to tell apart")


## From any mess the hint leads to the answer, one true step at a time.
func advice() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var kinds := {"take": 0, "only": 0, "beside": 0, "first": 0}
	for i in Boards.count():
		var b: Dictionary = Boards.all()[i]
		var right: Dictionary = b["answer"]
		var now := Board.bare(b)
		for _k in rng.randi_range(0, 30):
			var at := _sq(rng.randi_range(0, b["w"] - 1), rng.randi_range(0, b["h"] - 1))
			var pins := Board.reach(b, Board.bare(b), at)
			now = Board.with(b, now, pins[rng.randi_range(0, pins.size() - 1)], at)
		var steps := 0
		var most: int = b["w"] * b["h"] * 2
		while not Board.is_done(b, now) and steps < most:
			var a := Board.advice(b, now)
			steps += 1
			var at: Vector2i = a["at"]
			if a["do"] == "take":
				kinds["take"] += 1
				expect(now.get(at, -1) == a["pin"] and right[at] != a["pin"] and not b["home"].has(at), "board %d: what the hint takes lies on the wrong paper" % i)
				now = Board.without(b, now, at)
				expect(not now.has(at), "board %d: and it goes" % i)
			else:
				expect(a["do"] == "put" and not now.has(at) and a["pin"] == right[at], "board %d: what the hint lays is bare and goes to its own pin" % i)
				expect(now.keys().all(func(sq: Vector2i) -> bool: return now[sq] == right[sq]), "board %d: the hint lays nothing while a square is on the wrong paper" % i)
				expect(a["only"] == (Board.reach(b, now, at) == [a["pin"]]), "board %d: 'only' is true when it says so" % i)
				var touches: bool = Board.STEP.any(func(d: Vector2i) -> bool: return now.get(at + d, -1) == a["pin"])
				# The square touches paper that hangs on its own pin; among such squares one left to a single pin
				# comes first.
				var stray := Board.all_loose(b, now)
				var hangs := func(sq: Vector2i, pin: int) -> bool:
					return Board.STEP.any(func(d: Vector2i) -> bool: return now.get(sq + d, -1) == pin and not stray.has(sq + d))
				expect(hangs.call(at, a["pin"]), "board %d: the hint lays %s beside paper that hangs on its pin" % [i, str(at)])
				if not a["only"]:
					var forced := 0
					for sq in right:
						if not now.has(sq) and hangs.call(sq, right[sq]):
							forced += int(Board.reach(b, now, sq) == [right[sq]])
					expect(forced == 0, "board %d: a square left to one pin comes before one that two can have" % i)
				var loose_before := stray.size()
				kinds["only" if a["only"] else "beside" if touches else "first"] += 1
				var size := now.size()
				now = Board.with(b, now, a["pin"], at)
				expect(now.size() == size + 2 and now[at] == a["pin"], "board %d: the square and its twin are laid, nothing is taken" % i)
				expect(Board.all_loose(b, now).size() <= loose_before and Board.loose(b, now, a["pin"]).size() <= Board.all_loose(b, now).size(), "board %d: the hint never lays a loose piece" % i)
				expect(not Board.all_loose(b, now).has(at) and not Board.all_loose(b, now).has(Board.twin(b, a["pin"], at)), "board %d: what the hint lays hangs on its pin" % i)
			expect(_symmetric(b, now) and _home_kept(b, now), "board %d: every paper stays the same after a half turn" % i)
		expect(Board.is_done(b, now) and now == right and Board.advice(b, now).is_empty(), "board %d: the hint leads to the answer in %d steps" % [i, steps])
	print("the hint said: %s" % str(kinds))
	expect(kinds["first"] == 0, "the hint always finds a square beside paper that hangs on its pin (%d times not)" % kinds["first"])
	# From a bare board, by the hint alone, no piece ever comes away.
	for i in Boards.count():
		var b: Dictionary = Boards.all()[i]
		var now := Board.bare(b)
		var steps := 0
		while not Board.is_done(b, now) and steps < b["w"] * b["h"]:
			var a := Board.advice(b, now)
			now = Board.with(b, now, a["pin"], a["at"])
			steps += 1
			expect(a["do"] == "put" and Board.all_loose(b, now).is_empty(), "board %d: by the hint alone nothing ever comes away (step %d)" % [i, steps])
		expect(now == b["answer"], "board %d: the hint alone covers the board" % i)
	expect(kinds["take"] > 100 and kinds["only"] > 500, "the hint took wrong squares and laid forced ones")
