extends "res://scripts/race.gd"
## The score pad for people who roll real dice: tap the dice that were set aside and the pad adds them
## up by the house rules, or type the points. Every step can be taken back.

const MOST_PEOPLE := 8
const MAX_UNDO := 60

var rolls: Array = [[]]   # dice set aside in this turn, one list for each roll
var typed := 0            # points entered as a number
var undo: Array = []      # earlier states, oldest first


func start(rules: Dictionary, names: Array) -> void:
	house = R.clean(rules)
	seats = []
	for name in names.slice(0, MOST_PEOPLE):
		seats.append(new_seat(str(name)))
	seat = 0
	log = []
	final_from = -1
	winner = -1
	undo = []
	_fresh_turn()


func _fresh_turn() -> void:
	rolls = [[]]
	typed = 0


## Dice that were thrown in the roll being entered.
func thrown() -> int:
	var free := 6
	for r in rolls.slice(0, -1):
		free = R.remaining(free, r.size())
	return free


func can_add() -> bool:
	return not over() and rolls.back().size() < thrown()


func add(face: int) -> void:
	if can_add():
		_mark()
		rolls.back().append(face)


func type_points(n: int) -> void:
	if not over() and total() + n < R.MAX_SCORE:
		_mark()
		typed += n


## Points of the roll being entered, 0 while a die in it does not score.
func roll_points() -> int:
	return R.score(rolls.back(), house)


func roll_ok() -> bool:
	return rolls.back().is_empty() or roll_points() > 0


func total() -> int:
	var sum := typed
	for r in rolls:
		sum += R.score(r, house)
	return sum


func can_roll_on() -> bool:
	return not over() and not rolls.back().is_empty() and roll_points() > 0


func roll_on() -> void:
	if can_roll_on():
		_mark()
		rolls.append([])


func bank() -> bool:
	if not roll_ok() or not can_bank(total()):
		return false
	_mark()
	finish(total())
	_fresh_turn()
	return true


func farkle() -> void:
	if not over():
		_mark()
		finish(0)
		_fresh_turn()


func take_back() -> bool:
	if undo.is_empty():
		return false
	var s: Dictionary = undo.pop_back()
	var keep_undo := undo
	_apply(s)
	undo = keep_undo
	return true


func _state() -> Dictionary:
	var out := race_dict().duplicate(true)
	out["rolls"] = rolls.duplicate(true)
	out["typed"] = typed
	# The log only grows at its end, so an earlier state needs its length, not a copy.
	out["log"] = []
	out["log_size"] = log.size()
	return out


func _mark() -> void:
	undo.append(_state())
	if undo.size() > MAX_UNDO:
		undo.pop_front()


func _apply(s: Dictionary) -> void:
	seats = s["seats"]
	seat = s["seat"]
	final_from = s["final_from"]
	winner = s["winner"]
	rolls = s["rolls"]
	typed = s["typed"]
	log.resize(mini(log.size(), s["log_size"]))


func to_dict() -> Dictionary:
	var out := race_dict()
	out["rolls"] = rolls
	out["typed"] = typed
	out["undo"] = undo
	return out


func from_dict(v: Variant) -> bool:
	if not race_from(v, MOST_PEOPLE):
		return false
	_read_turn(v)
	undo = []
	if v.get("undo") is Array:
		for u in v["undo"].slice(-MAX_UNDO):
			var one: RefCounted = new_like()
			if not one.race_from(u, MOST_PEOPLE) or one.seats.size() != seats.size():
				undo = []
				continue
			one._read_turn(u)
			var s: Dictionary = one._state()
			s["log_size"] = whole(u.get("log_size"), 0, log.size())
			undo.append(s)
	return true


func new_like() -> RefCounted:
	return load("res://scripts/pad.gd").new()


func _read_turn(v: Dictionary) -> void:
	_fresh_turn()
	typed = whole(v.get("typed"), 0, R.MAX_SCORE)
	if v.get("rolls") is Array and not v["rolls"].is_empty() and v["rolls"].size() <= 200:
		var read: Array = v["rolls"].map(func(r: Variant) -> Array: return faces(r))
		rolls = [[]]
		for i in read.size():
			if i > 0:
				if not can_roll_on():
					_fresh_turn()
					return
				rolls.append([])
			if read[i].size() > thrown():
				_fresh_turn()
				return
			rolls[-1] = read[i]


## The pad as plain text, one line for each turn, to paste into a message or a note.
func as_text(farkle_word: String) -> String:
	var lines := PackedStringArray(["\t".join(PackedStringArray(seats.map(func(s: Dictionary) -> String: return s["name"])))])
	var row := PackedStringArray()
	for e in log:
		if e[0] == 0 and not row.is_empty() or row.size() == seats.size():
			lines.append("\t".join(row))
			row = PackedStringArray()
		while row.size() < e[0]:
			row.append("")
		row.append(str(e[1]) if e[1] > 0 else (farkle_word if e[2] == 0 else "%s -%d" % [farkle_word, e[2]]))
	if not row.is_empty():
		lines.append("\t".join(row))
	lines.append("= " + "\t".join(PackedStringArray(seats.map(func(s: Dictionary) -> String: return str(s["score"])))))
	return "\n".join(lines)
