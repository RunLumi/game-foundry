extends RefCounted
## States for tools/qa_shot.gd, the store captures and the tests. Never reached by play.

const Golf = preload("res://scripts/golf_rules.gd")
const Games = preload("res://scripts/games.gd")


static func run(host: Control, mode: String) -> void:
	host.instant = true
	var golf := mode.begins_with("golf")
	host.change_game(Games.GOLF if golf else Games.TRIPEAKS)
	host.coach_step = host.COACH_STEPS
	match mode:
		"golf":
			host.new_deal(7)
			var path := line(host)
			play(host, path, 28)
			# On to a table with a clear column, two ranks that fit and a card to play.
			for k in range(28, path.size() - 6):
				if (host.st["tab"] as Array).slice(0, 7).has(-1) and Golf.fitting_ranks(host.st).size() == 2 and path[k]["t"] == "play":
					break
				play(host, [path[k]], 1)
			host.hint()
		"golf_start":
			var first := 3
			while Golf.fitting_ranks(host.deals.start(first)).size() < 2:
				first += 1
			host.new_deal(first)
		"golf_stuck":
			var n := 2400
			while host.rules.won(end_of(host, n)) or host.rules.cleared(end_of(host, n)) < 26:
				n += 1  # a stuck table with some columns clear
			host.new_deal(n)
			play(host, host.rules.autoplay(host.start_st), 1000)
		"golf_win":
			host.new_deal(3)
			play(host, line(host), 1000)
		"golf_help":
			host.new_deal(7)
			play(host, line(host), 33)
			host.hint()
			host.sheets.open_help()
		"golf_menu":
			host.today_override = 25
			host.daily_cleared = [22, 24]
			host.new_deal(7)
			host.sheets.open_menu()
		"launch":
			host.new_deal(5)
			host.hint()
		"mid":
			host.new_deal(9)
			play(host, line(host), 17)
			host.hint()
		"stuck":
			host.new_deal(1)
			play(host, host.rules.autoplay(host.start_st), 1000)
		"back":
			run(host, "stuck")
			host.instant = true
			host.go_back()
		"lost":
			host.new_deal(1)
			var auto: Array = host.rules.autoplay(host.start_st)
			play(host, auto, auto.size() - 6)
			host.hint()
		"win":
			host.new_deal(3)
			play(host, line(host), 1000)
		"help":
			host.new_deal(9)
			play(host, line(host), 12)
			host.hint()
			host.sheets.open_help()
		"daily", "menu":
			host.today_override = 25
			host.daily_cleared = [19, 21, 22, 24]
			host.new_deal(12)
			if mode == "daily":
				host.play_daily()
				play(host, line(host), 14)
			else:
				host.sheets.open_menu()
		"language":
			host.sheets.open_languages()
	host.instant = false
	host.render()


## Where the game's own simple player ends on deal n.
static func end_of(host: Control, n: int) -> Dictionary:
	var st: Dictionary = host.deals.start(n)
	for m in host.rules.autoplay(st):
		st = host.rules.apply(st, m)
	return st


## A way to win the deal on the table.
static func line(host: Control) -> Array:
	return Games.TABLE[host.game_id]["solver"].solve(host.start_st)


## Plays the first n moves of a line through the game's own bookkeeping.
static func play(host: Control, path: Array, n: int) -> void:
	for m in path.slice(0, n):
		host._push_undo()
		host.st = host.rules.apply(host.st, m)
		host.moves += 1
		if host.rules.won(host.st):
			host._finish()
	host._clear_advice()
	if host.stuck():
		host._look_back()
