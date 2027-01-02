extends SceneTree
## Measures the computer players on paired deals: every hand is played twice from the same shuffle, once with one
## seat at the higher level and once with that seat at the lower level; all other seats are at the lower level
## both times. So the two columns differ only by what the one seat does.
##   godot --headless --path games/night-train-durak --script res://tools/measure.gd [-- hands [first seed [rows]]]
## hands: per row, 3,000 unless given. rows: a list such as 3:0:2,4:1:2 (players:transfer:higher level); all rows
## when left out. The seat changes every hand and leads the first bout every second hand. The slowest move and
## the count of moves over 50 ms are the higher level's: run this alone, or the times mean little.

const Rules = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")

const LEVEL_NAMES := ["Gentle", "Steady", "Sharp"]

var slowest := 0.0
var timed_moves := 0
var over_budget := 0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var hands := 3000 if a.size() < 1 else int(a[0])
	var first := 31000 if a.size() < 2 else int(a[1])
	var rows: Array = []
	if a.size() >= 3:
		for part: String in a[2].split(","):
			var p := part.split(":")
			rows.append([int(p[0]), p[1] == "1", int(p[2])])
	else:
		for transfer: bool in [false, true]:
			for players: int in [2, 3, 4]:
				for high: int in [AI.STEADY, AI.SHARP]:
					rows.append([players, transfer, high])
	print("| Table | Seat at the higher level: the fool | Same seat, same deals, at the lower level | Worse / better hands | Slowest move | Moves over 50 ms |")
	print("|---|---|---|---|---|---|")
	for row: Array in rows:
		report(row[0], row[2], int(row[2]) - 1, {"transfer": row[1]}, hands, first)
	quit(0)


func play(players: int, seed_value: int, opts: Dictionary, first_lead: int, levels: Array, timed: int) -> int:
	var s := Rules.new_hand(players, seed_value, opts, first_lead)
	var moves := 0
	while s["phase"] != "over" and moves < 3000:
		var seat: int = s["turn"]
		var began := Time.get_ticks_usec()
		var move := AI.choose(Rules.view(s, seat), levels[seat], seed_value + moves)
		if int(levels[seat]) == timed:
			var ms := (Time.get_ticks_usec() - began) / 1000.0
			slowest = maxf(slowest, ms)
			timed_moves += 1
			over_budget += 1 if ms > 50.0 else 0
		s = Rules.play(s, move)
		moves += 1
	return s["fool"]


func report(players: int, high: int, low: int, opts: Dictionary, hands: int, first: int) -> void:
	var fool_high := 0
	var fool_low := 0
	var worse := 0
	var better := 0
	slowest = 0.0
	timed_moves = 0
	over_budget = 0
	for h in hands:
		var seat := h % players
		var lead := seat if (h / players) % 2 == 0 else (seat + 1 + h % (players - 1)) % players
		var with_high: Array = []
		var all_low: Array = []
		for i in players:
			with_high.append(high if i == seat else low)
			all_low.append(low)
		var a := play(players, first + h, opts, lead, with_high, high)
		var b := play(players, first + h, opts, lead, all_low, -1)
		fool_high += 1 if a == seat else 0
		fool_low += 1 if b == seat else 0
		worse += 1 if a == seat and b != seat else 0
		better += 1 if b == seat and a != seat else 0
	print("| %d players%s, %s among %s, %d hands | %.1f %% | %.1f %% | %d / %d | %.1f ms | %d of %d |" % [
		players, ", transfer on" if opts["transfer"] else "", LEVEL_NAMES[high], LEVEL_NAMES[low], hands,
		100.0 * fool_high / hands, 100.0 * fool_low / hands, worse, better, slowest, over_budget, timed_moves])
