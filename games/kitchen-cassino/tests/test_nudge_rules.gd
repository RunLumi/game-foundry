extends "res://tests/base.gd"
## Return notes: hand-written banks of at least 20 lines for each kind, nothing banned, no
## numbers, scores or names; the shared caps and quiet hours hold over a simulated month; and
## this build schedules nothing and shows no reminder switch.

const Nudges = preload("res://scripts/nudges.gd")
const Scheduler = preload("res://scripts/foundry/nudge_scheduler.gd")
const Words = preload("res://scripts/words.gd")


func run() -> void:
	banks()
	earned()
	month()
	await not_sent()


func banks() -> void:
	var digits := RegEx.create_from_string("\\d")
	var names := RegEx.create_from_string("\\b(Nan|Ray|Dot|Uncle|Great-aunt)\\b")
	var guilt := RegEx.create_from_string("(?i)\\b(miss|lonely|streak|forgot|forget|lose|lost|still waiting for you|days)\\b|!")
	var seen := {}
	for kind in ["peg", "open_hand"]:
		var lines: Array = Nudges.bank(kind)
		expect(lines.size() >= 20, "%s has %d lines" % [kind, lines.size()])
		expect(Scheduler.validate_bank(lines).is_empty(), "%s passes the shared rules: %s" % [kind, Scheduler.validate_bank(lines)])
		for line in lines:
			expect(digits.search(line) == null, "no numbers: %s" % line)
			expect(names.search(line) == null, "no names: %s" % line)
			expect(guilt.search(line) == null, "no guilt or shouting: %s" % line)
			expect(not seen.has(line), "not used twice: %s" % line)
			seen[line] = true


func earned() -> void:
	expect(Nudges.kind_for({}) == "", "nothing without a hand")
	expect(Nudges.kind_for({"over": true, "builds": [], "log": [1]}) == "", "nothing after a hand")
	expect(Nudges.kind_for({"over": false, "builds": [], "log": []}) == "", "nothing before a move")
	expect(Nudges.kind_for({"over": false, "builds": [], "log": [1]}) == "open_hand", "a hand left in the middle")
	expect(Nudges.kind_for({"over": false, "builds": [{"owner": 0}], "log": [1]}) == "peg", "your build on the table")
	expect(Nudges.kind_for({"over": false, "builds": [{"owner": 1}], "log": [1]}) == "open_hand", "the computer's build is not yours")


func month() -> void:
	var sent: Array = []
	var scheduler := Scheduler.new(func(kind: String, body: String, day: int, hour: int) -> void:
		sent.append({"kind": kind, "body": body, "day": day, "hour": hour}))
	var table := {"over": false, "builds": [{"owner": 0}], "log": [1]}
	expect(Nudges.offer(scheduler, table, 1)["reason"] == "no_consent", "nothing without consent")
	scheduler.set_consent(true)
	scheduler.set_in_session(true)
	expect(Nudges.offer(scheduler, table, 1)["reason"] == "in_session", "nothing while playing")
	scheduler.set_in_session(false)
	scheduler.preferred_hour = 23
	for day in range(1, 31):
		for again in 3:
			Nudges.offer(scheduler, table, day)
	expect(not sent.is_empty(), "a month does send some")
	var bodies := {}
	for i in sent.size():
		var note: Dictionary = sent[i]
		expect(not scheduler.is_quiet_hour(note["hour"]), "not in quiet hours (%d)" % note["hour"])
		expect(sent.filter(func(n: Dictionary) -> bool: return n["day"] == note["day"]).size() <= 1, "one a day at most")
		expect(sent.filter(func(n: Dictionary) -> bool: return n["day"] > note["day"] - 7 and n["day"] <= note["day"]).size() <= 3, "three a week at most")
		expect(not bodies.has(note["body"]), "no line twice in a month")
		bodies[note["body"]] = true
	scheduler.record_ignored()
	scheduler.record_ignored()
	expect(Nudges.offer(scheduler, table, 60)["reason"] == "paused_after_ignores", "two ignored notes pause them")
	expect(Nudges.offer(scheduler, {}, 70)["reason"] == "not_earned", "nothing unearned")


func not_sent() -> void:
	for file in DirAccess.get_files_at("res://scripts"):
		if file.ends_with(".gd") and file != "nudges.gd":
			var source := FileAccess.get_file_as_string("res://scripts/" + file)
			expect(not source.contains("nudges.gd") and not source.contains("try_schedule"), "%s schedules nothing" % file)
	expect(FileAccess.get_file_as_string("res://scripts/nudges.gd").contains("NOTHING IS SCHEDULED BY THIS BUILD"), "the file says so at the top")
	fresh_save()
	await boot()
	app.open_drawer()
	await settle(4)
	for b in app.find_children("*", "BaseButton", true, false):
		var said: String = (str(b.get("text")) + " " + str(b.get("accessibility_name"))).to_lower()
		expect(not said.contains("remind") and not said.contains("notif"), "no reminder switch: %s" % said)
