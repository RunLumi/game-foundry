extends SceneTree
## Nudges (scripts/nudges.gd, scripts/foundry/nudge_scheduler.gd): the two banks (OPEN_GAME and
## NEXT_LAMP) hold at least 20 hand-written lines each with no banned phrase, emoji, "wrong" or
## exclamation mark; only an earned state offers one; the scheduler keeps its rules over a simulated
## 30-day run (consent on, one try each day, sessions in between): never more than 1 a day and 3 in any
## 7 days, no line twice within 30 days, nothing during a session, nothing without consent, and quiet
## hours respected. Prints checks=N failures=M; exits 1 on any failure.

const Nudges = preload("res://scripts/nudges.gd")
const Scheduler = preload("res://scripts/foundry/nudge_scheduler.gd")

const FOE := "Pip"
const DAYS := 30

var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(30.0)
	watchdog.timeout.connect(func() -> void:
		push_error("nudge test watchdog")
		quit(1))
	call_deferred("_run")


func _run() -> void:
	test_banks()
	test_earned()
	test_offer()
	test_simulated_month()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func test_banks() -> void:
	expect(Nudges.OPEN_GAME.size() >= 20, "open-game bank has at least 20 lines (%d)" % Nudges.OPEN_GAME.size())
	expect(Nudges.NEXT_LAMP.size() >= 20, "next-lamp bank has at least 20 lines (%d)" % Nudges.NEXT_LAMP.size())
	expect(Scheduler.validate_bank(Nudges.OPEN_GAME).is_empty(), "open-game lines pass the banned phrase and emoji checks: %s" % str(Scheduler.validate_bank(Nudges.OPEN_GAME)))
	expect(Scheduler.validate_bank(Nudges.NEXT_LAMP).is_empty(), "next-lamp lines pass the banned phrase and emoji checks: %s" % str(Scheduler.validate_bank(Nudges.NEXT_LAMP)))
	for line in Nudges.OPEN_GAME + Nudges.NEXT_LAMP:
		expect(not String(line).to_lower().contains("wrong"), "no nudge line uses the word wrong: %s" % line)
		expect(not String(line).contains("!"), "no nudge line has an exclamation mark: %s" % line)


func test_earned() -> void:
	expect(Nudges.earned(false, FOE, 0).is_empty(), "a fresh table with no lamps earns no nudge")
	var open := Nudges.earned(true, FOE, 0)
	expect(open.get("type") == "open_game", "a game in progress earns the open-game nudge")
	expect(open.get("context") == FOE and open.get("bank") == Nudges.OPEN_GAME, "the open-game nudge carries the bird's name and its bank")
	var lamp := Nudges.earned(false, FOE, 3)
	expect(lamp.get("type") == "next_lamp" and lamp.get("bank") == Nudges.NEXT_LAMP, "a stretch with some lamps lit earns the next-lamp nudge")
	expect(Nudges.earned(false, FOE, 6).is_empty(), "a stretch with all six lamps lit earns no next-lamp nudge")
	expect(Nudges.earned(true, FOE, 6).get("type") == "open_game", "a game in progress still earns the open-game nudge with all lamps lit")


func test_offer() -> void:
	var n := Nudges.new()
	expect(not n.offer(false, FOE, 0, 10)["scheduled"], "offer: an unearned state is not scheduled")
	var r: Dictionary = n.offer(true, FOE, 0, 10)
	expect(not r["scheduled"] and r["reason"] == "no_consent", "offer: without consent nothing is scheduled")
	n.scheduler.set_consent(true)
	var first: Dictionary = n.offer(true, FOE, 0, 10)
	expect(first["scheduled"], "offer: with consent an earned nudge is scheduled")
	var from_bank := false
	for line in Nudges.OPEN_GAME:
		if String(line).replace("{context}", FOE) == first["text"]:
			from_bank = true
	expect(from_bank, "offer: the line is from the open-game bank with the bird's name filled in")
	expect(not String(first["text"]).contains("{context}"), "offer: no placeholder is left")
	var second: Dictionary = n.offer(true, FOE, 0, 10)
	expect(not second["scheduled"] and second["reason"] == "daily_cap", "offer: no second nudge on the same day")


## One try a day for 30 days. A session is open on some days, and a nudge is then refused.
func test_simulated_month() -> void:
	var sched := Scheduler.new()
	sched.set_consent(true)
	var days_sent: Array[int] = []
	var texts := {}
	var seen_repeat := false
	var in_session_ok := true
	var quiet_ok := true
	for day in DAYS:
		var in_session := day % 3 == 1
		sched.set_in_session(in_session)
		var bank: Array = Nudges.OPEN_GAME if day % 2 == 0 else Nudges.NEXT_LAMP
		var typ := "open_game" if day % 2 == 0 else "next_lamp"
		var target := -1 if day % 4 != 3 else 22
		var got: Dictionary = sched.try_schedule(typ, FOE, bank, day, target)
		sched.set_in_session(false)
		if in_session:
			in_session_ok = in_session_ok and not got["scheduled"] and got["reason"] == "in_session"
			continue
		if got["scheduled"]:
			days_sent.append(day)
			quiet_ok = quiet_ok and not sched.is_quiet_hour(int(got["hour"]))
			if texts.has(got["text"]):
				seen_repeat = true
			texts[got["text"]] = day
	var per_day := {}
	for d in days_sent:
		per_day[d] = per_day.get(d, 0) + 1
	var max_day := 0
	for d in per_day:
		max_day = maxi(max_day, per_day[d])
	expect(max_day <= 1, "never more than one nudge a day (most in a day: %d)" % max_day)
	var worst := 0
	for d in DAYS:
		var in_week := 0
		for s in days_sent:
			if s <= d and d - s < 7:
				in_week += 1
		worst = maxi(worst, in_week)
	expect(worst <= 3, "never more than three nudges in any seven days (most: %d)" % worst)
	expect(days_sent.size() >= 5, "the simulated month schedules some nudges (%d)" % days_sent.size())
	expect(not seen_repeat, "no line is sent twice within 30 days")
	expect(in_session_ok, "nothing is scheduled during a session")
	expect(quiet_ok, "scheduled hours avoid quiet hours")
	var quiet := Scheduler.new()
	var sent_without := 0
	for day in DAYS:
		if quiet.try_schedule("open_game", FOE, Nudges.OPEN_GAME, day)["scheduled"]:
			sent_without += 1
	expect(sent_without == 0, "nothing is scheduled without consent over 30 days (%d)" % sent_without)
