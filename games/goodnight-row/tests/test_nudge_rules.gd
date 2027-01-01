extends SceneTree
## Nudges (scripts/nudges.gd, scripts/foundry/nudge_scheduler.gd): the two banks (OPEN_ROUND and
## NEXT_ROUND) hold at least 20 hand-written lines each with no banned phrase, emoji, "wrong" or
## exclamation mark, with every street filled in; the line is about the house, never about the player; only an earned state offers one; the scheduler
## keeps its rules over a simulated 30-day run (consent on, one try each day, sessions in between): never
## more than 1 a day and 3 in any 7 days, no line twice within 30 days, nothing during a session, nothing
## without consent, and quiet hours respected. Prints checks=N failures=M; exits 1 on any failure.

const Nudges = preload("res://scripts/nudges.gd")
const Scheduler = preload("res://scripts/foundry/nudge_scheduler.gd")
const Houses = preload("res://scripts/houses.gd")

const TITLE := "Mill Street 7"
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
	test_not_shipped()
	test_earned()
	test_offer()
	test_simulated_month()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func test_banks() -> void:
	for named in [["open-round", Nudges.OPEN_ROUND], ["next-round", Nudges.NEXT_ROUND]]:
		var bank: Array = named[1]
		expect(bank.size() >= 20, "%s bank has at least 20 lines (%d)" % [named[0], bank.size()])
		var errs := Scheduler.validate_bank(bank)
		expect(errs.is_empty(), "%s lines pass the banned phrase and emoji checks: %s" % [named[0], str(errs)])
	for line in Nudges.OPEN_ROUND + Nudges.NEXT_ROUND:
		expect(not String(line).to_lower().contains("wrong"), "no nudge line uses the word wrong: %s" % line)
		expect(not String(line).contains("!"), "no nudge line has an exclamation mark: %s" % line)
		for name_ in Houses.STREETS:
			var filled := String(line).replace("{context}", name_ + " 12")
			expect(Scheduler.validate_line(filled).is_empty() and not filled.contains("{"), "the line reads with a title: %s" % filled)
	for line in Nudges.OPEN_ROUND:
		expect(String(line).count("{context}") == 1, "a line about a house left lit names it once: %s" % line)
	for line in Nudges.NEXT_ROUND:
		expect(not String(line).contains("{"), "a line about the next house needs no name: %s" % line)
	var seen := {}
	for line in Nudges.OPEN_ROUND + Nudges.NEXT_ROUND:
		expect(not seen.has(line), "no line comes twice: %s" % line)
		seen[line] = true
	expect(not Nudges.available(), "this build has no way to send a notification, so none is offered")


## Nothing is asked and nothing is sent in a build without the native bridge: the menu has no switch for it.
func test_not_shipped() -> void:
	expect(not Engine.has_singleton("LocalNotifications"), "no native bridge for notifications in this build")
	var pages_src := FileAccess.get_file_as_string("res://scripts/pages.gd")
	expect(pages_src.contains("if Nudges.available():") and pages_src.find("if Nudges.available():") < pages_src.find("\"NudgeToggle\""), "the reminder switch is built only when a reminder can be sent")
	var main_src := FileAccess.get_file_as_string("res://scripts/main.gd")
	expect(main_src.contains("Nudges.available()") and main_src.find("Nudges.available()") < main_src.find("nudges.offer("), "and a reminder is offered only then")


func test_earned() -> void:
	expect(Nudges.earned(false, TITLE, 0).is_empty(), "nothing begun and nothing finished earns no nudge")
	var open := Nudges.earned(true, TITLE, 0)
	expect(open.get("type") == "open_round", "a begun round earns the open-round nudge")
	expect(open.get("context") == TITLE and open.get("bank") == Nudges.OPEN_ROUND, "the open-round nudge carries the title and its bank")
	var next := Nudges.earned(false, TITLE, 3)
	expect(next.get("type") == "next_round" and next.get("bank") == Nudges.NEXT_ROUND, "finished rounds and none begun earn the next-round nudge")
	expect(next.get("context") == TITLE, "the next-round nudge carries the title")
	expect(Nudges.earned(true, TITLE, 6).get("type") == "open_round", "a begun round comes before the next one")


func test_offer() -> void:
	var n := Nudges.new()
	expect(not n.offer(false, TITLE, 0, 10)["scheduled"], "offer: an unearned state is not scheduled")
	var r: Dictionary = n.offer(true, TITLE, 0, 10)
	expect(not r["scheduled"] and r["reason"] == "no_consent", "offer: without consent nothing is scheduled")
	n.scheduler.set_consent(true)
	var first: Dictionary = n.offer(true, TITLE, 0, 10)
	expect(first["scheduled"], "offer: with consent an earned nudge is scheduled")
	var from_bank := false
	for line in Nudges.OPEN_ROUND:
		if String(line).replace("{context}", TITLE) == first["text"]:
			from_bank = true
	expect(from_bank, "offer: the line is from the open-round bank with the title filled in")
	expect(not String(first["text"]).contains("{context}"), "offer: no placeholder is left")
	var second: Dictionary = n.offer(true, TITLE, 0, 10)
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
		var bank: Array = Nudges.OPEN_ROUND if day % 2 == 0 else Nudges.NEXT_ROUND
		var typ := "open_round" if day % 2 == 0 else "next_round"
		var target := -1 if day % 4 != 3 else 22
		var got: Dictionary = sched.try_schedule(typ, TITLE, bank, day, target)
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
		if quiet.try_schedule("open_round", TITLE, Nudges.OPEN_ROUND, day)["scheduled"]:
			sent_without += 1
	expect(sent_without == 0, "nothing is scheduled without consent over 30 days (%d)" % sent_without)
