extends RefCounted
## Save file I/O and validation for Yatzy Veranda. Every loaded field is checked. A damaged game
## is dropped and a fresh one starts, but the records, the vine and the settings stay. Rules: rules.gd.

const R = preload("res://scripts/rules.gd")
const P = preload("res://scripts/palette.gd")
const Fate = preload("res://scripts/fate.gd")

const MAX_BYTES := 262144
const VINE_KEEP := 60  # results kept for drawing


static func read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() > MAX_BYTES:
		return {}
	var parser := JSON.new()
	if parser.parse(f.get_as_text()) != OK:
		return {}
	var v: Variant = parser.data
	if not (v is Dictionary and v.get("version") == 1 and v.get("state") is Dictionary):
		return {}
	return v["state"]


## Writes beside the old file first, so a failed write keeps the last good save.
static func write(path: String, v: Dictionary) -> bool:
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("Save failed: %s" % FileAccess.get_open_error())
		return false
	var text := JSON.stringify({"version": 1, "state": v})
	f.store_string(text)
	f.flush()
	f.close()
	if FileAccess.get_file_as_string(path + ".tmp") != text:
		push_warning("Save failed: the file came up short")
		return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(path + ".tmp"), ProjectSettings.globalize_path(path)) == OK


## One game, or {} when an essential field is wrong. Saves from 1.0.x carry no seed: such a game
## goes on with a new one and separate dice.
static func parse_game(v: Variant, rng: RandomNumberGenerator) -> Dictionary:
	if not v is Dictionary:
		return {}
	var s: Dictionary = v
	var st := int_of(s.get("style"), 0, 1)
	var md := int_of(s.get("mode"), 0, 2)
	var tn := int_of(s.get("turn"), 0, 1)
	var rn := int_of(s.get("round"), 0, 100000)
	var hd := int_of(s.get("held"), 0, 31)
	var rl := int_of(s.get("rolls"), 0, 3)
	if st < 0 or md < 0 or tn < 0 or rn < 0 or hd < 0 or rl < 0:
		return {}
	var card_list: Variant = s.get("cards")
	if not card_list is Array or card_list.size() != 2:
		return {}
	var cards_out: Array = []
	for c in card_list:
		var card: Variant = int_card(c, st)
		if card == null:
			return {}
		cards_out.append(card)
	var dice_out: Variant = int_dice(s.get("dice"))
	if dice_out == null or (dice_out.is_empty() and (hd != 0 or rl != 0)) or (not dice_out.is_empty() and rl < 1):
		return {}
	if tn == 1 and md == P.MODE_SOLO:
		return {}
	var out := {"style": st, "mode": md, "cards": cards_out, "turn": tn, "round": rn, "dice": dice_out,
		"held": hd, "rolls": rl}
	var last: Variant = int_dice(s.get("last_dice"))
	out["last_dice"] = last if last != null else []
	out["names"] = clean_names(s.get("names"))
	out["undo"] = clean_undo(s.get("undo"), st)
	var seed_no := int_of(s.get("seed"), 1, Fate.SEED_MAX)
	out["seed"] = seed_no if seed_no > 0 else Fate.new_seed(rng)
	out["shared"] = seed_no > 0 and is_on(s.get("shared"), false)
	out["day"] = int_of(s.get("day"), 0, 1000000)
	out["replay"] = is_on(s.get("replay"), false)
	out["before"] = int_of(s.get("before"), 0, 100000)
	out["traced"] = seed_no > 0 and is_on(s.get("traced"), true)
	return out


## True when a game put aside has begun and is not finished.
static func in_progress(game: Dictionary) -> bool:
	if game.is_empty():
		return false
	var full: bool = R.game_over(game["style"], game["cards"][0]) and (game["mode"] == P.MODE_SOLO or R.game_over(game["style"], game["cards"][1]))
	return not full and (not game["cards"][0].is_empty() or not game["dice"].is_empty())


