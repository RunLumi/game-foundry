extends RefCounted
## QA hooks for tools/qa_shot.gd, tools/qa_capture.gd, store capture and the tests. Static
## functions that take the main scene as `host`. Never reached by play.

const R = preload("res://scripts/rules.gd")


## A fresh match with a fixed deal, the coach finished and nothing chosen.
static func reset(host, seed_value: int, dealer: int = 0) -> void:
	host.sheets.close_sheets()
	host.count_timer.stop()
	host.scores = [0, 0]
	host.before = [0, 0]
	host.dealer = dealer
	host.match_recorded = false
	host.coach_step = host.COACH_STEPS
	host.teach = false
	host.next_seed = seed_value
	host.deal()


## Plays your side by the hint until `stop` says so, or until the hand is over.
static func auto(host, stop: Callable = func() -> bool: return false) -> void:
	for guard in 40:
		if stop.call() or not host.my_turn():
			return
		var cards: Array = host.advice()["cards"]
		if host.phase == "discard":
			host.selected = cards
			host.discard()
		else:
			host.human_play(cards[0])


static func reveal(host, steps: int) -> void:
	for k in steps:
		host._reveal_next()
	host.count_timer.stop()


## Screenshot states (no effect on play). Scores are set so that the pegs stand on the board.
static func mode(host, name: String) -> void:
	match name:
		"deal":
			reset(host, 7)
			_scores(host, [52, 47], [44, 41])
		"throw":
			reset(host, 7)
			_scores(host, [52, 47], [44, 41])
			host.hint()
		"mid":
			reset(host, 12, 1)
			_scores(host, [38, 45], [32, 43])
			auto(host, func() -> bool: return host.phase == "peg" and host.seq.size() >= 3)
			host.held = []
		"show":
			reset(host, 673, 1)  # 5 6 7 8 of hearts and a nine: two fifteens, a run of five, a flush
			_scores(host, [61, 58], [55, 57])
			auto(host)
			reveal(host, 2)
		"counted":
			reset(host, 40, 1)
			auto(host)
			reveal(host, 99)
		"last":
			reset(host, 40, 1)
			auto(host)
			reveal(host, 99)
			host.sheets.open_last_hand()
		"win":
			reset(host, 3)
			host.scores = [host.GOAL, 97]
			host.before = [113, 91]
			host.phase = "finished"
			host.best_hand = 16
			host.render()
			host.sheets.show_win()
		"menu":
			reset(host, 7)
			host.sheets.open_menu()
		"help":
			reset(host, 7)
			host.sheets.open_help()
		"language":
			reset(host, 7)
			host.sheets.open_languages()
	host.render()


static func _scores(host, now: Array, back: Array) -> void:
	host.scores = now
	host.before = back
	host._sync_board(true)
	host.render()
