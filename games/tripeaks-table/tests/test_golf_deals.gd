extends SceneTree
## Golf deals: the numbered and daily deals are winnable, the winning list is what the solver says,
## the solver agrees with a plain search that shares no code with it, and it gives the same answer
## when a search runs out of budget and resumes in slices.
const G = preload("res://scripts/golf_rules.gd")
const Solver = preload("res://scripts/golf_solver.gd")
const Deals = preload("res://scripts/golf_deals.gd")
const Gen = preload("res://tools/gen_golf.gd")
const Wins = preload("res://scripts/golf_wins.gd")
const ALL := 1 << 40
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(55.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: golf deals watchdog")
		quit(1))
	call_deferred("_run")


## Plays a line through the game's own move rules and says whether it ends cleared.
func _wins(start: Dictionary, line: Array) -> bool:
	var cur := start
	for m in line:
		if not G.can_move(cur, m):
			return false
		cur = G.apply(cur, m)
	return G.won(cur)


## The slow, obvious way, written from the rules only: every move, remembering seen positions.
func _plain(st: Dictionary, seen: Dictionary) -> bool:
	var tab: Array = st["tab"]
	var stock: Array = st["stock"]
	var pile: int = (st["waste"] as Array).back()
	if tab.count(-1) == tab.size():
		return true
	var key := "%s|%d|%d" % [tab, stock.size(), pile]
	if seen.has(key):
		return false
	seen[key] = true
	for i in 35:
		if tab[i] == -1 or (i < 28 and tab[i + 7] != -1):
			continue
		if absi(int(tab[i]) % 13 - pile % 13) != 1:
			continue
		var nx := tab.duplicate()
		nx[i] = -1
		var next := {"tab": nx, "stock": stock, "waste": [int(tab[i])], "run": 0}
		if _plain(next, seen):
			return true
	if not stock.is_empty():
		var turned := stock.duplicate()
		var card: int = turned.pop_back()
		if _plain({"tab": tab, "stock": turned, "waste": [card], "run": 0}, seen):
			return true
	return false


## A position of the deal with 10 to 16 cards left on the table, from a random walk.
func _late_position(rng: RandomNumberGenerator, n: int) -> Dictionary:
	while true:
		var cur := Deals.start(n)
		var tries := 0
		while tries < 400:
			tries += 1
			var left: int = 35 - G.cleared(cur)
			if left <= 16 and left >= 10:
				return cur
			var legal := G.legal_moves(cur)
			if legal.is_empty() or left < 10:
				break
			cur = G.apply(cur, legal[rng.randi() % legal.size()])
	return {}


## A position with 10 to 16 cards left on a winning line of the deal (so the answer is WON).
func _line_position(rng: RandomNumberGenerator, n: int) -> Dictionary:
	var start := Deals.start(n)
	var cur := start
	var picks: Array = []
	for m in Solver.solve(start):
		cur = G.apply(cur, m)
		var left: int = 35 - G.cleared(cur)
		if left <= 16 and left >= 10:
			picks.append(cur)
	if picks.is_empty():
		return {}
	return picks[rng.randi() % picks.size()]


