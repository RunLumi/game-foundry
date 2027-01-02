extends RefCounted
## The "?" sheet: the game in four drawn steps, the five-card plays from low to high, the house rules in force, and a
## key of every mark on the screen. One tap closes it and gives focus back. No paragraph is longer than 25 words.

const HelpArt = preload("res://scripts/help_art.gd")
const I18n = preload("res://scripts/i18n.gd")

const STEPS := [
	["step_goal", "Everybody gets thirteen cards. Be the first to get rid of yours."],
	["step_sets", "Play one card, a pair, three of a kind or five cards that belong together."],
	["step_beat", "The next player needs as many cards, but higher ones, or passes. Three is the lowest, two the highest."],
	["step_round", "When nobody goes higher, whoever played last starts again with anything."],
]
const FIVES := [
	["five_straight", "Straight: five in a row."],
	["five_flush", "Flush: five of one suit."],
	["five_full", "Full house: three of a kind and a pair."],
	["five_quads", "Four of a kind, and any other card."],
	["five_royal", "Straight flush: five in a row of one suit."],
]
const HOUSE := {
	"hk": [
		["order_hk", "Hong Kong: between equal cards, spades beat hearts, hearts beat clubs, clubs beat diamonds."],
		["flush_hk", "The flush with the highest card wins."],
		["wheel", "Ace to five is the highest straight, two to six the next. Jack to two is none."],
	],
	"manila": [
		["order_manila", "Manila: between equal cards, diamonds beat hearts, hearts beat spades, spades beat clubs."],
		["flush_manila", "The flush in the higher suit wins, then the highest card."],
		["broadway", "Jack to two is the highest straight. Ace to five and two to six are none."],
	],
}
const KEY := [
	["storey", "The house: each play of this round is a storey. The top one has to be beaten."],
	["flag", "Flag on the roof: nobody went higher. Its color is the winner of the round."],
	["door", "A door: how many cards a neighbor holds. A frame means it is their turn."],
	["shutter", "Shutter down: has passed."],
	["bell", "Bell: only one card left."],
	["hint", "Hint: lifts a good play and says why."],
	["ways", "Lifts what you can play, one after another."],
	["back", "Take back your last move."],
	["score", "Score, and whether the deal is fair."],
]
const NOTES := [
	"Who holds the lowest card begins the hand and has to play it. Any card may be your last.",
	"Each card you still hold costs 1 point. From ten cards on each costs 2, and all thirteen cost 39.",
	"After a hand you can play the same deal again with the cards of a neighbor. It changes nothing in the match.",
	"Mei, Bo and Rosa see only their own cards, like you. They never know yours.",
	"There is no clock. Your turn waits, also when you close the game.",
]
const LOCKS := {true: "Who passes is out until the next round.", false: "Who passes may still play later in the same round."}

var sheets = null


func _init(s) -> void:
	sheets = s


func open() -> void:
	var host = sheets.host
	var v: VBoxContainer = sheets._sheet("HelpSheet", host.help_btn)
	sheets.help_root = v
	sheets.heading(v, "How to play", 24)
	for step in STEPS:
		_row(v, "help_step", step[0], Vector2(104, 84), I18n.t(step[1]))
	sheets.heading(v, "Five cards, from low to high")
	for row in FIVES:
		_row(v, "help_five", row[0], Vector2(112, 50), I18n.t(row[1]))
	sheets.heading(v, "House rules")
	for row in HOUSE[host.game.rules]:
		_row(v, "help_house", row[0], Vector2(112, 50), I18n.t(row[1]))
	sheets.text(v, I18n.t(LOCKS[host.game.locks]), 18)
	sheets.heading(v, "Key")
	for row in KEY:
		_row(v, "help_key", row[0], Vector2(60, 52), I18n.t(row[1]))
	for note in NOTES:
		sheets.text(v, I18n.t(note), 18)
	var close: Button = sheets.button(v, I18n.t("Close"), sheets.close_and_return, true)
	close.name = "CloseButton"
	sheets.focus_later(close, true)


func _row(parent: Control, group: String, kind: String, dims: Vector2, line: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.add_to_group(group)
	parent.add_child(row)
	var a := HelpArt.new()
	a.kind = kind
	a.pal = sheets.pal
	a.num_font = sheets.host.f_num
	a.custom_minimum_size = dims
	a.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(a)
	var l: Label = sheets.text(row, line)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
