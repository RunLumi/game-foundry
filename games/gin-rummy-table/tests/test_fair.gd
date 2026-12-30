extends SceneTree
## Is the deal fair, and does the computer keep to what it can see?
##   1. over 6,000 deals both seats get the same starting deadwood on average;
##   2. at every level a choice stays the same when your hidden cards and the stock are changed;
##   3. the same deal from the other chair holds the same cards, changed over;
##   4. "took" lists only cards that were taken in sight and are still held, also from a bad save.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const DEALS := 6000
const HANDS := 40
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	_even()
	_blind()
	_swapped()
	_took()
	print("test_fair: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _even() -> void:
	var sum := 0.0
	var sq := 0.0
	for n in range(1, DEALS + 1):
		var st := R.deal(n)
		var d: int = R.deadwood(st["hands"][0]) - R.deadwood(st["hands"][1])
		sum += d
		sq += d * d
	var mean := sum / DEALS
	var se := sqrt((sq / DEALS - mean * mean) / DEALS)
	print("starting deadwood, you minus computer: %.2f (standard error %.2f)" % [mean, se])
	expect(absf(mean) <= 3.0 * se, "neither seat is dealt better cards (%.2f, se %.2f)" % [mean, se])


## The state with everything the computer cannot see dealt anew: your cards that it did not see
## you take, and the stock.
func _reshuffled(st: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var n := R.copy(st)
	var seen: Array = R.took_by(n, 0)
	var pool: Array = (n["stock"] as Array).duplicate()
	for c in n["hands"][0]:
		if not c in seen:
			pool.append(c)
	for i in range(pool.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = pool[i]
		pool[i] = pool[j]
		pool[j] = t
	var need: int = (n["hands"][0] as Array).size() - seen.size()
	n["hands"][0] = seen.duplicate() + pool.slice(0, need)
	n["stock"] = pool.slice(need)
	return n


func _blind() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var compared := 0
	for level in AI.LEVELS:
		for n in range(1, HANDS + 1):
			var st := R.deal(n)
			while st["phase"] != "over":
				var who: int = st["turn"]
				if who == 1:
					var other := _reshuffled(st, rng)
					expect(R.valid(other), "the changed table is a legal one")
					expect(AI.draw_choice(st, level) == AI.draw_choice(other, level), "level %d hand %d: the pile it draws from does not depend on hidden cards" % [level, n])
					compared += 1
				st = R.draw(st, who, AI.draw_choice(st, level))
				var pick := AI.discard_choice(st, level)
				if who == 1:
					expect(AI.discard_choice(_reshuffled(st, rng), level) == pick, "level %d hand %d: the discard or knock does not depend on hidden cards" % [level, n])
				st = R.knock(st, who, pick["card"]) if pick["knock"] else R.discard(st, who, pick["card"])
	expect(compared > 500, "enough turns were compared (%d)" % compared)


func _swapped() -> void:
	for n in range(1, 60):
		var a := R.deal(n)
		var b := R.swapped(n)
		expect(a["hands"][0] == b["hands"][1] and a["hands"][1] == b["hands"][0], "deal %d: the hands are changed over" % n)
		expect(a["stock"] == b["stock"] and a["discard"] == b["discard"], "deal %d: stock and pile are the same" % n)
		expect(int(a["turn"]) == 1 - int(b["turn"]) and R.valid(b), "deal %d: the other side begins" % n)


func _took() -> void:
	var st := R.deal(1)
	var top: int = st["discard"].back()
	st = R.draw(st, 0, "discard")
	expect(R.took_by(st, 0) == [top], "a card taken from the pile is remembered")
	expect(R.took_by(R.deal(1), 0) == [], "nothing is remembered at the start")
	var other: int = (st["hands"][0] as Array).filter(func(c: int) -> bool: return c != top)[0]
	st = R.discard(st, 0, other)
	expect(R.took_by(st, 0) == [top], "it is still held after another discard")
	var drawn := R.draw(st, 1, "stock")
	expect(R.took_by(drawn, 1) == [], "a card from the stock is not known")
	var old := R.copy(st)
	old.erase("took")
	expect(R.valid(old) and R.normalised(old)["took"] == [[], []], "a save of 1.0 has no record and loads")
	var bad := R.copy(st)
	bad["took"] = [[99, "x"], [st["hands"][0][0], st["hands"][1][0], st["hands"][1][0]]]
	expect(R.normalised(bad)["took"] == [[], [st["hands"][1][0]]], "a damaged record keeps only cards in that hand, once")
