extends SceneTree
## Lists the shuffle seeds in a range whose Golf layout can be won, each with how forgiving it is: the
## wins in PLAYOUTS games of a casual player. Every other layout is searched to the end. Usage (tools/build_golf_deals.py runs this):
##   Godot --headless --path games/tripeaks-table --script res://tools/gen_golf.gd -- <first> <last>
const R = preload("res://scripts/golf_rules.gd")
const Solver = preload("res://scripts/golf_solver.gd")
const BUDGET := 20000000
const PLAYOUTS := 400


## A casual player: never turns the stock while a card fits, and among the cards that fit prefers, two
## times in three, one that lets another card follow. Returns the wins in PLAYOUTS games.
static func casual_wins(deal: Dictionary, shuffle_seed: int) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = shuffle_seed
	var tab: Array = (deal["tab"] as Array).map(func(c: int) -> int: return c % 13)
	var draws: Array = (deal["stock"] as Array).map(func(c: int) -> int: return c % 13)
	draws.reverse()
	var first: int = deal["waste"][0] % 13
	var wins := 0
	for game in PLAYOUTS:
		var left := [5, 5, 5, 5, 5, 5, 5]
		var pile := first
		var cards := 35
		var turned := 0
		while cards > 0:
			var fits: Array = []
			var leads: Array = []
			for c in 7:
				if left[c] == 0 or absi(tab[(left[c] - 1) * 7 + c] - pile) != 1:
					continue
				fits.append(c)
				var r: int = tab[(left[c] - 1) * 7 + c]
				for o in 7:
					var n: int = left[o] - 1 if o == c else left[o]
					if n > 0 and absi(tab[(n - 1) * 7 + o] - r) == 1:
						leads.append(c)
						break
			if fits.is_empty():
				if turned == draws.size():
					break
				pile = draws[turned]
				turned += 1
				continue
			var from := leads if not leads.is_empty() and rng.randf() < 0.667 else fits
			var c: int = from[rng.randi() % from.size()]
			left[c] -= 1
			pile = tab[left[c] * 7 + c]
			cards -= 1
		if cards == 0:
			wins += 1
	return wins


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var wins: Array = []
	var unsure: Array = []
	var most := 0
	var total := 0
	for n in range(int(a[0]), int(a[1]) + 1):
		var deal := R.layout(n)
		var s := Solver.new(deal)
		match s.search(deal, BUDGET):
			Solver.WON: wins.append([n, casual_wins(deal, n)])
			Solver.UNSURE: unsure.append(n)
		most = maxi(most, s.nodes)
		total += s.nodes
	print("RESULT ", JSON.stringify({"first": int(a[0]), "last": int(a[1]), "wins": wins, "unsure": unsure, "most": most, "total": total}))
	quit()
