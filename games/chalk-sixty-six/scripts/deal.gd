extends RefCounted
## The sealed pack. `shuffle` is a pure function from one 64-bit number to an order of the 20 cards,
## `layout` says where each place of that order goes, `report` lists the pack for "Open the pack".
## Nothing in this file, and nothing in Rules.new_hand, reads anything but the seed and who deals.
## (tests/test_deal.gd reads this source and fails if that stops being true.)

const _GOLDEN := -7046029254386353131  # 0x9E3779B97F4A7C15
const _MIX_A := -4658895280553007687   # 0xBF58476D1CE4E5B9
const _MIX_B := -7723592293110705685   # 0x94D049BB133111EB


static func _shr(x: int, n: int) -> int:
	return (x >> n) & ((1 << (64 - n)) - 1)


## SplitMix64 output for the state value z.
static func _mix(z: int) -> int:
	z = (z ^ _shr(z, 30)) * _MIX_A
	z = (z ^ _shr(z, 27)) * _MIX_B
	return z ^ _shr(z, 31)


## The order of the 20 cards for this seed: a Fisher-Yates shuffle of 0..19 driven by SplitMix64,
## each index equally likely (values that would favour low numbers are thrown away).
static func shuffle(seed: int) -> Array:
	var pack: Array = []
	for c in 20:
		pack.append(c)
	var z := seed
	for i in range(19, 0, -1):
		var n := i + 1
		var limit := (4294967296 / n) * n
		var r := limit
		while r >= limit:
			z += _GOLDEN
			r = _shr(_mix(z), 32)
		var j := r % n
		var t: int = pack[i]
		pack[i] = pack[j]
		pack[j] = t
	return pack


## The fingerprint of a sealed pack: the first 8 hex characters of SHA-256 over the text
## "<seed>:<c1>,<c2>,...,<c20>" (the seed in decimal, the 20 card numbers in pack order, ASCII).
## The screens show it before the first card of a hand and again when the pack is opened, with
## the seed; anybody can then recompute both the order (shuffle) and these 8 characters.
static func fingerprint(seed: int, pack: Array) -> String:
	var parts: PackedStringArray = []
	for c: int in pack:
		parts.append(str(c))
	return ("%d:%s" % [seed, ",".join(parts)]).sha256_text().left(8)


## The only function here that is not pure: 64 bits from the operating system's random source.
static func os_seed() -> int:
	var bytes := Crypto.new().generate_random_bytes(8)
	return bytes.decode_s64(0)


## Places 1-3 go to the non-dealer, 4-6 to the dealer, 7 is turned up as trump, 8-9 to the
## non-dealer, 10-11 to the dealer, 12-20 are the talon in the order they will be drawn.
static func layout(pack: Array, dealer: int) -> Dictionary:
	var hands: Array = [[], []]
	var forehand := 1 - dealer
	for i in [0, 1, 2, 7, 8]:
		hands[forehand].append(pack[i])
	for i in [3, 4, 5, 9, 10]:
		hands[dealer].append(pack[i])
	return {"hands": hands, "trump_card": pack[6], "talon": pack.slice(11, 20)}


## "Open the pack": the 20 places in order, with the card and where it went.
## Place 7 (the trump card) also has "exchanged": bool and, if it was exchanged, "jack_taken_by":
## who drew the jack that lay there instead (-1 nobody).
static func report(state: Dictionary) -> Array:
	var pack: Array = state["pack"]
	var dealer: int = state["dealer"]
	var forehand := 1 - dealer
	var draws: Array = state["draws"]
	var out: Array = []
	for i in 20:
		var e := {"pos": i + 1, "card": pack[i], "dest": "talon", "seat": -1, "how": "stayed"}
		if i < 3 or i == 7 or i == 8:
			e["dest"] = "first3" if i < 3 else "next2"
			e["seat"] = forehand
			e["how"] = "deal"
		elif i < 6 or i == 9 or i == 10:
			e["dest"] = "first3" if i < 6 else "next2"
			e["seat"] = dealer
			e["how"] = "deal"
		elif i == 6:
			e["dest"] = "trump"
			var swapped: bool = int(state["exchanged_by"]) >= 0
			e["exchanged"] = swapped
			if swapped:
				e["seat"] = state["exchanged_by"]
				e["how"] = "exchange"
				e["jack_taken_by"] = state["trump_taken_by"]
			elif int(state["trump_taken_by"]) >= 0:
				e["seat"] = state["trump_taken_by"]
				e["how"] = "last"
		elif i - 11 < draws.size():
			e["seat"] = draws[i - 11]
			e["how"] = "draw"
		out.append(e)
	return out
