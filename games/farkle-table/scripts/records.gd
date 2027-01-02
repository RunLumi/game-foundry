extends RefCounted
## What is remembered from match to match, the save file, and the backup text.

const Match = preload("res://scripts/match.gd")
const Pad = preload("res://scripts/pad.gd")
const R = preload("res://scripts/rules.gd")
const SAVE := "user://playtest_v1.json"
const BACKUP := "FARKLE-TABLE-1:"

var games := 0
var wins: Array = [0, 0, 0, 0]
var best_turn := 0
var fewest_turns := 0
var history: Array = []                                  # [[won, my score, best other, my turns], ...]
var faces: Array = [[0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 0, 0]]  # dice rolled: yours, the computers'
var farkles: Array = [0, 0]
var expected: Array = [0.0, 0.0]                         # farkles the odds promise for those rolls


func count_roll(mine: bool, dice: Array, house: Dictionary, farkled: bool) -> void:
	var k := 0 if mine else 1
	for d in dice:
		faces[k][d - 1] += 1
	farkles[k] += 1 if farkled else 0
	expected[k] += R.bust_probability(dice.size(), house)


func to_dict() -> Dictionary:
	return {"games": games, "wins": wins, "best_turn": best_turn, "fewest_turns": fewest_turns, "history": history,
		"faces": faces, "farkles": farkles, "expected": expected}


func from_dict(v: Variant) -> void:
	if not v is Dictionary:
		return
	games = Match.whole(v.get("games"), 0, 1000000)
	best_turn = Match.whole(v.get("best_turn"), 0, R.MAX_SCORE)
	fewest_turns = Match.whole(v.get("fewest_turns"), 0, 100000)
	wins = _list(v.get("wins"), 4)
	farkles = _list(v.get("farkles"), 2)
	if v.get("faces") is Array and v["faces"].size() == 2:
		faces = [_list(v["faces"][0], 6), _list(v["faces"][1], 6)]
	expected = Match._numbers(v.get("expected"), 2)
	history = []
	if v.get("history") is Array:
		for h in v["history"].slice(0, 5):
			if h is Array and h.size() == 4:
				history.append([h[0] == true, Match.whole(h[1], 0, R.MAX_SCORE), Match.whole(h[2], 0, R.MAX_SCORE), Match.whole(h[3], 0, 100000)])


static func _list(v: Variant, n: int) -> Array:
	var out: Array = []
	for i in n:
		out.append(Match.whole(v[i], 0, 1000000000) if v is Array and i < v.size() else 0)
	return out


## The state of version 1.0 (see tests/test_old_save.gd) as one of today; others come back unchanged.
static func upgraded(s: Dictionary) -> Dictionary:
	if s.has("match") or not s.get("scores") is Array or s["scores"].size() != 2:
		return s
	var house := R.preset("table")
	house["goal"] = Match.whole(s.get("target"), 3000, 10000, 10000)
	var brain := Match.whole(s.get("personality"), 0, 2, 1) if s.get("cpu") == true else Match.PERSON
	var m := Match.new()
	m.start(R.clean(house), [Match.PERSON, brain])
	m.traced = false
	for i in 2:
		m.seats[i]["score"] = Match.whole(s["scores"][i], 0, R.MAX_SCORE)
		m.seats[i]["on"] = m.seats[i]["score"] > 0
	var turns := Match.whole(s.get("turns"), 0, 100000)
	m.seats[0]["turns"] = (turns + 1) / 2
	m.seats[1]["turns"] = turns / 2
	m.seat = Match.whole(s.get("turn"), 0, 1)
	for i in 2:
		if m.seats[i]["score"] >= m.house["goal"]:
			m.winner = i
	if not m.over() and brain == Match.PERSON or m.seat == 0:
		m.left = Match.whole(s.get("left"), 1, 6, 6)
		m.points = Match.whole(s.get("points"), 0, R.MAX_SCORE)
		m.kept = Match.faces(s.get("kept_faces"))
		m.dice = Match.faces(s.get("dice"))
		m.roll_no = 1 if m.points > 0 or not m.dice.is_empty() else 0
	var history_: Array = []
	var line := RegEx.create_from_string("^(.+) · ([\\d,]+) to ([\\d,]+) · (\\d+) turn")
	for text in s.get("matches", []) if s.get("matches") is Array else []:
		var found := line.search(str(text))
		if found != null:
			var first: bool = found.get_string(1) in ["You", "Player 1"]
			var high := int(found.get_string(2).replace(",", ""))
			var low := int(found.get_string(3).replace(",", ""))
			history_.append([first, high if first else low, low if first else high, (int(found.get_string(4)) + 1) / 2])
	var old_wins: Array = _list(s.get("wins"), 3)
	return {"match": m.to_dict(), "house": m.house, "chosen": m.brains.slice(1), "coach": s.get("coach", 0), "mask": s.get("mask", 0),
		"reduced_motion": s.get("reduced_motion", false),
		"records": {"wins": old_wins + [0], "best_turn": s.get("best_turn", 0), "fewest_turns": (Match.whole(s.get("fewest_turns"), 0, 100000) + 1) / 2,
			"history": history_, "games": maxi(history_.size(), old_wins[0] + old_wins[1] + old_wins[2])}}


static func read() -> Dictionary:
	for path in [SAVE, SAVE + ".bak"]:
		if not FileAccess.file_exists(path):
			continue
		var f := FileAccess.open(path, FileAccess.READ)
		if f == null or f.get_length() > 4000000:
			continue
		var found := parse(f.get_as_text())
		if not found.is_empty():
			return found
	return {}


static func parse(text: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary:
		return {}
	var v: Dictionary = json.data
	return upgraded(v["state"]) if v.get("version") == 1 and v.get("state") is Dictionary else {}


## Writes beside the old file first, so a full phone or a crash leaves one good save.
static func write(state: Dictionary) -> bool:
	var f := FileAccess.open(SAVE + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("Save failed: %s" % FileAccess.get_open_error())
		return false
	var done := f.store_string(text_of(state))
	f.flush()
	var clean := f.get_error() == OK
	f.close()
	if not done or not clean:
		return false
	var at := ProjectSettings.globalize_path(SAVE)
	if FileAccess.file_exists(SAVE):
		DirAccess.copy_absolute(at, at + ".bak")
	return DirAccess.rename_absolute(at + ".tmp", at) == OK


static func text_of(state: Dictionary) -> String:
	return JSON.stringify({"version": 1, "state": state}, "", true, true)


static func backup(state: Dictionary) -> String:
	var bytes := text_of(state).to_utf8_buffer()
	return "%s%d:%s" % [BACKUP, bytes.size(), Marshalls.raw_to_base64(bytes.compress(FileAccess.COMPRESSION_DEFLATE))]


## The state in a backup text, or {} when it is none.
static func from_backup(text: String) -> Dictionary:
	# Notes and mail programs may break a long line.
	var whole := RegEx.create_from_string("\\s").sub(text, "", true)
	var parts := whole.trim_prefix(BACKUP).split(":")
	if not whole.begins_with(BACKUP) or parts.size() != 2 or not parts[0].is_valid_int():
		return {}
	var size := int(parts[0])
	if size < 2 or size > 4000000 or not RegEx.create_from_string("^[A-Za-z0-9+/=]+$").search(parts[1]):
		return {}
	var packed := Marshalls.base64_to_raw(parts[1])
	return {} if packed.is_empty() else parse(packed.decompress(size, FileAccess.COMPRESSION_DEFLATE).get_string_from_utf8())
