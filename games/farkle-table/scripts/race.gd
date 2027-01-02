extends RefCounted
## The race to the goal, shared by a match in the app and the score pad for real dice: whose turn it is,
## the opening score, three farkles in a row, the last turn and the winner. No dice here.

const R = preload("res://scripts/rules.gd")
const MAX_LOG := 3000

var house: Dictionary = R.preset("table")
var seats: Array = []       # [{"name", "score", "on", "strikes", "turns"}]
var seat := 0
var log: Array = []         # [[seat, points, penalty], ...]; 0 points is a farkle
var final_from := -1        # who reached the goal while the others still have a last turn
var winner := -1


static func new_seat(name: String = "") -> Dictionary:
	return {"name": name, "score": 0, "on": false, "strikes": 0, "turns": 0}


func over() -> bool:
	return winner >= 0


func leader() -> int:
	var best := 0
	for i in seats.size():
		if seats[i]["score"] > seats[best]["score"]:
			best = i
	return best


## The fewest points this seat may bank now.
func needed(i: int = seat) -> int:
	return 0 if seats[i]["on"] else int(house["open"])


func can_bank(points: int) -> bool:
	return points > 0 and not over() and points >= needed()


## The last turn: everybody but `final_from` has to pass the best score.
func is_final() -> bool:
	return final_from >= 0 and not over()


## Points this seat still needs to take the lead in its last turn.
func chase(i: int = seat) -> int:
	return int(seats[leader()]["score"]) - int(seats[i]["score"]) + R.STEP


## Ends the turn of the seat; 0 is a farkle. Returns the log entry.
func finish(points: int) -> Array:
	var s: Dictionary = seats[seat]
	var entry := [seat, points, 0]
	s["turns"] += 1
	if points > 0:
		s["score"] = mini(s["score"] + points, R.MAX_SCORE)
		s["on"] = true
		s["strikes"] = 0
	else:
		s["strikes"] += 1
		if s["strikes"] >= 3:
			s["strikes"] = 0
			entry[2] = mini(int(house["strikes"]), s["score"])
			s["score"] -= entry[2]
	log.append(entry)
	if log.size() > MAX_LOG:
		log.pop_front()
	if final_from < 0 and s["score"] >= house["goal"]:
		if house["last"] == 0 or seats.size() == 1:
			winner = seat
			return entry
		final_from = seat
	seat = (seat + 1) % seats.size()
	if final_from >= 0 and seat == final_from:
		winner = _front()
	return entry


## The best score; a tie goes to whoever had it first, counted from the seat that reached the goal.
func _front() -> int:
	var best := final_from
	for k in seats.size():
		var i := (final_from + k) % seats.size()
		if seats[i]["score"] > seats[best]["score"]:
			best = i
	return best


func race_dict() -> Dictionary:
	return {"house": house, "seats": seats, "seat": seat, "log": log, "final_from": final_from, "winner": winner}


## Reads race_dict() back; false (and nothing changed) when it is not one.
func race_from(v: Variant, most_seats: int) -> bool:
	if not v is Dictionary or not v.get("seats") is Array:
		return false
	var n: int = v["seats"].size()
	if n < 1 or n > most_seats:
		return false
	var people: Array = []
	for s in v["seats"]:
		if not s is Dictionary:
			return false
		var one := new_seat(str(s.get("name", "")).left(24))
		one["score"] = whole(s.get("score"), 0, R.MAX_SCORE)
		one["on"] = s.get("on") == true or one["score"] > 0
		one["strikes"] = whole(s.get("strikes"), 0, 2)
		one["turns"] = whole(s.get("turns"), 0, 1000000)
		people.append(one)
	var entries: Array = []
	if v.get("log") is Array:
		for e in v["log"].slice(-MAX_LOG):
			if e is Array and e.size() == 3:
				entries.append([whole(e[0], 0, n - 1), whole(e[1], 0, R.MAX_SCORE), whole(e[2], 0, 1000)])
	house = R.clean(v.get("house"))
	seats = people
	seat = whole(v.get("seat"), 0, n - 1)
	log = entries
	final_from = whole(v.get("final_from"), -1, n - 1, -1)
	winner = whole(v.get("winner"), -1, n - 1, -1)
	return true


static func whole(v: Variant, low: int, high: int, otherwise: int = 0) -> int:
	if (v is int or v is float) and is_finite(v) and v == floor(v):
		return clampi(int(v), low, high)
	return otherwise


static func faces(v: Variant, most: int = 6) -> Array:
	var out: Array = []
	if v is Array and v.size() <= most:
		for x in v:
			var d := whole(x, 0, 7)
			if d < 1 or d > 6:
				return []
			out.append(d)
	return out
