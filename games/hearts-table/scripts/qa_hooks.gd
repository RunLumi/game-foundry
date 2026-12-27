extends RefCounted
## States for tools/qa_shot.gd, the store captures and the tests. Never reached by play.

const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")


static func reset(host, seed_value: int) -> void:
	host.sheets.close_sheets()
	host.step_timer.stop()
	host.scores = [0, 0, 0, 0]
	host.hand_no = 1
	host.coach_step = host.COACH.size()
	host.game_recorded = false
	host.next_seed = seed_value
	host.instant = true
	host.deal()


## Plays your turns by the computer's choice until `stop` says so or the hand ends.
static func auto(host, stop: Callable) -> void:
	var guard := 0
	while not stop.call() and guard < 200:
		guard += 1
		if host.phase == "hand_end" or host.phase == "finished":
			return
		if host.phase == "pass":
			host.hint()
			host.confirm_pass()
		elif host.phase == "play" and host.turn == 0:
			host.play_human(AI.choose(host.context(0))["card"])
		elif host.phase == "trick":
			host.collect()
		else:
			host._pump()


static func never() -> bool:
	return false


static func mine(host) -> bool:
	return host.phase == "play" and host.turn == 0


## Seeds already found, by mode. The deal and the play depend on the seed alone, so the language
## tests can go straight back to it for each language and window size.
static var found: Dictionary = {}


## The first seed from `from` whose played hand passes `ok`.
static func find(host, mode: String, from: int, ok: Callable, stop: Callable = never) -> void:
	for s in range(found.get(mode, from), from + 400):
		reset(host, s)
		auto(host, stop)
		if ok.call():
			found[mode] = s
			return


static func clean(host) -> bool:
	return host.phase == "hand_end" and int(host.result["taken"][0]) == 0 and int(host.result["moon"]) < 0


static func run(host, mode: String) -> void:
	# "mid@ja" shows a mode in one language (store and locale pictures).
	if mode.contains("@"):
		var parts := mode.split("@")
		mode = parts[0]
		host.set_language(parts[1])
	match mode:
		"pass":
			reset(host, 5)
			host.hint()
		"mid":
			# Last to play, points already taken, most of the hand still held, and a hint shown.
			var stop := func() -> bool: return mine(host) and host.trick.size() == 3 and host.seen.size() >= 12
			find(host, "mid", 7, func() -> bool:
				return stop.call() and host.hands[0].size() >= 9 and range(4).filter(func(s: int) -> bool: return host.points_now(s) > 0).size() >= 2, stop)
			host.hint()
		"hand":
			find(host, "hand", 9, func() -> bool: return clean(host))
		"review", "review_deal":
			# A trick in which the three computer seats had three different reasons.
			var page := [0]
			find(host, "review", 9, func() -> bool:
				page[0] = 0
				for k in host.hand_log["tricks"].size():
					var why: Array = host.hand_log["tricks"][k]["why"].filter(func(c: String) -> bool: return c != "" and c != "only")
					if why.size() == 3 and why[0] != why[1] and why[1] != why[2] and why[0] != why[2] and ("stop" in why or "give" in why or "keep" in why):
						page[0] = k + 1
						return true
				return false)
			host.sheets.open_review(page[0] if mode == "review" else 0)
		"practice":
			reset(host, 9)
			auto(host, never)
			host.replay_deal()
			auto(host, func() -> bool: return mine(host) and host.seen.size() >= 4)
		"moon":
			# One player holds every point and it is your turn.
			var stop := func() -> bool: return mine(host) and R.moon_watch(host.won) > 0
			find(host, "moon", 20, stop, stop)
		"last":
			reset(host, 7)
			auto(host, func() -> bool: return mine(host) and host.seen.size() >= 12)
			host.sheets.open_last_trick()
		"win":
			reset(host, 3)
			host.scores = [38, 104, 61, 57]
			host.phase = "finished"
			host._record_game()
			host.render()
			host.sheets.show_win()
		"help":
			reset(host, 7)
			host.hint()
			host.sheets.open_help()
		"menu":
			reset(host, 7)
			host.sheets.open_menu()
	host.instant = false
	host.render()
