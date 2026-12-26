extends RefCounted
## Pure Mexican Train rules for two to four players on one hub: the double-nine set, a seeded
## deal, every train, open and closed trains, doubles that must be covered, scoring and save
## validation. No scene code lives here. Tiles are ids 0..54 in (low, high) order.
##
## House rules, as in the README: one tile a turn on your own train, the Mexican Train or any
## open train; a double must be covered at once, by you or by whoever can; with nothing to play
## you draw one tile, and if that does not fit either you pass and your train opens; playing on
## your own train closes it. A double whose number is all on the table needs no cover.

const TILES := 55
const TOP := 9
const DEALS := {2: 12, 3: 11, 4: 10}
const LENGTHS := [5, 10]


static func low(t: int) -> int:
	var lo := 0
	while t >= TOP + 1 - lo:
		t -= TOP + 1 - lo
		lo += 1
	return lo


static func high(t: int) -> int:
	var lo := 0
	while t >= TOP + 1 - lo:
		t -= TOP + 1 - lo
		lo += 1
	return lo + t


static func tile_id(a: int, b: int) -> int:
	var lo := mini(a, b)
	return lo * (TOP + 1) - lo * (lo - 1) / 2 + maxi(a, b) - lo


static func pips(t: int) -> int:
	return low(t) + high(t)


static func is_double(t: int) -> bool:
	return low(t) == high(t)


static func has(t: int, n: int) -> bool:
	return low(t) == n or high(t) == n


## The other number of tile t, seen from number n.
static func other(t: int, n: int) -> int:
	return high(t) if low(t) == n else low(t)


static func name_of(t: int) -> String:
	return "%d-%d" % [high(t), low(t)]


static func hand_pips(hand: Array) -> int:
	return hand.reduce(func(sum: int, t: int) -> int: return sum + pips(t), 0)


