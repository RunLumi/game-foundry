extends RefCounted
## States for tools/qa_shot.gd, the store captures and the tests. Never reached by play.

const AI = preload("res://scripts/ai.gd")


static func reset(host, seed_value: int, last_dealer: int = 3) -> void:
	host.sheets.close_sheets()
	host.step_timer.stop()
	host.scores = [0, 0]
	host.hand_no = 1
	host.dealer = last_dealer
	host.coach_step = host.COACH.size()
	host.game_recorded = false
	host.ledger = []
	host.next_seed = seed_value
	host.instant = true
	host.deal()


## Plays your turns by hint until `stop` says so.
static func auto(host, stop: Callable) -> void:
	var guard := 0
	while not stop.call() and guard < 120:
		guard += 1
		if host.phase == "hand_end" or host.phase == "finished":
			return
		if host.turn == 0 and host.phase in ["call1", "call2"]:
			host.hint()
			if host.hint_call is String and host.hint_call == "order":
				host.order_up()
			elif host.hint_call is int:
				host.name_suit(host.hint_call)
			else:
				host.pass_call()
		elif host.phase == "discard":
			host.hint()
			host.discard(host.hint_card)
		elif host.phase == "play" and host.turn == 0:
			host.play_human(AI.choose(host.context(0))["card"])
		elif host.phase == "trick":
			host.collect()
		else:
			host._pump()


static func run(host, mode: String) -> void:
	match mode:
		"call2":
			# Everyone passed once: you name a suit.
			for s in range(3, 900):
				reset(host, s, 0)  # West deals, so you are not the one who must name a suit
				if host.phase == "call1" and host.turn == 0:
					host.pass_call()
				if host.phase == "call2" and host.turn == 0 and not host.stuck():
					break
		"discard":
			for s in range(3, 200):
				reset(host, s)
				auto(host, func() -> bool: return host.phase == "discard" or host.phase == "play")
				if host.phase == "discard":
					break
			host.hint()
		"alone":
			# You go alone, two tricks in, last to play to the third.
			for s in range(1560, 4000):
				reset(host, s)
				auto(host, func() -> bool: return host.phase == "play" and (host.alone_seat != 0 or (host.turn == 0 and host.tricks_played() >= 2 and host.trick.size() == 2)))
				if host.phase == "play" and host.alone_seat == 0 and host.trick.size() == 2:
					break
		"review", "review_deal":
			# A trick in which the three computer seats had three different reasons.
			var page := 0
			for s in range(9, 400):
				reset(host, s)
				auto(host, func() -> bool: return false)
				for k in host.hand_log["tricks"].size():
					var why: Array = host.hand_log["tricks"][k]["why"].filter(func(c: String) -> bool: return c != "" and c != "only")
					if why.size() == 3 and why[0] != why[1] and why[1] != why[2] and why[0] != why[2]:
						page = k + 1
						break
				if page > 0 and int(host.result["maker_team"]) == 0 and not host.result["euchred"]:
					break
				page = 0
			host.sheets.open_review(page if mode == "review" else 0)
		"practice":
			run(host, "hand")
			host.instant = true
			host.replay_deal()
			auto(host, func() -> bool: return host.phase == "play" and host.turn == 0 and host.tricks_played() >= 1)
		"call":
			# A deal where you are first to call, with a hint shown.
			for s in range(3, 60):
				reset(host, s)
				if host.phase == "call1" and host.turn == 0:
					break
			host.hint()
		"mid":
			# Last to play to the third trick, with a hint shown.
			for s in range(19, 400):
				reset(host, s)
				auto(host, func() -> bool: return host.phase == "play" and host.turn == 0 and host.trick.size() == 3 and host.tricks_played() >= 2)
				if host.phase == "play" and host.turn == 0 and host.trick.size() == 3 and host.hands[0].size() == 3:
					break
			host.hint()
		"hand":
			for s in range(9, 60):
				reset(host, s)
				auto(host, func() -> bool: return false)
				if host.phase == "hand_end" and int(host.result["maker_team"]) == 0 and not host.result["euchred"]:
					break
		"win":
			reset(host, 3)
			host.scores = [10, 7]
			host.phase = "finished"
			host._record_game()
			host.render()
			host.sheets.show_win()
		"last":
			reset(host, 7)
			auto(host, func() -> bool: return host.phase == "play" and host.turn == 0 and host.tricks_played() >= 2 and host.trick.is_empty())
			host.render()
			host.sheets.open_last_trick()
		"ledger":
			reset(host, 9)
			for i in 4:
				auto(host, func() -> bool: return false)
				if host.phase == "hand_end":
					host.next_hand()
			auto(host, func() -> bool: return host.phase == "play" and host.turn == 0)
			host.sheets.open_menu()
		"help":
			reset(host, 7)
			auto(host, func() -> bool: return host.phase == "play" and host.turn == 0)
			host.hint()
			host.sheets.open_help()
	host.instant = false
	host.render()
