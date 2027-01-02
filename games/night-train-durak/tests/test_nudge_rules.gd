extends SceneTree
## Return nudges: both banks are large enough and clean, every line names the real trump suit
## or the real station, and a simulated 30 days keep the caps (one a day, three a week), the
## quiet hours, the consent, the switches, the pause after two ignored notes and the rule that
## nothing is sent during a session. Prints checks=N failures=M.
const Nudges = preload("res://scripts/nudges.gd")
const Scheduler = preload("res://scripts/foundry/nudge_scheduler.gd")
const Rules = preload("res://scripts/rules.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(60.0).timeout.connect(func() -> void:
		push_error("FAIL: watchdog")
		quit(1))
	call_deferred("_run")


func _done() -> void:
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)


func _scene() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	return scene

var sent: Array = []


func _caught(kind: String, body: String, day: int, hour: int) -> void:
	sent.append({"type": kind, "text": body, "day": day, "hour": hour})


func _run() -> void:
	var opts := {"transfer": false, "neighbours_only": false, "first_five": true}
	for pair in [["open hand", Nudges.OPEN_HAND, "{suit}"], ["next station", Nudges.NEXT_STATION, "{n}"]]:
		var bank: Array = pair[1]
		expect(bank.size() >= 20, "%s: at least 20 lines (%d)" % [pair[0], bank.size()])
		expect(Scheduler.validate_bank(bank).is_empty(), "%s: no banned phrase, no duplicate: %s" % [pair[0], str(Scheduler.validate_bank(bank))])
		for line: String in bank:
			expect(line.contains(pair[2]), "%s: names the real state (%s): %s" % [pair[0], pair[2], line])
			expect(not line.contains("!") and not line.contains("  ") and line.length() <= 110, "%s: calm and short: %s" % [pair[0], line])
			for bad in ["brain", "streak", "miss you", "come back", "don't forget", "level up", "hurry", "last chance", "reward", "coin", "😀", "🚂"]:
				expect(not line.to_lower().contains(bad), "%s: no '%s' in: %s" % [pair[0], bad, line])
	# What is earned comes from the real game.
	var open: Dictionary = Rules.new_hand(2, 3, opts)
	expect(Nudges.earned(open, {"hands": 0}).is_empty(), "a hand nobody has played a card in earns nothing")
	open = Rules.play(open, Rules.legal(open)[0])
	var e := Nudges.earned(open, {"hands": 0})
	expect(e.get("type") == Nudges.OPEN, "a hand left open earns the open-hand note")
	var suit: String = ["clubs", "diamonds", "hearts", "spades"][int(open["trump"])]
	var all_named := true
	for line: String in e["bank"]:
		all_named = all_named and line.contains(suit) and not line.contains("{")
	expect(all_named, "every open-hand line names the trump suit of that hand (%s)" % suit)
	var over := open.duplicate(true)
	over["phase"] = "over"
	var st := Nudges.earned(over, {"hands": 4, "stations": 3})
	expect(st.get("type") == Nudges.STATION, "a finished hand earns the station note")
	var numbered := true
	for line: String in st["bank"]:
		numbered = numbered and line.contains("station 3") or line.contains("Station 3")
	expect(numbered, "every station line names the station reached")
	expect(Nudges.earned({}, {"hands": 0}).is_empty(), "no play at all earns nothing")
	# No bridge in this build: nothing is offered.
	var plain := Nudges.new()
	plain.scheduler.set_consent(true)
	expect(not plain.available() and plain.offer(open, {"hands": 1}, 1)["reason"] == "no_bridge", "without the native bridge nothing is scheduled")
	# Thirty days, many attempts a day at every hour.
	var n := Nudges.new()
	n.force_available = true
	n.scheduler = Scheduler.new(_caught)
	expect(n.offer(open, {"hands": 1}, 0)["reason"] == "no_consent" and sent.is_empty(), "nothing without consent")
	expect(not n.scheduler.can_request_consent(0) and n.scheduler.can_request_consent(1), "consent is asked after a finished hand, never at launch")
	n.scheduler.set_consent(true)
	n.scheduler.set_in_session(true)
	expect(n.offer(open, {"hands": 1}, 0)["reason"] == "in_session" and sent.is_empty(), "nothing during a session")
	n.scheduler.set_in_session(false)
	var texts := {}
	for day in 30:
		for hour in [2, 8, 9, 13, 19, 21, 23]:
			var game: Dictionary = open if day % 2 == 0 else over
			var earned := Nudges.earned(game, {"hands": 5, "stations": day})
			n.scheduler.try_schedule(earned["type"], "table", earned["bank"], day, hour)
	expect(sent.size() > 0, "notes were scheduled (%d)" % sent.size())
	var per_day := {}
	for s: Dictionary in sent:
		per_day[s["day"]] = int(per_day.get(s["day"], 0)) + 1
		expect(int(s["hour"]) >= 9 and int(s["hour"]) < 21, "day %d: outside quiet hours (hour %d)" % [s["day"], s["hour"]])
		expect(not texts.has(s["text"]) or int(s["day"]) - int(texts[s["text"]]) >= 30, "no line twice within a month: %s" % s["text"])
		texts[s["text"]] = s["day"]
		expect(not str(s["text"]).contains("{"), "no unfilled mark in: %s" % s["text"])
	for day in per_day:
		expect(per_day[day] <= 1, "day %d: at most one note" % day)
	for start in 24:
		var week := 0
		for s: Dictionary in sent:
			if int(s["day"]) >= start and int(s["day"]) < start + 7:
				week += 1
		expect(week <= 3, "days %d to %d: at most three notes (%d)" % [start, start + 6, week])
	# Each kind has its own switch.
	var sw := Nudges.new()
	sw.force_available = true
	sw.scheduler.set_consent(true)
	sw.scheduler.set_type_enabled(Nudges.OPEN, false)
	expect(sw.offer(open, {"hands": 1}, 40)["reason"] == "type_disabled", "the open-hand switch stops open-hand notes")
	expect(sw.offer(over, {"hands": 1, "stations": 1}, 40)["scheduled"], "and leaves the station notes alone")
	# Two ignored notes pause everything until the game is opened again.
	var p := Nudges.new()
	p.force_available = true
	p.scheduler.set_consent(true)
	p.scheduler.record_ignored()
	p.scheduler.record_ignored()
	expect(p.offer(open, {"hands": 1}, 50)["reason"] == "paused_after_ignores", "two ignored notes pause the notes")
	p.scheduler.record_app_open()
	expect(p.offer(open, {"hands": 1}, 50)["scheduled"], "opening the game lifts the pause")
	# What is saved comes back.
	var box := {}
	p.snapshot(box)
	var q := Nudges.new()
	q.restore(box)
	expect(q.scheduler.consented and q.scheduler.sent_days == p.scheduler.sent_days and q.scheduler.line_last_day == p.scheduler.line_last_day, "the record of notes survives a restart")
	_done()
