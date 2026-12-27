extends SceneTree
## The moon guard in ai.gd, on the rules and computer players alone (no scene). 1,200 seeded deals:
## a determined shooter in seat 0 (passes its three lowest cards, leads its highest legal card, takes
## every trick it can, else plays its lowest card without points) against three seats playing
## AI.choose: the shooter takes all 26 points in fewer than 16% of deals (measured 12% with the
## guard, 22% without). Then all four seats play AI.choose for 1,200 deals: the mean score per seat
## stays between 6 and 7.6 (moon hands raise the mean, so this bounds how often the moon is shot).
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const DEALS := 1200
const SHOOT_LIMIT := 0.16
const MEAN_LOW := 6.0
const MEAN_HIGH := 7.6
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(170.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: moon guard watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in ["user://hearts_v1.json", "user://hearts_v1.json.tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


## The deal of a seed, as the game shuffles it: Fisher-Yates from the end, then dealt round the table.
func _deal(seed_value: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var d := R.deck()
	for i in range(51, 0, -1):
		var j := rng.randi_range(0, i)
		var t: int = d[i]
		d[i] = d[j]
		d[j] = t
	var hands: Array = [[], [], [], []]
	for i in 52:
		hands[i % 4].append(d[i])
	return hands


## The shooter's card: the highest card that wins the trick, else the lowest card without points,
## else the lowest card. Leading: its highest legal card.
func _shooter_card(legal: Array, trick: Array, broken_ok: bool) -> int:
	if trick.is_empty():
		return AI.highest(legal)
	var led := R.suit(trick[0])
	var win: int = trick[R.winning_index(trick)]
	var winners: Array = legal.filter(func(c: int) -> bool: return R.beats(c, win, led))
	if not winners.is_empty():
		return AI.highest(winners)
	var plain: Array = legal.filter(func(c: int) -> bool: return R.points_of(c) == 0)
	if not plain.is_empty():
		return AI.lowest(plain)
	return AI.lowest(legal)


## One whole hand. Seat 0 is the shooter when `shoot` is true, else every seat plays AI.choose.
## Returns the points each seat took.
func _play(seed_value: int, shoot: bool) -> Array:
	var hands := _deal(seed_value)
	var passes: Array = []
	for s in 4:
		if s == 0 and shoot:
			var low: Array = hands[0].duplicate()
			low.sort_custom(func(a: int, b: int) -> bool: return R.rank(a) < R.rank(b))
			passes.append(low.slice(0, R.PASS_COUNT))
		else:
			passes.append(AI.choose_pass(hands[s]))
	for s in 4:
		for c in passes[s]:
			hands[s].erase(c)
	for s in 4:
		hands[R.pass_target(s, R.LEFT)].append_array(passes[s])
	var leader := R.first_leader(hands)
	var won: Array = [[], [], [], []]
	var voids: Array = [[], [], [], []]
	var seen: Array = []
	var broken := false
	var taken := [0, 0, 0, 0]
	for t in 13:
		var trick: Array = []
		for i in 4:
			var seat := R.seat_of(leader, i)
			var hand: Array = hands[seat]
			var first := t == 0
			var c: int
			if seat == 0 and shoot:
				c = _shooter_card(R.legal(hand, trick, broken, first), trick, broken)
			else:
				c = AI.choose({"hand": hand, "seat": seat, "trick": trick.duplicate(), "leader": leader, "first": first,
					"broken": broken, "seen": seen.duplicate(), "voids": voids, "won": won})["card"]
			if not trick.is_empty() and R.suit(c) != R.suit(trick[0]) and not R.suit(trick[0]) in voids[seat]:
				voids[seat].append(R.suit(trick[0]))
			if R.suit(c) == R.HEART:
				broken = true
			hand.erase(c)
			trick.append(c)
			seen.append(c)
		var w := R.seat_of(leader, R.winning_index(trick))
		for c in trick:
			if R.points_of(c) > 0:
				won[w].append(c)
				taken[w] += R.points_of(c)
		leader = w
	return taken


func _run() -> void:
	_clean()
	var shot := 0
	for i in DEALS:
		var taken := _play(3000 + i, true)
		if int(taken[0]) == R.MOON:
			shot += 1
	var rate := float(shot) / DEALS
	print("shooter takes all 26 in %d of %d deals (%.1f%%)" % [shot, DEALS, rate * 100.0])
	expect(rate < SHOOT_LIMIT, "the shooter takes all 26 in fewer than %d%% of deals (%.1f%%)" % [int(SHOOT_LIMIT * 100), rate * 100.0])

	var total := 0.0
	var moons := 0
	for i in DEALS:
		var taken := _play(9000 + i, false)
		var delta: Array = R.score_hand(taken)["delta"]
		for s in 4:
			total += float(delta[s])
		if R.score_hand(taken)["moon"] >= 0:
			moons += 1
	var mean := total / (4.0 * DEALS)
	print("computer seats only: mean score per seat %.2f, moon shot in %d of %d deals" % [mean, moons, DEALS])
	expect(mean >= MEAN_LOW and mean <= MEAN_HIGH, "the mean score per seat is between %.1f and %.1f (%.2f)" % [MEAN_LOW, MEAN_HIGH, mean])
	_clean()
	print("test_moon_guard: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
