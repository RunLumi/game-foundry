extends RefCounted
## QA hooks for tests and captures: fresh deterministic hands, real moves through main's own
## methods, and the named moments the capture script asks for.
const Rules = preload("res://scripts/rules.gd")
const Ai = preload("res://scripts/ai.gd")
const Save = preload("res://scripts/save.gd")
const Display = preload("res://scripts/kit/display.gd")


## A fresh journey from `seed_value`, coach done, two players, the first hand dealt.
static func reset(main: Node, seed_value: int, players: int = 2, coach: int = Save.COACH_DONE) -> void:
	for key in main.pages:
		main.pages[key].close()
	var lang: String = main.data["lang"]
	main.data = Save.fresh()
	main.data["lang"] = lang
	main.data["coach"] = coach
	main.data["players"] = players
	main.data["journey"] = maxi(1, absi(seed_value))
	main._arrival_due = true
	main._deal()
	main.finish_playback()


## `n` real moves of the player's, each the one the hint would play.
static func play_moves(main: Node, n: int) -> void:
	for i in n:
		if not main.my_turn():
			break
		var h: Dictionary = Ai.hint(Rules.view(main.game, 0))
		var move: Dictionary = h.get("move", {})
		if move.is_empty() or not Rules.is_legal(main.game, move):
			move = Rules.legal(main.game)[0]
		_tap(main, move)
		main.finish_playback()


## The same taps a person would make for this move.
static func _tap(main: Node, move: Dictionary) -> void:
	match str(move["t"]):
		"take", "pass":
			main.tap_main()
		"attack":
			main.tap_card(int(move["c"]))
		"defend":
			main.tap_card(int(move["c"]))
			if main.picked >= 0:
				main.tap_place(int(move["on"]))
		"transfer":
			main.tap_card(int(move["c"]))
			if main.picked >= 0:
				main.tap_transfer()


static func mode(main: Node, what: String) -> void:
	match what:
		"mid":
			_mid(main)
		"win":
			_finish(main, false)
			main.pages["arrival"].close()
		"arrival":
			_finish(main, false)
			main.open_page("arrival", main.stage.main_btn)
		"menu":
			_mid(main)
			main.open_page("ticket", main.stage.menu_btn)
		"help":
			_mid(main)
			main.tap_hint()
			main.open_page("help", main.stage.help_btn)
		"hint":
			# The middle of a bout with the hint asked: its card lifted, its reason on the status line.
			_mid(main)
			main.tap_hint()
		"busy":
			# A bout that has grown by throwing in: at least four attack cards on the table, reached by play.
			_busy(main)
		"ticket36":
			_mid(main)
			main.open_page("punched", main.stage.table.discard)
		"large", "contrast", "four":
			# Captures of the middle of a bout with one display setting on (not saved by the game).
			_mid(main)
			if what == "large":
				Display.set_large_text(true)
			elif what == "contrast":
				Display.set_high_contrast(true)
			else:
				main.set_flag("four_colour", true)
			Display.apply(main)
			main._show_now()
		"menu_end", "help_end":
			# The lower end of the Ticket or of the Conductor's card.
			_mid(main)
			var key: String = "ticket" if what == "menu_end" else "help"
			main.open_page(key, main.stage.menu_btn)
			var bar: ScrollBar = main.pages[key].scroll.get_v_scroll_bar()
			main.get_tree().create_timer(0.4).timeout.connect(func() -> void: main.pages[key].scroll.scroll_vertical = int(bar.max_value))
		"table4":
			# Four players in the middle of a hand.
			_mid(main, 4)
		"hand25", "hand16", "hand9":
			# A very large hand under a full table (built for the picture, not reached by play).
			stuffed(main, int(what.substr(4)), 2 if what == "hand25" else 4)
		"coach":
			for key in main.pages:
				main.pages[key].close()
			var lang: String = main.data["lang"]
			main.data = Save.fresh()
			main.data["lang"] = lang
			main._arrival_due = true
			main._deal()
			main.finish_playback()
	main._save()


