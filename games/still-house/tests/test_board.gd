extends SceneTree
## The rules (scripts/board.gd) and all 180 boards (data/boards.json). On small boards made by hand: where a screen
## is refused, putting and taking, winds, floor that is shut in, rooms over their number, rooms that hold it, what may
## be read from a save, the squares the game shows as open, the end, the search, the hint's reasons and what the hint
## names first. On the 180 boards: thirty of each of six sizes in order, rooms that are rectangles and tile the board,
## an answer that keeps every rule and, searched again here, is the only one; no board comes twice, also not turned or
## mirrored, and no two boards of a size have answers that look alike when turned or mirrored; every board has enough
## rooms and screens; the first ten of each size fall to the hint's first pass alone ("room" and "wind", never "ahead"
## or "answer"); every reason the hint gives is true from what the player can see (counted again here from the
## screens, the marks and the game's dots), "ahead" comes only when that gives nothing, and the hint leads from a bare
## board and from any mess to the answer. Prints how many hint steps are room / wind / ahead / answer, and
## checks=N failures=M.

const Board = preload("res://scripts/board.gd")
const Boards = preload("res://scripts/boards.gd")

const SIZES := [Vector2i(5, 5), Vector2i(6, 6), Vector2i(6, 7), Vector2i(7, 7), Vector2i(7, 8), Vector2i(7, 9)]
const S := Board.SCREEN
const M := Board.MARK

var checks := 0
var failures := 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures < 30:
			print("FAIL: ", what)


func _initialize() -> void:
	refusals()
	putting()
	winds()
	shut_in()
	numbers()
	cleaning()
	plain_floor()
	the_end()
	searching()
	small_reasons()
	small_advice()
	well_formed()
	answers()
	one_answer()
	no_twins()
	no_twin_answers()
	rich_enough()
	first_ten()
	advice_alone()
	advice_from_a_mess()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


## A board made by hand: rooms as [x, y, w, h, n], the answer as rows of "." and "#".
func _board(rooms: Array, rows: Array) -> Dictionary:
	return Boards.whole({"w": rows[0].length(), "h": rows.size(), "rooms": rooms, "answer": rows})


func _sq(x: int, y: int) -> Vector2i:
	return Vector2i(x, y)


## The answer as the player would have it: a screen on each of its squares.
func _right(b: Dictionary) -> Dictionary:
	var own := {}
	for sq in b["answer"]:
		own[sq] = S
	return own


## Three by two. Room 0 is the square top left and holds 1; under it room 1; then two rooms of a column each.
##   # . .      The only answer: a screen top left (its room's number) and one bottom right (or the wind
##   . . #      runs along the lower row through three rooms).
func _small() -> Dictionary:
	return _board([[0, 0, 1, 1, 1], [0, 1, 1, 1, -1], [1, 0, 1, 2, -1], [2, 0, 1, 2, -1]], ["#..", "..#"])


## Three by three, one room of all nine squares that holds 2, and one without a number in `open`.
func _hall(n: int = 2) -> Dictionary:
	return _board([[0, 0, 3, 3, n]], ["#..", "...", "..#"])


## Five in a row: a room of two, a room of one, a room of two.
func _row() -> Dictionary:
	return _board([[0, 0, 2, 1, -1], [2, 0, 1, 1, -1], [3, 0, 2, 1, -1]], ["#...#"])


# ── the rules on small boards ───────────────────────────────────────────────
func refusals() -> void:
	var own := {_sq(1, 1): S}
	for d in Board.STEP:
		expect(Board.refusal(own, _sq(1, 1) + d) == "beside", "no screen beside a screen (%s)" % str(d))
	for c in [_sq(0, 0), _sq(2, 0), _sq(0, 2), _sq(2, 2)]:
		expect(Board.refusal(own, c) == "", "corner to corner is allowed %s" % str(c))
	expect(Board.refusal(own, _sq(3, 1)) == "" and Board.refusal({}, _sq(0, 0)) == "", "two squares away, or on an empty board, nothing is refused")
	expect(Board.refusal({_sq(1, 1): M}, _sq(1, 0)) == "", "a mark refuses nothing")
	expect(Board.refusal(own, _sq(1, 1)) == "", "the square of the screen itself is not beside a screen")
	expect(Board.is_screen(own, _sq(1, 1)) and not Board.is_screen(own, _sq(0, 0)) and not Board.is_screen({_sq(0, 0): M}, _sq(0, 0)), "is_screen knows a screen from a mark and from nothing")


func putting() -> void:
	var b := _hall()
	var none := {}
	var one := Board.with(b, none, _sq(1, 1), S)
	expect(one == {_sq(1, 1): S} and none.is_empty(), "with() stands a screen and leaves what it was given alone")
	expect(Board.with(b, one, _sq(1, 0), S) == one and Board.with(b, one, _sq(0, 1), S) == one, "a screen beside a screen is not stood")
	expect(Board.with(b, one, _sq(0, 0), S) == {_sq(1, 1): S, _sq(0, 0): S}, "corner to corner it is")
	expect(Board.with(b, one, _sq(1, 0), M) == {_sq(1, 1): S, _sq(1, 0): M}, "a mark may lie beside a screen")
	expect(Board.with(b, one, _sq(1, 1), M) == {_sq(1, 1): M}, "a mark takes the place of a screen")
	expect(Board.with(b, {_sq(1, 0): M}, _sq(1, 0), S) == {_sq(1, 0): S}, "and a screen the place of a mark")
	expect(Board.with(b, {_sq(1, 1): S, _sq(1, 0): M}, _sq(1, 0), S) == {_sq(1, 1): S, _sq(1, 0): M}, "but not beside a screen")
	expect(Board.with(b, one, _sq(1, 1), 0).is_empty() and Board.with(b, {_sq(0, 0): M}, _sq(0, 0), 0).is_empty(), "0 takes away a screen or a mark")
	expect(Board.with(b, one, _sq(2, 2), 0) == one and Board.with(b, one, _sq(1, 1), S) == one, "nothing changes where nothing would")
	for off in [_sq(-1, 0), _sq(0, -1), _sq(3, 0), _sq(0, 3)]:
		expect(Board.with(b, none, off, S).is_empty() and Board.with(b, none, off, M).is_empty() and not Board.inside(b, off), "nothing is put off the board %s" % str(off))
	expect(Board.inside(b, _sq(0, 0)) and Board.inside(b, _sq(2, 2)), "the corners are on the board")
	expect(Board.screens({_sq(0, 0): S, _sq(2, 2): S, _sq(1, 1): M}) == 2 and Board.screens({}) == 0, "screens() counts screens, not marks")
	expect(Board.squares_of(b, 0).size() == 9 and Board.squares_of(_small(), 2) == [_sq(1, 0), _sq(1, 1)], "squares_of gives a room's squares")


