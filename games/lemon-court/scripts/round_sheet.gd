extends RefCounted
## The end of a round: who won, what it is worth, and who got what out of the bag, so that a player who
## thinks the others had the better tiles can see it, and play the same bag from the winner's seat.

const Tiles = preload("res://scripts/tiles.gd")
const Words = preload("res://scripts/words.gd")
const Look = preload("res://scripts/kit/skin.gd")
const I18n = preload("res://scripts/i18n.gd")

var sheets = null


func _init(s) -> void:
	sheets = s


func open() -> void:
	var host = sheets.host
	var r = host.game
	if not r.is_over():
		return
	host.seen_results()
	var v: VBoxContainer = sheets._sheet("RoundSheet", host.go_btn)
	Look.label(v, Words.outcome(host), host.f_title, 24, sheets.pal["ink"])
	# One column for each player: names and numbers are short in every language, the headings are not.
	var grid := GridContainer.new()
	grid.name = "Results"
	grid.columns = r.seats + 1
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 8)
	v.add_child(grid)
	_cell(grid, "", host.f_ui, 16, true)
	for s in r.seats:
		_cell(grid, Words.name_of(host, s), host.f_ui_bold, 18, false)
	var points: Array = r.points()
	for row in [[I18n.t("Points"), points.map(func(n: int) -> String: return "%+d" % n if n != 0 else "0")],
			[I18n.t("Taken"), r.drew.map(func(n: int) -> String: return str(n))], [I18n.t("Lemons"), r.lemons.map(func(n: int) -> String: return str(n))]]:
		_cell(grid, row[0], host.f_ui, 16, true)
		for s in r.seats:
			_cell(grid, row[1][s], host.f_ui_bold if s in r.winners else host.f_ui, 18, false)
	sheets.text(v, I18n.t("Taken: tiles from the bag after the first %d. Lemons: how many came to each.") % r.DEAL, 16)
	sheets.text(v, I18n.t("Rounds won: %d of %d. All your points: %d.") % [host.data["won"], host.data["played"], host.data["points"]])
	var next: Button = sheets.button(v, I18n.t("Next round"), func() -> void:
		sheets.close_sheets()
		host.new_round(), true)
	next.name = "NextButton"
	sheets.button(v, I18n.t("Same bag, other seat"), func() -> void:
		sheets.close_sheets()
		host.same_bag()).name = "SameBagButton"
	if not 0 in r.winners:  # after a win it is the next seat's hand, and the button says enough
		sheets.text(v, I18n.t("You get the hand that won this round, and the same tiles wait in the bag."), 16)
	sheets.button(v, I18n.t("Look at the table"), sheets.close_and_return).name = "CloseButton"
	sheets.focus_later(next, true)


func _cell(grid: Control, value: String, font: Font, px: int, heading: bool) -> void:
	var l: Label = Look.label(grid, value, font, px, sheets.pal["ink"], HORIZONTAL_ALIGNMENT_LEFT if heading else HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if heading else TextServer.AUTOWRAP_OFF
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_stretch_ratio = 1.3 if heading else 1.0
	l.custom_minimum_size.x = 76.0 if heading else 44.0
