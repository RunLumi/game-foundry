extends RefCounted
## States for tests, captures and store pictures. No effect on play.

const Papers = preload("res://scripts/papers.gd")
const Rules = preload("res://scripts/rules.gd")
const Save = preload("res://scripts/save.gd")


static func reset(h, _seed: int) -> void:
	h.sheets.close_sheets()
	var lang: String = h.data["lang"]
	var look: String = h.data["look"]
	h.data = Save.defaults()
	h.data["lang"] = lang
	h.data["look"] = look
	h.data["coach"] = Save.COACH_STEPS
	h.data["open"] = "en:7:3"
	h._enter()
	h._show_paper()


static func show(h, id: String, words: int) -> void:
	reset(h, 0)
	h.data["open"] = id
	h.data["set"] = Papers.about(id)["set"]
	h._enter()
	h._show_paper()
	play(h, words)


## Writes `n` more words of the answer, the way a player would: each next to one that stands.
static func play(h, n: int) -> void:
	for _k in n:
		if h.over:
			return
		var s: Dictionary = Rules.advice(h.paper, h.placed, h.chosen)
		h._choose(s["slot"])
		h.put(s["word"])


static func enter(h, what: String) -> void:
	match what:
		"first":
			reset(h, 0)
			h.data["coach"] = 0
			h.data["open"] = "en:5:0"
			h._enter()
			h._show_paper()
		"small":
			show(h, "en:7:20", 4)
		"mid", "medium":
			show(h, "en:9:30", 6)
		"large":
			show(h, "en:11:40", 11)
		"number":
			show(h, "num:9:30", 6)
		"numberlarge":
			show(h, "num:11:35", 10)
		"hint1", "hint2", "numhint1", "numhint2":
			show(h, "num:9:24" if what.begins_with("num") else "en:9:24", 5)
			h.on_hint()
			if what.ends_with("2"):
				h.on_hint()
		"clash":
			show(h, "en:9:24", 5)
			for w in h.paper["words"].size():
				if h.paper["words"][w].length() == h.length and not w in h.placed and not w in h.fitting():
					h.put(w)
					break
		"solved", "end":
			show(h, "en:9:12", 99)
		"endhint":
			show(h, "en:7:2", 2)
			h.on_hint()
			play(h, 99)
		"papers":
			_shelf(h)
			h.sheets.open_papers()
		"menu":
			h.sheets.open_menu()
		"help":
			h.sheets.open_help()
		"languages":
			h.sheets.open_languages()


## A shelf of somebody who has played for a while.
static func _shelf(h) -> void:
	show(h, "en:9:30", 6)
	for i in 30:
		h.data["done"]["en:9:%d" % i] = 1 if i % 5 == 3 else 2
	for i in 40:
		h.data["done"]["en:7:%d" % i] = 2
	for id in Papers.recent("en", Papers.today(), 12).slice(1):
		h.data["done"][id] = 2
