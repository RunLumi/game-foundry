## API
## The rules of Kitchen Table Cassino (docs/CONTRACT.md). Pure static functions over plain data:
## no scene, no autoload. Load with preload("res://scripts/<file>.gd") or by class_name.
##
## Cards are ints 0..51 = suit * 13 + rank. Suits 0 clubs, 1 diamonds, 2 hearts, 3 spades.
## Ranks 0 ace .. 9 ten, 10 J, 11 Q, 12 K. Seats are 0 and 1.
##
## rules.gd (class_name Rules)
##   const BIG_CASINO := 22                      # 10 of diamonds
##   const LITTLE_CASINO := 40                   # 2 of spades
##   static func suit(c: int) -> int
##   static func rank(c: int) -> int
##   static func value(c: int) -> int            # 1..10, 0 for J Q K
##   static func is_face(c: int) -> bool
##   static func default_options() -> Dictionary # {"sweeps": true, "to_11": false}
##   static func target(options: Dictionary) -> int    # 11 or 21
##   static func new_hand(hand_seed: int, dealer: int, options: Dictionary) -> Dictionary
##   static func check(state: Dictionary, action: Dictionary) -> String
##   static func apply(state: Dictionary, action: Dictionary) -> Dictionary
##   static func captures_for(state: Dictionary, card: int) -> Array
##   static func builds_for(state: Dictionary, card: int) -> Array
##   static func legal_actions(state: Dictionary) -> Array
##   static func action_for_selection(state: Dictionary, card: int, loose_sel: Array, build_sel: Array) -> Array
##   static func why_not(state: Dictionary, card: int, loose_sel: Array, build_sel: Array) -> String
##   static func explain(state: Dictionary, action: Dictionary) -> Dictionary
##   static func score(state: Dictionary) -> Dictionary
##   static func match_new(options: Dictionary) -> Dictionary
##   static func match_apply(game: Dictionary, score_result: Dictionary) -> Dictionary
##   static func replay(hand_seed: int, dealer: int, options: Dictionary, log: Array) -> Dictionary
##
## State keys: seed, dealer, turn, deal_no (1..6), pack, hands [2 arrays], table (loose ids in the
##   order laid), builds [{id, value, cards, owner, multiple}], taken [2 arrays], sweeps [2 ints],
##   last_capturer (-1/0/1), over, log, options, and for the engine: next_card (cards dealt from the
##   pack so far), next_build, sweep_cards [{seat, cards}].
##
## Actions: {"type": "trail", "card": c}
##          {"type": "capture", "card": c, "loose": [ids], "builds": [build ids]}
##          {"type": "build", "card": c, "loose": [ids], "onto": build_id or -1, "value": v}
##   loose and builds are sorted ascending.
##
## check() returns "" or one of: not_your_card, face_one_only, sum, no_such_build,
##   no_card_to_take_it, owner_cannot_trail, keep_your_card, build_exists, over_ten,
##   faces_cannot_build, nothing_taken, game_over (and bad_action for a malformed action, which only
##   a damaged save can hold).
## Only one build of each value can be on the table, so build_exists answers both a new build of a
##   value that is there and a raise to such a value. Adding to that build is the legal move.
##
## apply() -> {"state", "events"}; illegal: {"state": the same state, "error": code, "events": []}.
## Events, in order:
##   {"kind": "played", "seat", "card"}
##   {"kind": "captured", "seat", "card": the played card, "cards": [table cards taken], "builds": [ids]}
##   {"kind": "sweep", "seat"}                      # also sent when the sweeps switch is off
##   {"kind": "built", "seat", "id", "value", "multiple"}
##   {"kind": "trailed", "seat", "card"}
##   {"kind": "dealt", "deal_no", "last"}
##   {"kind": "residue", "seat", "cards"}
##   {"kind": "over"}
##
## action_for_selection(): every legal action that uses exactly the selected loose cards (loose_sel,
##   card ids) and builds (build_sel, build ids); with nothing selected, the trail. why_not(): "" when
##   that list is not empty, else the check() code that says why the selection does nothing.
##
## explain() -> {"kind": "take"|"face"|"build"|"raise"|"add"|"trail", "value": v,
##   "groups": [[card ids of each group adding to v]], "builds": [build ids]}. Call it with the state
##   before the action. take: groups are the loose cards taken. face: one group holding the face card
##   taken, value 0. build/add: the played card leads the first group. raise: the first group is the
##   old build's cards then the played card. trail: no groups.
##
## score() -> {"lines": [{"key": "cards"|"spades"|"big"|"little"|"ace"|"sweep", "seat": 0/1/-1,
##   "points", "cards": [ids], "count": [a, b]}], "total": [a, b]}. cards and spades lines are always
##   there (seat -1, 0 points on a tie). One ace line per ace taken, one sweep line per counted sweep
##   (its cards are the sweeping card and what it took).
##
## match_new() -> {"points": [0, 0], "hands": 0, "winner": -1, "options"}.
## replay() -> {"state", "error": ""}; with an illegal action: {"state": {}, "error": code}.
##
## Options keys: "sweeps" (bool, default true) and "to_11" (bool, default false). Other keys are
## carried along untouched (four-colour suits is the screens' business).
##
## deal.gd (class_name Deal)
##   static func shuffle(hand_seed: int) -> Array            # 52 ids, [0] is dealt first
##   static func fingerprint(hand_seed: int, pack: Array) -> String
##   static func new_seed() -> int                           # from Crypto.generate_random_bytes
##   static func plan(dealer: int) -> Array                  # 52 x {"deal": 1..6, "to": 0/1/-1 table}
## seat_view.gd (class_name SeatView)
##   static func of(state: Dictionary, seat: int) -> Dictionary
##     keys: seat, hand, table, builds, taken, sweeps, other_count, pack_left, dealer, turn, deal_no,
##     options, unseen (sorted), last_capturer, over
## ai.gd (class_name AI)
##   static func choose(view: Dictionary, level: int, rng_seed: int) -> Dictionary  # an action
##     {} when the hand is over or it is not the view seat's turn. Safe to call from a thread.
## hint.gd (class_name Hint)
##   static func for_view(view: Dictionary) -> Dictionary    # {"action", "reason", "cards"}
##     with no move to make: {"action": {}, "reason": "", "cards": []}
##   const REASONS: only_move, sweep, big_casino, little_casino, aces, spades, most_cards, take,
##     build_for_later, safe_trail, lay_down
## tally.gd (class_name Tally)
##   static func new_record() -> Dictionary  # {"hands": 0, "big": [0,0], "little": [0,0], "aces": [0,0], "sweeps": [0,0]}
##   static func add_hand(record: Dictionary, state: Dictionary) -> Dictionary  # a finished hand only
class_name Rules
extends RefCounted

