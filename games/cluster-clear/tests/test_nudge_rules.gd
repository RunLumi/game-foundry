extends "res://tests/harness.gd"
## The return notes are not sent by this build. The bank still holds to the repository's rules,
## and the shared scheduler keeps its caps over 30 days with this bank.

const Nudges = preload("res://scripts/nudges.gd")
const Scheduler = preload("res://scripts/foundry/nudge_scheduler.gd")


func run() -> void:
	label = "nudge_rules"
	expect(Scheduler.validate_bank(Nudges.LINES).is_empty(), "the bank is clean: %s" % str(Scheduler.validate_bank(Nudges.LINES)))
	for line in Nudges.LINES:
		expect(not String(line).contains("%") and not String(line).contains("{"), "no number or name in: %s" % line)
	var sent: Array = []
	var s := Scheduler.new(func(_kind: String, body: String, day: int, hour: int) -> void: sent.append([body, day, hour]))
	expect(not s.try_schedule("tray", "left", Nudges.LINES, 100)["scheduled"], "nothing without consent")
	s.set_consent(true)
	s.set_in_session(true)
	expect(not s.try_schedule("tray", "left", Nudges.LINES, 100)["scheduled"], "nothing during a session")
	s.set_in_session(false)
	expect(not s.try_schedule("tray", "  ", Nudges.LINES, 100)["scheduled"], "nothing without a tray left open")
	for day in range(100, 130):
		for _try in 3:
			s.try_schedule("tray", "left", Nudges.LINES, day, 23)
	expect(sent.size() > 0, "some were scheduled")
	for i in sent.size():
		expect(not s.is_quiet_hour(sent[i][2]), "never in quiet hours (%d)" % sent[i][2])
		var week := sent.filter(func(e: Array) -> bool: return e[1] <= sent[i][1] and sent[i][1] - e[1] < 7)
		expect(week.size() <= 3, "at most three a week")
		var today := sent.filter(func(e: Array) -> bool: return e[1] == sent[i][1])
		expect(today.size() == 1, "at most one a day")
	var lines := {}
	for e in sent:
		lines[e[0]] = true
	expect(lines.size() == sent.size(), "no line repeats within the 30 days")
	var state := State.new()
	expect(not Nudges.earned(state), "nothing dealt, nothing earned")
	state.open_number(2)
	expect(not Nudges.earned(state), "untouched, nothing earned")
	state.collect(state.way[0])
	expect(Nudges.earned(state), "a tray begun earns a note")
	while not state.board.is_empty():
		state.collect(state.way[state.history.size()])
	expect(not Nudges.earned(state), "a finished tray earns none")
	expect(Nudges.next_line(-1) == 0 and Nudges.next_line(Nudges.LINES.size() - 1) == 0, "the lines rotate")
