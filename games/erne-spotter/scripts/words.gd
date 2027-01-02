extends RefCounted
## The word list (data/words.json): the short words crosswords reuse, each with an original clue.
## Row: [word, habitat, tier (1 = met most often), clue, field note]. English only, in every language.

const PATH := "res://data/words.json"
## Habitat key in the data -> its name in the game (a translated string).
const HABITATS := {
	"wild": "Wild things", "table": "Kitchen and table", "shore": "Shore and sea",
	"old": "Old words", "map": "On the map", "page": "Music and page",
	"green": "Green things", "things": "Bits and pieces", "myth": "Gods and legends", "talk": "Small talk",
}

static var _rows: Array = []
static var _by_word := {}
static var _order: Array = []


static func load_all() -> void:
	if not _rows.is_empty():
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if typeof(data) != TYPE_DICTIONARY:
		push_error("FAIL: cannot read " + PATH)
		return
	for row in data["words"]:
		var entry := {"word": String(row[0]), "habitat": String(row[1]), "tier": int(row[2]),
			"clue": String(row[3]), "note": String(row[4])}
		_rows.append(entry)
		_by_word[entry["word"]] = entry
	_order = data["groups"]


static func all() -> Array:
	load_all()
	return _rows


static func count() -> int:
	return all().size()


static func has(word: String) -> bool:
	load_all()
	return _by_word.has(word)


static func entry(word: String) -> Dictionary:
	load_all()
	return _by_word.get(word, {})


static func clue(word: String) -> String:
	return String(entry(word).get("clue", ""))


static func note(word: String) -> String:
	return String(entry(word).get("note", ""))


static func habitat(word: String) -> String:
	return String(entry(word).get("habitat", ""))


static func habitats() -> Array:
	load_all()
	return _order


static func in_habitat(key: String) -> Array:
	return all().filter(func(e: Dictionary) -> bool: return e["habitat"] == key).map(
		func(e: Dictionary) -> String: return e["word"])


## Words never met are offered most-met first. Within a tier the order is a fixed shuffle,
## so one habitat does not fill a whole corner and every phone starts the same way.
static func first_meeting_order() -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1867  # any fixed number
	var out: Array = []
	for tier in [1, 2, 3]:
		var words: Array = all().filter(func(e: Dictionary) -> bool: return e["tier"] == tier).map(
			func(e: Dictionary) -> String: return e["word"])
		for i in range(words.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var held: String = words[i]
			words[i] = words[j]
			words[j] = held
		out.append_array(words)
	# The first corner opens on the word the game is named for.
	out.erase("ERNE")
	out.push_front("ERNE")
	return out