func winds() -> void:
	var b := _row()
	var all: Array = [_sq(0, 0), _sq(1, 0), _sq(2, 0), _sq(3, 0), _sq(4, 0)]
	expect(Board.rooms_along(b, all) == 3 and Board.rooms_along(b, [_sq(0, 0), _sq(1, 0)]) == 1 and Board.rooms_along(b, []) == 0, "rooms_along counts the rooms a line passes")
	expect(Board.winds(b, {}) == [all], "open floor in a line through three rooms is a wind, as long as it goes")
	expect(Board.winds(b, {_sq(2, 0): M}) == [all], "a mark does not stop it")
	expect(Board.winds(b, {_sq(2, 0): S}).is_empty(), "a screen in its way does")
	expect(Board.winds(b, {_sq(0, 0): S}) == [[_sq(1, 0), _sq(2, 0), _sq(3, 0), _sq(4, 0)]], "a screen at its end shortens it: still three rooms")
	expect(Board.winds(b, {_sq(1, 0): S}).is_empty() and Board.winds(b, {_sq(3, 0): S}).is_empty(), "two rooms in a line are no wind")
	expect(Board.winds(b, {_sq(0, 0): S, _sq(4, 0): S}) == [[_sq(1, 0), _sq(2, 0), _sq(3, 0)]], "three squares, three rooms")
	# Down the board as well, and more than one at a time.
	var tall := _board([[0, 0, 2, 1, -1], [0, 1, 2, 1, -1], [0, 2, 2, 1, -1]], ["..", "#.", ".#"])
	var found := Board.winds(tall, {})
	expect(found.size() == 2 and found.has([_sq(0, 0), _sq(0, 1), _sq(0, 2)]) and found.has([_sq(1, 0), _sq(1, 1), _sq(1, 2)]), "winds run down the board too, each column its own (%d)" % found.size())
	expect(Board.winds(tall, {_sq(0, 1): S}) == [[_sq(1, 0), _sq(1, 1), _sq(1, 2)]], "a screen stops the one it stands in")
	expect(Board.winds(_hall(), {}).is_empty(), "inside one room there is no wind")
	for line in found:
		expect(Board.rooms_along(tall, line) >= 3, "every wind passes three rooms")


func shut_in() -> void:
	var b := _hall(-1)
	expect(Board.pieces(b, {}).size() == 1 and Board.pieces(b, {})[0].size() == 9 and Board.shut(b, {}).is_empty(), "an empty floor is one piece")
	var corner := {_sq(1, 0): S, _sq(0, 1): S}
	var p := Board.pieces(b, corner)
	expect(p.size() == 2 and p[0].size() == 6 and p[1] == {_sq(0, 0): true}, "two screens cut off a corner; the largest piece comes first")
	expect(Board.shut(b, corner) == {_sq(0, 0): true}, "the corner is shut in")
	expect(Board.shut(b, {_sq(1, 0): S, _sq(0, 1): M}).is_empty(), "a mark shuts nothing in")
	var cross := {_sq(1, 0): S, _sq(0, 1): S, _sq(2, 1): S, _sq(1, 2): S}
	expect(Board.pieces(b, cross).size() == 5 and Board.shut(b, cross).size() == 4, "four screens round the middle: five pieces, four squares shut in")
	var wall := _board([[0, 0, 3, 1, -1]], ["..."])
	expect(Board.shut(wall, {_sq(1, 0): S}).size() == 1, "a screen across a passage shuts in one side")
	var full := {_sq(0, 0): S}
	expect(Board.pieces(_board([[0, 0, 1, 1, -1]], ["#"]), full).is_empty(), "no floor, no pieces")


func numbers() -> void:
	var b := _board([[0, 0, 2, 2, 1], [2, 0, 1, 2, -1], [0, 2, 3, 1, 0]], ["#..", "..#", "..."])
	expect(Board.over(b, {}).is_empty() and not Board.met(b, {}, 0) and Board.met(b, {}, 1) and Board.met(b, {}, 2), "empty: the room of 1 is short, the room of 0 and the room without a number are met")
	var one := {_sq(0, 0): S}
	expect(Board.met(b, one, 0) and Board.over(b, one).is_empty() and Board.screens_in(b, one, 0) == 1, "one screen in the room of 1: met")
	var two := {_sq(0, 0): S, _sq(1, 1): S}
	expect(not Board.met(b, two, 0) and Board.over(b, two) == [0] and Board.screens_in(b, two, 0) == 2, "two: over")
	expect(Board.met(b, {_sq(0, 0): M}, 0) == false and Board.screens_in(b, {_sq(0, 0): M}, 0) == 0, "a mark is not a screen")
	var zero := {_sq(1, 2): S}
	expect(Board.over(b, zero) == [2] and not Board.met(b, zero, 2), "a screen in a room of 0 is one too many")
	expect(Board.over(b, {_sq(2, 0): S}).is_empty() and Board.met(b, {_sq(2, 0): S}, 1), "a room without a number is never over")
	expect(Board.over(b, {_sq(0, 0): S, _sq(1, 1): S, _sq(1, 2): M, _sq(0, 2): S}) == [0, 2], "every room over its number is named")


