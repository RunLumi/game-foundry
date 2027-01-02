extends RefCounted
## The states tools/qa_shot.gd asks for by name. Every one is reached by playing real hands
## through the rules from fixed numbers, never by writing a score or a table by hand (except
## "crowd", a stress layout for tests). Nothing here is saved.

const Rules = preload("res://scripts/rules.gd")
const Game = preload("res://scripts/game.gd")
const Recipe = preload("res://scripts/recipe_card.gd")

const MODES := ["home", "deal", "play", "build", "sweep", "receipt", "pack", "help", "settings", "large"]
## How many numbers are tried before giving up on finding a position.
const TRIES := 300


static func show(app: Control, mode: String) -> void:
	app.instant = true
	app.frozen = true
	app.close_overlay()
	var game = app.game
	game.store = false
	var lang: String = game.settings["lang"]
	game.settings = Game.default_settings()
	game.settings["lang"] = lang
	game.settings["coach"] = 3
	game.settings["large"] = mode == "large"
	game.match_state = {}
	game.hand = {}
	game.tally = game.Tally.new_record()
	app.last_hint = {}
	app.apply_settings()
	match mode:
		"home":
			_finished_hand(game, 2)
			app.show_home()
		"deal":
			game.settings["coach"] = 0
			game.new_game(20270102)
			app.show_play()
		"play", "large":
			_capture(app)
		"build", "why":
			var found := _search(game, 1, _wants_build)
			app.show_play()
			if mode == "build" and found:
				_pick_taker(app)
			if mode == "why" and found:
				app.screen.hint()
				app.open_recipe(Recipe.WHY)
		"sweep":
			_sweep(app)
		"receipt":
			_finished_hand(game, 1)
			app.show_receipt()
		"pack":
			_finished_hand(game, 1)
			app.show_pack()
		"pad":
			_finished_hand(game, 1)
			app.show_pad()
		"help":
			_search(game, 1, _wants_capture)
			app.show_play()
			app.open_recipe(0)
		"settings":
			app.show_home()
			app.open_drawer()
		"crowd":
			crowd(game, 16, 3)
			app.show_play()


static func _fallback(game) -> void:
	var action: Dictionary = game.computer_action()
	if action.is_empty() or Rules.check(game.hand, action) != "":
		action = Rules.legal_actions(game.hand)[0]
	game.play(action)


## Plays hands from fixed numbers until `wanted` says the position is the one.
static func _search(game, first_seed: int, wanted: Callable) -> bool:
	for seed_value in range(first_seed, first_seed + TRIES):
		game.settings["level"] = 1
		game.new_game(seed_value)
		while game.in_hand():
			if int(game.hand["turn"]) == 0 and wanted.call(game):
				return true
			_fallback(game)
	return false


static func _wants_capture(game) -> bool:
	var state: Dictionary = game.hand
	if (state["log"] as Array).size() < 6 or (state["table"] as Array).size() < 5:
		return false
	for card in state["hands"][0]:
		for take in Rules.captures_for(state, card):
			if take["loose"].size() == 2 and Rules.value(card) >= 7 \
					and Rules.value(take["loose"][0]) + Rules.value(take["loose"][1]) == Rules.value(card):
				return true
	return false


static func _capture(app: Control) -> void:
	var game = app.game
	_search(game, 40, _wants_capture)
	app.show_play()
	for card in game.hand["hands"][0]:
		for take in Rules.captures_for(game.hand, card):
			if take["loose"].size() == 2:
				app.screen.pick(card)
				return


## True once the player has a build pegged and the computer has moved since.
static func _wants_build(game) -> bool:
	var state: Dictionary = game.hand
	for build in state["builds"]:
		if int(build["owner"]) == 0:
			return (state["table"] as Array).size() >= 3
	if (state["builds"] as Array).is_empty() and (state["hands"][0] as Array).size() >= 3:
		for card in state["hands"][0]:
			for action in Rules.builds_for(state, card):
				if int(action["onto"]) < 0 and int(action["value"]) >= 6:
					game.play(action)
					return false
	return false


static func _pick_taker(app: Control) -> void:
	for card in app.game.hand["hands"][0]:
		for take in Rules.captures_for(app.game.hand, card):
			if not take["builds"].is_empty():
				app.screen.pick(card)
				return


static func _sweeping_action(state: Dictionary) -> Dictionary:
	for card in state["hands"][0]:
		for take in Rules.captures_for(state, card):
			var after: Dictionary = Rules.apply(state, take)["state"]
			if (after["table"] as Array).is_empty() and (after["builds"] as Array).is_empty() and not after["over"]:
				return take
	return {}


static func _sweep(app: Control) -> void:
	var game = app.game
	var found := _search(game, 1, func(g) -> bool:
		return (g.hand["table"] as Array).size() >= 2 and not _sweeping_action(g.hand).is_empty())
	app.show_play()
	if found:
		app.screen.act(_sweeping_action(game.hand))


## Plays `count` whole hands of one game, choosing a deal in which the player sweeps.
static func _finished_hand(game, count: int) -> void:
	for seed_value in range(100, 100 + TRIES):
		game.settings["level"] = 1
		game.tally = game.Tally.new_record()
		game.new_game(seed_value)
		for n in count:
			if n > 0:
				game.deal_hand(seed_value + n * 1000)
			while game.in_hand():
				var sweep := _sweeping_action(game.hand) if int(game.hand["turn"]) == 0 else {}
				if sweep.is_empty():
					_fallback(game)
				else:
					game.play(sweep)
			game.finish()
		var total: Array = game.score()["total"]
		if int(game.hand["sweeps"][0]) > 0 and total[0] >= 5 and total[1] >= 2 and game.game_open():
			return


## A table fuller than play ever makes it, for the layout tests and a look at the limit.
static func crowd(game, loose: int, builds: int) -> void:
	game.settings["level"] = 2
	game.new_game(7)
	var state: Dictionary = game.hand.duplicate(true)
	var free: Array = []
	for card in state["pack"]:
		if not (state["hands"][0] as Array).has(card) and not (state["hands"][1] as Array).has(card):
			free.append(card)
	state["builds"] = []
	var used := {}
	for i in builds:
		var value := 10 - i
		var cards: Array = []
		for a in free:
			for b in free:
				if a != b and not used.has(a) and not used.has(b) and Rules.value(a) > 0 and Rules.value(a) + Rules.value(b) == value:
					cards = [a, b]
					break
			if not cards.is_empty():
				break
		if cards.is_empty():
			continue
		for c in cards:
			used[c] = true
		state["builds"].append({"id": i + 1, "value": value, "cards": cards, "owner": i % 2, "multiple": i == 2})
	var table: Array = []
	for card in free:
		if table.size() >= loose:
			break
		if not used.has(card):
			table.append(card)
	state["table"] = table
	state["next_build"] = builds + 1
	state["turn"] = 0
	game.hand = state
