extends SceneTree
## Which words come back and when: a miss returns within two corners, a word typed without help
## waits longer each time, and over a long run of real corners the list keeps growing and no weak
## word is left waiting. A known word may wait: it is the least in need. Prints checks=N failures=M; exits 1 on any failure.

const Spotter = preload("res://scripts/spotter.gd")
const Words = preload("res://scripts/words.gd")
const Grid = preload("res://scripts/grid.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(240.0).timeout.connect(func() -> void:
		push_error("spotter test watchdog")
		quit(1))
	call_deferred("_run")


func _run() -> void:
	var r := {}
	expect(Spotter.level(r, "ERNE") == -1, "not met yet")
	Spotter.record(r, "ERNE", Spotter.CLEAN, 1)
	expect(r["ERNE"] == {"box": 1, "due": 4, "seen": 1, "clean": 1}, "typed unaided: box 1, back in three corners %s" % str(r["ERNE"]))
	Spotter.record(r, "ERNE", Spotter.CLEAN, 4)
	expect(r["ERNE"]["box"] == 2 and r["ERNE"]["due"] == 14, "then ten")
	Spotter.record(r, "ERNE", Spotter.CLEAN, 14)
	expect(r["ERNE"]["box"] == 3 and r["ERNE"]["due"] == 44 and Spotter.known(r) == 1, "then thirty, and it counts as known")
	Spotter.record(r, "ERNE", Spotter.CLEAN, 44)
	Spotter.record(r, "ERNE", Spotter.CLEAN, 134)
	expect(r["ERNE"]["box"] == 4 and r["ERNE"]["due"] == 224, "the top box stays at ninety")
	Spotter.record(r, "ERNE", Spotter.MISSED, 224)
	expect(r["ERNE"]["box"] == 0 and r["ERNE"]["due"] == 226 and r["ERNE"]["clean"] == 5, "a miss drops it to the start")
	Spotter.record(r, "OLIO", Spotter.PASSED, 5)
	expect(r["OLIO"] == {"box": 0, "due": 8, "seen": 1, "clean": 0}, "filled by crossings: neither way %s" % str(r["OLIO"]))
	expect(Spotter.met(r) == 2 and Spotter.spotted(r) == 1, "met and spotted are counted apart")

	var due := {"EMU": {"box": 2, "due": 3, "seen": 1, "clean": 1}, "EEL": {"box": 0, "due": 5, "seen": 1, "clean": 0},
		"ASP": {"box": 0, "due": 4, "seen": 1, "clean": 0}, "GNU": {"box": 0, "due": 9, "seen": 1, "clean": 0}}
	expect(Spotter.due_words(due, 5) == ["ASP", "EEL", "EMU"], "the weakest and longest waiting first %s" % str(Spotter.due_words(due, 5)))
	var order := Words.first_meeting_order()
	var pool := Spotter.pool(due, order, 5)
	expect(pool[0] == "ASP" and not due.has(pool[1]) and pool.slice(2, 4) == ["EEL", "EMU"], "the weakest due word, a new one, then the rest %s" % str(pool.slice(0, 5)))
	expect(pool.size() <= Spotter.POOL and pool.size() >= 20, "a list long enough to cross (%d)" % pool.size())
	var unique := {}
	for w in pool:
		unique[w] = true
	expect(unique.size() == pool.size(), "no word twice in the list")

	# Four hundred real corners by a player who misses one word in four.
	var records := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var late := 0
	var overdue_worst := 0
	var new_in_early := 0
	for corner in range(1, 401):
		var built := Grid.build(Spotter.pool(records, order, corner), Spotter.TARGET, 7, 7, corner)
		expect(built["words"].size() >= 3, "corner %d has words (%d)" % [corner, built["words"].size()])
		for p in built["words"]:
			var w: String = p["word"]
			if records.has(w) and int(records[w]["box"]) <= 1:
				overdue_worst = maxi(overdue_worst, corner - int(records[w]["due"]))
			elif corner <= 10:
				new_in_early += 1
			var roll := rng.randf()
			Spotter.record(records, w, Spotter.MISSED if roll < 0.25 else (Spotter.PASSED if roll < 0.3 else Spotter.CLEAN), corner)
		for w in Spotter.due_words(records, corner - 12):
			if int(records[w]["box"]) == 0:
				late += 1
	expect(records.size() >= 200, "the list keeps growing: %d of %d words in 400 corners" % [records.size(), Words.count()])
	expect(new_in_early >= 22, "new words keep coming from the start (%d in ten corners)" % new_in_early)
	expect(overdue_worst <= 40 and late <= 40, "a weak word does not wait long after it is due (worst %d corners, %d long waits)" % [overdue_worst, late])
	expect(Spotter.known(records) > 100, "practice makes words known (%d)" % Spotter.known(records))
	print("checks=%d failures=%d met=%d known=%d worst_overdue=%d" % [checks, failures, records.size(), Spotter.known(records), overdue_worst])
	quit(1 if failures else 0)
