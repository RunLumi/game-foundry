extends SceneTree
## Whole rounds with every mix of players: every table legal, no tile lost or made, the play each one makes is
## allowed, rounds end, points add up to nothing, saving and loading keep the round, illegal plays change
## nothing. Then how strong the three are against each other.

const Tiles = preload("res://scripts/tiles.gd")
const Groups = preload("res://scripts/groups.gd")
const Round = preload("res://scripts/round.gd")
const Seat = preload("res://scripts/seat.gd")

var checks := 0
var failures := 0
var slowest := {}


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures < 20:
			print("FAIL: ", what)


func _initialize() -> void:
	rules()
	broken_saves()
	var rounds: int = int(OS.get_environment("ROUNDS")) if OS.get_environment("ROUNDS") != "" else 8
	for pair in [["hen", "goat"], ["goat", "cat"], ["hen", "cat"], ["hen", "goat", "cat"], ["cat", "cat", "hen", "goat"]]:
		var wins := {}
		var turns := 0
		var blocked := 0
		for k in rounds:
			var r = Round.deal(100 + k / pair.size(), pair.size(), k, 30)  # each bag from every side
			turns += _play_out(r, pair, k < 2)
			blocked += 1 if r.by_block else 0
			for s in r.winners:
				wins[pair[s]] = int(wins.get(pair[s], 0)) + 1
		print("%s: %s of %d, %d turns a round, %d blocked" % ["/".join(pair), str(wins), rounds, turns / rounds, blocked])
	print("longest thought, ms: %s" % str(slowest))
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _play_out(r, who: Array, closely: bool) -> int:
	var turns := 0
	while not r.is_over() and turns < 400:
		turns += 1
		var s: int = r.turn
		var had: int = r.hands[s].size()
		var from := Time.get_ticks_msec()
		var after := Seat.choose(who[s], r.table, r.hands[s], r.opened[s], r.first, r.left() == 0)
		slowest[who[s]] = maxi(int(slowest.get(who[s], 0)), Time.get_ticks_msec() - from)
		if after.is_empty():
			if closely and who[s] == "cat" and not r.hands[s].any(Tiles.is_lemon):
				expect(Seat.best(r.table, r.hands[s], r.opened[s], r.first).is_empty(), "the cat takes a tile only when nothing fits")
			r.take()
			continue
		expect(r.problem(after) == "", "%s plays by the rules (%s)" % [who[s], r.problem(after)])
		if not r.play(after):
			break
		expect(r.hands[s].size() < had, "a play lays at least one tile")
		expect(r.table.all(Groups.is_good), "every group on the table is good")
		if closely:
			var again = Round.from_dict(JSON.parse_string(JSON.stringify(r.to_dict())))
			expect(again != null and str(again.to_dict()) == str(r.to_dict()), "a round is the same after saving")
	expect(r.is_over(), "the round ends (%d turns)" % turns)
	var seen := {}
	for place in r.table + r.hands + [r.bag.slice(r.taken)]:
		for id in place:
			expect(not seen.has(id), "each tile is in one place")
			seen[id] = true
	expect(seen.size() == Tiles.COUNT, "no tile is lost")
	var sum := 0
	for p in r.points():
		sum += p
	expect(sum == 0, "points add up to nothing (%d)" % sum)
	return turns


func rules() -> void:
	var r = Round.deal(1, 2, 0, 30)
	expect(r.turn == 0 and r.left() == 106 - 28, "fourteen tiles each")
	var b := func(n: int, copy: int = 0) -> int: return Tiles.make(0, n, copy)
	r.hands[0] = [b.call(7), b.call(8), b.call(9), b.call(10), b.call(1), b.call(2)]
	expect(r.problem([[b.call(7), b.call(8), b.call(9)]]) == "first", "24 is not enough for a first play")
	expect(r.problem([[b.call(7), b.call(8), b.call(9), b.call(10)]]) == "", "34 is")
	expect(r.problem([[b.call(7), b.call(8)]]) == "group", "two tiles are no group")
	expect(r.problem([]) == "none", "nothing laid is no play")
	expect(r.problem([[b.call(7), b.call(8), b.call(9), b.call(11)]]) == "tiles", "only tiles from the hand")
	r.table = [[b.call(3), b.call(4), b.call(5)]]
	expect(r.problem([[b.call(2), b.call(3), b.call(4), b.call(5)], [b.call(7), b.call(8), b.call(9), b.call(10)]]) == "locked", "the first play leaves the table alone")
	expect(r.problem([[b.call(7), b.call(8), b.call(9), b.call(10)]]) == "tiles", "nothing leaves the table")
	expect(not r.play([[b.call(7), b.call(8), b.call(9)]]) and r.turn == 0 and r.hands[0].size() == 6, "an illegal play changes nothing")
	expect(r.play(r.table + [[b.call(10), b.call(9), b.call(8), b.call(7)]]), "a legal one is laid")
	expect(r.table[1] == [b.call(7), b.call(8), b.call(9), b.call(10)] and r.turn == 1 and r.opened[0], "in order, and the turn goes on")
	var a = Round.deal(9, 3, 0, 30)
	var c = Round.deal(9, 3, 1, 30)
	expect(a.hands[1] == c.hands[0] and a.turn == 0 and c.turn == 2, "the same bag from the next seat: its hand is yours, and the same hand begins")


func broken_saves() -> void:
	var good: Dictionary = Round.deal(3, 2, 0, 30).to_dict()
	expect(Round.from_dict(good) != null, "a new round loads")
	for change in [["bag", []], ["taken", 27], ["taken", 28.5], ["hands", [[1], [2]]], ["table", [[1, 2, 3]]], ["turn", 2], ["first", 7], ["drew", [0]],
			["opened", [1, 0]], ["winners", [0]], ["shift", -1], ["idle", "x"], ["lemons", null]]:
		var bad := good.duplicate(true)
		bad[change[0]] = change[1]
		expect(Round.from_dict(bad) == null, "a save with a broken %s is not loaded" % change[0])
