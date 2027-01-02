extends "res://tests/harness.gd"
## The promise of the game: every numbered tray, and every tray of a day that was tried, can be
## emptied. Each known way is played out tap by tap with the game's own rules.

const Levels = preload("res://scripts/levels.gd")
const Builder = preload("res://scripts/builder.gd")

const DAYS := 400


func run() -> void:
	label = "builder"
	watchdog_s = 420.0
	var seen := {}
	for n in range(1, Levels.COUNT + 1):
		var spec := Levels.spec(n)
		var made := Levels.build(n)
		expect(not made.is_empty(), "tray %d is made" % n)
		if made.is_empty():
			continue
		_check("tray %d" % n, made, spec[0], spec[1], spec[2])
		seen[str(made["board"])] = true
		if n % 9 == 0:
			expect(Rules.equal(Levels.build(n)["board"], made["board"]), "tray %d is the same twice" % n)
		await process_frame
	expect(seen.size() == Levels.COUNT, "no two numbered trays are alike (%d)" % seen.size())
	var year := Time.get_unix_time_from_datetime_string("2027-01-01T12:00:00")
	var missing: Array = []
	for d in DAYS:
		var day := Levels.day_text(Time.get_date_dict_from_unix_time(year + d * 86400))
		var made := Levels.build_day(day)
		if made.is_empty():
			missing.append(day)
			continue
		if d % 4 == 0:
			_check("day " + day, made, Levels.DAY_SPEC[0], Levels.DAY_SPEC[1], Levels.DAY_SPEC[2])
		if d % 20 == 0:
			await process_frame
	expect(missing.is_empty(), "every day of %d has a tray; missing %s" % [DAYS, str(missing.slice(0, 5))])
	expect(Levels.build_day("nonsense").is_empty(), "a bad date makes no tray")
	expect(Builder.build(1, 9, 3, 1).is_empty() and Builder.build(5, 7, 9, 1).is_empty(), "impossible sizes are refused")
	expect(Levels.shore_of(1) == 0 and Levels.shore_of(10) == 0 and Levels.shore_of(11) == 1 and Levels.shore_of(100) == 9,
		"ten trays to a shore")
	for spec in Levels.SHORES:
		expect(spec[0] <= 7 and spec[1] <= 9 and spec[2] <= Rules.KINDS, "no tray is wider than seven")


func _check(name: String, made: Dictionary, width: int, height: int, kinds: int) -> void:
	var board: Array = made["board"]
	var full := board.size() == width
	for column in board:
		full = full and (column as Array).size() == height
	expect(full, "%s is a full %d by %d" % [name, width, height])
	var n := Rules.counts(board)
	for kind in Rules.KINDS:
		expect((n[kind] >= 4) == (kind < kinds), "%s holds %d kinds" % [name, kinds])
	var at := Rules.copy(board)
	var ok := true
	for cell in made["way"]:
		var group := Rules.group_at(at, cell)
		if group.size() < 2:
			ok = false
			break
		at = Rules.take(at, group)
	expect(ok and at.is_empty(), "%s is emptied by its known way (%d left)" % [name, Rules.pieces(at)])
