## The sealed pack. A hand's order of cards comes from one 64-bit number and nothing else: the
## number is drawn from the operating system's random source, and shuffle() is a pure function of it.
## See the "## API" block in rules.gd.
class_name Deal
extends RefCounted


static func new_seed() -> int:
	var bytes := Crypto.new().generate_random_bytes(8)
	# 63 bits, so that the number reads the same everywhere it is written down.
	return bytes.decode_s64(0) & 0x7FFFFFFFFFFFFFFF


## Fisher-Yates. The random words are SHA-256 of "<seed>:<counter>", read four bytes at a time; a
## word that would favour some positions is thrown away (rejection sampling).
static func shuffle(hand_seed: int) -> Array:
	var pack: Array = range(52)
	var block := PackedByteArray()
	var used := 0
	var counter := 0
	for i in range(51, 0, -1):
		var bound := i + 1
		var limit := (0x100000000 / bound) * bound
		var word := limit
		while word >= limit:
			if used >= block.size():
				block = ("%d:%d" % [hand_seed, counter]).sha256_buffer()
				counter += 1
				used = 0
			word = (block[used] << 24) | (block[used + 1] << 16) | (block[used + 2] << 8) | block[used + 3]
			used += 4
		var j := word % bound
		var held = pack[i]
		pack[i] = pack[j]
		pack[j] = held
	return pack


static func fingerprint(hand_seed: int, pack: Array) -> String:
	var cards := PackedStringArray()
	for c in pack:
		cards.append(str(int(c)))
	return ("%d:%s" % [hand_seed, ",".join(cards)]).sha256_text().substr(0, 8)


## Where each card of the pack goes: 2 to the non-dealer, 2 face up to the table, 2 to the dealer,
## twice over; then five deals of 2, 2, 2, 2 with none to the table.
static func plan(dealer: int) -> Array:
	var other := 1 - dealer
	var out: Array = []
	for deal_no in range(1, 7):
		var round_of: Array = [other, -1, dealer] if deal_no == 1 else [other, dealer]
		for _half in 2:
			for to in round_of:
				for _card in 2:
					out.append({"deal": deal_no, "to": to})
	return out
