extends SceneTree
## The hint: a legal move, and a reason that is true of the position. Every kind of reason is checked
## here against its own working-out, over thousands of positions.

const Rules := preload("res://scripts/rules.gd")
const SeatView := preload("res://scripts/seat_view.gd")
const Hint := preload("res://scripts/hint.gd")

const POSITIONS := 4000
const KEYS := ["only_move", "sweep", "big_casino", "little_casino", "aces", "spades", "most_cards",
	"take", "build_for_later", "safe_trail", "lay_down"]
const SCORING := [22, 40, 0, 13, 26, 39]  # 10 of diamonds, 2 of spades, the four aces

var _checks := 0
var _failures := 0
var _finished := 0
var _seen := {}


func _initialize() -> void:
	var started := Time.get_ticks_msec()
	var tests: Array[Callable] = [_test_keys, _test_named, _test_positions]
	for t in tests:
		t.call()
	if _finished != tests.size():
		_fail("only %d of %d test groups ran to the end" % [_finished, tests.size()])
	print("test_hint: %d checks, %d failures, %.1f s" % [_checks, _failures, (Time.get_ticks_msec() - started) / 1000.0])
	quit(1 if _failures > 0 else 0)


func _fail(message: String) -> void:
	_failures += 1
	if _failures <= 40:
		print("FAIL " + message)


