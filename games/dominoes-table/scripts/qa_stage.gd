extends RefCounted
## Puts the table into one state for tests and store pictures (tools/qa_shot.gd). Players never reach this.

const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const T = preload("res://scripts/train_rules.gd")
const TrainAI = preload("res://scripts/train_ai.gd")


## A fresh deterministic round, coach done, player to lead.
static func reset(g: Control, seed_no: int) -> void:
	g.instant = true
	g.scores = [0, 0]
	g.coach_step = g.COACH.size()
	if seed_no > 999:
		# Store capture passes a date seed: keep the title to a believable round number.
		seed_no = seed_no % 40 + 1
	g.start_round(seed_no if seed_no % 2 == 1 else seed_no + 1)


## Plays n of your turns through the game's own methods (draw when forced, else the computer's choice).
## A run of several turns stops while you still hold two tiles, so a capture shows a table mid-round.
static func play_moves(g: Control, n: int) -> void:
	if g.is_train():
		train_moves(g, n)
		return
	for _i in n:
		if not g.my_turn():
			break
		if n > 1 and (g.st["hands"][0] as Array).size() <= 2:
			break
		while g.can_draw_now():
			g.tap_boneyard()
		if g.can_pass_now():
			g.pass_turn()
			continue
		var p := AI.choose(g.st, 0)
		if p.is_empty():
			break
		g.tap_tile(p["tile"])
		if g.sel >= 0:
			g.tap_end(p["end"])


## n steps at the Mexican Train table: a tile, a draw or a pass.
static func train_moves(g: Control, n: int) -> void:
	for _i in n:
		if not g.train.my_turn() or (n > 1 and (g.train.st["hands"][0] as Array).size() <= 2):
			return
		if g.train.can_draw_now():
			g.train.tap_boneyard()
		elif g.train.can_pass_now():
			g.train.pass_turn()
		else:
			var p := TrainAI.choose(g.train.st, 0, "sharp")
			g.train.tap_tile(p["tile"])
			if g.train.sel >= 0:
				g.train.tap_train(p["train"])


## A crafted table. `links` are [left, right] pairs in chain order; hands are [a, b] pairs.
static func table(g: Control, links: Array, mine: Array, theirs: Array, game_mode: String) -> void:
	var chain: Array = []
	var used := {}
	var spin := -1
	for lk in links:
		var t := R.tile_id(lk[0], lk[1])
		chain.append({"t": t, "l": lk[0], "r": lk[1]})
		used[t] = true
		if spin < 0 and lk[0] == lk[1] and game_mode == "fives":
			spin = t
	var hands: Array = [[], []]
	for pr in mine:
		hands[0].append(R.tile_id(pr[0], pr[1]))
	for pr in theirs:
		hands[1].append(R.tile_id(pr[0], pr[1]))
	for h in hands:
		for t in h:
			used[t] = true
	g.mode = game_mode
	g.st = {"mode": game_mode, "number": g.round_no, "hands": hands, "boneyard": range(28).filter(func(t: int) -> bool: return not used.has(t)),
		"chain": chain, "turn": 0, "phase": "play", "passes": 0, "result": {}, "arms": {"u": [], "d": []}, "spin": spin, "pts": [0, 0]}
	g.undo_stack.clear()
	g._clear_marks()
	g.last_t = chain.back()["t"] if not chain.is_empty() else -1
	g.render()


## A fresh Mexican Train game with fixed tiles.
static func train_table(g: Control, players: int, seed_no: int, moves: int) -> void:
	g.instant = true
	g.train.players = players
	g.train.length = 5
	g.train.seed_no = seed_no
	g.train.st = {}
	g.train.sorted = false
	g.train.coach = g.train.COACH.size()
	if g.is_train():
		g.train.open()
	else:
		g.set_mode("train")
	train_moves(g, moves)


## An All Fives table with four arms open and a tile in hand that scores; with `pick` that tile
## fits more than one end and is chosen.
static func fives_table(g: Control, pick: bool) -> void:
	for deal in 60:
		reset(g, 1 + deal * 2)
		for i in 9:
			if not g.my_turn():
				break
			if R.arms_open(g.st) and (g.st["hands"][0] as Array).size() >= 3:
				for t in R.playable_tiles(g.st, 0):
					var places := R.places(g.st, t)
					if places.any(func(e: String) -> bool: return R.gain(g.st, 0, t, e) > 0) and (not pick or places.size() > 1):
						if pick:
							g.tap_tile(t)
						return
			play_moves(g, 1)


## Plays on, deal after deal, until a tile of yours fits more than one train, and chooses it.
static func train_choose(g: Control) -> void:
	for deal in 40:
		train_table(g, 3, 20 + deal, 3)
		for i in 12:
			if g.train.st["phase"] == "over":
				break
			for t in g.train.playable():
				if T.trains_for(g.train.st, 0, t).size() > 1:
					g.train.tap_tile(t)
					return
			train_moves(g, 1)


static func show_mode(g: Control, m: String) -> void:
	g.instant = true
	g.coach_step = g.COACH.size()
	if not m.begins_with("train") and g.is_train():
		g.train.leave()
		g.mode = str(g.st["mode"])
	if m in ["launch", "mid", "help", "lead", "helpkey", "menu"]:
		g.mode = "draw"
	match m:
		"launch":
			g.start_round(1)
		"mid", "help":
			reset(g, 9)
			play_moves(g, 4)
			if g.my_turn() and g.st["phase"] == "play":
				g.hint()
			if m == "help":
				g.sheets.open_help()
		"lead":
			reset(g, 3)
		"block":
			reset(g, 3)
			table(g, [[6, 6], [6, 0]], [[1, 2], [3, 3]], [[1, 1], [2, 4]], "block")
		"out":
			reset(g, 3)
			table(g, [[3, 3], [3, 5], [5, 1], [1, 4]], [[4, 2]], [[6, 6], [5, 5], [2, 6], [0, 0]], "draw")
			g.tap_tile(R.tile_id(4, 2))
		"helpkey":
			reset(g, 9)
			play_moves(g, 4)
			g.sheets.open_help()
			var sc := g.sheets.help_root.get_parent() as ScrollContainer
			(func() -> void:
				await g.get_tree().process_frame
				await g.get_tree().process_frame
				sc.scroll_vertical = 100000).call_deferred()
		"menu":
			reset(g, 5)
			g.sheets.open_menu()
		"win":
			reset(g, 3)
			g.scores = [92, 60]
			table(g, [[3, 3], [3, 5], [5, 1], [1, 4]], [[4, 2]], [[6, 6], [5, 5], [2, 6], [0, 0]], "draw")
			g.tap_tile(R.tile_id(4, 2))
		"fives", "fives_help", "fives_pick", "fives_end":
			g.mode = "fives"
			fives_table(g, m == "fives_pick")
			if m == "fives_help":
				g.sheets.open_help()
			elif m == "fives_end":
				while g.st["phase"] == "play":
					play_moves(g, 1)
		"train", "train_sort", "train_pick", "train_end", "train_help", "train4", "train_menu", "train_start":
			train_table(g, 4 if m == "train4" else 3, 11, 0 if m == "train_start" else 6)
			if m in ["train_sort", "train4"]:
				g.train.toggle_sort()
			elif m == "train_pick":
				train_choose(g)
			elif m == "train_help":
				g.sheets.open_help()
			elif m == "train_menu":
				g.sheets.open_menu()
			elif m == "train_end":
				while g.train.st["phase"] == "play":
					train_moves(g, 1)
	g.instant = DisplayServer.get_name() == "headless"
	g.render()
