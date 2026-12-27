extends SceneTree
## Every reason shown in the hand review is true of the cards. 1,500 hands are played with fixed
## seeds; each logged reason is checked against all four hands and the trick on the table.

const R = preload("res://scripts/rules.gd")
const HandLog = preload("res://scripts/hand_log.gd")
const QaHooks = preload("res://scripts/qa_hooks.gd")
const HANDS := 1500
var checks := 0
var failures := 0
var used: Dictionary = {}


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures < 20:
			push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(170.0).timeout.connect(func() -> void:
		push_error("FAIL: reasons watchdog")
		quit(1))
	call_deferred("_run")


func _run() -> void:
	var s: Node = load("res://scenes/main.tscn").instantiate()
	s.instant = true
	root.add_child(s)
	await process_frame
	for n in HANDS:
		QaHooks.reset(s, 5000 + n)
		QaHooks.auto(s, func() -> bool: return false)
		expect(s.phase == "hand_end", "hand %d ends" % n)
		_check(s, 5000 + n)
	for code in HandLog.WHY:
		expect(used.get(code, 0) > 0, "the reason \"%s\" came up" % code)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(s.SAVE))
	print("reasons checks=%d failures=%d %s" % [checks, failures, used])
	quit(1 if failures > 0 else 0)


func _check(s: Node, seed_no: int) -> void:
	var log: Dictionary = s.hand_log
	var trump: int = s.trump
	var seen: Array = []
	# What each seat still plays, in order: its hand at any moment.
	var hands: Array = [[], [], [], []]
	for t in log["tricks"]:
		for i in t["cards"].size():
			hands[t["seats"][i]].append(t["cards"][i])
	for k in log["tricks"].size():
		var t: Dictionary = log["tricks"][k]
		for i in t["cards"].size():
			var seat: int = t["seats"][i]
			var c: int = t["cards"][i]
			var code: String = t["why"][i]
			var before: Array = t["cards"].slice(0, i)
			if code != "":
				used[code] = used.get(code, 0) + 1
				var tag := "seed %d trick %d seat %d %s: %s" % [seed_no, k + 1, seat, R.name_card(c), code]
				expect(_true(code, c, seat, before, t, hands, seen, trump, s.maker), tag)
			hands[seat].erase(c)
			seen.append(c)


func _true(code: String, c: int, seat: int, before: Array, t: Dictionary, hands: Array, seen: Array, trump: int, maker: int) -> bool:
	var mine: Array = hands[seat]
	var led := R.eff_suit(before[0] if not before.is_empty() else c, trump)
	var takes: bool = before.is_empty() or R.beats(c, before[R.winning_index(before, trump)], led, trump)
	var out: Array = R.deck().filter(func(o: int) -> bool: return not o in seen and not o in mine)
	var higher: Array = out.filter(func(o: int) -> bool: return R.eff_suit(o, trump) == R.eff_suit(c, trump) and R.power(o, trump) > R.power(c, trump))
	match code:
		"only":
			return R.legal(mine, before, trump).size() == 1
		"pull", "top":
			return before.is_empty() and R.is_trump(c, trump) and higher.is_empty() and t["winner"] == seat
		"cash":
			return takes and higher.is_empty() and not R.is_trump(c, trump)
		"sure":
			return takes and t["winner"] == seat
		"help":
			return before.is_empty() and R.is_trump(c, trump) and maker == R.partner(seat)
		"low":
			return before.is_empty() and mine.all(func(o: int) -> bool: return R.is_trump(o, trump) and R.power(o, trump) >= R.power(c, trump))
		"short":
			var off: Array = mine.filter(func(o: int) -> bool: return not R.is_trump(o, trump) and R.rank(o) != R.ACE)
			return before.is_empty() and not R.is_trump(c, trump) \
				and off.all(func(o: int) -> bool: return R.count_suit(mine, R.suit(o), trump) >= R.count_suit(mine, R.suit(c), trump))
		"partner":
			return not takes and R.team(t["seats"][R.winning_index(before, trump)]) == R.team(seat)
		"cant":
			return R.legal(mine, before, trump).all(func(o: int) -> bool: return not R.beats(o, before[R.winning_index(before, trump)], led, trump))
		"cheap":
			return takes and not before.is_empty() and R.legal(mine, before, trump).all(func(o: int) -> bool:
				return not R.beats(o, before[R.winning_index(before, trump)], led, trump) or R.is_trump(o, trump) or not R.is_trump(c, trump) and R.power(o, trump) >= R.power(c, trump))
		"ruff":
			return takes and R.is_trump(c, trump) and R.count_suit(mine, led, trump) == 0
	return false