const BIG_CASINO := 22
const LITTLE_CASINO := 40

const _Deal := preload("deal.gd")
## No more moves of one kind are listed for one card than this, the largest first.
const _LIST_CAP := 64
## Up to this many number cards the lists walk every subset (captures, then builds). A table larger
## than this only comes from a line of play that hardly ever captures; there the lists hold large
## captures and builds found greedily, not every one. check() stays exact at any size.
const _ALL_SUBSETS_TAKE := 14
const _ALL_SUBSETS_BUILD := 11
const _NOT_A_NUMBER := -1000
## Which reason to give when a selection does nothing, the most telling first.
const _REASON_ORDER := ["keep_your_card", "no_card_to_take_it", "build_exists", "over_ten",
	"faces_cannot_build", "sum", "nothing_taken", "no_such_build"]


static func suit(c: int) -> int:
	return c / 13


static func rank(c: int) -> int:
	return c % 13


static func value(c: int) -> int:
	var r := c % 13
	return r + 1 if r < 10 else 0


static func is_face(c: int) -> bool:
	return c % 13 >= 10


static func default_options() -> Dictionary:
	return {"sweeps": true, "to_11": false}


static func target(options: Dictionary) -> int:
	return 11 if bool(options.get("to_11", false)) else 21


static func _settle_options(options: Dictionary) -> Dictionary:
	var out := options.duplicate(true)
	out["sweeps"] = bool(options.get("sweeps", true))
	out["to_11"] = bool(options.get("to_11", false))
	return out


# ---- a hand ----------------------------------------------------------------------------------------

static func new_hand(hand_seed: int, dealer: int, options: Dictionary) -> Dictionary:
	var state := {
		"seed": hand_seed,
		"dealer": dealer,
		"turn": 1 - dealer,
		"deal_no": 1,
		"pack": _Deal.shuffle(hand_seed),
		"hands": [[], []],
		"table": [],
		"builds": [],
		"taken": [[], []],
		"sweeps": [0, 0],
		"last_capturer": -1,
		"over": false,
		"log": [],
		"options": _settle_options(options),
		"next_card": 0,
		"next_build": 1,
		"sweep_cards": [],
	}
	_deal_cards(state)
	return state


