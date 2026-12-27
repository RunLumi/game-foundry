extends RefCounted
## States for tools/qa_shot.gd, the store captures and the tests. Never reached by play.

const R = preload("res://scripts/rules.gd")
const Games = preload("res://scripts/games.gd")


static func run(host: Control, mode: String) -> void:
	host.instant = true
	host.sheets.close_sheets()
	host.today_override = 41
	var saying := mode.begins_with("saying")
	host.change_game(Games.CRYPTOGRAM if saying else Games.CODEWORD)
	host.boards.clear()
	host.solved.clear()
	host.a = R.blank(host.puzzle())
	host.coach_step = host.COACH_STEPS
	match mode:
		"launch":
			host.coach_step = 0
			host.level(0)
		"mid":
			host.level(1)
			play(host, 4)
		"grid", "grid_menu", "grid_help":
			host.level(30)
			play(host, 9)
			host.solved = range(0, 30)
			host.render()
		"grid_big":
			host.level(45)
			play(host, 8)
		"grid_hint":
			host.level(24)
			play(host, 7)
			host.hint()
		"win":
			host.solved = range(0, 28)
			host.level(28)
			play(host, 27)
		"saying", "saying_help":
			host.level(41)
			play(host, 7)
		"saying_start":
			host.level(13)
		"saying_hint":
			host.level(62)
			play(host, 5)
			host.hint()
		"saying_long":
			host.level(longest())
			play(host, 5)
		"saying_win":
			host.solved = range(0, 12)
			host.level(12)
			play(host, 27)
		"menu", "saying_menu":
			host.solved = range(0, 9)
			host.level(9)
			host.sheets.open_menu()
		"shelf":
			host.solved = range(0, 21) + [24, 25]
			host.level(21)
			host.sheets.open_shelf()
	if mode.ends_with("_help"):
		host.hint()
		host.sheets.open_help()


## Fills the next n open numbers with the right letters, in reading order.
static func play(host: Control, n: int) -> void:
	for i in n:
		var q: int = R.next_square(host.puzzle(), host.a, -1)
		if q < 0:
			return
		host._tap_square(q)
		host.put(host.puzzle()["answer"][host.puzzle()["codes"][q]])


static func longest() -> int:
	var best := 0
	for i in Games.count(Games.CRYPTOGRAM):
		if Games.puzzle(Games.CRYPTOGRAM, i)["codes"].size() > Games.puzzle(Games.CRYPTOGRAM, best)["codes"].size():
			best = i
	return best
