extends RefCounted
## The "?" sheet: the game in four drawn steps, the tickets, and a key of every mark on the screen. One tap closes it
## and gives focus back to the "?" button. No paragraph is longer than 25 words.

const HelpArt = preload("res://scripts/help_art.gd")
const I18n = preload("res://scripts/i18n.gd")

const STEPS := [
	["step_deal", "Everybody gets thirteen cards. The last one is turned up and shows the trumps."],
	["step_bid", "Say how many tricks you will win: take a ticket, or pass. The highest bid is played."],
	["step_follow", "Play a card of the suit that is led, if you have one. If not, play what you like."],
	["step_trick", "The highest card takes the trick, but any trump beats the other suits. Who takes it leads next."],
]
const TICKETS := [
	["bid_prop", "Prop: eight tricks with a partner. Whoever says cop is the partner."],
	["bid_solo", "Solo: five tricks, alone against three."],
	["bid_misere", "Misère: not a single trick, and there are no trumps."],
	["bid_abundance", "Abundance: nine tricks alone. You choose the trumps."],
	["bid_open", "Open misère: no trick either, and your cards lie open after the first one."],
	["bid_all", "All thirteen tricks alone, without trumps. You lead."],
]
const KEY := [
	["label", "Luggage label: the trumps. Crossed out, there are none."],
	["star", "Star: who plays the contract. The number is the tricks won."],
	["dealer", "Small card: who has dealt. The next one on the left speaks first and leads."],
	["ring", "Gold ring: the card that took the trick, or the one the hint means."],
	["hint", "Hint: the best move, and why. Imagined deals are kinder than real ones."],
	["back", "Take back your last card or bid."],
	["last", "Look at the last trick again."],
	["score", "Score, contracts, and whether the deal is fair."],
]
const NOTES := [
	"Each of the others pays you, or you pay each of them: solo 1, misère 2, abundance 3, open misère 4, all thirteen 6.",
	"With a partner, each of you wins or loses 1.",
	"The player who speaks first may still say cop after passing, if nobody else has.",
	"Winnie, Arthur and Ted see only their own cards, like you. They never know yours.",
	"There is no clock. Your turn waits, also when you close the game.",
]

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
	sheets.heading(v, "The tickets")
	for row in TICKETS:
		_row(v, "help_ticket", row[0], Vector2(92, 62), I18n.t(row[1]))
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