static func _deal_cards(state: Dictionary) -> void:
	var plan: Array = _Deal.plan(state["dealer"])
	var pack: Array = state["pack"]
	var i: int = state["next_card"]
	while i < 52 and plan[i]["deal"] == state["deal_no"]:
		var to: int = plan[i]["to"]
		if to < 0:
			state["table"].append(pack[i])
		else:
			state["hands"][to].append(pack[i])
		i += 1
	state["next_card"] = i


# ---- is this move legal ----------------------------------------------------------------------------

static func check(state: Dictionary, action: Dictionary) -> String:
	if state["over"]:
		return "game_over"
	var clean := _clean(action)
	return "bad_action" if clean.is_empty() else _check_clean(state, clean)


static func _whole(x: Variant) -> int:
	if typeof(x) == TYPE_INT:
		return x
	if typeof(x) == TYPE_FLOAT and is_equal_approx(x, roundf(x)) and absf(x) < 1000000.0:
		return int(roundf(x))
	return _NOT_A_NUMBER


## A sorted copy of a list of whole numbers, or null.
static func _whole_list(x: Variant) -> Variant:
	if typeof(x) != TYPE_ARRAY:
		return null
	var out: Array = []
	for item in x:
		var n := _whole(item)
		if n == _NOT_A_NUMBER:
			return null
		out.append(n)
	out.sort()
	return out


## The action written the one way the log keeps it, or {} when it is not an action at all.
static func _clean(action: Dictionary) -> Dictionary:
	var type: String = str(action.get("type", ""))
	var card := _whole(action.get("card"))
	if card == _NOT_A_NUMBER:
		return {}
	if type == "trail":
		return {"type": "trail", "card": card}
	var loose: Variant = _whole_list(action.get("loose"))
	if loose == null:
		return {}
	if type == "capture":
		var builds: Variant = _whole_list(action.get("builds"))
		return {} if builds == null else {"type": "capture", "card": card, "loose": loose, "builds": builds}
	if type == "build":
		var onto := _whole(action.get("onto"))
		var worth := _whole(action.get("value"))
		if onto == _NOT_A_NUMBER or worth == _NOT_A_NUMBER:
			return {}
		return {"type": "build", "card": card, "loose": loose, "onto": onto, "value": worth}
	return {}


static func _check_clean(state: Dictionary, action: Dictionary) -> String:
	var seat: int = state["turn"]
	var card: int = action["card"]
	if not (state["hands"][seat] as Array).has(card):
		return "not_your_card"
	if action["type"] == "trail":
		return "owner_cannot_trail" if _owns_a_build(state, seat) else ""
	if action["type"] == "capture":
		return _check_capture(state, seat, card, action["loose"], action["builds"])
	return _check_build(state, seat, card, action["loose"], action["onto"], action["value"])


static func _check_capture(state: Dictionary, seat: int, card: int, loose: Array, ids: Array) -> String:
	if loose.is_empty() and ids.is_empty():
		return "nothing_taken"
	for i in ids.size():
		if (i > 0 and ids[i] == ids[i - 1]) or _build_index(state, ids[i]) < 0:
			return "no_such_build"
	var table: Array = state["table"]
	if is_face(card):
		if not ids.is_empty() or loose.size() != 1 or not table.has(loose[0]) or rank(loose[0]) != rank(card):
			return "face_one_only"
	else:
		var v := value(card)
		for i in loose.size():
			if (i > 0 and loose[i] == loose[i - 1]) or not table.has(loose[i]):
				return "sum"
		for id in ids:
			if state["builds"][_build_index(state, id)]["value"] != v:
				return "sum"
		if not _splits(loose, v):
			return "sum"
	return "" if _keeps(state, seat, card, ids) else "keep_your_card"


static func _check_build(state: Dictionary, seat: int, card: int, loose: Array, onto: int, worth: int) -> String:
	if is_face(card):
		return "faces_cannot_build"
	var table: Array = state["table"]
	for i in loose.size():
		if (i > 0 and loose[i] == loose[i - 1]) or not table.has(loose[i]):
			return "sum"
		if is_face(loose[i]):
			return "faces_cannot_build"
	if worth > 10:
		return "over_ten"
	if worth < 1:
		return "sum"
	var with_card: Array = [card]
	with_card.append_array(loose)
	if onto == -1:
		if loose.is_empty():
			return "nothing_taken"
		if not _splits(with_card, worth):
			return "sum"
		if _build_of_value(state, worth) >= 0:
			return "build_exists"
	else:
		var at := _build_index(state, onto)
		if at < 0:
			return "no_such_build"
		var build: Dictionary = state["builds"][at]
		if worth == build["value"]:
			if not _splits(with_card, worth):
				return "sum"
		else:
			if build["multiple"] or build["value"] + value(card) != worth or not _splits(loose, worth):
				return "sum"
			# One build of each value: none may be raised to a value that is taken.
			if _build_of_value(state, worth) >= 0:
				return "build_exists"
	if not _holds(state["hands"][seat], worth, card):
		return "no_card_to_take_it"
	# The build built on no longer asks for its old value (-1 names none).
	return "" if _keeps(state, seat, card, [onto]) else "keep_your_card"