## Records and settings; each falls back on its own.
static func parse_records(s: Dictionary) -> Dictionary:
	var out := {}
	out["best"] = [maxi(int_of(_at(s.get("best"), 0), 0, 100000), 0), maxi(int_of(_at(s.get("best"), 1), 0, 100000), 0)]
	out["games"] = maxi(int_of(s.get("games"), 0, 1000000), 0)
	out["wins"] = maxi(int_of(s.get("wins"), 0, 1000000), 0)
	out["losses"] = maxi(int_of(s.get("losses"), 0, 1000000), 0)
	out["coach"] = clampi(int_of(s.get("coach"), 0, P.COACH.size()), 0, P.COACH.size())
	out["reduced_motion"] = is_on(s.get("reduced_motion"), false)
	out["same_dice"] = is_on(s.get("same_dice"), true)
	out["results"] = int_list(s.get("results"), 0, 3, VINE_KEEP)
	if not s.get("results") is Array:  # games finished before the vine was planted are plain leaves
		for i in mini(int(out["games"]), VINE_KEEP):
			out["results"].append(0)
	out["daily_done"] = int_list(s.get("daily_done"), 0, 1000000, 400)
	out["rolled"] = [_counts(_at(s.get("rolled"), 0)), _counts(_at(s.get("rolled"), 1))]
	return out


static func _counts(v: Variant) -> Array:
	var out := int_list(v, 0, 1000000000, 6)
	return out if out.size() == 6 else [0, 0, 0, 0, 0, 0]


## The whole numbers of `v` within the limits, the newest `keep` of them.
static func int_list(v: Variant, lo: int, hi: int, keep: int) -> Array:
	var out: Array = []
	if v is Array:
		for x in (v as Array).slice(maxi(0, (v as Array).size() - keep)):
			var n := int_of(x, lo, hi)
			if n >= 0:
				out.append(n)
	return out


static func is_on(v: Variant, otherwise: bool) -> bool:
	return v if v is bool else otherwise


static func int_of(v: Variant, lo: int, hi: int) -> int:
	if (v is int or v is float) and v >= lo and v <= hi and v == int(v):
		return int(v)
	return -1


static func _at(v: Variant, i: int) -> Variant:
	return v[i] if v is Array and v.size() > i else null


## A card with integer values for this style, or null when it is not valid.
static func int_card(c: Variant, st: int) -> Variant:
	if not c is Dictionary:
		return null
	var out := {}
	for k in c:
		var v: Variant = int_of(c[k], 0, 100000)
		if v < 0:
			return null
		out[k] = v
	return out if R.valid_card(st, out) else null


static func int_dice(v: Variant) -> Variant:
	if not v is Array:
		return null
	var out: Array = []
	for x in v:
		var n := int_of(x, 1, 6)
		if n < 0:
			return null
		out.append(n)
	return out if R.valid_dice(out) else null


static func clean_names(v: Variant) -> Array:
	var out: Array = ["You", P.MAREN_NAME]
	if v is Array and v.size() == 2:
		for i in range(2):
			if v[i] is String and not String(v[i]).strip_edges().is_empty():
				out[i] = String(v[i]).strip_edges().left(P.MAX_NAME)
	return out


## An undo snapshot must be complete and valid; anything else is dropped.
static func clean_undo(v: Variant, st: int) -> Dictionary:
	if not v is Dictionary or v.is_empty():
		return {}
	var p := int_of(v.get("player"), 0, 1)
	var card: Variant = int_card(v.get("card"), st)
	var dice: Variant = int_dice(v.get("dice"))
	var held_mask := int_of(v.get("held"), 0, 31)
	var rl := int_of(v.get("rolls"), 1, 3)
	var rn := int_of(v.get("round"), 0, 100000)
	if p < 0 or card == null or dice == null or dice.is_empty() or held_mask < 0 or rl < 0 or rn < 0:
		return {}
	return {"player": p, "card": card, "dice": dice, "held": held_mask, "rolls": rl, "round": rn}
