extends "res://tests/harness.gd"
## Return notes: five banks, each large enough and clean; no line carries a number (no score, no
## card points, no count), a mark to fill in, an invented person or an activity the game does not
## have; each kind is earned by exactly the state its lines describe, read off the real game;
## and a simulated 30 days keep the caps (one a day, three a week), the quiet hours, the
## consent, each kind's own switch, the pause after two ignored notes and the rule that nothing
## is sent during a session. This build has no notification bridge: nothing is offered, and
## the settings show no reminder switches.
const Nudges = preload("res://scripts/nudges.gd")
const Scheduler = preload("res://scripts/foundry/nudge_scheduler.gd")
const Bout = preload("res://scripts/bout.gd")

## People and doings the game does not have (review of 2027-01-02): nobody stands at the table
## while the player is away, and nobody asks after them.
const INVENTED := ["landlord", "regulars", "somebody", "someone", "asked", " i ", "i said", "i stood", "we ", "waiter", "guest", "neighbour", "friend",
	"stove", "lamp", "window", "corner table", "table four", "chair", "walked", "everyone", "people", "players are"]
## Number words that would stand for a score or a count.
const COUNT_WORDS := ["two", "three", "four", "five", "six", "seven", "twenty", "forty", "sixty", "points", "score", " to nil"]
const PRESSURE := ["brain", "streak", "miss you", "come back", "don't forget", "level up", "hurry", "last chance", "reward", "coin", "senior",
	"beer", "schnaps", "wine", "drink", "waiting for you", "still time", "before it", "only today", "😀", "🃏"]

var sent: Array = []


func _caught(kind: String, body: String, day: int, hour: int) -> void:
	sent.append({"type": kind, "text": body, "day": day, "hour": hour})


## A hand played with the hint's moves until `until` holds. Returns {} if it never does.
func _hand_where(until: Callable, seeds: Array, close: bool = false) -> Dictionary:
	for seed_value: int in seeds:
		var b := Bout.new()
		b.new_game(1)
		b.deal(seed_value)
		for i in 30:
			if until.call(b.hand):
				return b.hand
			if not b.my_turn():
				break
			var a: Dictionary = b.hint()["action"]
			if close and b.can("close") and int(b.hand["trick_no"]) >= 1:
				a = {"type": "close"}
			elif str(a["type"]) == "close":
				a = b.legal()[-1]
			b.act(a)
	return {}