# ── deal ────────────────────────────────────────────────────────────────────
## Round 1 is played on the double nine, round 2 on the double eight, and so on. The same seed,
## round and number of players always deal the same. Players lead in turn, you first.
static func deal(seed_no: int, round_no: int, players: int) -> Dictionary:
	var n := clampi(players, 2, 4)
	var hub := TOP - posmod(round_no - 1, TOP + 1)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_no * 7919 + round_no * 104729 + n * 31
	var deck: Array = range(TILES)
	deck.erase(tile_id(hub, hub))
	for i in range(deck.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: int = deck[i]
		deck[i] = deck[j]
		deck[j] = tmp
	var size: int = DEALS[n]
	var hands: Array = []
	for i in n:
		hands.append(deck.slice(i * size, (i + 1) * size))
	return {"players": n, "seed": seed_no, "round": round_no, "hub": hub, "hands": hands,
		"boneyard": deck.slice(n * size), "trains": range(n + 1).map(func(_i: int) -> Array: return []),
		"open": range(n).map(func(_i: int) -> bool: return false), "turn": posmod(round_no - 1, n),
		"must": -1, "drew": false, "passes": 0, "phase": "play", "result": {}}


static func copy(st: Dictionary) -> Dictionary:
	return st.duplicate(true)


static func key(st: Dictionary) -> String:
	return JSON.stringify([st["hands"], st["boneyard"], st["trains"], st["open"], st["turn"], st["must"], st["drew"], st["passes"], st["phase"]])


# ── the trains ──────────────────────────────────────────────────────────────
## Train i belongs to player i; the last one is the Mexican Train.
static func mexican(st: Dictionary) -> int:
	return int(st["players"])


## The number the next tile of a train must match.
static func end_of(st: Dictionary, train: int) -> int:
	var run: Array = st["trains"][train]
	return int(st["hub"]) if run.is_empty() else int(run[run.size() - 1]["b"])


## May this player lay a tile on this train now?
static func may_use(st: Dictionary, who: int, train: int) -> bool:
	if int(st["must"]) >= 0:
		return train == int(st["must"])
	return train == who or train == mexican(st) or bool(st["open"][train])


static func trains_for(st: Dictionary, who: int, t: int) -> Array:
	return range(int(st["players"]) + 1).filter(func(i: int) -> bool:
		return may_use(st, who, i) and has(t, end_of(st, i)))


## Every legal play: [{"tile", "train"}], tiles in id order.
static func legal_plays(st: Dictionary, who: int) -> Array:
	var out: Array = []
	if st["phase"] != "play" or int(st["turn"]) != who:
		return out
	var hand: Array = (st["hands"][who] as Array).duplicate()
	hand.sort()
	for t in hand:
		for i in trains_for(st, who, t):
			out.append({"tile": t, "train": i})
	return out


static func can_draw(st: Dictionary, who: int) -> bool:
	return st["phase"] == "play" and int(st["turn"]) == who and not st["drew"] \
		and not (st["boneyard"] as Array).is_empty() and legal_plays(st, who).is_empty()


static func can_pass(st: Dictionary, who: int) -> bool:
	return st["phase"] == "play" and int(st["turn"]) == who and legal_plays(st, who).is_empty() and not can_draw(st, who)


## Is there a tile with number n that is not on the table yet?
static func number_left(st: Dictionary, n: int) -> bool:
	for pile in (st["hands"] as Array) + [st["boneyard"]]:
		for t in pile:
			if has(int(t), n):
				return true
	return false


## Lays tile t on a train. An illegal play returns the state unchanged.
static func play(st: Dictionary, who: int, t: int, train: int) -> Dictionary:
	var out := copy(st)
	if st["phase"] != "play" or int(st["turn"]) != who or not t in st["hands"][who] \
			or train < 0 or train > mexican(st) or not train in trains_for(st, who, t):
		return out
	var from := end_of(st, train)
	(out["trains"][train] as Array).append({"t": t, "a": from, "b": other(t, from)})
	(out["hands"][who] as Array).erase(t)
	out["passes"] = 0
	out["drew"] = false
	out["must"] = -1
	if train == who:
		out["open"][who] = false
	if (out["hands"][who] as Array).is_empty():
		return _over(out, "out", who)
	if is_double(t) and number_left(out, low(t)):
		out["must"] = train  # the same player goes on, to cover it
		return out
	out["turn"] = (who + 1) % int(st["players"])
	return out


static func draw(st: Dictionary, who: int) -> Dictionary:
	var out := copy(st)
	if not can_draw(st, who):
		return out
	(out["hands"][who] as Array).append((out["boneyard"] as Array).pop_back())
	out["drew"] = true
	return out


## Passing opens your own train to everyone until you play on it again.
static func pass_turn(st: Dictionary, who: int) -> Dictionary:
	var out := copy(st)
	if not can_pass(st, who):
		return out
	out["open"][who] = true
	out["drew"] = false
	out["passes"] = int(st["passes"]) + 1
	out["turn"] = (who + 1) % int(st["players"])
	if (out["boneyard"] as Array).is_empty() and not _anyone_can_play(out):
		return _over(out, "block", -1)
	return out


## With an empty boneyard: does any player hold a tile that fits a train they may use? A pass
## opens a train, so somebody who passed before may be able to play again.
static func _anyone_can_play(st: Dictionary) -> bool:
	for who in int(st["players"]):
		var turn := st.duplicate()
		turn["turn"] = who
		if not legal_plays(turn, who).is_empty():
			return true
	return false


static func _over(st: Dictionary, kind: String, who: int) -> Dictionary:
	st["phase"] = "over"
	var left: Array = st["hands"].map(func(h: Array) -> int: return hand_pips(h))
	if who < 0 and left.count(left.min()) == 1:
		who = left.find(left.min())
	st["result"] = {"kind": kind, "winner": who, "pips": left}
	return st


# ── the game ────────────────────────────────────────────────────────────────
## Pips left are bad: totals grow and the lowest total after the last round wins.
static func add_totals(totals: Array, result: Dictionary) -> Array:
	return range(totals.size()).map(func(i: int) -> int: return int(totals[i]) + int(result["pips"][i]))


## Everyone with the lowest total (more than one: a shared win).
static func leaders(totals: Array) -> Array:
	return range(totals.size()).filter(func(i: int) -> bool: return totals[i] == totals.min())


# ── save validation ─────────────────────────────────────────────────────────
static func _whole(v: Variant, lo: int, hi: int) -> bool:
	return (v is int or v is float) and not is_nan(float(v)) and not is_inf(float(v)) \
		and float(v) == floorf(float(v)) and float(v) >= lo and float(v) <= hi


static func valid(st: Variant) -> bool:
	if not st is Dictionary:
		return false
	for k in ["seed", "round", "hub", "turn", "must", "passes", "players"]:
		if not _whole(st.get(k), -1, 1 << 40):
			return false
	var n := int(st["players"])
	if n < 2 or n > 4 or int(st["round"]) < 1 or int(st["hub"]) < 0 or int(st["hub"]) > TOP \
			or int(st["turn"]) < 0 or int(st["turn"]) >= n or int(st["must"]) > n \
			or not st.get("drew") is bool or not st.get("phase") in ["play", "over"]:
		return false
	for k in [["hands", n], ["trains", n + 1], ["open", n]]:
		if not st.get(k[0]) is Array or (st[k[0]] as Array).size() != k[1]:
			return false
	if not st.get("boneyard") is Array or not (st["open"] as Array).all(func(o: Variant) -> bool: return o is bool):
		return false
	var hub := int(st["hub"])
	var seen := {tile_id(hub, hub): true}
	for pile in (st["hands"] as Array) + [st["boneyard"]]:
		if not pile is Array:
			return false
		for t in pile:
			if not _whole(t, 0, TILES - 1) or seen.has(int(t)):
				return false
			seen[int(t)] = true
	for run in st["trains"]:
		if not run is Array:
			return false
		var at := hub
		for link in run:
			if not link is Dictionary or not _whole(link.get("t"), 0, TILES - 1) or seen.has(int(link["t"])) \
					or not _whole(link.get("a"), at, at) or not has(int(link["t"]), at) \
					or not _whole(link.get("b"), 0, TOP) or int(link["b"]) != other(int(link["t"]), at):
				return false
			seen[int(link["t"])] = true
			at = int(link["b"])
	if seen.size() != TILES:
		return false
	if int(st["must"]) >= 0 and st["phase"] == "play":
		var run: Array = st["trains"][int(st["must"])]
		if run.is_empty() or not is_double(int(run[run.size() - 1]["t"])):
			return false
	if st["phase"] == "over":
		var r: Variant = st.get("result")
		return r is Dictionary and r.get("kind") in ["out", "block"] and _whole(r.get("winner"), -1, n - 1) \
			and r.get("pips") is Array and (r["pips"] as Array).size() == n \
			and (r["pips"] as Array).all(func(p: Variant) -> bool: return _whole(p, 0, 1000))
	return true


## A clean copy of a saved state with whole numbers. Call only after valid() is true.
static func normalised(st: Dictionary) -> Dictionary:
	var ints := func(a: Array) -> Array: return a.map(func(x: Variant) -> int: return int(x))
	var res: Dictionary = {}
	if st["phase"] == "over":
		res = {"kind": str(st["result"]["kind"]), "winner": int(st["result"]["winner"]), "pips": ints.call(st["result"]["pips"])}
		if st["result"].get("counted") == true:
			res["counted"] = true
	return {"players": int(st["players"]), "seed": int(st["seed"]), "round": int(st["round"]), "hub": int(st["hub"]),
		"hands": (st["hands"] as Array).map(ints), "boneyard": ints.call(st["boneyard"]),
		"trains": (st["trains"] as Array).map(func(run: Array) -> Array: return run.map(func(k: Dictionary) -> Dictionary:
			return {"t": int(k["t"]), "a": int(k["a"]), "b": int(k["b"])})),
		"open": (st["open"] as Array).duplicate(), "turn": int(st["turn"]), "must": int(st["must"]), "drew": st["drew"],
		"passes": int(st["passes"]), "phase": str(st["phase"]), "result": res}
