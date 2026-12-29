extends SceneTree
## The three levels are really three strengths. Every deal is played twice, once from each chair,
## so the cards cancel out. Deterministic: the same deals give the same numbers.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
var strong := AI.STEADY
var weak := AI.GENTLE
var deals := 400
var least := 3.0  # points a hand
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var sum := 0.0
	var sq := 0.0
	var wins := [0, 0]
	for n in range(5001, 5001 + deals):
		var both := 0.0
		for start in [R.deal(n), R.swapped(n)]:
			var res := _play(start, [strong, weak])
			var w: int = res["winner"]
			if w >= 0:
				wins[w] += 1
				both += float(res["points"]) * (1.0 if w == 0 else -1.0)
		sum += both / 2.0
		sq += both * both / 4.0
	var mean := sum / deals
	var se := sqrt((sq / deals - mean * mean) / deals)
	print("level %d against %d: %+.2f points a hand (standard error %.2f), %d hands won and %d lost" % [strong, weak, mean, se, wins[0], wins[1]])
	expect(mean >= least and mean >= 2.0 * se, "level %d beats level %d by at least %.1f points a hand (%.2f)" % [strong, weak, least, mean])
	print("test_levels: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _play(st: Dictionary, levels: Array) -> Dictionary:
	var turns := [0, 0]
	while st["phase"] != "over":
		var who: int = st["turn"]
		turns[who] += 1
		st = R.draw(st, who, AI.draw_choice(st, levels[who]))
		var pick := AI.discard_choice(st, levels[who])
		if pick["knock"]:
			var left: int = (st["stock"] as Array).size()
			st = R.knock(st, who, pick["card"])
			if levels[who] == AI.GENTLE and left > AI.GENTLE_WAIT:
				expect(st["result"]["kind"] == "gin", "Gentle does not knock early (%d cards left)" % left)
		else:
			st = R.discard(st, who, pick["card"])
	return st["result"]