## A bout with beaten and unbeaten cards on the table, the player to defend, and a jack, a
## queen and a king among the cards on screen. Three players.
static func _mid(main: Node, players: int = 3) -> void:
	for candidate in range(3, 240):
		reset(main, candidate, players)
		for step in 14:
			if not main.my_turn():
				break
			if _good_mid(main.game):
				return
			play_moves(main, 1)
	reset(main, 7, 3)
	play_moves(main, 3)


## The player defending against four or more attack cards, some beaten and some not, three players.
static func _busy(main: Node) -> void:
	for candidate in range(3, 400):
		reset(main, candidate, 3)
		for step in 30:
			if not main.my_turn():
				break
			var s: Dictionary = main.game
			var open := 0
			for pair: Array in s["table"]:
				if int(pair[1]) < 0:
					open += 1
			if s["phase"] == "defend" and (s["table"] as Array).size() >= 4 and open >= 1 and (s["hands"][0] as Array).size() >= 4:
				return
			play_moves(main, 1)
	_mid(main)


static func _good_mid(s: Dictionary) -> bool:
	var table: Array = s["table"]
	var beaten := 0
	var open := 0
	var seen := {}
	for pair: Array in table:
		if int(pair[1]) >= 0:
			beaten += 1
		else:
			open += 1
		for c: int in pair:
			if c >= 0:
				seen[c % 9] = true
	for c: int in s["hands"][0]:
		seen[c % 9] = true
	if not (s["talon"] as Array).is_empty():
		seen[int(s["trump_card"]) % 9] = true
	return s["phase"] == "defend" and beaten >= 1 and open >= 1 and (s["discard"] as Array).size() >= 4 \
		and seen.has(5) and seen.has(6) and seen.has(7) and (s["hands"][0] as Array).size() >= 6


## A hand of `count` cards for the player under a table of six attack cards, three of them beaten; every other
## player holds at least one card when there are enough. The cards are simply handed out for it, so this is a
## picture to lay out and look at, not a hand that play could reach.
static func stuffed_state(count: int, players: int) -> Dictionary:
	var s: Dictionary = Rules.new_hand(players, 4, {"transfer": true, "neighbours_only": false, "first_five": true})
	var deck: Array = (s["deck_order"] as Array).duplicate()
	var table: Array = []
	for i in 6:
		table.append([deck.pop_back(), deck.pop_back() if i < 3 else -1])
	var hands: Array = []
	for seat in players:
		hands.append([])
	for i in mini(count, deck.size()):
		(hands[0] as Array).append(deck.pop_back())
	var seat := 1
	while deck.size() > 1 and (hands[seat] as Array).size() < 6:
		(hands[seat] as Array).append(deck.pop_back())
		seat = 1 + seat % (players - 1)
	s["hands"] = hands
	s["talon"] = deck
	s["trump_card"] = deck[0] if not deck.is_empty() else int(table[0][0])
	s["trump"] = Rules.suit_of(s["trump_card"])
	s["table"] = table
	s["phase"] = "defend"
	s["turn"] = 0
	s["defender"] = 0
	s["lead"] = players - 1
	s["bout"] = 1
	return s


static func stuffed(main: Node, count: int, players: int) -> void:
	reset(main, 3, players)
	main.game = stuffed_state(count, players)
	main.data["stats"]["teas"] = 2
	main._show_now()


## Plays a whole hand. With `as_fool` false it looks for a journey in which the player is not
## the fool.
static func _finish(main: Node, as_fool: bool) -> void:
	for candidate in range(11, 60):
		reset(main, candidate, 2)
		main.data["level"] = 0
		var guard := 0
		while main.game["phase"] != "over" and guard < 400:
			guard += 1
			play_moves(main, 1)
		if (int(main.game["fool"]) == 0) == as_fool:
			return
