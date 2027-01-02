extends "res://tests/harness.gd"
## One tray in play, the records, the way back and the file.

const Solver = preload("res://scripts/solver.gd")
const Levels = preload("res://scripts/levels.gd")


func run() -> void:
	label = "state"
	fresh()
	var s := State.new()
	expect(s.open_number(3), "tray 3 opens")
	expect(s.has_tray() and not s.over() and not s.can_take_back(), "a dealt tray waits")
	var dealt := Rules.copy(s.board)
	var first := s.collect(s.way[0])
	expect(not first.is_empty() and s.score == first["points"] and s.can_take_back(), "a tap scores")
	expect(s.collect(Vector2i(99, 99)).is_empty(), "a tap on nothing takes nothing")
	expect(s.take_back() and Rules.equal(s.board, dealt) and s.score == 0, "take back restores tray and score")
	expect(not s.take_back(), "nothing more to take back")
	# The whole way.
	while not s.board.is_empty():
		s.collect(s.way[s.history.size()])
	expect(s.over() and s.emptied(), "the way empties the tray")
	expect(s.cleared.has("n3") and s.best["n3"] == s.score and s.finished == 1, "it is recorded")
	expect(s.score > Rules.CLEAR_BONUS, "the empty tray is worth a bonus")
	expect(s.next_open_number() == 4, "the next open tray is 4")
	var kept := s.score
	s.restart()
	expect(not s.over() and s.best["n3"] == kept, "starting again keeps the record")
	# The way back after leaving the known way.
	s.open_number(12)
	expect(s.way_step(s.board) == 0 and s.taps_back_to_way() == 0, "the start is on the way")
	var shown := s.show_way()
	expect(shown["answer"] == Solver.YES and shown["known"] and shown["cell"] == s.way[0], "the start shows the way's tap")
	var off := _off_the_way(s)
	expect(off, "a tap can leave the way")
	if off:
		expect(s.way_step(s.board) == -1, "it is not on the way")
		var back := s.taps_back_to_way()
		expect(back >= 1, "the way is some taps back")
		for i in back:
			s.take_back()
		expect(s.way_step(s.board) >= 0, "and taking them back stands on it")
	# A tray that cannot be emptied says so.
	var hopeless := State.new()
	hopeless.start = [[0, 0], [1]]
	hopeless.board = [[0, 0], [1]]
	expect(hopeless.show_way()["answer"] == Solver.NO, "one lonely piece: no way")
	expect(not hopeless.over(), "but a tap is still possible")
	# The file.
	fresh()
	s = State.new()
	s.open_number(22)
	s.collect(s.way[0])
	s.collect(s.way[1])
	s.coach_done = true
	s.two_taps = false
	s.lang = "de"
	expect(s.save(), "saved")
	var back := State.new()
	expect(back.load_file(), "read")
	expect(back.number == 22 and back.mode == "shore" and back.score == s.score and back.history.size() == 2, "the tray is back")
	expect(Rules.equal(back.board, s.board) and Rules.equal(back.start, s.start) and back.way == s.way, "with its way")
	expect(back.coach_done and not back.two_taps and back.lang == "de", "and the settings")
	expect(back.take_back() and back.history.size() == 1, "take back works after reading")
	# A half-done tray is kept while another is looked at.
	var halfway := Rules.copy(s.board)
	expect(s.open_day("2027-01-02"), "the day's tray opens")
	expect(s.mode == "day" and s.key() == "d2027-01-02" and s.history.is_empty(), "a fresh day tray")
	s.collect(s.way[0])
	var today := Rules.copy(s.board)
	expect(s.open_number(22) and Rules.equal(s.board, halfway) and s.history.size() == 2, "tray 22 is as it was left")
	expect(s.open_day("2027-01-02") and Rules.equal(s.board, today), "and so is the day's tray")
	expect(s.open_number(23) and s.history.is_empty(), "another number is dealt fresh")
	s.save()
	back = State.new()
	back.load_file()
	expect(back.open_number(22) and Rules.equal(back.board, halfway), "parked trays survive closing the game")
	# Damaged files.
	for text in ["", "not json", "[1,2]", "{\"board\": 3}", "{\"mode\":\"shore\",\"day\":\"\",\"start\":[[9]],\"board\":[[9]],\"way\":[]}",
			"{\"mode\":\"shore\",\"day\":\"\",\"start\":[[1,1]],\"board\":[[1,1]],\"way\":[[0]]}", "{\"number\":\"x\",\"best\":[1],\"cleared\":7}"]:
		var file := FileAccess.open(State.PATH, FileAccess.WRITE)
		file.store_string(text)
		file.close()
		var damaged := State.new()
		damaged.load_file()
		expect(not damaged.has_tray() and damaged.number >= 1 and damaged.number <= Levels.COUNT, "a damaged file starts clean: %s" % text.left(30))
	# Old days are dropped, numbered records are not.
	var old := State.new()
	for i in 80:
		old.best["d2026-%02d-%02d" % [1 + i / 28, 1 + i % 28]] = i
	old.best["n1"] = 5
	old._drop_old_days()
	expect(old.best.size() == State.DAYS_KEPT + 1 and old.best.has("n1"), "sixty days are kept (%d)" % old.best.size())


## Takes some group that leaves the known way, if there is one within a few taps.
func _off_the_way(s: State) -> bool:
	for _step in 6:
		for group in Rules.groups(s.board):
			if s.way_step(Rules.take(s.board, group)) < 0:
				s.collect(group[0])
				return true
		s.collect(s.way[s.history.size()])
	return false