func cleaning() -> void:
	var b := _hall()
	expect(Board.clean(b, {}).is_empty(), "nothing stays nothing")
	var good := {_sq(0, 0): S, _sq(1, 1): S, _sq(1, 0): M, _sq(2, 2): M}
	expect(Board.clean(b, good) == good, "screens apart and marks stay")
	expect(Board.clean(b, {_sq(0, 0): S, _sq(1, 0): S}) == {_sq(0, 0): S}, "of two screens side by side the first stays")
	expect(Board.clean(b, {_sq(1, 1): S, _sq(1, 0): S, _sq(0, 1): S, _sq(2, 1): S, _sq(1, 2): S}) == {_sq(1, 0): S, _sq(0, 1): S, _sq(2, 1): S, _sq(1, 2): S}, "read row by row: what stands beside an earlier screen goes")
	expect(Board.clean(b, {_sq(5, 5): S, _sq(-1, 0): M, _sq(0, 0): M}) == {_sq(0, 0): M}, "what lies off the board goes")
	expect(Board.clean(b, {_sq(0, 0): 3, _sq(1, 1): 0, _sq(2, 2): -1, _sq(2, 0): S}) == {_sq(2, 0): S}, "what is neither a screen nor a mark goes")
	var cleaned := Board.clean(b, {_sq(0, 0): S, _sq(0, 1): S, _sq(0, 2): S})
	expect(cleaned == {_sq(0, 0): S, _sq(0, 2): S}, "a third screen stays when the second has gone")
	for sq in cleaned:
		expect(Board.refusal(cleaned, sq) == "", "after cleaning no two screens stand side by side")


func plain_floor() -> void:
	var b := _board([[0, 0, 2, 2, 1], [2, 0, 1, 2, -1], [0, 2, 3, 1, 0]], ["#..", "..#", "..."])
	expect(Board.plain_floor(b, {}) == {_sq(0, 2): true, _sq(1, 2): true, _sq(2, 2): true}, "empty: only the room of 0, which holds its number, is shown as open")
	var one := Board.plain_floor(b, {_sq(0, 0): S})
	expect(one.has(_sq(1, 0)) and one.has(_sq(0, 1)) and one.has(_sq(1, 1)) and not one.has(_sq(0, 0)), "a room that holds its number: the rest of it is open, the screen is not")
	expect(not one.has(_sq(2, 0)) and not one.has(_sq(2, 1)), "a room without a number shows nothing by itself")
	var beside := Board.plain_floor(b, {_sq(2, 0): S})
	expect(beside.has(_sq(1, 0)) and beside.has(_sq(2, 1)) and not beside.has(_sq(0, 0)) and not beside.has(_sq(2, 0)), "the squares beside a screen are open")
	expect(beside.keys().all(func(sq: Vector2i) -> bool: return Board.inside(b, sq)), "never a square off the board")
	expect(Board.plain_floor(b, {_sq(2, 0): M}) == Board.plain_floor(b, {}), "a mark shows nothing more")
	var over := Board.plain_floor(b, {_sq(0, 0): S, _sq(1, 1): S})
	expect(over.has(_sq(1, 0)) and over.has(_sq(0, 1)) and not over.has(_sq(0, 0)) and not over.has(_sq(1, 1)), "a room over its number: only what lies beside its screens")
	var none := _hall(-1)
	expect(Board.plain_floor(none, {}).is_empty(), "no number, no screen: nothing is shown")


func the_end() -> void:
	var b := _small()
	var right := _right(b)
	expect(right == {_sq(0, 0): S, _sq(2, 1): S} and Board.is_done(b, right) and not Board.is_done(b, {}), "done with the answer, not before")
	expect(not Board.is_done(b, {_sq(0, 0): S}), "not done while a wind is left")
	expect(not Board.is_done(b, {_sq(0, 0): S, _sq(1, 1): S}), "not done with floor shut in")
	expect(not Board.is_done(b, {_sq(2, 0): S, _sq(0, 1): S}), "not done while a room is short of its number")
	var marked := right.duplicate()
	marked[_sq(1, 0)] = M
	marked[_sq(1, 1)] = M
	expect(Board.is_done(b, marked), "marks on open floor do not matter")
	var h := _hall(1)
	expect(Board.is_done(h, {_sq(1, 1): S}) and not Board.is_done(h, {_sq(0, 0): S, _sq(2, 2): S}) and not Board.is_done(h, {}), "a room holds exactly its number: not more, not fewer")
	expect(not Board.is_done(_hall(-1), {_sq(0, 0): S, _sq(1, 0): S}), "two screens side by side are never an answer")
	expect(Board.is_done(_hall(-1), {}), "a hall without a number is still with nothing in it")


func searching() -> void:
	var b := _small()
	var found := Board.solve(b, 5)
	expect(found.size() == 1 and found[0] == _right(b), "the small board has one answer (%d)" % found.size())
	# Without the number top left the board can be turned round: two answers.
	var loose := _board([[0, 0, 1, 1, -1], [0, 1, 1, 1, -1], [1, 0, 1, 2, -1], [2, 0, 1, 2, -1]], ["#..", "..#"])
	var ways := Board.solve(loose, 9)
	expect(ways.size() >= 2 and ways.has(_right(loose)), "without its number it has more than one (%d)" % ways.size())
	for k in ways.size():
		expect(Board.is_done(loose, ways[k]), "every way found keeps every rule")
		for j in k:
			expect(ways[j] != ways[k], "and no way is found twice")
	expect(Board.solve(loose, 1).size() == 1 and Board.solve(loose, 2).size() == 2, "the search stops at its limit")
	expect(Board.solve(_board([[0, 0, 2, 1, 2]], ["##"]), 5).is_empty(), "a room that asks for two screens side by side has no answer")
	expect(Board.solve(_board([[0, 0, 1, 1, -1], [1, 0, 1, 1, 0], [2, 0, 1, 1, 0], [3, 0, 1, 1, 0], [4, 0, 1, 1, -1]], ["....."]), 5).is_empty(), "a wind that no screen may stop: no answer")
	var hall := Board.solve(_hall(0), 5)
	expect(hall == [{}], "a hall of 0 has the empty answer and no other")
	# Every way to stand screens in a hall of 2 by 2 without a number: none, or one, or two corner to corner
	# would shut nothing in... but two corner to corner cut a 2 by 2 floor in two.
	var four := Board.solve(_board([[0, 0, 2, 2, -1]], ["..", ".."]), 20)
	expect(four.size() == 5, "a room of four without a number: empty, or one screen on any square (%d)" % four.size())


