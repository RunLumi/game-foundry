extends RefCounted
## Every sentence the play screen says, as complete English sentences for I18n.t. Words and numbers have their own.
## Host is main.gd.

const I18n = preload("res://scripts/i18n.gd")
const Papers = preload("res://scripts/papers.gd")
const Rules = preload("res://scripts/rules.gd")

const COACH := [
	["Tap a word below. It is written where the marker is.", "Tap a number below. It is written where the marker is."],
	["Where two places cross, they share the square. Tap a square to choose its place.", "Where two places cross, they share the square. Tap a square to choose its place."],
	["Every word is used once. The lamp helps when you are stuck.", "Every number is used once. The lamp helps when you are stuck."],
]
## First where to look and why, then which word.
const HINTS := {
	"only_word": [["Look here: only one word of the list still fits.", "Look here: only one number of the list still fits."],
		["Only %s fits here.", "Only %s fits here."]],
	"only_place": [["Look at the list: one of these words has only one place left.", "Look at the list: one of these numbers has only one place left."],
		["%s fits nowhere else.", "%s fits nowhere else."]],
	"ahead": [["Look here and think one step ahead: what would be left for the places that cross?", "Look here and think one step ahead: what would be left for the places that cross?"],
		["Only %s leaves a word for every place that crosses.", "Only %s leaves a number for every place that crosses."]],
	"look": [["Look here: few words still fit.", "Look here: few numbers still fit."],
		["%s belongs here.", "%s belongs here."]],
	"wrong": [["One word fits here, but it belongs somewhere else.", "One number fits here, but it belongs somewhere else."],
		["Take %s out of this place.", "Take %s out of this place."]],
}
const SAID := {
	"clash": ["%s does not fit: the square already has %s.", "%s does not fit: the square already has %s."],
	"printed": ["This word is printed. It stays.", "This number is printed. It stays."],
	"none": ["No unused word fits here. Something around it is not right.", "No unused number fits here. Something around it is not right."],
	"back": ["Your page is as you left it.", "Your page is as you left it."],
	"cleared": ["A clean page. Undo brings everything back.", "A clean page. Undo brings everything back."],
}
## The region of the device decides how an English date is written. Captures for the US listing set it.
static var region := OS.get_locale()

const SIZE_NAMES := {5: "Pocket", 7: "Small", 9: "Medium", 11: "Large"}


static func two(h, pair: Array) -> String:
	return I18n.t(pair[1] if h.numbers else pair[0])


static func sentence(h) -> String:
	if h.over:
		return I18n.t("Solved on your own.") if h.data["done"].get(h.paper["id"], 2) == 2 else I18n.t("Solved with a hint.")
	if not h.hint.is_empty():
		var s := two(h, HINTS[h.hint["kind"]][h.hint["level"]])
		return s % h.paper["words"][h.hint["word"]] if h.hint["level"] == 1 else s
	if h.said == "clash":
		return two(h, SAID["clash"]) % h.clash
	if h.data["coach"] < COACH.size():
		return two(h, COACH[h.data["coach"]])
	if h.said != "":
		return two(h, SAID[h.said])
	return place(h)


## "Across · 7 letters"
static func place(h) -> String:
	var slot: Array = h.paper["slots"][h.chosen]
	return (I18n.t("Across") if Rules.is_across(slot) else I18n.t("Down")) + " · " + length(h.numbers, slot.size())


static func length(numbers: bool, n: int) -> String:
	return I18n.t("%d digits" if numbers else "%d letters") % n


## What a screen reader says about the chosen place: "Across, 5 letters: C, empty, A".
static func spoken(h) -> String:
	var out := place(h) + ": "
	var parts: Array = h.paper["slots"][h.chosen].map(func(c: int) -> String: return h.letters[c] if h.letters[c] != "" else I18n.t("empty"))
	return out + ", ".join(parts)


## The line under the game's name.
static func title(h) -> String:
	return paper_name(h.paper["id"])


static func paper_name(id: String) -> String:
	var a := Papers.about(id)
	if a["day"] > 0:
		return I18n.t("Today's paper") if a["day"] == Papers.today() else day_name(a["day"])
	return I18n.t(SIZE_NAMES[a["size"]]) + " " + str(a["n"])


## A date in figures, in the order of the player's language: 1/4 in American English, 4.1. in German, 4/1 elsewhere.
static func day_name(day: int) -> String:
	var d := Time.get_date_dict_from_unix_time(day)
	var lang := TranslationServer.get_locale()
	var code := lang.split("_")[0]
	if code in ["ja", "zh", "ko"]:
		return "%d/%d" % [d["month"], d["day"]]
	if code in ["de", "da", "nb", "fi", "cs", "sk", "sl", "hr", "sr", "et", "is", "pl", "ru", "uk", "be", "bg", "mk", "ro", "lv", "tr", "az", "hy", "ka", "kk", "ky", "sq", "rm"]:
		return "%d.%d." % [d["day"], d["month"]]
	if code == "en" and not (region.begins_with("en_") and not region.contains("US")):
		return "%d/%d" % [d["month"], d["day"]]
	if code in ["hu", "lt", "mn", "fa", "eu"] or lang == "fr_CA":
		return "%02d-%02d" % [d["month"], d["day"]]
	return "%d/%d" % [d["day"], d["month"]]


## The second line of a finished paper.
static func after(h) -> String:
	if Papers.about(h.paper["id"])["day"] == Papers.today():
		return I18n.t("Tomorrow's paper comes at midnight.")
	return I18n.t("Finished papers: %d") % h.data["done"].size()
