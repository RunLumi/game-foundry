extends RefCounted
## Pure Dominoes rules: the double-six set, a seeded deal, Draw and Block play, the
## chain with two open ends, scoring and save validation. No scene code lives here.
## Tiles are ids 0..27 in (low, high) order: 0 = 0-0, 1 = 0-1 ... 27 = 6-6.

const HAND := 7
const TARGET := 100
## All Fives (Muggins with a spinner) is played to 150, because points also fall during a round.
const TARGET_FIVES := 150
const MODES := ["draw", "block", "fives"]
const _PAIRS := [[0, 0], [0, 1], [0, 2], [0, 3], [0, 4], [0, 5], [0, 6], [1, 1], [1, 2], [1, 3], [1, 4], [1, 5], [1, 6], [2, 2], [2, 3], [2, 4], [2, 5], [2, 6], [3, 3], [3, 4], [3, 5], [3, 6], [4, 4], [4, 5], [4, 6], [5, 5], [5, 6], [6, 6]]
const WORDS := ["blank", "one", "two", "three", "four", "five", "six"]


static func low(t: int) -> int:
	return _PAIRS[t][0]


static func high(t: int) -> int:
	return _PAIRS[t][1]


static func pips(t: int) -> int:
	return low(t) + high(t)


static func is_double(t: int) -> bool:
	return low(t) == high(t)


static func has_number(t: int, n: int) -> bool:
	return low(t) == n or high(t) == n


static func tile_id(a: int, b: int) -> int:
	var lo := mini(a, b)
	var hi := maxi(a, b)
	for t in 28:
		if _PAIRS[t][0] == lo and _PAIRS[t][1] == hi:
			return t
	return -1


## "6-4" (the larger number first).
static func name_of(t: int) -> String:
	return "%d-%d" % [high(t), low(t)]


## Spoken name for screen readers: "six-four", "double five".
static func spoken(t: int) -> String:
	if is_double(t):
		return String(TranslationServer.translate("double %s")) % TranslationServer.translate(WORDS[low(t)])
	return "%s-%s" % [TranslationServer.translate(WORDS[high(t)]), TranslationServer.translate(WORDS[low(t)])]


static func hand_pips(hand: Array) -> int:
	var n := 0
	for t in hand:
		n += pips(int(t))
	return n


