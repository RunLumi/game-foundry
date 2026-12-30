extends RefCounted
## QA hooks for Yatzy Veranda: deterministic states for the capture tool and tests. A mode may end
## in "@<locale>" (for example "mid@ja"). Each one drives main.gd (`g`) through its own methods.

const R = preload("res://scripts/rules.gd")
const Ai = preload("res://scripts/ai.gd")
const Advisor = preload("res://scripts/advisor.gd")
const P = preload("res://scripts/palette.gd")
const DAY := 30  # the "today" of the captures


## Fresh, deterministic solo Classic game with the coach finished.
static func reset(g: Control, seed_value: int, m: int = P.MODE_SOLO, s: int = R.CLASSIC) -> void:
	g.sheets.close_all()
	g.rng.seed = seed_value
	g.home_game = {}
	g.daily_game = {}
	g.today_override = DAY
	g.daily_done = [DAY - 5, DAY - 4, DAY - 2]
	g.start_game(m, s, seed_value)
	g.coach = P.COACH.size()
	g.persist()
	g.render()


## `n` full turns (roll, keep, roll, score) through the game's own methods.
static func play_moves(g: Control, n: int) -> void:
	for k in range(n):
		if g.is_over():
			break
		turn(g)


static func turn(g: Control) -> void:
	for used in [1, 2, 3]:
		g.roll()
		if g.dice.is_empty() or g.is_over():
			return
		var advice: Dictionary = Advisor.advise(g.style, g.dice, used, g.cards[g.turn])
		if int(advice["keep"]) == Ai.KEEP_ALL:
			g.score_box(advice["box"], true)
			return
		_hold(g, advice["keep"])


static func _hold(g: Control, keep: int) -> void:
	for i in 5:
		if ((keep >> i) & 1) != ((g.held >> i) & 1):
			g.toggle_hold(i)


## Records of someone who has played for a while.
static func _seasoned(g: Control) -> void:
	g.games = 27
	g.results = [0, 0, 1, 0, 0, 2, 0, 1, 0, 0, 3, 0, 0, 1, 0, 0, 0, 1, 0, 2, 0, 0, 1, 0, 0, 1, 0]
	g.best = [268, 241]
	g.wins = 7
	g.losses = 5
	g.rolled = [[1412, 1391, 1424, 1385, 1407, 1396], [441, 462, 449, 455, 438, 460]]


## States for captures and tests (no effect on play).
static func mode(g: Control, mode_name: String) -> void:
	var parts := mode_name.split("@")
	if parts.size() > 1:
		g.set_language(parts[1])
		g.relocalize()
	_seasoned(g)
	match parts[0]:
		"launch":
			reset(g, 5)
			g.games = 0
			g.results = []
			g.best = [0, 0]
			g.coach = 0
		"mid", "hint", "hintbox":
			reset(g, 31)
			play_moves(g, 4)
			g.roll()
			if parts[0] == "mid":
				_hold(g, Advisor.advise(g.style, g.dice, 1, g.cards[0])["keep"])
			else:
				if parts[0] == "hintbox":
					g.roll()
					g.roll()
				g.hint()
		"win", "solved":
			reset(g, 7)
			stage_win(g)
		"bird":
			g.games = 24
			reset(g, 7)
			stage_win(g)
		"yatzy":
			reset(g, 13)
			g.cards[0] = {"ones": 3, "twos": 4, "fours": 12, "chance": 22}
			g.dice = [6, 6, 6, 6, 6]
			g.held = 0
			g.rolls = 1
			g.score_box("yatzy", true)
		"nordic":
			reset(g, 21, P.MODE_SOLO, R.NORDIC)
			play_moves(g, 6)
			g.roll()
		"maren", "marenwin":
			reset(g, 17, P.MODE_MAREN)
			g.cards = [{"ones": 3, "threes": 9, "fives": 15, "small_straight": 30, "chance": 23},
				{"twos": 6, "threes": 9, "sixes": 18, "full_house": 25, "small_straight": 30}]
			if parts[0] == "maren":
				g.roll()
			else:
				g.cards = [stage_card(), stage_card()]
				g.cards[1]["yatzy"] = 0
				g.cards[1]["sixes"] = 18
				g._finish()
			g.render()
		"two":
			reset(g, 11, P.MODE_PASS)
			play_moves(g, 6)
			g.roll()
			g.toggle_hold(0)
		"daily", "dailywin":
			reset(g, 9)
			g.play_daily()
			if parts[0] == "daily":
				play_moves(g, 3)
				g.roll()
			else:
				stage_win(g)
		"zero":
			reset(g, 3)
			g.roll()
			g.sheets.confirm_zero("large_straight")
		"help":
			reset(g, 31)
			play_moves(g, 4)
			g.roll()
			g.hint()
			g.open_help()
		"menu", "language", "dice":
			reset(g, 9, P.MODE_MAREN)
			g.roll()
			g._open_menu(false)
			if parts[0] == "language":
				g.sheets.open_language()
			elif parts[0] == "dice":
				g.sheets.open_dice()
	g.render()


## A believable finished Classic card (302 points, upper bonus earned).
static func stage_card() -> Dictionary:
	return {"ones": 3, "twos": 4, "threes": 9, "fours": 12, "fives": 20, "sixes": 18,
		"three_kind": 22, "four_kind": 0, "full_house": 25, "small_straight": 30,
		"large_straight": 40, "yatzy": 50, "chance": 28}


static func stage_win(g: Control) -> void:
	g.cards = [stage_card(), {}]
	g.turn = 0
	g.dice = []
	g.last_dice = [5, 5, 5, 5, 5]
	g.held = 0
	g.rolls = 0
	g.undo = {}
	g._finish()
	g.persist()
	g.render()