func small_reasons() -> void:
	var b := _small()
	var first := Board.reason(b, {})
	expect(first == {"at": _sq(0, 0), "why": "room", "room": 0}, "first the room whose number leaves no choice (%s)" % str(first))
	# The middle of the lower row shows no dot, so the wind along that row is not plain to see: a step ahead.
	var second := Board.reason(b, {_sq(0, 0): S})
	expect(second == {"at": _sq(2, 1), "why": "ahead", "line": [_sq(0, 1), _sq(1, 1), _sq(2, 1)]}, "then, a step ahead, the square where only a screen stops the wind (%s)" % str(second))
	expect(Board.reason(b, _right(b)).is_empty(), "nothing is left to reason when the answer stands")
	var marked := Board.reason(b, {_sq(0, 0): S, _sq(1, 1): M})
	expect(marked == {"at": _sq(2, 1), "why": "wind", "line": [_sq(0, 1), _sq(1, 1), _sq(2, 1)]}, "with the player's mark on that square the wind is plain to see (%s)" % str(marked))
	# Plain from the start: a row of three rooms, the two at the ends full with 0.
	var plain := _board([[0, 0, 1, 1, 0], [1, 0, 1, 1, -1], [2, 0, 1, 1, 0], [0, 1, 3, 1, -1]], [".#.", "..."])
	var seen := Board.reason(plain, {})
	expect(seen == {"at": _sq(1, 0), "why": "wind", "line": [_sq(0, 0), _sq(1, 0), _sq(2, 0)]}, "floor in full rooms is open for all to see: the wind between them (%s)" % str(seen))
	# A room of three in a row that holds 2: both ends, whatever else.
	var ends := _board([[0, 0, 3, 1, 2], [0, 1, 3, 1, -1]], ["#.#", "..."])
	var r := Board.reason(ends, {})
	expect(r.get("why") == "room" and r.get("room") == 0 and r.get("at") == _sq(0, 0), "two screens in a row of three: the ends (%s)" % str(r))
	r = Board.reason(ends, {_sq(0, 0): S})
	expect(r.get("why") == "room" and r.get("at") == _sq(2, 0), "and then the other end (%s)" % str(r))
	# Nothing follows from the simple rules on a hall without a number.
	expect(Board.reason(_hall(-1), {}).is_empty(), "no number and no wind: the simple rules give nothing")


func small_advice() -> void:
	var b := _small()
	expect(Board.advice(b, {}) == {"do": "put", "at": _sq(0, 0), "why": "room", "room": 0}, "on an empty board: the first screen, with its reason")
	expect(Board.advice(b, _right(b)).is_empty(), "nothing to say when all is right")
	var a := Board.advice(b, {_sq(1, 0): S})
	expect(a == {"do": "take", "at": _sq(1, 0), "why": "take"}, "a screen in the wrong place is named first (%s)" % str(a))
	a = Board.advice(b, {_sq(2, 1): M})
	expect(a == {"do": "take", "at": _sq(2, 1), "why": "unmark"}, "so is a mark where a screen belongs (%s)" % str(a))
	a = Board.advice(b, {_sq(0, 0): S, _sq(1, 1): S})
	expect(a == {"do": "take", "at": _sq(1, 1), "why": "take"}, "a wrong screen comes before the next right one (%s)" % str(a))
	a = Board.advice(b, {_sq(0, 0): M, _sq(2, 0): S})
	expect(a["do"] == "take" and a["at"] == _sq(0, 0) and a["why"] == "unmark", "of two things wrong, the first in reading order (%s)" % str(a))
	a = Board.advice(b, {_sq(1, 0): M, _sq(1, 1): M})
	expect(a["do"] == "put" and a["at"] == _sq(0, 0), "marks on open floor are left alone (%s)" % str(a))
	var marked := _right(b)
	marked[_sq(1, 0)] = M
	expect(Board.advice(b, marked).is_empty(), "also when the answer stands")
	# Where the simple rules give nothing, a screen of the answer without a reason.
	var hall := _hall(2)
	a = Board.advice(hall, {})
	expect(a == {"do": "put", "at": _sq(0, 0), "why": "answer"}, "no reason to be had: a screen of the answer, and it says so (%s)" % str(a))
	var own := {_sq(1, 0): S, _sq(2, 1): M, _sq(1, 1): M}
	var steps := 0
	while not Board.is_done(b, own) and steps < 20:
		a = Board.advice(b, own)
		own = Board.with(b, own, a["at"], S if a["do"] == "put" else 0)
		steps += 1
	expect(Board.is_done(b, own) and steps == 4, "the hint leads from a mess to the answer (%d steps)" % steps)