static func _owns_a_build(state: Dictionary, seat: int) -> bool:
	for build in state["builds"]:
		if build["owner"] == seat:
			return true
	return false


## Whether the hand, without the card played, still holds a card of value v.
static func _holds(hand: Array, v: int, played: int) -> bool:
	for c in hand:
		if c != played and value(c) == v:
			return true
	return false


## Every build of the seat's that the move leaves alone must still have its card.
static func _keeps(state: Dictionary, seat: int, card: int, gone: Array) -> bool:
	for build in state["builds"]:
		if build["owner"] == seat and not gone.has(build["id"]) and not _holds(state["hands"][seat], build["value"], card):
			return false
	return true


static func _build_index(state: Dictionary, id: int) -> int:
	var builds: Array = state["builds"]
	for i in builds.size():
		if builds[i]["id"] == id:
			return i
	return -1


static func _build_of_value(state: Dictionary, v: int) -> int:
	var builds: Array = state["builds"]
	for i in builds.size():
		if builds[i]["value"] == v:
			return i
	return -1


# ---- sums ------------------------------------------------------------------------------------------

## Can the number cards be split into groups that each add to v? No cards at all: yes.
static func _splits(cards: Array, v: int) -> bool:
	var total := 0
	for c in cards:
		var x := value(c)
		if x == 0 or x > v:
			return false
		total += x
	if total % v != 0:
		return false
	return total <= v or not _partition(cards, v).is_empty()


## The groups themselves; the first card given is in the first group. [] when there is no way.
static func _partition(cards: Array, v: int) -> Array:
	var groups: Array = []
	return groups if _fill(cards, v, 0, groups, {}) else []


## `failed` remembers, by how many cards of each value are used up, the rests that cannot be split.
static func _fill(cards: Array, v: int, used: int, groups: Array, failed: Dictionary) -> bool:
	var spent := 0
	var i := 0
	var bits := used
	while bits != 0:
		if bits & 1:
			spent += 1 << (3 * value(cards[i]))
		bits >>= 1
		i += 1
	if failed.has(spent):
		return false
	var first := 0
	while first < cards.size() and used & (1 << first):
		first += 1
	if first == cards.size():
		return true
	var x := value(cards[first])
	if x != 0 and x <= v and _grow(cards, v, used | (1 << first), groups, [cards[first]], first + 1, v - x, failed):
		return true
	failed[spent] = true
	return false


static func _grow(cards: Array, v: int, used: int, groups: Array, group: Array, from: int, need: int, failed: Dictionary) -> bool:
	if need == 0:
		groups.append(group.duplicate())
		if _fill(cards, v, used, groups, failed):
			return true
		groups.pop_back()
		return false
	var tried := 0
	for i in range(from, cards.size()):
		var x := value(cards[i])
		# Two cards of one value lead to the same rest, so one of them is enough to try.
		if x > need or x == 0 or used & (1 << i) or tried & (1 << x):
			continue
		tried |= 1 << x
		group.append(cards[i])
		if _grow(cards, v, used | (1 << i), groups, group, i + 1, need - x, failed):
			return true
		group.pop_back()
	return false


## Bit masks over `values` of every subset that adds to exactly `need`.
static func _subsets_adding(values: Array, need: int, from: int, mask: int, out: Array) -> void:
	for i in range(from, values.size()):
		var x: int = values[i]
		if x < need:
			_subsets_adding(values, need - x, i + 1, mask | (1 << i), out)
		elif x == need:
			out.append(mask | (1 << i))


## Bit masks of every way of taking groups that add to v and share no card, the empty one included.
static func _unions(values: Array, v: int) -> Array:
	var groups: Array = []
	_subsets_adding(values, v, 0, 0, groups)
	var out: Array = [0]
	var seen := {0: true}
	for g: int in groups:
		for i in out.size():
			var m: int = out[i]
			if m & g == 0 and not seen.has(m | g):
				seen[m | g] = true
				out.append(m | g)
	return out


