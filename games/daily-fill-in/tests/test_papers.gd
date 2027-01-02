extends SceneTree
## Every paper of every set can be finished with the three reasons the hints give, each named word is right, and names,
## books and days hold together. tools/levelgen/fill_in_papers.py --verify checks the single answer a second way.

const Check = preload("res://tests/check.gd")
const Rules = preload("res://scripts/rules.gd")
const Papers = preload("res://scripts/papers.gd")

const PARTS := 4
var part := 0
var t := Check.new()


func _initialize() -> void:
	if part == 0:
		names()
		days()
	var reasons := {}
	var k := 0
	for s in Papers.SETS:
		var ids: Array = range(Papers.content(s[0])["days"].size()).map(func(i: int) -> String: return "%s:d:%d" % [s[0], i])
		for size in Papers.SIZES:
			ids.append_array(Papers.book(s[0], size).filter(func(id: String) -> bool: return id.contains(":")))
		for id in ids:
			k += 1
			if k % PARTS == part:
				solve(id, reasons)
	for r in ["only_word", "only_place", "ahead"]:
		t.that(reasons.get(r, 0) > 10, "papers need the reason %s (%d)" % [r, reasons.get(r, 0)])
	t.that(not reasons.has("look"), "no paper needs a guess")
	t.finish(self, "papers %d" % part)


func solve(id: String, reasons: Dictionary) -> void:
	var p := Papers.open(id)
	var n: int = p["n"]
	t.that(p["grid"].length() == n * n and p["start"] >= 0 and not -1 in p["answer"], "%s: whole" % id)
	t.that(p["slots"].size() == p["words"].size(), "%s: as many words as places" % id)
	var placed := Rules.blank(p)
	var near := -1
	while -1 in placed:
		var s := Rules.advice(p, placed, near)
		if s["word"] != p["answer"][s["slot"]] or s["kind"] == "look":
			t.that(false, "%s: %s" % [id, str(s)])
			return
		reasons[s["kind"]] = reasons.get(s["kind"], 0) + 1
		placed[s["slot"]] = s["word"]
		near = (s["slot"] + 1) % placed.size()
	t.that(Rules.complete(p, placed), "%s: solved" % id)


func names() -> void:
	for bad in [null, 7, "", "390", "-1", "007", "en", "en:7", "en:7:40", "en:8:1", "xx:7:1", "en:7:x", "en:d:-1", "en:7:01", "num:5:24"]:
		t.that(Papers.about(bad).is_empty(), "%s names nothing" % str(bad))
	t.that(Papers.about("0") == {"set": "en", "size": 5, "n": 25, "day": 0}, "the first old paper follows the new ones")
	t.that(Papers.about("96")["day"] > 0 and Papers.about("97") == {"set": "en", "size": 5, "n": 95, "day": 0} and Papers.about("389")["n"] == 387, "old days that new ones replace are papers of the book")
	t.that(Papers.count("en", 5) == 387 and Papers.count("num", 5) == 24, "pocket books")
	t.that(Papers.book("en", 5).map(func(id: String) -> int: return Papers.about(id)["n"]) == range(1, 388), "numbered without a gap")
	for s in Papers.SETS:
		var all := {}
		for size in Papers.SIZES:
			for id in Papers.book(s[0], size):
				var a := Papers.about(id)
				t.that(a["set"] == s[0] and a["size"] == size and not all.has(id), "%s: its name leads back to its book" % id)
				all[id] = true


func days() -> void:
	var monday := Papers.FIRST_DAY
	t.that(Time.get_date_dict_from_unix_time(monday)["weekday"] == Time.WEEKDAY_MONDAY, "the first new day is a Monday")
	t.that(Papers.of_day("en", monday) == "en:d:0" and Papers.of_day("en", monday - Papers.DAY) == "96", "new days follow the old ones")
	t.that(Papers.of_day("num", monday - Papers.DAY) == "" and Papers.of_day("en", Papers.OLD_FIRST_DAY - 1) == "", "no paper before the first")
	t.that(Papers.about("70")["day"] == Papers.OLD_FIRST_DAY, "the old daily papers keep their date")
	t.that(Papers.about("en:d:6")["size"] == 11 and Papers.about("en:d:7")["size"] == 7, "large on Sunday, small on Monday")
	t.that(Papers.recent("num", monday + 2 * Papers.DAY, 30) == ["num:d:2", "num:d:1", "num:d:0"], "recent papers, today first")
	var far := Papers.open("fr:d:800") if Papers.content("fr")["days"].size() > 0 else {}
	t.that(not far.is_empty() and far["n"] == Papers.about("fr:d:800")["size"], "after a year the papers come round again, each on its weekday")