# ── the 180 boards ──────────────────────────────────────────────────────────
func well_formed() -> void:
	expect(Boards.count() == 180 and Boards.EACH == 30 and Boards.PARTS.size() == 6 and SIZES.size() == 6, "180 boards, six parts of thirty (%d)" % Boards.count())
	expect(Boards.PARTS == ["Cottages", "Lodges", "Farmhouses", "Inns", "Manors", "Halls"], "the six parts by name")
	expect(Boards.part_of(0) == 0 and Boards.part_of(29) == 0 and Boards.part_of(30) == 1 and Boards.part_of(179) == 5, "part_of: thirty to a part")
	expect(Boards.number(0) == 1 and Boards.number(29) == 30 and Boards.number(30) == 1 and Boards.number(179) == 30, "number: 1 to 30 in each part")
	var raw: Array = JSON.parse_string(FileAccess.get_file_as_string(Boards.PATH))
	expect(raw.size() == Boards.count(), "boards.json holds them all")
	for i in Boards.count():
		var b: Dictionary = Boards.all()[i]
		var want: Vector2i = SIZES[Boards.part_of(i)]
		expect(b["w"] is int and b["h"] is int and Vector2i(b["w"], b["h"]) == want, "board %d is %d by %d (%s by %s)" % [i, want.x, want.y, str(b["w"]), str(b["h"])])
		expect(b["w"] <= Board.MOST and b["h"] <= Board.MOST, "board %d is no larger than a board may be" % i)
		var rows: Array = raw[i]["answer"]
		expect(rows.size() == b["h"] and rows.all(func(row: String) -> bool: return row.length() == b["w"]), "board %d has full rows" % i)
		expect("".join(rows).replace(".", "").replace("#", "") == "", "board %d: the answer is written in . and # only" % i)
		expect("".join(rows).count("#") == b["answer"].size(), "board %d: every # is a screen of the answer" % i)
		expect(raw[i]["rooms"].size() == b["rooms"].size() and raw[i]["rooms"].all(func(r: Array) -> bool:
			return r.size() == 5 and r.all(func(v: Variant) -> bool: return (v is float or v is int) and float(v) == floorf(float(v)))), "board %d: every room is five whole numbers" % i)
		# Rooms are rectangles on the board, and every square lies in exactly one of them.
		var times := {}
		var area := 0
		for r in b["rooms"].size():
			var room: Dictionary = b["rooms"][r]
			var at: Rect2i = room["at"]
			expect(at.size.x >= 1 and at.size.y >= 1 and at.position.x >= 0 and at.position.y >= 0 and at.end.x <= b["w"] and at.end.y <= b["h"], "board %d: room %d is a rectangle on the board %s" % [i, r, str(at)])
			area += at.get_area()
			var most := 0  # screens a room has room for: every other square
			for sq in Board.squares_of(b, r):
				times[sq] = int(times.get(sq, 0)) + 1
				most += int((sq.x + sq.y) % 2 == (at.position.x + at.position.y) % 2)
			expect(room["n"] is int and room["n"] >= -1 and room["n"] <= most, "board %d: room %d asks for a number it has room for (%d of %d)" % [i, r, room["n"], most])
			expect(Board.squares_of(b, r).all(func(sq: Vector2i) -> bool: return b["room"].get(sq) == r), "board %d: room %d knows its squares" % [i, r])
		expect(area == b["w"] * b["h"] and times.size() == b["w"] * b["h"] and times.values().all(func(n: int) -> bool: return n == 1), "board %d: the rooms cover the board and none lies on another (%d squares)" % [i, area])
		expect(b["room"].size() == b["w"] * b["h"], "board %d: every square has its room" % i)
		expect(b["answer"].keys().all(func(sq: Vector2i) -> bool: return Board.inside(b, sq) and b["answer"][sq] == true), "board %d: the answer lies on the board" % i)
		expect(b["rooms"].any(func(room: Dictionary) -> bool: return room["n"] >= 0), "board %d has a number" % i)


func answers() -> void:
	for i in Boards.count():
		var b: Dictionary = Boards.all()[i]
		var right := _right(b)
		expect(Board.is_done(b, right), "board %d: its answer keeps every rule" % i)
		expect(right.keys().all(func(sq: Vector2i) -> bool: return Board.refusal(right, sq) == ""), "board %d: no two screens side by side" % i)
		expect(Board.pieces(b, right).size() == 1 and Board.shut(b, right).is_empty(), "board %d: the floor is in one piece" % i)
		expect(Board.winds(b, right).is_empty(), "board %d: no wind is left" % i)
		expect(Board.over(b, right).is_empty() and range(b["rooms"].size()).all(func(r: int) -> bool: return Board.met(b, right, r)), "board %d: every room holds its number" % i)
		expect(not Board.is_done(b, {}) and not Board.winds(b, {}).is_empty(), "board %d is not done at the start: there is wind" % i)
		expect(Board.clean(b, right) == right, "board %d: the answer is what a save may hold" % i)
		expect(Board.advice(b, right).is_empty() and not Board.advice(b, {}).is_empty(), "board %d: the hint has something to say until all is right" % i)
		var stood := {}
		for sq in right:
			expect(Board.refusal(stood, sq) == "", "board %d: %s can be stood" % [i, str(sq)])
			stood = Board.with(b, stood, sq, S)
			expect(not Board.is_done(b, Board.with(b, right, sq, 0)), "board %d needs the screen at %s" % [i, str(sq)])
		expect(stood == right, "board %d: stood screen by screen, the answer is there" % i)
		# One screen more is never an answer either.
		var more := 0
		for y in b["h"]:
			for x in b["w"]:
				if more < 8 and not right.has(_sq(x, y)) and Board.refusal(right, _sq(x, y)) == "":
					more += 1
					expect(not Board.is_done(b, Board.with(b, right, _sq(x, y), S)), "board %d: a screen more at %s is not an answer" % [i, str(_sq(x, y))])


## Written apart from the tool that made the boards: the search in board.gd finds the stored answer and no other.
func one_answer() -> void:
	var began := Time.get_ticks_msec()
	var slowest := 0
	var which := -1
	for i in Boards.count():
		var b: Dictionary = Boards.all()[i]
		var t := Time.get_ticks_msec()
		var all := Board.solve(b, 2)
		expect(all.size() == 1 and all[0] == _right(b), "board %d has one answer, the stored one (%d found)" % [i, all.size()])
		if Time.get_ticks_msec() - t > slowest:
			slowest = Time.get_ticks_msec() - t
			which = i
	var took := Time.get_ticks_msec() - began
	print("boards searched again: %d in %d ms (slowest: board %d, %d ms)" % [Boards.count(), took, which, slowest])
	expect(took < 90000, "the search is quick enough to run on every board (%d ms)" % took)