## One group of exactly `need` from the unused values, larger ones first; 0 when there is none.
static func _complete(values: Array, order: Array, from: int, need: int, used: int, mask: int) -> int:
	if need == 0:
		return mask
	var tried := 0
	for k in range(from, order.size()):
		var i: int = order[k]
		var x: int = values[i]
		if x > need or used & (1 << i) or tried & (1 << x):
			continue
		tried |= 1 << x
		var found := _complete(values, order, k + 1, need - x, used, mask | (1 << i))
		if found != 0:
			return found
	return 0


static func _largest_value_first(values: Array) -> Array:
	var order: Array = range(values.size())
	order.sort_custom(func(a: int, b: int) -> bool: return values[a] > values[b] or (values[a] == values[b] and a < b))
	return order


## The bounded stand-in for _unions on a very large table: starting from each card in turn, groups
## are piled up until none fits; every pile on the way is a legal union.
static func _greedy_unions(values: Array, v: int) -> Array:
	var order := _largest_value_first(values)
	var out: Array = [0]
	var seen := {0: true}
	for start: int in order:
		var used := 0
		var pile := 0
		var first := start
		while first >= 0:
			var group := _complete(values, order, 0, v - values[first], used | (1 << first), 1 << first)
			used |= group if group != 0 else 1 << first
			pile |= group
			for m in [group, pile]:
				if not seen.has(m):
					seen[m] = true
					out.append(m)
			first = -1
			for i: int in order:
				if used & (1 << i) == 0:
					first = i
					break
	return out


static func _picked(cards: Array, mask: int) -> Array:
	var out: Array = []
	var i := 0
	while mask != 0:
		if mask & 1:
			out.append(cards[i])
		mask >>= 1
		i += 1
	out.sort()
	return out


static func _bits(mask: int) -> int:
	var n := 0
	while mask != 0:
		mask &= mask - 1
		n += 1
	return n


# ---- the lists of moves ----------------------------------------------------------------------------

## The indices of the largest entries first (ties: the earlier one first), at most _LIST_CAP.
static func _largest_first(sizes: Array) -> Array:
	var keys := PackedInt64Array()
	keys.resize(sizes.size())
	for i in sizes.size():
		keys[i] = (int(sizes[i]) << 32) | (0xffffffff - i)
	keys.sort()
	var out: Array = []
	for k in range(keys.size() - 1, maxi(-1, keys.size() - 1 - _LIST_CAP), -1):
		out.append(0xffffffff - (keys[k] & 0xffffffff))
	return out


static func captures_for(state: Dictionary, card: int) -> Array:
	var out: Array = []
	if state["over"]:
		return out
	var seat: int = state["turn"]
	if not (state["hands"][seat] as Array).has(card):
		return out
	var table: Array = state["table"]
	if is_face(card):
		if _keeps(state, seat, card, []):
			for c in table:
				if rank(c) == rank(card):
					out.append({"type": "capture", "card": card, "loose": [c], "builds": []})
		return out
	var v := value(card)
	var pool: Array = []
	var values: Array = []
	for c in table:
		var x := value(c)
		if x > 0 and x <= v:
			pool.append(c)
			values.append(x)
	var build_options: Array = [[]]
	var at := _build_of_value(state, v)
	if at >= 0:
		build_options.append([state["builds"][at]["id"]])
	var masks := _unions(values, v) if values.size() <= _ALL_SUBSETS_TAKE else _greedy_unions(values, v)
	var sizes: Array = []
	var picks: Array = []  # [mask, build ids]
	for ids in build_options:
		if not _keeps(state, seat, card, ids):
			continue
		var extra: int = 0 if ids.is_empty() else state["builds"][at]["cards"].size()
		for m: int in masks:
			if m == 0 and ids.is_empty():
				continue
			sizes.append(_bits(m) + extra)
			picks.append([m, ids])
	for i in _largest_first(sizes):
		out.append({"type": "capture", "card": card, "loose": _picked(pool, picks[i][0]), "builds": picks[i][1].duplicate()})
	return out