func _check(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_fail(message)


func _test_keys() -> void:
	var listed: Array = Hint.REASONS.duplicate()
	listed.sort()
	var want := KEYS.duplicate()
	want.sort()
	_check(listed == want, "Hint.REASONS is not the list this test checks: %s" % str(listed))
	var source := FileAccess.get_file_as_string("res://scripts/hint.gd").to_lower()
	_check(not source.contains("best_move") and not source.contains("\"best"), "the hint claims a best move")
	_check(not source.contains("deal.gd") and not source.contains("\"pack\"") and not source.contains("\"seed\""), "the hint reaches for the pack")
	_finished += 1


func _value(card: int) -> int:
	var r := card % 13
	return 0 if r > 9 else r + 1


## Is there a group with `card` in it, made of cards on the table, adding to v?
func _in_a_group(card: int, table: Array, v: int) -> bool:
	var need := v - _value(card)
	if _value(card) == 0 or need < 0:
		return false
	var others: Array = table.filter(func(c: int) -> bool: return c != card and _value(c) > 0)
	var reach := {0: true}
	for c in others:
		for sum in reach.keys():
			if sum + _value(c) <= need:
				reach[sum + _value(c)] = true
	return reach.has(need)


## Could one card `u` take this card from the table?
func _can_take(u: int, card: int, table: Array) -> bool:
	if u % 13 > 9:
		return card % 13 == u % 13
	return _in_a_group(card, table, _value(u))


## Could one card `u` take everything: all loose cards and all builds?
func _can_sweep(u: int, table: Array, builds: Array) -> bool:
	if table.is_empty() and builds.is_empty():
		return false
	if u % 13 > 9:
		return builds.is_empty() and table.size() == 1 and table[0] % 13 == u % 13
	var v := _value(u)
	for b in builds:
		if b["value"] != v:
			return false
	var total := 0
	var values: Array = []
	for c in table:
		var x := _value(c)
		if x == 0 or x > v:
			return false
		total += x
		values.append(x)
	if total % v != 0:
		return false
	return _splits(values, v)


func _splits(values: Array, v: int) -> bool:
	if values.is_empty():
		return true
	var rest := values.duplicate()
	var first: int = rest.pop_back()
	# Every way of filling the first group from the rest.
	for mask in (1 << rest.size()):
		var sum := first
		var left: Array = []
		for i in rest.size():
			if mask & (1 << i):
				sum += rest[i]
			else:
				left.append(rest[i])
		if sum == v and _splits(left, v):
			return true
	return false


func _pile_after(action: Dictionary, builds: Array) -> Array:
	var out: Array = [action["card"]]
	out.append_array(action["loose"])
	for id in action["builds"]:
		for b in builds:
			if b["id"] == id:
				out.append_array(b["cards"])
	return out


## "" when the reason is true of the position, else what is wrong with it.
func _truth(s: Dictionary, view: Dictionary, hint: Dictionary) -> String:
	var action: Dictionary = hint["action"]
	var reason: String = hint["reason"]
	var cards: Array = hint["cards"]
	var seat: int = s["turn"]
	var legal: Array = Rules.legal_actions(s)
	if Rules.check(s, action) != "":
		return "the move is not legal"
	if cards.is_empty():
		return "no cards named"
	for c in cards:
		if typeof(c) != TYPE_INT or c < 0 or c > 51:
			return "a card that is none"
	var after: Dictionary = Rules.apply(s, action)["state"]
	if reason == "only_move":
		return "" if legal.size() == 1 else "there are %d moves" % legal.size()
	if legal.size() == 1:
		return "one move only, reason %s" % reason
	var kind: String = action["type"]
	if reason in ["sweep", "big_casino", "little_casino", "aces", "spades", "most_cards", "take"]:
		if kind != "capture":
			return "not a capture"
		var pile := _pile_after(action, s["builds"])
		for c in cards:
			if not pile.has(c):
				return "card %d does not go to the pile" % c
		match reason:
			"sweep":
				var empties: bool = action["loose"].size() == s["table"].size() and action["builds"].size() == s["builds"].size()
				return "" if empties and s["options"]["sweeps"] else "not a counted sweep"
			"big_casino":
				return "" if cards == [22] else "no 10 of diamonds"
			"little_casino":
				return "" if cards == [40] else "no 2 of spades"
			"aces":
				return "" if cards.all(func(c: int) -> bool: return c % 13 == 0) else "not aces"
			"spades":
				return "" if cards.all(func(c: int) -> bool: return c / 13 == 3) else "not spades"
			"most_cards":
				for a in legal:
					if a["type"] == "capture" and _pile_after(a, s["builds"]).size() > pile.size():
						return "another capture takes more cards"
				return ""
		return ""
	if reason == "build_for_later":
		if kind != "build":
			return "not a build"
		for b in after["builds"]:
			if b["owner"] == seat and b["value"] == action["value"]:
				var held: bool = after["hands"][seat].any(func(c: int) -> bool: return _value(c) == b["value"])
				var named: bool = cards.all(func(c: int) -> bool: return b["cards"].has(c))
				return "" if held and named else "no card to take it, or wrong cards"
		return "the build is not there"
	if kind != "trail":
		return "not a trail"
	if cards != [action["card"]]:
		return "the card laid down is not named"
	if reason == "lay_down":
		return ""
	# safe_trail: it scores nothing by itself, and it gives the other side nothing new that scores.
	var card: int = action["card"]
	if SCORING.has(card) or card / 13 == 3:
		return "the card scores"
	var table: Array = s["table"]
	var bigger: Array = table.duplicate()
	bigger.append(card)
	for u in view["unseen"]:
		# Whether or not sweeps count: the screen says the card opens no new sweep.
		if _can_sweep(u, bigger, s["builds"]):
			return "card %d could sweep" % u
		for p in bigger:
			if (SCORING.has(p) or p / 13 == 3) and _can_take(u, p, bigger) and not _can_take(u, p, table):
				return "card %d can now take %d" % [u, p]
	return ""


func _test_named() -> void:
	var s: Dictionary = Rules.new_hand(1, 1, {})
	s["hands"] = [[9, 14], [25, 38]]
	s["table"] = [22]
	var h: Dictionary = Hint.for_view(SeatView.of(s, 0))
	_check(h["reason"] == "sweep" and h["action"]["card"] == 9, "sweeping the 10 of diamonds: %s" % str(h))
	s["options"]["sweeps"] = false
	h = Hint.for_view(SeatView.of(s, 0))
	_check(h["reason"] == "big_casino" and h["cards"] == [22], "with sweeps off it is the 10 of diamonds: %s" % str(h))
	s["hands"] = [[12], [25]]
	s["table"] = [1]
	h = Hint.for_view(SeatView.of(s, 0))
	_check(h["reason"] == "only_move" and h["action"] == {"type": "trail", "card": 12} and h["cards"] == [12], "one move: %s" % str(h))
	s["over"] = true
	_check(Hint.for_view(SeatView.of(s, 0))["action"] == {}, "no hint after the end")
	_finished += 1


func _test_positions() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	var n := 0
	var done := 0
	var wrong := 0
	while done < POSITIONS:
		n += 1
		var s: Dictionary = Rules.new_hand(n * 31 + 7, n % 2, {"sweeps": n % 5 != 0})
		while not s["over"] and done < POSITIONS:
			var view: Dictionary = SeatView.of(s, s["turn"])
			var hint: Dictionary = Hint.for_view(view)
			done += 1
			var problem := "unknown reason %s" % hint["reason"]
			if KEYS.has(hint["reason"]):
				problem = _truth(s, view, hint)
				_seen[hint["reason"]] = _seen.get(hint["reason"], 0) + 1
			if problem != "":
				wrong += 1
				if wrong <= 10:
					_fail("%s, but %s (hand %s table %s builds %s action %s)" % [hint["reason"], problem, str(view["hand"]), str(view["table"]), str(view["builds"]), str(hint["action"])])
			if done % 97 == 0:
				_check(Hint.for_view(view) == hint, "the hint changes when asked again")
			# Play on with the hint or with any move, so that the positions are varied.
			var actions: Array = Rules.legal_actions(s)
			var move: Dictionary = hint["action"] if rng.randf() < 0.5 else actions[rng.randi() % actions.size()]
			s = Rules.apply(s, move)["state"]
	_check(wrong == 0, "%d of %d hints gave a reason that is not true" % [wrong, done])
	var summary := PackedStringArray()
	for key in KEYS:
		summary.append("%s %d" % [key, _seen.get(key, 0)])
		_check(_seen.get(key, 0) >= 5, "reason %s came up %d times" % [key, _seen.get(key, 0)])
	print("  %d positions: %s" % [done, ", ".join(summary)])
	_finished += 1