## A board and its turned and mirrored copies share one name. A board is its size and its rooms with their numbers.
func _name(b: Dictionary) -> String:
	var best := ""
	for t in 8:
		var size := Vector2i(b["w"], b["h"])
		var out: Array = []
		for room in b["rooms"]:
			var at: Rect2i = room["at"]
			var p := at.position
			var s := at.size
			if t & 2:
				p.x = b["w"] - p.x - s.x
			if t & 4:
				p.y = b["h"] - p.y - s.y
			if t & 1:
				p = Vector2i(p.y, p.x)
				s = Vector2i(s.y, s.x)
			out.append("%02d,%02d,%d,%d,%d" % [p.x, p.y, s.x, s.y, room["n"]])
		if t & 1:
			size = Vector2i(size.y, size.x)
		out.sort()
		var text := "%dx%d " % [size.x, size.y] + " ".join(out)
		if best == "" or text < best:
			best = text
	return best


func no_twins() -> void:
	var a := _board([[0, 0, 2, 2, 1], [2, 0, 1, 2, -1]], ["...", "..."])
	var mirrored := _board([[1, 0, 2, 2, 1], [0, 0, 1, 2, -1]], ["...", "..."])
	var turned := _board([[0, 0, 2, 2, 1], [0, 2, 2, 1, -1]], ["..", "..", ".."])
	var other := _board([[0, 0, 2, 2, 2], [2, 0, 1, 2, -1]], ["...", "..."])
	expect(_name(a) == _name(mirrored) and _name(a) == _name(turned) and _name(a) != _name(other), "a board is known again when it is turned or mirrored")
	var seen := {}
	var plain := {}
	var walls := {}
	var same_walls := 0
	for i in Boards.count():
		var b: Dictionary = Boards.all()[i]
		var n := _name(b)
		expect(not seen.has(n), "board %d is board %s again, turned or mirrored" % [i, str(seen.get(n))])
		seen[n] = i
		var same := "%dx%d %s" % [b["w"], b["h"], str(b["rooms"])]
		expect(not plain.has(same), "board %d is board %s again" % [i, str(plain.get(same))])
		plain[same] = i
		var bare := "%dx%d %s" % [b["w"], b["h"], str(b["rooms"].map(func(room: Dictionary) -> Rect2i: return room["at"]))]
		same_walls += int(walls.has(bare))
		walls[bare] = i
	expect(seen.size() == Boards.count(), "%d boards, each its own (%d)" % [Boards.count(), seen.size()])
	expect(same_walls == 0, "no two boards share their walls and differ only in numbers (%d)" % same_walls)


## An answer's picture under every way to turn or mirror it that keeps the board's size: 4 ways, 8 for a square.
func _pictures(b: Dictionary) -> Array:
	var w: int = b["w"]
	var h: int = b["h"]
	var out: Array = []
	for t in 8:
		if t & 1 and w != h:
			continue
		var rows: Array = []
		for y in h:
			var row := ""
			for x in w:
				var p := _sq(x, y)
				if t & 1:
					p = _sq(p.y, p.x)
				if t & 2:
					p.x = w - 1 - p.x
				if t & 4:
					p.y = h - 1 - p.y
				row += "#" if b["answer"].has(p) else "."
			rows.append(row)
		out.append("/".join(rows))
	return out


## No two boards of a size have answers that look alike, also not when one is turned or mirrored.
func no_twin_answers() -> void:
	var probe := _board([[0, 0, 3, 2, -1]], ["#..", "..."])
	expect(_pictures(probe).size() == 4 and _pictures(probe).has("..#/...") and _pictures(probe).has(".../#..") and _pictures(probe).has(".../..#"), "a board that is not square is looked at in four ways")
	var square := _board([[0, 0, 2, 2, -1]], ["#.", ".."])
	expect(_pictures(square).size() == 8 and _pictures(square).has(".#/..") and _pictures(square).has("../.#") and _pictures(square).has("../#."), "a square one in eight")
	var alike := 0
	for part in Boards.PARTS.size():
		var seen := {}
		for k in Boards.EACH:
			var i := part * Boards.EACH + k
			var b: Dictionary = Boards.all()[i]
			var all := _pictures(b)
			expect(all.size() == (8 if b["w"] == b["h"] else 4), "board %d: %d ways to look at it" % [i, all.size()])
			var twin := -1
			for pic in all:
				twin = maxi(twin, int(seen.get(pic, -1)))
			alike += int(twin >= 0)
			expect(twin < 0, "board %d has the answer of board %d, turned or mirrored" % [i, twin])
			seen[all[0]] = i
	print("answers that look like an earlier one of their size: %d" % alike)


## Enough to do on every board: at least five rooms and at least five screens in the answer.
func rich_enough() -> void:
	var least_rooms := 999
	var least_screens := 999
	var least_numbers := 999
	for i in Boards.count():
		var b: Dictionary = Boards.all()[i]
		var numbered: int = b["rooms"].filter(func(room: Dictionary) -> bool: return room["n"] >= 0).size()
		least_rooms = mini(least_rooms, b["rooms"].size())
		least_screens = mini(least_screens, b["answer"].size())
		least_numbers = mini(least_numbers, numbered)
		expect(b["rooms"].size() >= 5, "board %d has at least five rooms (%d)" % [i, b["rooms"].size()])
		expect(b["answer"].size() >= 5, "board %d has at least five screens in its answer (%d)" % [i, b["answer"].size()])
		expect(b["answer"].size() * 2 <= b["w"] * b["h"] + 1, "board %d: no more screens than squares of one colour of a chequerboard" % i)
	print("least on a board: %d rooms, %d with a number, %d screens" % [least_rooms, least_numbers, least_screens])


## Floor that anybody can see stays open: the player's marks and the game's own dots.
func _seen_floor(b: Dictionary, own: Dictionary) -> Dictionary:
	var floor := Board.plain_floor(b, own)
	for sq in own:
		if own[sq] == M:
			floor[sq] = true
	return floor


