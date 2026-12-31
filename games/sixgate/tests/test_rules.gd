extends SceneTree
## Ludo rules as built (DESIGN.md › Rules as built). Written before scripts/rules.gd.
const R = preload("res://scripts/rules.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


## A seed whose first dice are exactly `want`.
func seed_for(want: Array) -> int:
	for s in range(1, 4000000):
		var ok := true
		for i in want.size():
			if R.die_at(s, i) != want[i]:
				ok = false
				break
		if ok:
			return s
	return -1


## A game with chosen positions; `dice` are the next dice to come.
func game(pos: Array, dice: Array, turn: int = 0, blocks: bool = false, active: Array = [true, true, true, true]) -> Dictionary:
	var st := R.new_game(seed_for(dice), active, 4, blocks, false, turn)
	for s in 4:
		for t in pos[s].size():
			st["pos"][s][t] = pos[s][t]
	return st


func _initialize() -> void:
	_board()
	_start()
	_six_and_gate()
	_three_sixes()
	_captures_and_safety()
	_blocks()
	_home()
	_turn_order()
	_replay()
	_take_back()
	_preview()
	_whole_games()
	print("rules checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _board() -> void:
	var seen := {}
	for i in R.TRACK:
		var c: Vector2i = R.TRACK_CELLS[i]
		expect(not seen.has(c), "track square %d is its own cell" % i)
		seen[c] = true
		var n: Vector2i = R.TRACK_CELLS[(i + 1) % R.TRACK]
		expect(absi(c.x - n.x) <= 1 and absi(c.y - n.y) <= 1, "square %d touches the next" % i)
		expect(c.x >= 0 and c.x < 15 and c.y >= 0 and c.y < 15, "square %d is on the board" % i)
	expect(seen.size() == 52, "52 squares in the loop")
	expect(R.STARTS == [0, 13, 26, 39], "start squares are 13 apart")
	for s in 4:
		expect(R.is_safe(R.STARTS[s]) and R.is_safe(R.STARS[s]), "start and star of side %d are safe" % s)
		expect(R.square_of(s, 0) == R.STARTS[s], "progress 0 is the start square")
		expect(R.square_of(s, 50) == (R.STARTS[s] + 50) % 52, "progress 50 is the last shared square")
		expect(R.square_of(s, 51) == -1 and R.square_of(s, R.YARD) == -1 and R.square_of(s, R.HOME) == -1, "home column, yard and home are off the loop")
		for p in range(51, 56):
			var cell: Vector2i = R.cell_of(s, p, 0)
			expect(not seen.has(cell), "home column cell of side %d is off the loop" % s)
	var safe := 0
	for i in R.TRACK:
		safe += 1 if R.is_safe(i) else 0
	expect(safe == 8, "eight safe squares")


func _start() -> void:
	var st := R.new_game(7, [true, false, true, false], 4, false, false, 0)
	expect(st["pos"][0] == [-1, -1, -1, -1] and st["pos"][2] == [-1, -1, -1, -1], "all tokens start in the yard")
	expect(st["pos"][1].is_empty() and st["pos"][3].is_empty(), "an empty seat has no tokens")
	expect(st["turn"] == 0 and st["die"] == 0 and not R.is_over(st), "the first side is to roll")
	var q := R.new_game(7, [true, true, true, true], 2, false, true, 2)
	expect(q["pos"][1] == [0, -1] and q["turn"] == 2, "quick game with one token out: one on the start, one in the yard")
	expect(R.new_game(7, [true, false, false, false], 4, false, false, 0).is_empty(), "one side is not a game")
	expect(R.new_game(7, [true, true, false, false], 3, false, false, 0).is_empty(), "two or four tokens only")
	expect(R.new_game(7, [true, true, false, false], 4, false, false, 2).is_empty(), "an empty seat cannot start")


func _six_and_gate() -> void:
	var st := game([[-1, -1, -1, -1], [-1, -1, -1, -1], [], []], [3, 6, 2, 6, 6, 1], 0, false, [true, true, false, false])
	st = R.roll(st)
	expect(st["turn"] == 1 and st["die"] == 0 and st["last"]["kind"] == "stuck", "a 3 with every token in the yard passes the turn")
	st = R.roll(st)
	expect(st["turn"] == 1 and st["die"] == 6 and R.legal(st) == [0, 1, 2, 3], "a six lets any yard token out")
	expect(R.choices(st) == [0], "yard tokens are one choice")
	st = R.move(st, 2)
	expect(st["pos"][1][2] == 0 and st["turn"] == 1 and st["die"] == 0, "the token stands on its start square and the side rolls again")
	st = R.roll(st)
	expect(st["die"] == 2 and R.legal(st) == [2], "a 2 moves only the token that is out")
	st = R.move(st, 2)
	expect(st["pos"][1][2] == 2 and st["turn"] == 0 and st["sixes"] == 0, "no six: the turn passes")
	expect(R.move(st, 0) == st, "no move before a roll")
	st = R.roll(st)
	expect(R.roll(st) == st, "no second roll before the move")
	expect(R.move(st, 9) == st and R.move(st, -1) == st, "a token that does not exist does not move")


func _three_sixes() -> void:
	var st := game([[5, -1, -1, -1], [-1, -1, -1, -1], [], []], [6, 6, 6, 4], 0, false, [true, true, false, false])
	st = R.move(R.roll(st), 0)
	st = R.move(R.roll(st), 0)
	expect(st["pos"][0][0] == 17 and st["sixes"] == 2 and st["turn"] == 0, "two sixes: still this side's roll")
	st = R.roll(st)
	expect(st["last"]["kind"] == "forfeit" and st["turn"] == 1 and st["die"] == 0 and st["sixes"] == 0, "the third six forfeits the turn")
	expect(st["pos"][0][0] == 17, "nothing moves with the third six")
	expect(st["counts"][0][5] == 3, "the forfeited six is still in the dice record")
	# A six with no legal move still rolls again and still counts towards three.
	var b := game([[55, 56, 56, 56], [-1, -1, -1, -1], [], []], [6, 6, 6], 0, false, [true, true, false, false])
	b = R.roll(b)
	expect(b["last"]["kind"] == "stuck" and b["turn"] == 0 and b["sixes"] == 1, "a six that cannot be used still gives another roll")
	b = R.roll(R.roll(b))
	expect(b["turn"] == 1 and b["last"]["kind"] == "forfeit", "three unusable sixes forfeit too")


func _captures_and_safety() -> void:
	# Side 1's token on loop square 16 (its progress 3); side 0 at progress 13 rolls a 3.
	var st := game([[13, -1, -1, -1], [3, 20, -1, -1], [], []], [3, 1], 0, false, [true, true, false, false])
	st = R.roll(st)
	var pv := R.preview(st, 0)
	expect(pv["kind"] == "capture" and pv["captured"] == [[1, 0]], "the preview says it captures")
	st = R.move(st, 0)
	expect(st["pos"][1][0] == R.YARD and st["pos"][0][0] == 16, "the captured token is back in its yard")
	expect(st["turn"] == 1, "a capture gives no extra roll")
	# A star square: both stay.
	var s := game([[5, -1, -1, -1], [47, -1, -1, -1], [], []], [3], 0, false, [true, true, false, false])
	expect(R.square_of(1, 47) == 8 and R.is_safe(8), "set-up: side 1 is on the star at square 8")
	s = R.roll(s)
	expect(R.preview(s, 0)["kind"] == "safe" and R.preview(s, 0)["captured"].is_empty(), "landing on a star is safe and captures nothing")
	s = R.move(s, 0)
	expect(s["pos"][1][0] == 47 and s["pos"][0][0] == 8, "no capture on a safe square")
	# A start square is safe for everyone, also against the side that enters there.
	var g := game([[-1, -1, -1, -1], [39, -1, -1, -1], [], []], [6], 0, false, [true, true, false, false])
	expect(R.square_of(1, 39) == 0, "set-up: side 1 sits on side 0's start")
	g = R.move(R.roll(g), 0)
	expect(g["pos"][1][0] == 39 and g["pos"][0][0] == 0, "entering does not capture on the start square")
	# Without blocks, two tokens of one colour are both captured.
	var d := game([[10, -1, -1, -1], [1, 1, -1, -1], [], []], [4], 0, false, [true, true, false, false])
	d = R.roll(d)
	expect(R.preview(d, 0)["captured"].size() == 2, "blocks off: both tokens on the square are captured")
	d = R.move(d, 0)
	expect(d["pos"][1][0] == R.YARD and d["pos"][1][1] == R.YARD, "both went back")
	# Your own tokens share a square.
	var o := game([[10, 14, -1, -1], [-1, -1, -1, -1], [], []], [4], 0, false, [true, true, false, false])
	o = R.move(R.roll(o), 0)
	expect(o["pos"][0] == [14, 14, -1, -1], "two of your own tokens may share a square")
	# The home column cannot be reached by anyone else.
	var h := game([[52, -1, -1, -1], [37, -1, -1, -1], [], []], [1, 2], 1, false, [true, true, false, false])
	h = R.move(R.roll(h), 0)
	expect(h["pos"][0][0] == 52, "a token in its home column is never captured")


func _blocks() -> void:
	var pos := [[10, -1, -1, -1], [1, 1, -1, -1], [], []]
	var st := R.roll(game(pos, [4], 0, true, [true, true, false, false]))
	expect(st["last"]["kind"] == "stuck", "blocks on: you cannot land on a block (the only move)")
	st = R.roll(game(pos, [5], 0, true, [true, true, false, false]))
	expect(st["last"]["kind"] == "stuck", "blocks on: you cannot pass a block")
	st = R.roll(game(pos, [3], 0, true, [true, true, false, false]))
	expect(R.legal(st) == [0], "stopping short of a block is fine")
	# A pair on a safe square is not a block.
	var safe := R.roll(game([[5, -1, -1, -1], [47, 47, -1, -1], [], []], [4], 0, true, [true, true, false, false]))
	expect(R.legal(safe) == [0], "two tokens on a star do not block")
	# Your own pair does not block you.
	var own := R.roll(game([[10, 12, 12, -1], [-1, -1, -1, -1], [], []], [4], 0, true, [true, true, false, false]))
	expect(0 in R.legal(own), "you pass your own block")
	var make := R.roll(game([[10, 14, -1, -1], [-1, -1, -1, -1], [], []], [4], 0, true, [true, true, false, false]))
	expect(R.preview(make, 0)["kind"] == "block", "the preview says a block is formed")
	var off := R.roll(game([[10, 14, -1, -1], [-1, -1, -1, -1], [], []], [4], 0, false, [true, true, false, false]))
	expect(R.preview(off, 0)["kind"] == "move", "with blocks off, joining your own token is a plain move")


func _home() -> void:
	var st := R.roll(game([[53, 50, -1, -1], [-1, -1, -1, -1], [], []], [4], 0, false, [true, true, false, false]))
	expect(R.legal(st) == [1], "a 4 is too many for a token three from home; the other token may move")
	expect(R.preview(st, 1)["to"] == 54 and R.preview(st, 1)["kind"] == "safe", "the home column counts as safe")
	st = R.roll(game([[53, -1, -1, -1], [-1, -1, -1, -1], [], []], [3], 0, false, [true, true, false, false]))
	expect(R.preview(st, 0)["kind"] == "home", "the exact roll goes home")
	st = R.move(st, 0)
	expect(st["pos"][0][0] == R.HOME and not R.is_over(st) and st["turn"] == 1, "home, and the game goes on")
	st = R.roll(game([[53, 56, 56, 56], [-1, -1, -1, -1], [], []], [3], 0, false, [true, true, false, false]))
	st = R.move(st, 0)
	expect(R.is_over(st) and R.winner(st) == 0, "the last token home wins")
	expect(R.roll(st) == st and R.legal(st).is_empty(), "nothing happens after the end")
	st = R.roll(game([[50, 56, 56, 56], [-1, -1, -1, -1], [], []], [6], 0, false, [true, true, false, false]))
	expect(R.preview(st, 0)["to"] == R.HOME, "50 plus 6 is home exactly")
	expect(R.home_count(st, 0) == 3, "three tokens are counted home")


func _turn_order() -> void:
	var st := game([[-1, -1, -1, -1], [], [-1, -1, -1, -1], [-1, -1, -1, -1]], [1, 1, 1, 1], 0, false, [true, false, true, true])
	var order: Array = []
	for _i in 4:
		order.append(st["turn"])
		st = R.roll(st)
	expect(order == [0, 2, 3, 0], "empty seats are skipped")


func _replay() -> void:
	var st := R.new_game(4242, [true, true, true, true], 4, true, true, 1)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for _i in 300:
		if R.is_over(st):
			break
		if st["die"] == 0:
			st = R.roll(st)
		else:
			var l := R.legal(st)
			st = R.move(st, l[rng.randi_range(0, l.size() - 1)])
		var again := R.replay(R.config(st), st["log"])
		expect(again["pos"] == st["pos"] and again["turn"] == st["turn"] and again["die"] == st["die"]
			and again["sixes"] == st["sixes"] and again["counts"] == st["counts"] and again["rolls"] == st["rolls"], "replay rebuilds the game, also mid-turn")
		if failures > 0:
			return
	expect(R.replay(R.config(st), [3]).is_empty(), "a log that starts with a move is refused")
	expect(R.replay(R.config(st), [R.ROLL, R.ROLL, 7]).is_empty(), "an illegal entry is refused")
	expect(R.replay({"seed": "x"}, []).is_empty(), "a damaged set-up is refused")
	expect(R.replay(R.config(st), "no").is_empty(), "a log that is not a list is refused")
	expect(R.replay(R.config(st), [1.5]).is_empty(), "a fraction is not a log entry")


func _take_back() -> void:
	# Two choices: taking the move back keeps the die.
	var st := R.roll(game([[10, 20, -1, -1], [-1, -1, -1, -1], [], []], [4, 5, 2], 0, false, [true, true, false, false]))
	var rolled := st
	expect(not R.can_take_back(st), "a roll is not taken back")
	st = R.move(st, 0)
	expect(R.can_take_back(st), "a chosen move can be taken back")
	var back := R.take_back(st)
	expect(back["die"] == 4 and back["pos"] == rolled["pos"] and back["turn"] == 0 and back["rolls"] == rolled["rolls"], "the die is the same 4: no new roll")
	expect(back["counts"] == rolled["counts"], "the dice record is not counted twice")
	var other := R.move(back, 1)
	expect(R.roll(other)["last"]["die"] == 5 and R.roll(st)["last"]["die"] == 5, "the next die is the same whichever token moved")
	expect(not R.can_take_back(R.roll(st)), "once the next die is rolled the move stands")
	# Only one choice: nothing to take back.
	var one := R.move(R.roll(game([[10, -1, -1, -1], [-1, -1, -1, -1], [], []], [4], 0, false, [true, true, false, false])), 0)
	expect(not R.can_take_back(one), "a forced move is not taken back")
	var won := R.move(R.roll(game([[53, 56, 56, 56], [10, -1, -1, -1], [], []], [3], 0, false, [true, true, false, false])), 0)
	expect(not R.can_take_back(won), "not after the game has ended")
	expect(R.take_back(one) == one, "take_back refuses when it may not")


func _preview() -> void:
	var st := R.roll(game([[-1, 4, 20, -1], [-1, -1, -1, -1], [], []], [6], 0, false, [true, true, false, false]))
	expect(R.preview(st, 0)["kind"] == "enter" and R.preview(st, 0)["to"] == 0, "leaving the yard is its own kind")
	expect(R.preview(st, 1)["kind"] == "move" and R.preview(st, 1)["square"] == 10, "a plain move names its square")
	expect(R.preview(st, 2)["path"].size() == 6 and R.preview(st, 2)["path"][-1] == 26, "the path lists every step")
	expect(R.choices(st) == [0, 1, 2], "tokens in different places are different choices")
	expect(R.preview(R.new_game(1, [true, true, false, false], 4, false, false, 0), 0).is_empty(), "no preview before a roll")


## Random whole games: they end, nothing leaves the board, the record adds up.
func _whole_games() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	for g in 60:
		var active := [true, g % 3 != 0, true, g % 2 == 0]
		var st := R.new_game(1000 + g, active, 2 if g % 2 == 0 else 4, g % 4 < 2, g % 5 != 0, 0)
		var steps := 0
		while not R.is_over(st) and steps < 20000:
			steps += 1
			if st["die"] == 0:
				st = R.roll(st)
			else:
				var l := R.legal(st)
				st = R.move(st, l[rng.randi_range(0, l.size() - 1)])
			for s in 4:
				for p in st["pos"][s]:
					if p < R.YARD or p > R.HOME:
						expect(false, "game %d: a token left the board (%d)" % [g, p])
						return
		expect(R.is_over(st), "game %d ends (%d steps)" % [g, steps])
		var w := R.winner(st)
		expect(w >= 0 and active[w] and R.home_count(st, w) == st["n"], "game %d: the winner has every token home" % g)
		var total := 0
		for s in 4:
			for f in 6:
				total += st["counts"][s][f]
			expect(active[s] or st["counts"][s] == [0, 0, 0, 0, 0, 0], "game %d: an empty seat never rolled" % g)
		expect(total == st["rolls"], "game %d: the dice record adds up to the rolls" % g)