func run() -> void:
	label = "nudge rules"
	fresh()
	expect(Nudges.BANKS.size() == 5 and Nudges.TYPES.size() == 5, "five kinds of note")
	var all_lines := {}
	for kind: String in Nudges.TYPES:
		var bank: Array = Nudges.BANKS[kind]
		expect(bank.size() >= 20, "%s: at least 20 lines (%d)" % [kind, bank.size()])
		expect(Scheduler.validate_bank(bank).is_empty(), "%s: no banned phrase, no duplicate: %s" % [kind, str(Scheduler.validate_bank(bank))])
		for line: String in bank:
			var low := " " + line.to_lower() + " "
			expect(not all_lines.has(line), "%s: the line is in one bank only: %s" % [kind, line])
			all_lines[line] = true
			var digit := false
			for i in line.length():
				digit = digit or (line.unicode_at(i) >= 48 and line.unicode_at(i) <= 57)
			expect(not digit, "%s: no number in a note (no score, no card points): %s" % [kind, line])
			expect(not line.contains("{") and not line.contains("}") and not line.contains("%"), "%s: nothing to fill in, so nothing can be filled in wrongly: %s" % [kind, line])
			for word: String in COUNT_WORDS:
				expect(not low.contains(word), "%s: no count in words either ('%s'): %s" % [kind, word.strip_edges(), line])
			for word2: String in INVENTED:
				expect(not low.contains(word2), "%s: no invented person or activity ('%s'): %s" % [kind, word2.strip_edges(), line])
			for bad: String in PRESSURE:
				expect(not low.contains(bad), "%s: no '%s' in: %s" % [kind, bad, line])
			expect(not line.contains("!") and not line.contains("?") and not line.contains("  ") and line.length() <= 110 and line.ends_with("."),
				"%s: calm, a statement, and short (%d): %s" % [kind, line.length(), line])
			expect(line.left(1) == line.left(1).to_upper(), "%s: begins with a capital: %s" % [kind, line])
	# The lines of the build reviewed on 2027-01-02 are gone, in every form.
	var source := FileAccess.get_file_as_string("res://scripts/nudges.gd")
	for gone in ["The regulars asked", "Somebody asked", "The landlord", "{mine}", "{theirs}", "{suit}", "I said", "I stood"]:
		expect(not source.contains(gone), "the note file no longer holds \"%s\"" % gone)
	# What is earned comes from the real game, and each kind from exactly its state.
	var game: Dictionary = Rules.new_match(1)
	var fresh_hand: Dictionary = Rules.new_hand(5, 1, {})
	expect(Nudges.earned(fresh_hand, game).is_empty(), "a hand nobody has played a card in earns nothing")
	expect(Nudges.earned({}, {}).is_empty(), "no game at all earns nothing")
	var played: Dictionary = _hand_where(func(h: Dictionary) -> bool: return int(h["trick_no"]) >= 1 and int(h["turn"]) == 0 and not bool(h["closed"]) and Rules.talon_count(h) > 0, [5, 6, 7])
	expect(not played.is_empty(), "a hand left in the middle with the talon open was reached")
	game["scores"] = [5, 3]
	game["hands"] = 2
	var e := Nudges.earned(played, game)
	expect(e.get("type") == Nudges.OPEN and e["bank"] == Nudges.OPEN_HAND, "a hand left open with cards to draw earns the open-hand note")
	var closed: Dictionary = _hand_where(func(h: Dictionary) -> bool: return bool(h["closed"]) and h["phase"] != "over" and int(h["turn"]) == 0, range(1, 40), true)
	expect(not closed.is_empty(), "a hand left after the talon was closed was reached")
	if not closed.is_empty():
		expect(Nudges.earned(closed, game).get("type") == Nudges.CLOSED, "a hand left with the talon closed earns the closed-talon note, not the open one")
	var used_up: Dictionary = _hand_where(func(h: Dictionary) -> bool: return Rules.talon_count(h) == 0 and not bool(h["closed"]) and h["phase"] != "over" and int(h["turn"]) == 0, range(30, 60))
	expect(not used_up.is_empty(), "a hand with the talon used up was reached")
	if not used_up.is_empty():
		expect(Nudges.earned(used_up, game).is_empty(), "a hand being played out after the talon ran out earns nothing: no line would be true of it")
	var over: Dictionary = _hand_where(func(h: Dictionary) -> bool: return h["phase"] == "over", [9])
	expect(not over.is_empty() and Nudges.earned(over, game, false).get("type") == Nudges.PACK, "a finished hand whose pack was never opened earns the pack note")
	expect(Nudges.earned(over, game, true).is_empty(), "once the pack has been opened there is nothing left to say")
	expect(Nudges.earned(over, game).is_empty(), "and nothing is said unless the game knows the pack is unopened")
	var lost := game.duplicate(true)
	lost["over"] = true
	lost["winner"] = 1
	lost["scores"] = [3, 0]
	var won := lost.duplicate(true)
	won["winner"] = 0
	won["scores"] = [0, 3]
	expect(Nudges.earned(over, lost, false).get("type") == Nudges.LOST and Nudges.earned(over, won, false).get("type") == Nudges.WON, "a Bummerl just lost or just won earns its own note")
	for kind2: String in Nudges.TYPES:
		for line2: String in Nudges.BANKS[kind2]:
			var low2 := line2.to_lower()
			match kind2:
				Nudges.OPEN:
					expect(not low2.contains("closed") and not low2.contains("bummerl is"), "open hand: says nothing of a closed talon or a finished Bummerl: %s" % line2)
				Nudges.LOST:
					expect(not low2.contains("you won") and not low2.contains("was yours."), "lost: does not say won: %s" % line2)
				Nudges.WON:
					expect(not low2.contains("you lost") and not low2.contains("against you"), "won: does not say lost: %s" % line2)
	# The game itself keeps track of whether the last pack was opened.
	var probe: Node = await launch()
	expect(bool(probe.settings["pack_seen"]), "before any hand is finished there is no unopened pack")
	play_hand_out(probe)
	await settle()
	expect(probe.bout.hand_over() and not bool(probe.settings["pack_seen"]), "a finished hand leaves its pack unopened")
	var earned_now: Dictionary = Nudges.earned(probe.bout.hand, probe.bout.game, bool(probe.settings["pack_seen"]))
	expect(bool(probe.bout.game["over"]) or earned_now.get("type") == Nudges.PACK, "which is what a note would be about")
	probe.slate.open("pack", "result")
	await settle(3)
	expect(bool(probe.settings["pack_seen"]), "opening the pack is remembered")
	await quit_scene(probe)
	var between := game.duplicate(true)
	# No bridge in this build: nothing is offered, and nothing is shown for it.
	var plain := Nudges.new()
	plain.scheduler.set_consent(true)
	expect(not plain.available() and plain.offer(played, game, {}, 1)["reason"] == "no_bridge", "without the native bridge nothing is scheduled")
	var main: Node = await launch()
	await visit(main, "settings")
	var reminder := false
	for node in shown(main):
		var text := str(node.get("text")).to_lower() if node.get("text") != null else ""
		reminder = reminder or text.contains("remind") or text.contains("notif")
	expect(not reminder, "the settings show no reminder switch in a build that cannot send one")
	await quit_scene(main)
	# Thirty days, many attempts a day at every hour.
	var n := Nudges.new()
	n.force_available = true
	n.scheduler = Scheduler.new(_caught)
	expect(n.offer(played, game, {}, 0)["reason"] == "no_consent" and sent.is_empty(), "nothing without consent")
	expect(not n.scheduler.can_request_consent(0) and n.scheduler.can_request_consent(1), "consent is asked after a finished hand, never at launch")
	n.scheduler.set_consent(true)
	n.scheduler.set_in_session(true)
	expect(n.offer(played, game, {}, 0)["reason"] == "in_session" and sent.is_empty(), "nothing during a session")
	n.scheduler.set_in_session(false)
	var texts := {}
	for day in 30:
		for hour in [2, 8, 9, 13, 19, 21, 23]:
			var earned := Nudges.earned(played if day % 2 == 0 else over, between if day % 2 == 1 else game, false)
			if earned.is_empty():
				continue
			n.scheduler.try_schedule(earned["type"], "slate", earned["bank"], day, hour)
	expect(sent.size() > 0, "notes were scheduled (%d)" % sent.size())
	var per_day := {}
	for item: Dictionary in sent:
		per_day[item["day"]] = int(per_day.get(item["day"], 0)) + 1
		expect(int(item["hour"]) >= 9 and int(item["hour"]) < 21, "day %d: outside quiet hours (hour %d)" % [item["day"], item["hour"]])
		expect(not texts.has(item["text"]) or int(item["day"]) - int(texts[item["text"]]) >= 30, "no line twice within a month: %s" % item["text"])
		texts[item["text"]] = item["day"]
		expect(not str(item["text"]).contains("{") and all_lines.has(item["text"]), "every note sent is a line of the banks: %s" % item["text"])
	for day2: int in per_day:
		expect(per_day[day2] <= 1, "day %d: at most one note" % day2)
	for start in 24:
		var week := 0
		for item2: Dictionary in sent:
			if int(item2["day"]) >= start and int(item2["day"]) < start + 7:
				week += 1
		expect(week <= 3, "days %d to %d: at most three notes (%d)" % [start, start + 6, week])
	# Each kind has its own switch.
	var sw := Nudges.new()
	sw.force_available = true
	sw.scheduler.set_consent(true)
	sw.scheduler.set_type_enabled(Nudges.OPEN, false)
	expect(sw.offer(played, game, {}, 40)["reason"] == "type_disabled", "the open-hand switch stops open-hand notes")
	expect(sw.offer(over, between, {"pack_seen": false}, 40)["scheduled"], "and leaves the pack notes alone")
	expect(sw.offer(over, between, {"pack_seen": true}, 41)["reason"] == "not_earned", "an opened pack earns no note through the game's own setting")
	# Two ignored notes pause everything until the game is opened again.
	var p := Nudges.new()
	p.force_available = true
	p.scheduler.set_consent(true)
	p.scheduler.record_ignored()
	p.scheduler.record_ignored()
	expect(p.offer(played, game, {}, 50)["reason"] == "paused_after_ignores", "two ignored notes pause the notes")
	p.scheduler.record_app_open()
	expect(p.offer(played, game, {}, 50)["scheduled"], "opening the game lifts the pause")
	var box := {}
	p.snapshot(box)
	var q := Nudges.new()
	q.restore(Ledger.whole_numbers(JSON.parse_string(JSON.stringify(box))))   # as the save file reads it back
	expect(q.scheduler.consented and q.scheduler.sent_days == p.scheduler.sent_days and q.scheduler.line_last_day.size() == p.scheduler.line_last_day.size(),
		"the record of notes survives being saved and read back")
	sw.snapshot(box)
	var q2 := Nudges.new()
	q2.restore(Ledger.whole_numbers(JSON.parse_string(JSON.stringify(box))))
	expect(not q2.scheduler.is_type_enabled(Nudges.OPEN) and q2.scheduler.is_type_enabled(Nudges.PACK), "and so does each kind's own switch")
	var q3 := Nudges.new()
	q3.restore({"asked": "no", "allowed": "yes", "types": [1], "ignored": [], "sent": "abc", "lines": 5})
	expect(not q3.scheduler.consented and not q3.scheduler.consent_asked and q3.scheduler.sent_days.is_empty() and q3.scheduler.is_type_enabled(Nudges.OPEN),
		"a damaged record gives no consent and sends nothing")
	fresh()