static func builds_for(state: Dictionary, card: int) -> Array:
	var out: Array = []
	if state["over"] or is_face(card):
		return out
	var seat: int = state["turn"]
	var hand: Array = state["hands"][seat]
	if not hand.has(card):
		return out
	var own := value(card)
	var builds: Array = state["builds"]
	var held := 0  # values the hand still holds once this card has gone
	for c in hand:
		if c != card:
			held |= 1 << value(c)
	var sizes: Array = []
	var picks: Array = []  # [pool, mask, onto, value]
	for v in range(maxi(own, 1), 11):
		if held & (1 << v) == 0:
			continue
		var at := _build_of_value(state, v)
		# A single build may be raised only to a value that no build has.
		var raisable: Array = [] if at >= 0 else builds.filter(func(b: Dictionary) -> bool: return not b["multiple"] and b["value"] + own == v)
		var pool: Array = []
		var values: Array = []
		for c in state["table"]:
			var x := value(c)
			if x > 0 and x <= v:
				pool.append(c)
				values.append(x)
		if pool.is_empty() and at < 0 and raisable.is_empty():
			continue
		var every := values.size() <= _ALL_SUBSETS_BUILD
		var unions := _unions(values, v) if every else _greedy_unions(values, v)
		# The card's own group, then any further groups that do not share a card with it.
		var first: Array = []
		if own == v:
			first.append(0)
		elif every:
			_subsets_adding(values, v - own, 0, 0, first)
		else:
			var order := _largest_value_first(values)
			for i in values.size():
				if values[i] <= v - own:
					var group := _complete(values, order, 0, v - own - values[i], 1 << i, 1 << i)
					if group != 0 and not first.has(group):
						first.append(group)
		if not every and unions.size() > _LIST_CAP:
			var counts: Array = unions.map(func(m: int) -> int: return _bits(m))
			var largest: Array = _largest_first(counts).map(func(i: int) -> int: return unions[i])
			largest.append(0)
			unions = largest
		var onto: int = -1 if at < 0 else builds[at]["id"]
		if _keeps(state, seat, card, [] if at < 0 else [onto]):
			var seen := {}
			for f: int in first:
				for u: int in unions:
					if f & u == 0:
						seen[f | u] = true
			var extra: int = 0 if at < 0 else builds[at]["cards"].size()
			for m: int in seen:
				if m == 0 and at < 0:
					continue
				sizes.append(_bits(m) + extra)
				picks.append([pool, m, onto, v])
		for build in raisable:
			if not _keeps(state, seat, card, [build["id"]]):
				continue
			for m: int in unions:
				sizes.append(_bits(m) + build["cards"].size())
				picks.append([pool, m, build["id"], v])
	for i in _largest_first(sizes):
		var p: Array = picks[i]
		out.append({"type": "build", "card": card, "loose": _picked(p[0], p[1]), "onto": p[2], "value": p[3]})
	return out


static func legal_actions(state: Dictionary) -> Array:
	var out: Array = []
	if state["over"]:
		return out
	var seat: int = state["turn"]
	var may_trail := not _owns_a_build(state, seat)
	for card in state["hands"][seat]:
		out.append_array(captures_for(state, card))
		out.append_array(builds_for(state, card))
		if may_trail:
			out.append({"type": "trail", "card": card})
	return out


static func action_for_selection(state: Dictionary, card: int, loose_sel: Array, build_sel: Array) -> Array:
	var out: Array = []
	if state["over"] or not (state["hands"][state["turn"]] as Array).has(card):
		return out
	var loose: Array = loose_sel.duplicate()
	loose.sort()
	var ids: Array = build_sel.duplicate()
	ids.sort()
	var candidates: Array = []
	if loose.is_empty() and ids.is_empty():
		candidates.append({"type": "trail", "card": card})
	else:
		candidates.append({"type": "capture", "card": card, "loose": loose, "builds": ids})
		if ids.size() <= 1:  # a build move is made on one build at most
			var onto: int = -1 if ids.is_empty() else ids[0]
			for v in range(1, 11):
				candidates.append({"type": "build", "card": card, "loose": loose.duplicate(), "onto": onto, "value": v})
	for action in candidates:
		if _check_clean(state, action) == "":
			out.append(action)
	return out


static func why_not(state: Dictionary, card: int, loose_sel: Array, build_sel: Array) -> String:
	if state["over"]:
		return "game_over"
	if not (state["hands"][state["turn"]] as Array).has(card):
		return "not_your_card"
	if not action_for_selection(state, card, loose_sel, build_sel).is_empty():
		return ""
	if loose_sel.is_empty() and build_sel.is_empty():
		return check(state, {"type": "trail", "card": card})
	var taking := check(state, {"type": "capture", "card": card, "loose": loose_sel, "builds": build_sel})
	if is_face(card):
		return taking
	var codes := {taking: true}
	if build_sel.is_empty():
		for v in range(1, 11):
			codes[check(state, {"type": "build", "card": card, "loose": loose_sel, "onto": -1, "value": v})] = true
	elif build_sel.size() == 1:
		var at := _build_index(state, build_sel[0])
		if at >= 0:
			var old: int = state["builds"][at]["value"]
			for v in [old, old + value(card)]:
				codes[check(state, {"type": "build", "card": card, "loose": loose_sel, "onto": build_sel[0], "value": v})] = true
	elif build_sel.size() == 2:
		# Two builds picked: say so when one would be raised to the value the other has.
		for pair in [[build_sel[0], build_sel[1]], [build_sel[1], build_sel[0]]]:
			var to := _build_index(state, pair[1])
			if to >= 0:
				codes[check(state, {"type": "build", "card": card, "loose": loose_sel, "onto": pair[0], "value": state["builds"][to]["value"]})] = true
	for code in _REASON_ORDER:
		if codes.has(code):
			return code
	return taking


