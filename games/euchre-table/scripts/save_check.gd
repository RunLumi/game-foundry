extends RefCounted
## Reading a save: every value is checked before it is used. Pure; the host keeps the state.

const R = preload("res://scripts/rules.gd")
const HandLog = preload("res://scripts/hand_log.gd")

const LEDGER_MAX := 40
const LEDGER_RANGE := [0, 4]  # points one side can score in a hand
const PHASES := ["call1", "call2", "discard", "play", "trick"]


static func is_num(v: Variant) -> bool:
	return v is int or v is float


static func flag(v: Variant) -> bool:
	return v is bool and v


static func int_in(v: Variant, lo: int, hi: int) -> Variant:
	if not is_num(v):
		return null
	var f := float(v)
	if f != floorf(f) or f < lo or f > hi:
		return null
	return int(f)


static func int_or(v: Variant, lo: int, hi: int, fallback: int) -> int:
	var n: Variant = int_in(v, lo, hi)
	return int(n) if n != null else fallback


static func card_list(v: Variant, lo: int = 0, hi: int = R.DECK_SIZE - 1) -> Variant:
	if not (v is Array):
		return null
	var out: Array = []
	for x in v:
		var n: Variant = int_in(x, lo, hi)
		if n == null:
			return null
		out.append(n)
	return out


## A saved hand, checked and complete, or {} when anything is in doubt.
static func hand(h: Variant) -> Dictionary:
	if not (h is Dictionary):
		return {}
	var ph: Variant = h.get("phase")
	if not ph in PHASES:
		return {}
	var hv: Variant = h.get("hands")
	if not (hv is Array) or hv.size() != 4:
		return {}
	var new_hands: Array = []
	for x in hv:
		var cl: Variant = card_list(x)
		if cl == null or cl.size() > R.HAND_SIZE + 1:
			return {}
		new_hands.append(cl)
	var kt: Variant = card_list(h.get("kitty"))
	var tr: Variant = card_list(h.get("trick"))
	var ts: Variant = card_list(h.get("trick_seats"), 0, 3)
	var sn: Variant = card_list(h.get("seen"))
	var tv: Variant = card_list(h.get("tricks"), 0, 5)
	var vv: Variant = h.get("voids")
	var u: Variant = int_in(h.get("up"), 0, R.DECK_SIZE - 1)
	var tp: Variant = int_in(h.get("trump"), -1, 3)
	var mk: Variant = int_in(h.get("maker"), -1, 3)
	var al: Variant = int_in(h.get("alone"), -1, 3)
	var ld: Variant = int_in(h.get("leader"), 0, 3)
	var tn: Variant = int_in(h.get("turn"), 0, 3)
	if null in [kt, tr, ts, sn, tv, u, tp, mk, al, ld, tn] or tv.size() != 4 or tr.size() != ts.size():
		return {}
	if not (vv is Array) or vv.size() != 4 or tr.size() > 4:
		return {}
	if (ph == "call1" or ph == "call2") != (int(tp) < 0):
		return {}
	var taken := 0
	for t in tv:
		taken += int(t)
	# Every card is in a hand, the kitty or already played; nothing repeats.
	var all: Dictionary = {}
	var count := 0
	for cl in new_hands + [kt, sn]:
		for c in cl:
			all[c] = true
			count += 1
	if all.size() != R.DECK_SIZE or count != R.DECK_SIZE or taken * R.players_in(int(al)) + tr.size() != sn.size():
		return {}
	var new_voids: Array = []
	for x in vv:
		var vs: Variant = card_list(x, 0, 3)
		if vs == null:
			return {}
		new_voids.append(vs)
	return {"hands": new_hands, "kitty": kt, "up": int(u), "trump": int(tp), "maker": int(mk), "alone": int(al),
		"go_alone": flag(h.get("go_alone")), "tricks": tv, "trick": tr, "trick_seats": ts, "seen": sn,
		"voids": new_voids, "last_trick": last_trick(h.get("last_trick")), "leader": int(ld), "turn": int(tn),
		"phase": str(ph), "practice": flag(h.get("practice")), "log": HandLog.valid(h.get("log"))}


## The last trick is optional: anything malformed loads as "no trick yet" and the hand still resumes.
static func last_trick(v: Variant) -> Dictionary:
	if not (v is Dictionary) or v.is_empty():
		return {}
	var cards: Variant = card_list(v.get("cards"))
	var seats: Variant = card_list(v.get("seats"), 0, 3)
	var winner: Variant = int_in(v.get("winner"), 0, 3)
	if not (cards is Array) or not (seats is Array) or cards.size() != seats.size():
		return {}
	if cards.size() < 1 or cards.size() > 4 or winner == null or not (int(winner) in seats):
		return {}
	return {"cards": cards, "seats": seats, "winner": int(winner)}


## The ledger is optional: a non-array loads as empty and a bad entry is skipped.
static func ledger(v: Variant) -> Array:
	var out: Array = []
	if not (v is Array):
		return out
	for e in v:
		var entry := ledger_entry(e)
		if not entry.is_empty():
			out.append(entry)
	if out.size() > LEDGER_MAX:
		out = out.slice(out.size() - LEDGER_MAX)
	return out


static func ledger_entry(e: Variant) -> Dictionary:
	if not (e is Dictionary):
		return {}
	var hand_no: Variant = int_in(e.get("hand"), 1, 999)
	var trump_v: Variant = int_in(e.get("trump"), 0, 3)
	var team: Variant = int_in(e.get("maker_team"), 0, 1)
	var alone: Variant = e.get("alone")
	var delta: Variant = e.get("delta")
	if hand_no == null or trump_v == null or team == null or not (alone is bool) or not (delta is Array) or delta.size() != 2:
		return {}
	var d0: Variant = int_in(delta[0], LEDGER_RANGE[0], LEDGER_RANGE[1])
	var d1: Variant = int_in(delta[1], LEDGER_RANGE[0], LEDGER_RANGE[1])
	if d0 == null or d1 == null:
		return {}
	return {"hand": int(hand_no), "trump": int(trump_v), "maker_team": int(team), "alone": alone, "delta": [int(d0), int(d1)]}
