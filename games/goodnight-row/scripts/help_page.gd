extends RefCounted
## The "?" page: the game in three drawn steps, a key of every mark on the screen, and why the hint can be
## trusted. One tap closes it and gives focus back to the "?" button. No paragraph is longer than 25 words.

const HelpArt = preload("res://scripts/help_art.gd")
const Words = preload("res://scripts/words.gd")
const I18n = preload("res://scripts/i18n.gd")

const STEPS := [
	["step_press", "Press a window. It switches, and so do the windows right above, below and beside it."],
	["step_sleep", "When every shutter is closed, the house sleeps and the moon comes out."],
	["step_pot", "A flower pot marks a window you pressed. Press it again and the press is taken back."],
]
const KEY := [
	["lit", "Light on: this window is still awake."],
	["dark", "Shutters closed: this window sleeps."],
	["pot", "A flower pot: you pressed here."],
	["ring", "A frame: the hint points at this window."],
	["hint", "Hint: first it shows a window, then it presses it for you."],
	["undo", "One step back."],
	["again", "The house as it first stood."],
	["sign", "The street sign opens the row with all houses. You can begin anywhere."],
	["moon", "A moon over a house: asleep in the fewest presses."],
]
const WHY := [
	"Pressing a window twice changes nothing, and the order of presses never matters. So a house only asks which windows to press.",
	"The hint compares every set of windows that darkens the house, takes the smallest, and shows one window from it.",
]
const NOTES := [
	"Every house can be put to sleep.",
	"There is no clock. Every house stays as you leave it.",
]

var pages = null


func _init(p) -> void:
	pages = p


func open() -> void:
	var host = pages.host
	var v: VBoxContainer = pages.page("HelpPage", "How to play", host.help_btn)
	pages.help_root = v
	for step in STEPS:
		_row(v, "help_step", step[0], Vector2(104, 92), I18n.t(step[1]))
	pages.heading(v, "Key")
	for row in KEY:
		_row(v, "help_key", row[0], Vector2(60, 50), I18n.t(row[1]))
	pages.heading(v, "Why this window?").name = "WhyHeading"
	if host.ring >= 0 and not host.solved:
		pages.text(v, Words.sentence(host)).name = "WhyNow"
	for line in WHY:
		pages.text(v, I18n.t(line)).add_to_group("help_why")
	for note in NOTES:
		pages.text(v, I18n.t(note), 18)
	var close: Button = pages.button(v, I18n.t("Close"), pages.close_and_return, true)
	close.name = "CloseBelow"
	pages.focus_later(host.page_layer.find_child("CloseButton", true, false), true)


func _row(parent: Control, group: String, kind: String, dims: Vector2, line: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.add_to_group(group)
	parent.add_child(row)
	var a := HelpArt.new()
	a.kind = kind
	a.pal = pages.pal
	a.custom_minimum_size = dims
	a.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(a)
	var l: Label = pages.text(row, line)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
