extends RefCounted
## Capture modes for tools/qa_shot.gd and the store pictures, and helpers for the tests. A mode
## may end in "@<locale>" (for example "mid@ja"). Everything goes through the game's own methods.
## Not used in play.

const R = preload("res://scripts/rules.gd")
const DAY := 30  # the daily board of the captures


static func run(host, mode: String) -> void:
	var parts := mode.split("@")
	if parts.size() > 1:
		host.set_language(parts[1])
		host.relocalize()
	var was: bool = host.instant
	host.instant = true
	host.coach_step = host.COACH.size()
	match parts[0]:
		"launch":
			host.coach_step = 0
			host.start_board(1)
		"mid", "help":
			reset(host, 7)
			play(host, 9)
			host.hint()
			if parts[0] == "help":
				host.sheets.open_help()
		"stuck":
			reset(host, 7)
			play(host, 500, true)
		"blocked":
			reset(host, 7)
			play(host, 7)
			block(host)
		"wrap":
			wrap_round(host)
		"back":
			dead_end(host)
		"win":
			reset(host, 7)
			play(host, 500)
		"seal":
			host.boards_cleared = 9
			reset(host, 7)
			play(host, 500)
		"daily", "dailywin":
			host.today_override = DAY
			host.daily_cleared = [DAY - 5, DAY - 4, DAY - 2, DAY - 1]
			host.start_board(12)
			host.play_daily()
			play(host, 8 if parts[0] == "daily" else 500)
		"menu":
			host.today_override = DAY
			host.daily_cleared = [DAY - 5, DAY - 4, DAY - 2, DAY - 1]
			host.boards_cleared = maxi(host.boards_cleared, 27)
			reset(host, 5)
			host.sheets.open_menu()
		"language":
			reset(host, 5)
			host.sheets.open_language()
	host.instant = was
	host.render()


## A fresh deterministic board, coach done.
static func reset(host, n: int) -> void:
	host.instant = true
	host.coach_step = host.COACH.size()
	host.start_board(n)


## Plays the "top" way to clear the current board, stopping after n steps, or at the first Add
## when stop_at_add is set. Returns the steps played.
static func play(host, n: int, stop_at_add: bool = false) -> int:
	var done := 0
	for m in R.solve(R.deal(host.board_no)["cells"], R.WITNESS_ADDS, "top")["moves"]:
		if done >= n:
			break
		if m[0] == R.ADD:
			if stop_at_add:
				break
			host.add_rows()
		else:
			host.tap_tile(m[0])
			host.tap_tile(m[1])
		done += 1
	return done


## Taps two matching tiles with another tile between them, a few cells apart.
static func block(host) -> bool:
	var cells: Array = host.st["cells"]
	for gap in [3, 2, 4, 5]:
		for a in cells.size():
			for b in [a + gap, a + gap * R.COLS, a + gap * (R.COLS + 1), a + gap * (R.COLS - 1)]:
				if b < cells.size() and R.matches(cells[a], cells[b]) and not R.can_pair(cells, a, b) \
						and not host.Sight.blockers(cells, a, b).is_empty():
					host.tap_tile(a)
					host.tap_tile(b)
					return true
	return false


## Plays boards until a pair that goes round the end of a row can be marked, and marks it.
static func wrap_round(host) -> bool:
	for n in range(1, 60):
		reset(host, n)
		for k in 14:
			for p in R.legal_pairs(host.st["cells"]):
				if p[0] % R.COLS < 7 and host.Sight.path(host.st["cells"], p[0], p[1]).size() == 2:
					host._mark(p[0], p[1])
					host.render()
					return true
			if not play_first(host):
				break
	return false


static func play_first(host) -> bool:
	var pairs := R.legal_pairs(host.st["cells"])
	if pairs.is_empty():
		return false
	host.tap_tile(pairs[0][0])
	host.tap_tile(pairs[0][1])
	return true


## Plays boards carelessly (always the pair nearest the bottom) until one ends with nothing left to do.
static func dead_end(host) -> bool:
	for n in range(1, 80):
		reset(host, n)
		for k in 400:
			if R.won(host.st) or host.dead_end():
				break
			var pairs := R.legal_pairs(host.st["cells"])
			if pairs.is_empty() or k in [2, 4, 6, 8]:
				host.add_rows()
			else:
				host.tap_tile(pairs[-1][0])
				host.tap_tile(pairs[-1][1])
		if host.dead_end() and host.can_go_back():
			return true
	return false
