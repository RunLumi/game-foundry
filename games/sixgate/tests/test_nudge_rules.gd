extends SceneTree
## Return nudges: every line comes from a reviewed bank of at least 20, no banned phrase,
## caps and quiet hours hold over 30 simulated days, nothing during a session or without
## consent, and a nudge is earned only by the real state of the game. The build sends none:
## it has no native notification bridge, and that is checked too.
const R = preload("res://scripts/rules.gd")
const Nudges = preload("res://scripts/nudges.gd")
const Palette = preload("res://scripts/palette.gd")
const Scheduler = preload("res://scripts/foundry/nudge_scheduler.gd")
const SEATS := ["person", "steady", "steady", "off"]
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _open_game() -> Dictionary:
	var st := R.new_game(5, [true, true, true, false], 2, false, true, 0)
	for _i in 9:
		st = R.roll(st) if st["die"] == 0 else R.move(st, R.legal(st)[0])
	while st["turn"] != 0:  # a line is earned on your own turn only
		st = R.roll(st) if st["die"] == 0 else R.move(st, R.legal(st)[0])
	return st


func _initialize() -> void:
	for bank in [Nudges.OPEN_GATE, Nudges.ONE_SHORT]:
		expect(bank.size() >= 20, "a bank has at least 20 lines (%d)" % bank.size())
		var errs: Array = Scheduler.validate_bank(bank)
		expect(errs.is_empty(), "the lines pass the bank rules: %s" % [errs])
		for line in bank:
			var words: int = line.split(" ", false).size()
			expect(words >= 4 and words <= 18 and line.length() <= 110, "a line is one or two short sentences: %s" % line)
			expect(line.count("{context}") <= 2 and not line.contains("!") and not line.contains("%"), "no shouting, no numbers to fill in: %s" % line)
			for banned in ["streak", "miss you", "hurry", "last chance", "don't forget", "brain", "level up", "expires", "only today", "come back now"]:
				expect(not line.to_lower().contains(banned), "no pressure in: %s" % line)
	expect(not Nudges.available(), "this build cannot send a reminder at all")
	var st := _open_game()
	var n := Nudges.new()
	expect(not n.offer(st, SEATS, Palette.NAMES, 1)["scheduled"], "nothing without consent")
	expect(n.scheduler.can_request_consent(1) and not n.scheduler.can_request_consent(0), "consent may be asked only after a finished game")
	n.scheduler.set_consent(true)
	n.scheduler.set_in_session(true)
	expect(n.offer(st, SEATS, Palette.NAMES, 1)["reason"] == "in_session", "nothing while playing")
	n.scheduler.set_in_session(false)

	# Earned only by the real state.
	var fresh := R.new_game(5, [true, true, true, false], 2, false, true, 0)
	expect(Nudges.earned(fresh, SEATS, Palette.NAMES).is_empty(), "a game you have not rolled in earns nothing")
	expect(Nudges.earned(st, ["person", "person", "steady", "off"], Palette.NAMES).is_empty(), "a shared game earns nothing")
	expect(Nudges.earned({}, SEATS, Palette.NAMES).is_empty(), "no game earns nothing")
	var e := Nudges.earned(st, SEATS, Palette.NAMES)
	expect(e.get("type") == "open_gate" and e["context"] in ["Bay", "Cress"], "an unfinished game names the computer that leads: %s" % [e.get("context")])
	var lead := st.duplicate(true)
	lead["pos"][2] = [56, 30]
	lead["pos"][1] = [10, 12]
	expect(Nudges.earned(lead, SEATS, Palette.NAMES)["context"] == "Cress", "the leader is the one furthest on")
	var lost := st.duplicate(true)
	lost["pos"] = [[56, 50], [56, 56], [3, -1], []]
	lost["winner"] = 1
	var close := Nudges.earned(lost, SEATS, Palette.NAMES)
	expect(close.get("type") == "one_short" and close["context"] == "Bay", "losing with all but one token home earns the rematch line")
	lost["pos"][0] = [20, 40]
	expect(Nudges.earned(lost, SEATS, Palette.NAMES).is_empty(), "a plain loss earns nothing")
	lost["pos"][0] = [56, 56]
	lost["winner"] = 0
	expect(Nudges.earned(lost, SEATS, Palette.NAMES).is_empty(), "a win earns nothing")

	# 30 simulated days.
	var seen := {}
	var days: Array = []
	for day in range(100, 130):
		for again in 2:
			var got: Dictionary = n.offer(st, SEATS, Palette.NAMES, day)
			if got["scheduled"]:
				expect(not seen.has(got["text"]), "no line repeats within the month")
				expect(not n.scheduler.is_quiet_hour(got["hour"]), "quiet hours hold")
				expect(not got["text"].contains("{") and got["text"] != "", "the line is complete: %s" % got["text"])
				seen[got["text"]] = true
				days.append(day)
	expect(days.size() >= 8, "nudges were scheduled over the month (%d)" % days.size())
	for d in days:
		expect(days.count(d) == 1, "at most one a day")
		expect(days.filter(func(x: int) -> bool: return x <= d and d - x < 7).size() <= 3, "at most three a week")
	n.scheduler.set_type_enabled("open_gate", false)
	expect(n.offer(st, SEATS, Palette.NAMES, 300)["reason"] == "type_disabled", "each kind has its own switch")
	n.scheduler.set_type_enabled("open_gate", true)
	n.scheduler.record_ignored()
	n.scheduler.record_ignored()
	expect(n.offer(st, SEATS, Palette.NAMES, 301)["reason"] == "paused_after_ignores", "two ignored nudges pause them")
	n.scheduler.record_app_open()
	expect(n.offer(st, SEATS, Palette.NAMES, 302)["scheduled"], "opening the app lifts the pause")
	var src := FileAccess.get_file_as_string("res://scripts/sheets.gd")
	expect(src.contains("NudgeOpenToggle") and src.contains("NudgeShortToggle") and src.contains("if not Nudges.available():"), "the two switches exist and are hidden while nothing can be sent")
	print("nudge rules checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