# ---- making a move ---------------------------------------------------------------------------------

static func apply(state: Dictionary, action: Dictionary) -> Dictionary:
	var clean := _clean(action)
	var error := "game_over"
	if not state["over"]:
		error = "bad_action" if clean.is_empty() else _check_clean(state, clean)
	if error != "":
		return {"state": state, "error": error, "events": []}
	var next := state.duplicate(true)
	var events: Array = []
	_mutate(next, clean, events)
	return {"state": next, "events": events}


## Carries out a move already checked, in place.
static func _mutate(state: Dictionary, action: Dictionary, events: Array) -> void:
	var seat: int = state["turn"]
	var card: int = action["card"]
	var table: Array = state["table"]
	var builds: Array = state["builds"]
	(state["hands"][seat] as Array).erase(card)
	state["log"].append(action)
	events.append({"kind": "played", "seat": seat, "card": card})
	if action["type"] == "trail":
		table.append(card)
		events.append({"kind": "trailed", "seat": seat, "card": card})
	elif action["type"] == "capture":
		var pile: Array = state["taken"][seat]
		var got: Array = []
		for c in action["loose"]:
			table.erase(c)
			got.append(c)
		for id in action["builds"]:
			var at := _build_index(state, id)
			got.append_array(builds[at]["cards"])
			builds.remove_at(at)
		pile.append(card)
		pile.append_array(got)
		state["last_capturer"] = seat
		events.append({"kind": "captured", "seat": seat, "card": card, "cards": got, "builds": action["builds"].duplicate()})
		if table.is_empty() and builds.is_empty():
			state["sweeps"][seat] += 1
			var swept: Array = [card]
			swept.append_array(got)
			state["sweep_cards"].append({"seat": seat, "cards": swept})
			events.append({"kind": "sweep", "seat": seat})
	else:
		var worth: int = action["value"]
		var added: Array = [card]
		for c in action["loose"]:
			table.erase(c)
			added.append(c)
		var build: Dictionary
		if action["onto"] == -1:
			var sum := 0
			for c in added:
				sum += value(c)
			build = {"id": state["next_build"], "value": worth, "cards": added, "owner": seat, "multiple": sum > worth}
			state["next_build"] += 1
			builds.append(build)
		else:
			var at := _build_index(state, action["onto"])
			build = builds[at]
			if build["value"] == worth:
				build["cards"].append_array(added)
				build["multiple"] = true
			else:
				build["cards"].append_array(added)
				build["value"] = worth
				build["multiple"] = not action["loose"].is_empty()
		build["owner"] = seat
		events.append({"kind": "built", "seat": seat, "id": build["id"], "value": worth, "multiple": build["multiple"]})
	state["turn"] = 1 - seat
	if state["hands"][0].is_empty() and state["hands"][1].is_empty():
		_close_deal(state, events)


static func _close_deal(state: Dictionary, events: Array) -> void:
	if state["next_card"] < 52:
		state["deal_no"] += 1
		_deal_cards(state)
		events.append({"kind": "dealt", "deal_no": state["deal_no"], "last": state["deal_no"] == 6})
		return
	var left: Array = state["table"].duplicate()
	for build in state["builds"]:
		left.append_array(build["cards"])
	var taker: int = state["last_capturer"]
	if taker >= 0 and not left.is_empty():
		state["taken"][taker].append_array(left)
		state["table"].clear()
		state["builds"].clear()
		events.append({"kind": "residue", "seat": taker, "cards": left})
	state["over"] = true
	events.append({"kind": "over"})


# ---- words and numbers for the screens -------------------------------------------------------------

## Largest first, so that a sum reads "5 + 3".
static func _by_value(cards: Array) -> Array:
	var out := cards.duplicate()
	out.sort_custom(func(a: int, b: int) -> bool: return value(a) > value(b) or (value(a) == value(b) and a < b))
	return out