func _run() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 60
	# Every numbered deal from 1 to 40 is won by the solver, and its line replays to a win.
	var wrong: Array = []
	for n in range(1, 41):
		var start := Deals.start(n)
		var s := Solver.new(start)
		var res := s.search(start, ALL)
		if not (Deals.winnable(n) and res == Solver.WON and _wins(start, s.line)):
			wrong.append(n)
	expect(wrong.is_empty(), "deals 1 to 40 are winnable and their lines win (%s)" % [wrong])
	# Sixty random deals up to the end of the winning list.
	wrong.clear()
	for k in 60:
		var n := rng.randi_range(41, Wins.COUNT)
		var start := Deals.start(n)
		var s := Solver.new(start)
		var res := s.search(start, ALL)
		if not (res == Solver.WON and _wins(start, s.line)):
			wrong.append(n)
	expect(wrong.is_empty(), "60 random deals up to the list's end are won by a replayed line (%s)" % [wrong])
	# No shuffle is dealt twice.
	var winning := {}
	for n in range(1, Wins.COUNT + 1):
		winning[Deals.seed_of(n)] = true
	expect(winning.size() == Wins.COUNT, "%d deals, %d different shuffles" % [Wins.COUNT, winning.size()])
	# Harder as the numbers rise, for a casual player simulated apart from the solver.
	var share: Array = []
	for first in [1, 2490, 4981]:
		var wins := 0
		for n in range(first, first + 20):
			wins += Gen.casual_wins(Deals.start(n), n)
		share.append(wins / float(20 * Gen.PLAYOUTS))
	expect(share[0] > 0.3 and share[0] > share[1] * 1.5 and share[1] > share[2] and share[2] > 0.0, "a casual player wins less as the numbers rise (%s)" % [share])
	# Shuffles that cannot be won stay out: these 25 were searched to the end.
	var losing: Array = [1, 2, 4, 7, 12, 13, 16, 17, 19, 23, 24, 25, 26, 27, 28, 29, 33, 35, 36, 38, 41, 42, 43, 46, 50]
	expect(losing.all(func(n: int) -> bool: return not winning.has(n)), "no shuffle known to be lost is dealt")
	var lost_ok := 0
	var not_lost: Array = []
	for k in losing.size():
		var seed: int = losing[k]
		var st := G.layout(seed)
		var res := Solver.new(st).search(st, ALL)
		if res == Solver.LOST:
			lost_ok += 1
		else:
			not_lost.append(seed)
	expect(losing.size() >= 25 and not_lost.is_empty(), "and the solver finds no way to win them (%d tried, %d lost, not lost: %s)" % [losing.size(), lost_ok, not_lost])
	# The solver against the plain search, from 60 late positions (both answers occur).
	var tally := {true: 0, false: 0}
	var differ: Array = []
	for k in 60:
		var n := rng.randi_range(1, 40)
		var cur: Dictionary = _late_position(rng, n) if k % 2 == 0 else _line_position(rng, n)
		if cur.is_empty():
			continue
		var start := Deals.start(n)
		var plain := _plain(cur, {})
		tally[plain] += 1
		var got := Solver.new(start).search(cur, ALL)
		if got != Solver.UNSURE and ((got == Solver.WON) != plain):
			differ.append(n)
		elif got == Solver.UNSURE:
			differ.append(n)
	expect(differ.is_empty() and tally[true] > 3 and tally[false] > 3, "the solver agrees with a plain search (%s won and lost; differ: %s)" % [tally, differ])
	# A search with a small budget runs out, and slices reach the same answer as one big search.
	var hard_seed: int = losing[0]
	var hard := G.layout(hard_seed)
	var one := Solver.new(hard)
	var big := one.search(hard, ALL)
	var big_nodes := one.nodes
	expect(big == Solver.LOST and big_nodes > 50, "the first losing layout needs more than 50 positions (%d)" % big_nodes)
	var slow := Solver.new(hard)
	expect(slow.search(hard, 50) == Solver.UNSURE, "a search cut off at 50 positions is unsure, never lost")
	var slices := 1
	var res := Solver.UNSURE
	while res == Solver.UNSURE and slices < 5000:
		slices += 1
		res = slow.search(hard, 2500)
	expect(res == big and slices > 1, "slices of 2500 reach the same answer as one big search (%d slices)" % slices)
	# Next, previous and daily: the numbers stay in the winnable range.
	var out_of_range: Array = []
	for n in range(1, Deals.NUMBERED + 1, 7):
		var nx := Deals.next_after(n)
		var pv := Deals.previous_before(n)
		if not (Deals.winnable(nx) and nx <= Deals.NUMBERED and Deals.winnable(pv) and pv <= Deals.NUMBERED):
			out_of_range.append(n)
	expect(out_of_range.is_empty(), "next and previous stay in the numbered range (%s)" % [out_of_range.slice(0, 5)])
	expect(Deals.next_after(Deals.NUMBERED) == 1 and Deals.next_after(900000) == 1, "after the last deal the numbers start again")
	expect(Deals.previous_before(1) == 1 and Deals.previous_before(900000) == Deals.NUMBERED, "there is always a deal before")
	var walk := 1
	var steps := 1
	var walk_ok := true
	while Deals.next_after(walk) > walk:
		walk = Deals.next_after(walk)
		steps += 1
		walk_ok = walk_ok and Deals.winnable(walk) and walk <= Deals.NUMBERED
	expect(walk_ok and steps == Deals.NUMBERED, "walking Next visits only winnable numbered deals (%d)" % steps)
	var daily_bad: Array = []
	var seen := {}
	for d in 1000:
		var n := Deals.daily(d)
		seen[n] = true
		if n <= Deals.NUMBERED or n > Wins.COUNT or not Deals.winnable(n):
			daily_bad.append(d)
	expect(daily_bad.is_empty() and seen.size() == 1000, "1000 days give 1000 different winnable deals, none numbered (%s)" % [daily_bad.slice(0, 5)])
	expect(Deals.winnable(Deals.daily(-3)) and Deals.winnable(Deals.daily(1000000)), "any date gets a winnable daily deal")
	print("test_golf_deals: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
