extends SceneTree
## Golf Solitaire rules, pure: the layout, the moves, the stuck and won tests and the checks that
## guard a saved state. The expected answers are restated here from the rules, without calling the
## game's own functions for them, and compared with what golf_rules.gd gives.
const G = preload("res://scripts/golf_rules.gd")
const COLS := 7
const ROWS := 5
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	_layout_checks()
	_adjacency_checks()
	_playout_checks()
	_round_trip_checks()
	_damage_checks()
	_fit_checks()
	print("test_golf_rules: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


# Restated rule: a card lies in its column at row r (row 4 in front) and is exposed when no card
# sits in a row below it in the same column.
func _exposed(tab: Array, i: int) -> bool:
	if tab[i] == -1:
		return false
	var col := i % COLS
	for row in range(i / COLS + 1, ROWS):
		if tab[row * COLS + col] != -1:
			return false
	return true


# Restated rule: an exposed card plays on the pile card when the ranks differ by one (no wrap).
func _expected_moves(st: Dictionary) -> Array:
	var out: Array = []
	var tab: Array = st["tab"]
	var pile: int = (st["waste"] as Array).back()
	for i in tab.size():
		if _exposed(tab, i) and absi(int(tab[i]) % 13 - pile % 13) == 1:
			out.append("p%d" % i)
	if not (st["stock"] as Array).is_empty():
		out.append("d")
	out.sort()
	return out


func _got_moves(st: Dictionary) -> Array:
	var out: Array = []
	for m in G.legal_moves(st):
		out.append("p%d" % m["i"] if m["t"] == "play" else "d")
	out.sort()
	return out


func _conserved(st: Dictionary) -> bool:
	var seen: Array = []
	for c in st["tab"]:
		if c != -1:
			seen.append(c)
	seen.append_array(st["stock"])
	seen.append_array(st["waste"])
	seen.sort()
	var want: Array = []
	for c in 52:
		want.append(c)
	return seen == want and G.cleared(st) == (st["tab"] as Array).count(-1)


func _sig(st: Dictionary) -> String:
	return "%s|%s|%s" % [st["tab"], st["stock"], st["waste"]]


func _layout_checks() -> void:
	var a := G.layout(7)
	var b := G.layout(7)
	expect(JSON.stringify(a) == JSON.stringify(b), "the same seed gives the same layout")
	expect(JSON.stringify(a) != JSON.stringify(G.layout(8)), "another seed gives another layout")
	var all_ok := true
	var sizes_ok := true
	for seed in range(1, 201):
		var st := G.layout(seed)
		var ids := {}
		for c in st["tab"]:
			ids[c] = true
		for c in st["stock"]:
			ids[c] = true
		for c in st["waste"]:
			ids[c] = true
		all_ok = all_ok and ids.size() == 52 and _conserved(st)
		sizes_ok = sizes_ok and (st["tab"] as Array).size() == 35 and (st["stock"] as Array).size() == 16 and (st["waste"] as Array).size() == 1
	expect(all_ok, "200 layouts each hold 52 distinct cards, every card in exactly one place")
	expect(sizes_ok, "every layout is 35 on the table, 16 in the stock and 1 on the pile")
	expect(G.layout(5)["run"] == 0 and G.layout(5)["stock"].size() == 16, "a new layout starts with no run and a full stock")


func _adjacency_checks() -> void:
	var bad: Array = []
	for a in 52:
		for b in 52:
			var want := absi(a % 13 - b % 13) == 1
			if G.adjacent(a, b) != want:
				bad.append([a, b])
	expect(bad.is_empty(), "adjacent() is one rank apart for all 52 x 52 pairs (%d wrong)" % bad.size())
	expect(not G.adjacent(0, 12) and not G.adjacent(12, 0), "an Ace and a King are not neighbours")
	expect(not G.adjacent(-1, 3), "an empty place is never a neighbour")
	# Playing Ace on King or King on Ace is a rejected move in Golf.
	var st := G.layout(4)
	st["waste"] = [12]
	st["tab"][28] = 0
	expect(not G.can_play(st, 28), "an Ace does not play on a King")
	st["waste"] = [0]
	st["tab"][28] = 12
	expect(not G.can_play(st, 28), "a King does not play on an Ace")


func _playout_checks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var positions := 0
	var mismatch: Array = []
	var lost_cards: Array = []
	var covered_playable := 0
	var stuck_wrong := 0
	var stuck_seen := 0
	var won_seen := 0
	for seed in range(1, 301):
		var st := G.layout(seed)
		for step in 300:
			positions += 1
			var want := _expected_moves(st)
			var got := _got_moves(st)
			if want != got:
				mismatch.append("seed %d step %d" % [seed, step])
			if not _conserved(st):
				lost_cards.append("seed %d step %d" % [seed, step])
			for i in 28:
				if st["tab"][i] != -1 and st["tab"][i + COLS] != -1 and G.can_play(st, i):
					covered_playable += 1
			var legal: Array = G.legal_moves(st)
			var terminal := legal.is_empty()
			if G.stuck(st) != (terminal and not G.won(st)):
				stuck_wrong += 1
			if terminal:
				if G.won(st):
					won_seen += 1
				else:
					stuck_seen += 1
				break
			var m: Dictionary = legal[rng.randi() % legal.size()]
			st = G.apply(st, m)
			if not _conserved(st):
				lost_cards.append("after a move, seed %d step %d" % [seed, step])
	expect(mismatch.is_empty(), "legal moves match the restated rules on %d positions (first: %s)" % [positions, mismatch.slice(0, 3)])
	expect(lost_cards.is_empty(), "each card is in exactly one place after every move (%s)" % [lost_cards.slice(0, 3)])
	expect(covered_playable == 0, "a covered card is never playable")
	expect(stuck_wrong == 0, "stuck() agrees with 'no move and not won' on every position")
	expect(stuck_seen > 0, "random playouts reach a stuck table (%d)" % stuck_seen)
	# A cleared table is won, and is not stuck.
	var won := {"tab": [], "stock": [], "waste": [0], "run": 0}
	for i in 35:
		won["tab"].append(-1)
	for c in range(1, 52):
		won["stock"].append(c)
	expect(G.won(won) and not G.stuck(won) and G.cleared(won) == 35, "a cleared table is won, not stuck")
	# A stock card left to turn means no stuck, even with no play.
	var blocked: Dictionary = G.layout(12)
	blocked["waste"] = [12]
	blocked["tab"] = []
	for i in 35:
		blocked["tab"].append(-1)
	blocked["tab"][0] = 1  # the Ace of clubs is not a neighbour of a King
	blocked["stock"] = [2, 3]
	expect(not G.stuck(blocked) and G.legal_moves(blocked).size() == 1, "with stock left, the table is not stuck")
	blocked["stock"] = []
	blocked["waste"] = [12]
	expect(G.stuck(blocked) and G.legal_moves(blocked).is_empty(), "with an empty stock and no fit, the table is stuck")
	print("playouts: %d positions, %d stuck, %d won" % [positions, stuck_seen, won_seen])


func _round_trip_checks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var start := G.layout(21)
	var st := start
	for k in 25:
		var legal: Array = G.legal_moves(st)
		if legal.is_empty():
			break
		st = G.apply(st, legal[rng.randi() % legal.size()])
	expect(G.valid(st) and G.same_deal(start, st), "a played position is valid and belongs to its deal")
	var text := JSON.stringify(st)
	var back = JSON.parse_string(text)
	expect(back is Dictionary, "a position survives JSON")
	if back is Dictionary:
		var n := G.normalised(back)
		expect(G.valid(n) and G.same_deal(start, n), "after a JSON round trip it is valid and still this deal")
		expect(JSON.stringify(n) == JSON.stringify(st), "normalised() gives back the same ints")
		expect(G.valid(back), "valid() also accepts the raw JSON numbers, which come back as floats")
	var fresh := G.layout(21)
	expect(G.valid(fresh) and G.same_deal(fresh, fresh), "a fresh layout is valid and belongs to its deal")


func _accepts(start: Dictionary, st: Dictionary) -> bool:
	return G.valid(st) and G.same_deal(start, st)


func _damage_checks() -> void:
	var base := G.layout(9)
	expect(_accepts(base, base), "the untouched deal is accepted")
	var missing := G.copy(base)
	(missing["stock"] as Array).pop_back()
	expect(not G.valid(missing) and not _accepts(base, missing), "a state with a missing card is rejected")
	var dup := G.copy(base)
	dup["tab"][0] = dup["stock"][0]
	expect(not G.valid(dup) and not _accepts(base, dup), "a state with a duplicate card is rejected")
	var hole := G.copy(base)
	var card: int = hole["tab"][21]
	hole["tab"][21] = -1
	(hole["waste"] as Array).append(card)
	expect(not _accepts(base, hole), "a hole in a column is rejected by same_deal, the check a save must pass")
	var reversed := G.copy(base)
	reversed["stock"] = (base["stock"] as Array).duplicate()
	reversed["stock"].reverse()
	expect(not _accepts(base, reversed), "a stock in the wrong order is rejected")
	var short := G.copy(base)
	short["tab"].pop_back()
	expect(not G.valid(short), "a table of 34 places is rejected")
	var long := G.copy(base)
	long["tab"].append(-1)
	expect(not G.valid(long), "a table of 36 places is rejected")
	var nan_card := G.copy(base)
	nan_card["tab"][3] = NAN
	expect(not G.valid(nan_card) and not _accepts(base, nan_card), "a NaN card is rejected")
	var nan_run := G.copy(base)
	nan_run["run"] = NAN
	expect(not G.valid(nan_run), "a NaN run is rejected")
	var no_pile := G.copy(base)
	no_pile["waste"] = []
	expect(not G.valid(no_pile), "a state with no pile card is rejected")


func _fit_checks() -> void:
	var all_ok := true
	var failed := ""
	for c in 52:
		var st := G.layout(9)
		st["waste"] = [c]
		var want: Array = []
		for r in 13:
			var ok := false
			for x in 52:
				if x % 13 == r and absi(x % 13 - c % 13) == 1:
					ok = true
			if ok:
				want.append(r)
		var got := G.fitting_ranks(st)
		if got != want:
			all_ok = false
			failed = "card %d: %s, want %s" % [c, got, want]
	expect(all_ok, "fitting_ranks matches the adjacent ranks for all 52 pile cards (%s)" % failed)
	var ace := G.layout(9)
	ace["waste"] = [0]
	var king := G.layout(9)
	king["waste"] = [12]
	expect(G.fitting_ranks(ace) == [1] and G.fitting_ranks(king) == [11], "an Ace and a King have one rank to fit")
	var mid := G.layout(9)
	mid["waste"] = [5 + 13 * 2]
	expect(G.fitting_ranks(mid) == [4, 6], "a middle rank fits the two ranks beside it")
