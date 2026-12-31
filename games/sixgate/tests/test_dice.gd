extends SceneTree
## Fair dice you can check: the generator is even, has no memory worth the name, does not
## know who rolls, and the record the "?" sheet shows is exactly what was rolled.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	_even()
	_no_memory()
	_same_dice_for_every_table()
	_record_is_the_rolls()
	_nobody_is_favoured()
	_source_has_no_side()
	print("dice checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _chi(counts: Array, total: int) -> float:
	var want := float(total) / counts.size()
	var chi := 0.0
	for c in counts:
		chi += (c - want) * (c - want) / want
	return chi


## 60,000 dice of one game and the first die of 60,000 games: each face about a sixth.
func _even() -> void:
	var along := [0, 0, 0, 0, 0, 0]
	var across := [0, 0, 0, 0, 0, 0]
	for i in 60000:
		var a := R.die_at(20261231, i)
		var b := R.die_at(i, 0)
		if a < 1 or a > 6 or b < 1 or b > 6:
			expect(false, "a die is 1 to 6")
		along[a - 1] += 1
		across[b - 1] += 1
	# Chi-square with 5 degrees of freedom: 20.5 is the 0.1 % point.
	expect(_chi(along, 60000) < 20.5, "one game's dice are even: %s" % [along])
	expect(_chi(across, 60000) < 20.5, "first dice across games are even: %s" % [across])
	print("faces over 60,000 dice of one game: %s" % [along])
	for seed_no in [0, 1, -5, 4294967295, 9007199254740991]:
		var seen := {}
		for i in 600:
			seen[R.die_at(seed_no, i)] = true
		expect(seen.size() == 6, "seed %d shows every face" % seed_no)


## The die after a six is as even as any other, and so is the die after a die.
func _no_memory() -> void:
	var after_six := [0, 0, 0, 0, 0, 0]
	var pairs: Array = []
	pairs.resize(36)
	pairs.fill(0)
	var sixes := 0
	var prev := R.die_at(77, 0)
	for i in range(1, 180000):
		var d := R.die_at(77, i)
		pairs[(prev - 1) * 6 + d - 1] += 1
		if prev == 6:
			after_six[d - 1] += 1
			sixes += 1
		prev = d
	expect(_chi(after_six, sixes) < 20.5, "the die after a six is even: %s" % [after_six])
	# 35 degrees of freedom: 66.6 is the 0.1 % point.
	expect(_chi(pairs, 179999) < 66.6, "pairs of dice in a row are even (chi %.1f)" % _chi(pairs, 179999))
	expect(R.die_at(5, 9) == R.die_at(5, 9), "the same seed and number give the same die")


## Die number i is the same whoever sits at the table and whatever was moved.
func _same_dice_for_every_table() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for table in [[true, true, false, false], [true, false, true, false], [true, true, true, true], [false, true, true, true]]:
		for blocks in [false, true]:
			var st := R.new_game(31337, table, 4, blocks, true, table.find(true))
			var rolled: Array = []
			while not R.is_over(st) and rolled.size() < 300:
				if st["die"] == 0:
					st = R.roll(st)
					rolled.append(st["last"]["die"])
				else:
					var l := R.legal(st)
					st = R.move(st, l[rng.randi_range(0, l.size() - 1)])
			var same := true
			for i in rolled.size():
				same = same and rolled[i] == R.die_at(31337, i)
			expect(same and rolled.size() > 50, "table %s blocks %s: die i is die_at(seed, i)" % [table, blocks])


## counts[side][face] is exactly what that side rolled, forfeits and unusable rolls included.
func _record_is_the_rolls() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	for g in 30:
		var st := R.new_game(4000 + g, [true, true, g % 2 == 0, true], 2 if g % 3 == 0 else 4, g % 4 == 0, true, 0)
		var mine := [[0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 0, 0]]
		while not R.is_over(st):
			if st["die"] == 0:
				var who: int = st["turn"]
				st = R.roll(st)
				mine[who][int(st["last"]["die"]) - 1] += 1
				if st["last"]["side"] != who:
					expect(false, "the roll is recorded for the side that rolled")
			else:
				st = R.move(st, AI.choose(st, "steady", rng))
		expect(mine == st["counts"], "game %d: the record is what was rolled" % g)
		expect(R.replay(R.config(st), st["log"])["counts"] == st["counts"], "game %d: a restored game shows the same record" % g)


## Over many games nobody's dice are better: the share of sixes of the first seat, of the
## last seat and of every level of computer is about a sixth.
func _nobody_is_favoured() -> void:
	var sixes := [0, 0, 0, 0]
	var rolls := [0, 0, 0, 0]
	var levels := ["easy", "steady", "sharp", "sharp"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for g in 240:
		var st := R.new_game(70000 + g * 13, [true, true, true, true], 4, false, true, g % 4)
		while not R.is_over(st):
			if st["die"] == 0:
				st = R.roll(st)
			else:
				st = R.move(st, AI.choose(st, levels[st["turn"]], rng))
		for s in 4:
			sixes[s] += st["counts"][s][5]
			for f in 6:
				rolls[s] += st["counts"][s][f]
	for s in 4:
		var share: float = float(sixes[s]) / float(rolls[s])
		print("seat %d (%s): %d sixes in %d rolls (%.4f)" % [s, levels[s], sixes[s], rolls[s], share])
		# About 20,000 rolls a seat: four standard deviations are 0.011.
		expect(absf(share - 1.0 / 6.0) < 0.011, "seat %d rolls a six about one time in six (%.4f)" % [s, share])


## The generator's own lines never mention a side, a turn, a seat or a level.
func _source_has_no_side() -> void:
	var src := FileAccess.get_file_as_string("res://scripts/rules.gd")
	var from := src.find("static func die_at(")
	var body := src.substr(from, src.find("\n\n\n", from) - from)
	expect(body.begins_with("static func die_at(game_seed: int, index: int) -> int:"), "die_at takes a seed and a number, nothing else")
	var code := RegEx.create_from_string("#[^\n]*").sub(body, "", true)
	for word in ["turn", "side", "seat", "level", "pos", "st", "person", "randi", "randf", "active", "counts"]:
		expect(RegEx.create_from_string("\\b%s\\b" % word).search(code) == null, "die_at does not mention %s" % word)
	var all_code := RegEx.create_from_string("#[^\n]*").sub(src, "", true)
	expect(all_code.count("die_at(") == 3, "the rules ask for a die in one place only: the definition, its own retry, and roll (%d)" % all_code.count("die_at("))
	for file in ["main.gd", "ai.gd", "board.gd", "words.gd", "sheets.gd", "save.gd", "nudges.gd"]:
		expect(not FileAccess.get_file_as_string("res://scripts/" + file).contains("die_at"), "%s never asks for a die itself" % file)
