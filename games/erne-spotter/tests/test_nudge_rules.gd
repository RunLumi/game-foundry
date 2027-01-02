extends SceneTree
## Return nudges (scripts/nudges.gd, scripts/foundry/nudge_scheduler.gd): at least 20 hand-written
## lines with no banned phrase, emoji or exclamation mark, each carrying the clue once; only a word
## that is due earns one, and it never gives the answer; over a simulated 30 days there is never
## more than one a day or three in a week, no line twice, none during a session or without consent.
## This build cannot send any. Prints checks=N failures=M; exits 1 on any failure.

const Nudges = preload("res://scripts/nudges.gd")
const Scheduler = preload("res://scripts/foundry/nudge_scheduler.gd")
const Save = preload("res://scripts/save.gd")
const Spotter = preload("res://scripts/spotter.gd")
const Words = preload("res://scripts/words.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://i18n/ui/en.json"))
	var bank: Array = Nudges.DUE
	expect(bank.size() >= 20, "at least 20 lines (%d)" % bank.size())
	expect(Scheduler.validate_bank(bank).is_empty(), "no banned phrase or emoji: %s" % str(Scheduler.validate_bank(bank)))
	var seen := {}
	for line in bank:
		var text := String(line)
		expect(not seen.has(text), "no line twice: %s" % text)
		seen[text] = true
		expect(text.count("{context}") == 1, "the clue once: %s" % text)
		expect(not text.contains("!") and not text.contains("?"), "no shouting or asking: %s" % text)
		expect(not text.to_lower().contains("streak") and not text.to_lower().contains("miss you"), "no pressure: %s" % text)
		expect(table.has(text), "the line is in the language table: %s" % text)
	var data := Save.fresh()
	expect(Nudges.earned(data).is_empty(), "a fresh notebook earns nothing")
	data["corner"] = 1
	Spotter.record(data["records"], "ERNE", Spotter.CLEAN, 1)
	expect(Nudges.earned(data).is_empty(), "a word not yet due earns nothing")
	Spotter.record(data["records"], "ETUI", Spotter.MISSED, 1)
	data["corner"] = 2
	var e := Nudges.earned(data)
	expect(e.get("type") == "due_word" and e.get("context") == "Small case for needles (4)", "a due word's clue and length: %s" % str(e.get("context")))
	for entry in Words.all():
		var line := String(bank[0]).replace("{context}", "%s (%d)" % [entry["clue"], String(entry["word"]).length()])
		expect(not line.to_upper().split(" ").has(entry["word"]), "the line never gives the answer: %s" % line)
		expect(Scheduler.validate_line(line).is_empty(), "the line reads well: %s" % line)

	var nudges := Nudges.new()
	var scheduler := nudges.scheduler
	expect(nudges.offer(data, 100)["reason"] == "no_consent", "nothing without consent")
	scheduler.set_consent(true)
	scheduler.set_in_session(true)
	expect(nudges.offer(data, 100)["reason"] == "in_session", "nothing during a session")
	scheduler.set_in_session(false)
	var sent: Array = []
	var lines := {}
	for day in range(100, 130):
		if day % 2 == 0:
			scheduler.record_app_open()
		var out := nudges.offer(data, day)
		if out["scheduled"]:
			sent.append(day)
			expect(not lines.has(out["text"]), "no line twice in 30 days")
			lines[out["text"]] = true
			expect(not scheduler.is_quiet_hour(out["hour"]), "not in quiet hours")
	for day in range(100, 130):
		expect(sent.count(day) <= 1, "one a day at most")
		expect(sent.filter(func(d: int) -> bool: return d <= day and day - d < 7).size() <= 3, "three a week at most")
	expect(sent.size() >= 8, "the rules still let some through (%d)" % sent.size())
	expect(not Nudges.available(), "this build has no way to send one")
	var main_src := FileAccess.get_file_as_string("res://scripts/main.gd")
	expect(main_src.contains("Nudges.available()") and main_src.find("Nudges.available()") < main_src.find("nudges.offer("), "one is offered only where it can be sent")
	expect(not FileAccess.get_file_as_string("res://scripts/sheets.gd").contains("Nudge"), "no reminder switch for a reminder that cannot be sent")
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)
