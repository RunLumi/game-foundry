extends RefCounted
## QA hooks for tools/qa_shot.gd, store capture and the tests. Static functions that take the
## main scene as `host`. Never reached by play.

const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")


## A fresh deterministic hand, coach done, player to move.
static func reset(host, seed_no: int) -> void:
	host.instant = true
	host.scores = [0, 0]
	host.coach_step = host.COACH_STEPS
	host.start_hand(seed_no if seed_no % 2 == 1 else seed_no + 1)


## Plays n of your turns through the game's own methods (draw per hint, discard per hint).
static func play_moves(host, n: int) -> void:
	for _i in n:
		if not host.my_turn() or host.st["phase"] == "over":
			break
		var d := AI.draw_hint(host.st, 0)
		if d["from"] == "discard":
			host.tap_discard()
		else:
			host.tap_stock()
		var pick := AI.discard_hint(host.st, 0)
		host.tap_card(pick["card"])
		if R.can_knock(host.st, 0, pick["card"]) and (int(pick["dw"]) <= 4 or (host.st["stock"] as Array).size() < 16):
			host.knock()
			return
		host._discard(pick["card"])


static func hand(codes: String) -> Array:
	var out: Array = []
	for code in codes.split(" ", false):
		out.append(R.SUITS.find(code.right(1)) * 13 + R.RANKS.find(code.left(code.length() - 1)))
	return out


## A knock-ready table: you hold 11 cards, dropping the king leaves 6 deadwood.
static func knock_table(host) -> void:
	var mine := hand("AH 2H 3H 5C 5D 5S 9S 10S JS 6D KC")
	var theirs := hand("4H 5H 8S 8D 8C QC KD 2D 3C 9D")
	var used := {}
	for c in mine + theirs:
		used[c] = true
	var rest: Array = []
	for c in 52:
		if not used.has(c):
			rest.append(c)
	var top: int = rest.pop_back()
	host.st = {"hands": [mine, theirs], "stock": rest, "discard": [top], "turn": 0, "phase": "discard",
		"taken": -1, "result": {}, "number": host.hand_no}
	host.undo_stack.clear()
	host._clear_marks()


static func mode(host, what: String) -> void:
	host.instant = true
	host.coach_step = host.COACH_STEPS
	match what:
		"launch":
			host.start_hand(1)
		"mid", "help":
			reset(host, 7)
			play_moves(host, 3)
			if host.st["phase"] == "draw":
				host.tap_stock()
			host.hint()
			if what == "help":
				host.sheets.open_help()
		"ready":
			reset(host, 3)
			knock_table(host)
			host.coach_step = host.COACH_STEPS
			host.sel = -1
			host.render()
		"knock":
			reset(host, 3)
			knock_table(host)
			host.sel = hand("KC")[0]
			host.render()
			host.knock()
		"gin":
			reset(host, 3)
			knock_table(host)
			host.st["hands"][0] = hand("AH 2H 3H 4H 5C 5D 5S 9S 10S JS KC")
			host.st["hands"][1] = hand("4D 5H 8S 8D 2C QC KD 2D 3C 9D")
			var used := {}
			for c in host.st["hands"][0] + host.st["hands"][1]:
				used[c] = true
			var rest: Array = []
			for c in 52:
				if not used.has(c):
					rest.append(c)
			host.st["discard"] = [rest.pop_back()]
			host.st["stock"] = rest
			host.sel = hand("KC")[0]
			host.knock()
		"swap":
			reset(host, 3)
			knock_table(host)
			host.sel = hand("KC")[0]
			host.knock()
			host.play_swapped()
		"swapped":
			mode(host, "swap")
			host.instant = true
			for guard in 60:
				if host.st["phase"] == "over":
					break
				play_moves(host, 1)
		"language":
			reset(host, 5)
			host.sheets.open_languages()
		"menu":
			reset(host, 5)
			host.sheets.open_menu()
		"win":
			host.scores = [92, 60]
			reset(host, 3)
			host.scores = [92, 60]
			knock_table(host)
			host.sel = hand("KC")[0]
			host.knock()
	host.instant = DisplayServer.get_name() == "headless"
	host.render()