## Counted here, apart from board.gd: the squares of room r that could still take a screen, and every way to stand
## the screens it still needs on them with no two side by side. [free squares, ways as lists of squares].
func _ways_seen(b: Dictionary, own: Dictionary, r: int) -> Array:
	var floor := _seen_floor(b, own)
	var free: Array = []
	for sq in Board.squares_of(b, r):
		if own.get(sq, 0) != S and not floor.has(sq):
			free.append(sq)
	var need: int = b["rooms"][r]["n"] - Board.screens_in(b, own, r)
	var ways: Array = []
	if b["rooms"][r]["n"] < 0 or need <= 0 or free.is_empty():
		return [free, ways]
	for bits in 1 << free.size():
		var way: Array = []
		for k in free.size():
			if bits & (1 << k):
				way.append(free[k])
		if way.size() != need:
			continue
		var apart := true
		for i in way.size():
			for j in i:
				apart = apart and absi(way[i].x - way[j].x) + absi(way[i].y - way[j].y) != 1
		if apart:
			ways.append(way)
	return [free, ways]


## Counted here as well: does a screen follow from what can be seen, by the room rule or the wind rule?
func _seen_forced(b: Dictionary, own: Dictionary) -> bool:
	for r in b["rooms"].size():
		var got := _ways_seen(b, own, r)
		for sq in got[0]:
			if not got[1].is_empty() and got[1].all(func(way: Array) -> bool: return sq in way):
				return true
	var floor := _seen_floor(b, own)
	for y in b["h"]:
		for x in b["w"]:
			var at := _sq(x, y)
			if own.get(at, 0) == S or floor.has(at):
				continue
			for d in [Vector2i(1, 0), Vector2i(0, 1)]:
				var line: Array = [at]
				var sq: Vector2i = at - d
				while floor.has(sq):
					line.push_front(sq)
					sq -= d
				sq = at + d
				while floor.has(sq):
					line.append(sq)
					sq += d
				if Board.rooms_along(b, line) >= 3:
					return true
	return false


## Is what the hint says about this square true? A reason is "room", "wind" or "ahead" here.
func _true_reason(i: int, b: Dictionary, own: Dictionary, a: Dictionary) -> void:
	var at: Vector2i = a["at"]
	var floor := _seen_floor(b, own)
	expect(b["answer"].has(at) and own.get(at, 0) != S, "board %d: the reasoned screen at %s is one of the answer and not yet there" % [i, str(at)])
	expect(a.has("room") != a.has("line"), "board %d: a reason names a room or a line, one of the two" % i)
	if a["why"] == "ahead":
		expect(not _seen_forced(b, own), "board %d: 'ahead' only when what can be seen gives no screen" % i)
		if a.has("room"):
			expect(b["room"][at] == a["room"] and b["rooms"][a["room"]]["n"] > Board.screens_in(b, own, a["room"]), "board %d: 'ahead' with a room names the square's own room, still short" % i)
		else:
			_true_line(i, b, own, a["line"], at)
		return
	expect(not floor.has(at), "board %d: the reasoned square %s is not one that is seen to stay open" % [i, str(at)])
	if a["why"] == "room":
		var r: int = a["room"]
		expect(b["room"][at] == r and b["rooms"][r]["n"] >= 0 and Board.screens_in(b, own, r) < b["rooms"][r]["n"], "board %d: 'room' names the square's own numbered room, still short" % i)
		var got := _ways_seen(b, own, r)
		expect(got[0].has(at) and got[1].size() >= 1, "board %d: room %d can still be filled, counted from what is seen (%d ways)" % [i, r, got[1].size()])
		expect(got[1].all(func(way: Array) -> bool: return at in way), "board %d: every one of the %d ways to fill room %d uses %s" % [i, got[1].size(), r, str(at)])
	else:
		expect(a["why"] == "wind", "board %d: a reason is 'room', 'wind' or 'ahead' (%s)" % [i, str(a["why"])])
		var line: Array = a["line"]
		_true_line(i, b, own, line, at)
		expect(line.all(func(sq: Vector2i) -> bool: return sq == at or floor.has(sq)), "board %d: all of the line but the square is marked or dotted: floor seen to stay open %s" % [i, str(line)])


## A hint's line: straight, square after square, on the board, through three rooms, with the hinted square in it
## and no screen; all of it but that square stays open in the answer.
func _true_line(i: int, b: Dictionary, own: Dictionary, line: Array, at: Vector2i) -> void:
	expect(line.has(at) and line.count(at) == 1 and line.all(func(sq: Vector2i) -> bool: return Board.inside(b, sq)), "board %d: the line holds the square once and lies on the board" % i)
	if not line.all(func(sq: Vector2i) -> bool: return Board.inside(b, sq)):
		return
	expect(Board.rooms_along(b, line) >= 3, "board %d: the line passes three rooms (%d)" % [i, Board.rooms_along(b, line)])
	var straight := true
	for k in range(1, line.size()):
		var d: Vector2i = line[k] - line[k - 1]
		straight = straight and d == line[1] - line[0] and (d == Vector2i(1, 0) or d == Vector2i(0, 1))
	expect(line.size() >= 3 and straight, "board %d: the line is straight, square after square %s" % [i, str(line)])
	expect(line.all(func(sq: Vector2i) -> bool: return sq == at or not b["answer"].has(sq)), "board %d: all of the line but the square stays open in the answer" % i)
	expect(line.all(func(sq: Vector2i) -> bool: return own.get(sq, 0) != S), "board %d: no screen stands in the line yet" % i)


## The first ten boards of every size need only what can be seen: every screen follows by "room" or "wind".
func first_ten() -> void:
	var not_so: Array = []
	for part in Boards.PARTS.size():
		for k in 10:
			var i := part * Boards.EACH + k
			var b: Dictionary = Boards.all()[i]
			var own := {}
			var steps := 0
			var whys := {}
			while not Board.is_done(b, own) and steps < b["w"] * b["h"]:
				var a := Board.advice(b, own)
				whys[a.get("why", "")] = true
				if a.get("why") in ["room", "wind"]:
					_true_reason(i, b, own, a)
					expect(_seen_forced(b, own), "board %d: and a screen does follow from what is seen" % i)
				own = Board.with(b, own, a["at"], S)
				steps += 1
			var done: bool = Board.is_done(b, own) and own == _right(b)
			var plain: bool = whys.keys().all(func(w: String) -> bool: return w in ["room", "wind"])
			if not done or not plain:
				not_so.append("%d %s" % [i, str(whys.keys())])
			expect(done and steps == b["answer"].size(), "board %d, one of the first ten of its size, is finished by the hint, a step for each screen (%d of %d)" % [i, steps, b["answer"].size()])
			expect(plain, "board %d: every step is 'room' or 'wind', never 'ahead' or 'answer' (%s)" % [i, str(whys.keys())])
	print("first ten of each size not finished by the first pass alone: %s" % (", ".join(not_so) if not not_so.is_empty() else "none"))