# ── deal ────────────────────────────────────────────────────────────────────
## A seeded round: 7 tiles each, the rest is the boneyard. Odd rounds you lead,
## even rounds the computer leads. The same number and mode always deal the same.
static func deal(number: int, mode: String = "draw") -> Dictionary:
	var rng := RandomNumberGenerator.new()
	# All Fives has its own deals: knowing round 1 of Draw must not give away the other hand.
	rng.seed = number * 7919 + 104729 + (611953 if mode == "fives" else 0)
	var deck: Array = range(28)
	for i in range(deck.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Variant = deck[i]
		deck[i] = deck[j]
		deck[j] = tmp
	return {
		"mode": mode if mode in MODES else "draw", "number": number,
		"hands": [deck.slice(0, HAND), deck.slice(HAND, HAND * 2)],
		"boneyard": deck.slice(HAND * 2),
		"chain": [], "turn": 0 if number % 2 == 1 else 1, "phase": "play", "passes": 0, "result": {},
		"arms": {"u": [], "d": []}, "spin": -1, "pts": [0, 0],
	}


static func target(mode: String) -> int:
	return TARGET_FIVES if mode == "fives" else TARGET


static func copy(st: Dictionary) -> Dictionary:
	return {
		"mode": st["mode"], "number": st["number"],
		"hands": [(st["hands"][0] as Array).duplicate(), (st["hands"][1] as Array).duplicate()],
		"boneyard": (st["boneyard"] as Array).duplicate(),
		"chain": (st["chain"] as Array).duplicate(true),
		"turn": st["turn"], "phase": st["phase"], "passes": st["passes"],
		"result": (st["result"] as Dictionary).duplicate(true),
		"arms": arms(st).duplicate(true), "spin": spinner(st), "pts": pts(st),
	}


static func key(st: Dictionary) -> String:
	return JSON.stringify([st["mode"], st["hands"], st["boneyard"], st["chain"], st["turn"], st["phase"], st["passes"], arms(st), spinner(st), pts(st)])


## Points made during this round, before the round is over (All Fives only; else [0, 0]).
static func pts(st: Dictionary) -> Array:
	var p: Array = st.get("pts", [0, 0])
	return [int(p[0]), int(p[1])]


## All Fives: the first double played, or -1. Its two free sides are the arms "u" and "d".
static func spinner(st: Dictionary) -> int:
	return int(st.get("spin", -1))


static func arms(st: Dictionary) -> Dictionary:
	return st.get("arms", {"u": [], "d": []})


# ── the chain ───────────────────────────────────────────────────────────────
## The open numbers: {"l": value or -1, "r": value or -1} (-1 while the chain is empty).
static func ends(st: Dictionary) -> Dictionary:
	var ch: Array = st["chain"]
	if ch.is_empty():
		return {"l": -1, "r": -1}
	return {"l": int(ch[0]["l"]), "r": int(ch[ch.size() - 1]["r"])}


## True once a tile lies on both long sides of the spinner: then its ends open too.
static func arms_open(st: Dictionary) -> bool:
	var sp := spinner(st)
	var ch: Array = st["chain"]
	return sp >= 0 and ch.size() >= 3 and int(ch[0]["t"]) != sp and int(ch[ch.size() - 1]["t"]) != sp


## Every open number by end: "l" and "r", and in All Fives also "u" and "d" once they open.
static func open_ends(st: Dictionary) -> Dictionary:
	var e := ends(st)
	if arms_open(st):
		for side in ["u", "d"]:
			var arm: Array = arms(st)[side]
			e[side] = low(spinner(st)) if arm.is_empty() else int(arm[arm.size() - 1]["r"])
	return e


## What one end adds to the count: a double at the end counts both halves, an arm of the
## spinner nothing until a tile lies on it.
static func end_count(st: Dictionary, end: String) -> int:
	var link: Dictionary
	if end in ["u", "d"]:
		var arm: Array = arms(st)[end]
		if arm.is_empty():
			return 0
		link = arm[arm.size() - 1]
	else:
		var ch: Array = st["chain"]
		link = ch[0] if end == "l" else ch[ch.size() - 1]
	return pips(int(link["t"])) if is_double(int(link["t"])) else int(link["l"] if end == "l" else link["r"])


## What the open ends add up to. A single tile counts all its pips.
static func count(st: Dictionary) -> int:
	var ch: Array = st["chain"]
	if ch.is_empty():
		return 0
	if ch.size() == 1:
		return pips(int(ch[0]["t"]))
	var n := 0
	for end in open_ends(st):
		n += end_count(st, end)
	return n


## The points a count gives: the count itself when it is a multiple of five.
static func fives(n: int) -> int:
	return n if n > 0 and n % 5 == 0 else 0


## The points tile t would score on `end`, before it is played (0 outside All Fives).
static func gain(st: Dictionary, who: int, t: int, end: String) -> int:
	if st["mode"] != "fives":
		return 0
	return pts(play(st, who, t, end))[who] - pts(st)[who]


static func round5(n: int) -> int:
	return int(roundf(n / 5.0)) * 5


## Can tile t go on the given end ("l" or "r")? An empty chain takes any tile.
static func fits(st: Dictionary, t: int, end: String) -> bool:
	var e := open_ends(st)
	if e["l"] < 0:
		return true
	if not e.has(end):
		return false
	var v: int = e[end]
	return low(t) == v or high(t) == v


## Where tile t may go: [] , ["r"], ["l"] or ["l", "r"]. When both ends show the same
## number the two places are the same, so only "r" is offered.
static func places(st: Dictionary, t: int) -> Array:
	var e := ends(st)
	if e["l"] < 0:
		return ["r"]
	var out: Array = []
	if st["mode"] == "fives":
		# Two ends with the same number are one choice only when they also count the same.
		var seen := {}
		var open := open_ends(st)
		for end in ["r", "l", "u", "d"]:
			if open.has(end) and fits(st, t, end):
				var k := end_count(st, end)
				if not (seen.has(open[end]) and k in seen[open[end]]):
					seen[open[end]] = seen.get(open[end], []) + [k]
					out.append(end)
		return out
	if fits(st, t, "l") and e["l"] != e["r"]:
		out.append("l")
	if fits(st, t, "r"):
		out.append("r")
	return out


## Every legal play for a player: [{"tile", "end"}], in tile id order.
static func legal_plays(st: Dictionary, who: int) -> Array:
	var out: Array = []
	var hand: Array = (st["hands"][who] as Array).duplicate()
	hand.sort()
	for t in hand:
		for end in places(st, t):
			out.append({"tile": t, "end": end})
	return out


static func playable_tiles(st: Dictionary, who: int) -> Array:
	var out: Array = []
	for p in legal_plays(st, who):
		if not p["tile"] in out:
			out.append(p["tile"])
	return out


static func can_play(st: Dictionary, who: int) -> bool:
	return st["phase"] == "play" and st["turn"] == who and not playable_tiles(st, who).is_empty()


## Draw mode: with no tile to play you draw from the boneyard until one fits.
static func can_draw(st: Dictionary, who: int) -> bool:
	return st["phase"] == "play" and st["turn"] == who and st["mode"] != "block" \
		and not (st["boneyard"] as Array).is_empty() and playable_tiles(st, who).is_empty() \
		and not (st["chain"] as Array).is_empty()


## You pass only with nothing to play and nothing to draw.
static func can_pass(st: Dictionary, who: int) -> bool:
	return st["phase"] == "play" and st["turn"] == who and playable_tiles(st, who).is_empty() \
		and not (st["chain"] as Array).is_empty() and not can_draw(st, who)


## Plays tile t on `end`. Returns a new state; an illegal play returns the state unchanged.
static func play(st: Dictionary, who: int, t: int, end: String) -> Dictionary:
	var out := copy(st)
	if st["phase"] != "play" or st["turn"] != who or not t in st["hands"][who] or not end in places(st, t):
		return out
	var link := {"t": t, "l": low(t), "r": high(t)}
	var chain: Array = out["chain"]
	if not chain.is_empty():
		var v: int = open_ends(st)[end]
		var other := high(t) if low(t) == v else low(t)
		link = {"t": t, "l": other, "r": v} if end == "l" else {"t": t, "l": v, "r": other}
	if end in ["u", "d"]:
		(out["arms"][end] as Array).append(link)
	elif end == "l" and not chain.is_empty():
		chain.push_front(link)
	else:
		chain.append(link)
	if st["mode"] == "fives":
		if is_double(t) and spinner(st) < 0:
			out["spin"] = t
		out["pts"][who] = int(out["pts"][who]) + fives(count(out))
	(out["hands"][who] as Array).erase(t)
	out["passes"] = 0
	if (out["hands"][who] as Array).is_empty():
		out["phase"] = "over"
		out["result"] = _domino_result(out, who)
	else:
		out["turn"] = 1 - who
	return out


static func draw(st: Dictionary, who: int) -> Dictionary:
	var out := copy(st)
	if not can_draw(st, who):
		return out
	var t: int = (out["boneyard"] as Array).pop_back()
	(out["hands"][who] as Array).append(t)
	return out


static func pass_turn(st: Dictionary, who: int) -> Dictionary:
	var out := copy(st)
	if not can_pass(st, who):
		return out
	out["passes"] = int(out["passes"]) + 1
	out["turn"] = 1 - who
	if int(out["passes"]) >= 2:
		out["phase"] = "over"
		out["result"] = _block_result(out)
	return out


static func _domino_result(st: Dictionary, winner: int) -> Dictionary:
	var p: Array = [hand_pips(st["hands"][0]), hand_pips(st["hands"][1])]
	return {"kind": "domino", "winner": winner, "points": round5(p[1 - winner]) if st["mode"] == "fives" else p[1 - winner], "pips": p}


static func _block_result(st: Dictionary) -> Dictionary:
	var p: Array = [hand_pips(st["hands"][0]), hand_pips(st["hands"][1])]
	if p[0] == p[1]:
		return {"kind": "tie", "winner": -1, "points": 0, "pips": p}
	var w := 0 if p[0] < p[1] else 1
	var diff := absi(p[0] - p[1])
	return {"kind": "block", "winner": w, "points": round5(diff) if st["mode"] == "fives" else diff, "pips": p}


# ── match scoring ───────────────────────────────────────────────────────────
static func add_score(scores: Array, result: Dictionary) -> Array:
	var out := [int(scores[0]), int(scores[1])]
	var w := int(result.get("winner", -1))
	if w >= 0:
		out[w] += int(result.get("points", 0))
	return out


## 0 or 1 once someone reaches the target (the higher total if both did), else -1.
static func match_winner(scores: Array, mode: String = "draw") -> int:
	var a := int(scores[0])
	var b := int(scores[1])
	if a < target(mode) and b < target(mode):
		return -1
	if a == b and mode == "fives":
		return -1  # level on points: one more round
	return 0 if a >= b else 1


# ── save validation ─────────────────────────────────────────────────────────
static func _ints(v: Variant, lo: int, hi: int) -> Variant:
	if not v is Array:
		return null
	var out: Array = []
	for x in v:
		if not (x is int or x is float) or is_nan(float(x)) or is_inf(float(x)):
			return null
		var i := int(x)
		if i < lo or i > hi:
			return null
		out.append(i)
	return out


static func _norm_result(res: Dictionary) -> Dictionary:
	var out := {}
	for k in res:
		var v: Variant = res[k]
		if v is float:
			out[k] = int(v)
		elif v is Array:
			var a: Array = []
			for x in v:
				a.append(int(x) if x is float else x)
			out[k] = a
		else:
			out[k] = v
	return out


## A checked, int-clean copy of a saved state. Call only after valid() is true.
static func normalised(st: Dictionary) -> Dictionary:
	var chain: Array = []
	for link in st["chain"]:
		chain.append({"t": int(link["t"]), "l": int(link["l"]), "r": int(link["r"])})
	var res: Dictionary = st.get("result", {}) if st.get("result") is Dictionary else {}
	return {
		"mode": str(st["mode"]), "number": int(st["number"]),
		"hands": [_ints(st["hands"][0], 0, 27), _ints(st["hands"][1], 0, 27)],
		"boneyard": _ints(st["boneyard"], 0, 27), "chain": chain,
		"turn": int(st["turn"]), "phase": str(st["phase"]), "passes": int(st["passes"]),
		"result": _norm_result(res),
		"arms": {"u": _links(arms(st)["u"]), "d": _links(arms(st)["d"])}, "spin": spinner(st), "pts": pts(st),
	}


static func _links(from: Array) -> Array:
	return from.map(func(k: Dictionary) -> Dictionary: return {"t": int(k["t"]), "l": int(k["l"]), "r": int(k["r"])})


static func valid(st: Variant) -> bool:
	if not st is Dictionary:
		return false
	for k in ["mode", "number", "hands", "boneyard", "chain", "turn", "phase", "passes"]:
		if not st.has(k):
			return false
	if not str(st["mode"]) in MODES or not str(st["phase"]) in ["play", "over"]:
		return false
	for k in ["number", "turn", "passes"]:
		if not (st[k] is int or st[k] is float) or is_nan(float(st[k])) or is_inf(float(st[k])):
			return false
	if int(st["turn"]) < 0 or int(st["turn"]) > 1 or int(st["passes"]) < 0 or int(st["passes"]) > 2:
		return false
	if not st["hands"] is Array or (st["hands"] as Array).size() != 2 or not st["chain"] is Array:
		return false
	var h0: Variant = _ints(st["hands"][0], 0, 27)
	var h1: Variant = _ints(st["hands"][1], 0, 27)
	var yard: Variant = _ints(st["boneyard"], 0, 27)
	if h0 == null or h1 == null or yard == null:
		return false
	var seen := {}
	for group in [h0, h1, yard]:
		for t in group:
			if seen.has(t):
				return false
			seen[t] = true
	if not _run_ok(st["chain"], -1, seen):
		return false
	if str(st["mode"]) == "fives":
		if not _fives_ok(st, seen):
			return false
	elif st.has("arms") and (st["arms"] != {"u": [], "d": []} or not _ints([st.get("spin")], -1, -1) or _ints(st.get("pts"), 0, 0) != [0, 0]):
		return false  # Draw and Block have no spinner and no points during a round
	return seen.size() == 28


## A run of links whose numbers meet; `from` is the number it starts at (-1: any).
static func _run_ok(run: Array, from: int, seen: Dictionary) -> bool:
	var prev := from
	for link in run:
		if not link is Dictionary or not (link.get("t") is int or link.get("t") is float):
			return false
		var lv: Variant = link.get("l")
		var rv: Variant = link.get("r")
		if not (lv is int or lv is float) or not (rv is int or rv is float):
			return false
		var t := int(link["t"])
		var l := int(lv)
		var r := int(rv)
		if t < 0 or t > 27 or seen.has(t) or l < 0 or l > 6 or r < 0 or r > 6:
			return false
		if not ((low(t) == l and high(t) == r) or (low(t) == r and high(t) == l)):
			return false
		if prev >= 0 and prev != l:
			return false
		prev = r
		seen[t] = true
	return true


## The extra parts of an All Fives table: the spinner lies in the chain, the arms start at its
## number, and the points are whole fives.
static func _fives_ok(st: Dictionary, seen: Dictionary) -> bool:
	if not st.get("arms") is Dictionary or not (st.get("spin") is int or st.get("spin") is float):
		return false
	var p: Variant = _ints(st.get("pts"), 0, 2000)
	if p == null or (p as Array).size() != 2 or int(p[0]) % 5 != 0 or int(p[1]) % 5 != 0:
		return false
	var sp := int(st["spin"])
	var doubles: Array = []
	for link in st["chain"]:
		if is_double(int(link["t"])):
			doubles.append(int(link["t"]))
	if (sp < 0) != doubles.is_empty() or (sp >= 0 and not sp in doubles):
		return false
	for side in ["u", "d"]:
		var arm: Variant = st["arms"].get(side)
		if not arm is Array or (not (arm as Array).is_empty() and not arms_open(st)):
			return false
		if not (arm as Array).is_empty() and not _run_ok(arm, low(sp), seen):
			return false
	return true