static func explain(state: Dictionary, action: Dictionary) -> Dictionary:
	var out := {"kind": "trail", "value": 0, "groups": [], "builds": []}
	var clean := _clean(action)
	if clean.is_empty():
		return out
	var card: int = clean["card"]
	if clean["type"] == "trail":
		out["value"] = value(card)
		return out
	var loose: Array = clean["loose"]
	if clean["type"] == "capture":
		out["builds"] = clean["builds"]
		if is_face(card):
			out["kind"] = "face"
			out["groups"] = [loose]
		else:
			out["kind"] = "take"
			out["value"] = value(card)
			out["groups"] = _partition(_by_value(loose), value(card))
		return out
	var worth: int = clean["value"]
	out["value"] = worth
	var with_card: Array = [card]
	with_card.append_array(_by_value(loose))
	var at := -1 if clean["onto"] == -1 else _build_index(state, clean["onto"])
	if at < 0:
		out["kind"] = "build"
		out["groups"] = _partition(with_card, worth)
		return out
	out["builds"] = [clean["onto"]]
	var build: Dictionary = state["builds"][at]
	if build["value"] == worth:
		out["kind"] = "add"
		out["groups"] = _partition(with_card, worth)
		return out
	out["kind"] = "raise"
	var raised := _by_value(build["cards"])
	raised.append(card)
	var groups: Array = [raised]
	groups.append_array(_partition(_by_value(loose), worth))
	out["groups"] = groups
	return out


# ---- the end of a hand and the game ------------------------------------------------------------------

static func score(state: Dictionary) -> Dictionary:
	var lines: Array = []
	var taken: Array = state["taken"]
	var spades: Array = [[], []]
	var aces: Array = [[], []]
	for seat in 2:
		for c in taken[seat]:
			if suit(c) == 3:
				spades[seat].append(c)
			if rank(c) == 0:
				aces[seat].append(c)
	_add_majority(lines, "cards", 3, taken)
	_add_majority(lines, "spades", 1, spades)
	for pair in [["big", BIG_CASINO, 2], ["little", LITTLE_CASINO, 1]]:
		for seat in 2:
			if taken[seat].has(pair[1]):
				lines.append({"key": pair[0], "seat": seat, "points": pair[2], "cards": [pair[1]], "count": [1 - seat, seat]})
	for seat in 2:
		var held: Array = aces[seat].duplicate()
		held.sort()
		for c in held:
			lines.append({"key": "ace", "seat": seat, "points": 1, "cards": [c], "count": [aces[0].size(), aces[1].size()]})
	if bool(state["options"].get("sweeps", true)):
		for entry in state["sweep_cards"]:
			lines.append({"key": "sweep", "seat": entry["seat"], "points": 1, "cards": entry["cards"].duplicate(), "count": state["sweeps"].duplicate()})
	var total: Array = [0, 0]
	for line in lines:
		if line["seat"] >= 0:
			total[line["seat"]] += line["points"]
	return {"lines": lines, "total": total}


## "Most cards" and "most spades": a tie is nobody's.
static func _add_majority(lines: Array, key: String, worth: int, piles: Array) -> void:
	var a: int = piles[0].size()
	var b: int = piles[1].size()
	var seat := -1 if a == b else (0 if a > b else 1)
	lines.append({"key": key, "seat": seat, "points": 0 if seat < 0 else worth,
		"cards": [] if seat < 0 else piles[seat].duplicate(), "count": [a, b]})


static func match_new(options: Dictionary) -> Dictionary:
	return {"points": [0, 0], "hands": 0, "winner": -1, "options": _settle_options(options)}


static func match_apply(game: Dictionary, score_result: Dictionary) -> Dictionary:
	var next := game.duplicate(true)
	if int(next["winner"]) >= 0:
		return next
	# A game read back from a file may hold floats.
	var a := int(next["points"][0]) + int(score_result["total"][0])
	var b := int(next["points"][1]) + int(score_result["total"][1])
	next["points"] = [a, b]
	next["hands"] = int(next["hands"]) + 1
	if maxi(a, b) >= target(next.get("options", {})) and a != b:
		next["winner"] = 0 if a > b else 1
	return next


static func replay(hand_seed: int, dealer: int, options: Dictionary, log: Array) -> Dictionary:
	var state := new_hand(hand_seed, dealer, options)
	var events: Array = []
	for step in log:
		var clean := _clean(step) if step is Dictionary else {}
		var error := "game_over"
		if not state["over"]:
			error = "bad_action" if clean.is_empty() else _check_clean(state, clean)
		if error != "":
			return {"state": {}, "error": error}
		_mutate(state, clean, events)
	return {"state": state, "error": ""}
