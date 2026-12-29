extends RefCounted
## QA hooks for tools/qa_shot.gd, tools/qa_capture.gd, store capture and the tests. Static
## functions that take the main scene as `host`, so main.gd stays under the project's line limit.
## Never reached by play. main.gd keeps one-line wrappers, so callers do not change.

const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")

## Seeds already found, by mode. The deal and the play depend on the seed alone, so the language
## tests can go straight back to it for each language and window size.
static var found: Dictionary = {}


## Starts a fresh deal with a fixed seed, with the coach already finished and no computer delay.
static func reset(host, seed_value: int) -> void:
	host.sheets.close_sheets()
	host.step_timer.stop()
	host.scores = [0, 0]
	host.bags = [0, 0]
	host.hand_no = 1
	host.dealer = 3
	host.coach_step = host.COACH.size()
	host.game_recorded = false
	host.next_seed = seed_value
	host.instant = true
	host.deal()


## Plays the human's turns by the computer's choice until `stop` says so or the hand ends.
## A bid is the hint's bid. The table is drawn once, at the end: redrawing it for every card made
## up most of the time of the language tests.
static func auto(host, stop: Callable) -> void:
	host.hud.built = false  # render() waits for a built table
	_play_on(host, stop)
	host.hud.built = true
	host.render()


static func _play_on(host, stop: Callable) -> void:
	var guard := 0
	while not stop.call() and guard < 300:
		guard += 1
		if host.phase == "hand_end" or host.phase == "finished":
			return
		if host.phase == "bid" and host.turn == 0:
			host.hint()
			host.confirm_bid()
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


## The first seed from `from` whose played hand passes `ok`. Returns false when none does.
static func find(host, mode: String, from: int, ok: Callable, stop: Callable = never) -> bool:
	for s in range(found.get(mode, from), from + 400):
		reset(host, s)
		auto(host, stop)
		if ok.call():
			found[mode] = s
			return true
	return false


## A trick in which the three computer seats each had a different reason, one of them a
## set, cover, shield, probe or high play. Sets `at` to the page that shows it.
static func review_trick(host, at: Array) -> bool:
	at[0] = 0
	var log: Dictionary = host.hand_log
	for k in log["tricks"].size():
		var t: Dictionary = log["tricks"][k]
		var why: Array = []
		for i in 4:
			if (int(t["leader"]) + i) % 4 != 0:
				why.append(t["why"][i])
		if why.size() != 3 or "" in why or "only" in why:
			continue
		var telling := ["set", "cover", "shield", "probe", "high"]
		var distinct: bool = why[0] != why[1] and why[1] != why[2] and why[0] != why[2]
		if distinct and why.any(func(w: String) -> bool: return w in telling):
			at[0] = k + 1
			return true
	return false


static func run(host, mode: String) -> void:
	# "mid@ja" shows a mode in one language (store and locale pictures).
	if mode.contains("@"):
		var parts := mode.split("@")
		mode = parts[0]
		host.set_language(parts[1])
	match mode:
		"bid":
			reset(host, 5)
			host.hint()
		"mid":
			# Last to play in the trick, your team already has two tricks, most of the hand held,
			# spades broken if it can be found, and a hint shown.
			# auto() stops at `stop`, so the full state must be in it, not only in the check after.
			var stop := func() -> bool:
				return mine(host) and host.trick.size() == 3 and host.hands[0].size() >= 7 \
					and host.tricks[0] + host.tricks[R.partner(0)] >= 2
			if not find(host, "mid", 7, func() -> bool: return stop.call() and host.broken, stop):
				find(host, "mid", 7, stop, stop)
			host.hint()
		"hand":
			# Your team made its bid and a Nil or bag line shows.
			find(host, "hand", 9, func() -> bool:
				return host.phase == "hand_end" and host.result["made"][0] and host.result["lines"][0].size() >= 2)
		"review", "review_deal":
			var at := [0]
			find(host, "review", 9, func() -> bool: return review_trick(host, at))
			host.sheets.open_review(at[0] if mode == "review" else 0)
		"practice":
			reset(host, 9)
			auto(host, never)
			host.replay_deal()
			auto(host, func() -> bool: return mine(host) and host.seen.size() >= 4)
		"last":
			reset(host, 7)
			auto(host, func() -> bool: return mine(host) and host.seen.size() >= 12)
			host.sheets.open_last_trick()
		"win":
			reset(host, 3)
			host.scores = [512, 388]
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
		"nil":
			# Your partner's Nil is in danger and you can take the trick away; the hint shows how.
			var cover := func() -> bool:
				return mine(host) and host.bids[R.partner(0)] == 0 and host.trick.size() == 3 and AI.choose(host.context(0))["code"] == "cover"
			find(host, "nil", 9, cover, cover)
			host.hint()
	host.instant = false
	host.render()