## From an empty board the hint alone leads to the answer: it never takes anything away, and all it says is true.
func advice_alone() -> void:
	var kinds := {"room": 0, "wind": 0, "ahead": 0, "answer": 0}
	var with_ahead := 0
	var with_answer := 0
	for i in Boards.count():
		var b: Dictionary = Boards.all()[i]
		var own := {}
		var steps := 0
		var here := {"ahead": 0, "answer": 0}
		while not Board.is_done(b, own) and steps < b["w"] * b["h"]:
			var a := Board.advice(b, own)
			steps += 1
			expect(a.get("do") == "put" and kinds.has(a.get("why")), "board %d: by the hint alone nothing is ever taken away (step %d: %s)" % [i, steps, str(a.get("why"))])
			if a.get("do") != "put" or not kinds.has(a.get("why")):
				break
			var at: Vector2i = a["at"]
			kinds[a["why"]] += 1
			if a["why"] == "answer":
				here["answer"] += 1
				expect(b["answer"].has(at) and not own.has(at) and Board.reason(b, own).is_empty() and not _seen_forced(b, own), "board %d: 'answer' only when the rules give nothing, and it is a screen of the answer" % i)
				expect(not a.has("room") and not a.has("line"), "board %d: 'answer' comes with no room and no line" % i)
			else:
				here["ahead"] += int(a["why"] == "ahead")
				_true_reason(i, b, own, a)
			expect(Board.refusal(own, at) == "", "board %d: the hint's screen can be stood at %s" % [i, str(at)])
			var size := own.size()
			own = Board.with(b, own, at, S)
			expect(own.size() == size + 1 and own[at] == S, "board %d: and it stands" % i)
		with_ahead += int(here["ahead"] > 0)
		with_answer += int(here["answer"] > 0)
		expect(Board.is_done(b, own) and own == _right(b) and steps == b["answer"].size(), "board %d: the hint alone reaches the answer, one step for each screen (%d for %d)" % [i, steps, b["answer"].size()])
		expect(Board.advice(b, own).is_empty(), "board %d: and then has nothing more to say" % i)
	print("hint steps over all boards: room %d, wind %d, ahead %d, answer %d; boards with a step ahead: %d; boards with a screen named without a reason: %d" % [kinds["room"], kinds["wind"], kinds["ahead"], kinds["answer"], with_ahead, with_answer])
	expect(kinds["room"] > 100 and kinds["wind"] > 100, "both plain reasons are given often (%d, %d)" % [kinds["room"], kinds["wind"]])


## From any mess of screens and marks the hint leads to the answer: first what is wrong goes, in reading order.
func advice_from_a_mess() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var took := {"take": 0, "unmark": 0}
	for i in Boards.count():
		var b: Dictionary = Boards.all()[i]
		var right := _right(b)
		var own := {}
		for _k in rng.randi_range(0, 30):
			var at := _sq(rng.randi_range(0, b["w"] - 1), rng.randi_range(0, b["h"] - 1))
			own = Board.with(b, own, at, [S, S, M, 0][rng.randi_range(0, 3)])
		expect(Board.clean(b, own) == own, "board %d: with() never leaves two screens side by side" % i)
		var steps := 0
		var putting := false
		while steps < b["w"] * b["h"] * 2:
			var a := Board.advice(b, own)
			if a.is_empty():
				break
			steps += 1
			var at: Vector2i = a["at"]
			if a["do"] == "take":
				took[a["why"]] += 1
				expect(not putting, "board %d: everything wrong goes before the first screen is stood" % i)
				if a["why"] == "take":
					expect(own.get(at, 0) == S and not right.has(at), "board %d: what the hint takes is a screen in the wrong place" % i)
				else:
					expect(a["why"] == "unmark" and own.get(at, 0) == M and right.has(at), "board %d: or a mark where a screen belongs" % i)
				for y in at.y + 1:
					for x in (at.x if y == at.y else b["w"]):
						var sq := _sq(x, y)
						expect(not (own.get(sq, 0) == S and not right.has(sq)) and not (own.get(sq, 0) == M and right.has(sq)), "board %d: nothing wrong lies before it in reading order" % i)
				own = Board.with(b, own, at, 0)
				expect(not own.has(at), "board %d: and it goes" % i)
			else:
				putting = true
				expect(a["do"] == "put" and right.has(at) and own.get(at, 0) != S, "board %d: what the hint stands belongs to the answer" % i)
				expect(own.keys().all(func(sq: Vector2i) -> bool: return (own[sq] == S) == right.has(sq)), "board %d: nothing is stood while something is wrong" % i)
				if a["why"] != "answer":
					_true_reason(i, b, own, a)
				else:
					expect(Board.reason(b, own).is_empty() and not _seen_forced(b, own), "board %d: 'answer' only when the rules give nothing" % i)
				expect(Board.refusal(own, at) == "", "board %d: the hint's screen can be stood" % i)
				own = Board.with(b, own, at, S)
				expect(own.get(at, 0) == S, "board %d: and it stands" % i)
		expect(Board.is_done(b, own) and Board.advice(b, own).is_empty(), "board %d: the hint leads to the answer in %d steps" % [i, steps])
		expect(own.keys().filter(func(sq: Vector2i) -> bool: return own[sq] == S).size() == right.size() and right.keys().all(func(sq: Vector2i) -> bool: return own.get(sq, 0) == S), "board %d: with exactly the screens of the answer" % i)
	print("the hint took away: %s" % str(took))
	expect(took["take"] > 100 and took["unmark"] > 20, "the hint took wrong screens and wrong marks (%d, %d)" % [took["take"], took["unmark"]])
