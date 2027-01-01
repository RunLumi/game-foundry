extends RefCounted
## Was it you or the dice? The look back at a finished box, and what the dial means.

const Rules = preload("res://scripts/rules.gd")
const Box = preload("res://scripts/box.gd")
const Dice = preload("res://scripts/dice.gd")
const Words = preload("res://scripts/words.gd")
const I18n = preload("res://scripts/i18n.gd")
const Pictures = preload("res://scripts/pictures.gd")
const Look = preload("res://scripts/kit/skin.gd")

var sheets = null


func _init(s) -> void:
	sheets = s


func open() -> void:
	var host = sheets.host
	var a := Box.account(host.box)
	var v: VBoxContainer = sheets._sheet("AccountSheet", host.side_btn)
	sheets.heading(v, "You or the dice?", 24)
	_sum(v, "StartRow", I18n.t("Forecast at the start"), I18n.one_decimal(a["start"]))
	# What is shown adds up: the dice take the rounding of the other rows.
	_sum(v, "DiceRow", I18n.t("The dice"), _signed(a["left"] - snappedf(a["start"], 0.1) - snappedf(a["choices"], 0.1)))
	_sum(v, "ChoiceRow", I18n.t("Your choices"), _signed(a["choices"]))
	_sum(v, "LeftRow", I18n.t("Left standing"), str(a["left"]), true)
	if a["worst"] < 0:
		sheets.text(v, I18n.t("Every choice was the best one. The rest was the dice.")).name = "Verdict"
	else:
		sheets.text(v, I18n.t("Your choices can only cost points. The marked roll cost the most.")).name = "Verdict"
	sheets.heading(v, "Roll by roll")
	for i in a["lines"].size():
		_roll(v, i, a["lines"][i], i == a["worst"])
	if host.mode == "alone":
		var again: Button = sheets.button(v, I18n.t("The same dice again"), func() -> void:
			sheets.close_sheets()
			host.play_again(), true)
		again.name = "AgainButton"
		sheets.text(v, I18n.t("A box with the same dice is not counted in the log."), 16)
	var close: Button = sheets.button(v, I18n.t("Close"), sheets.close_and_return)
	close.name = "CloseButton"
	sheets.focus_later(close, true)


static func _signed(x: float) -> String:
	if absf(x) < 0.05:
		return I18n.one_decimal(0.0)
	return ("+" if x > 0.0 else "−") + I18n.one_decimal(absf(x))


func _sum(v: Control, node_name: String, what: String, value: String, strong: bool = false) -> void:
	var row := HBoxContainer.new()
	row.name = node_name
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	var l: Label = sheets.text(row, what, 18)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var n: Label = Look.label(row, value, sheets.host.f_num, 26 if strong else 21, sheets.pal["ink"])
	n.autowrap_mode = TextServer.AUTOWRAP_OFF
	n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	n.size_flags_horizontal = Control.SIZE_SHRINK_END


## The dice, what went down for them, and the better way when there was one.
func _roll(v: Control, i: int, line: Dictionary, marked: bool) -> void:
	var host = sheets.host
	var panel := PanelContainer.new()
	panel.name = "Roll_%d" % i
	panel.add_theme_stylebox_override("panel", Look.box(sheets.pal["panel"], 10, sheets.pal["ring"] if marked else sheets.pal["guide"], 3 if marked else 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(10, 6, 10, 6)))
	v.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	panel.add_child(row)
	var pair := Dice.pair(host.box["seed"], i)
	var art := Control.new()
	art.custom_minimum_size = Vector2(82, 44)
	art.layout_direction = Control.LAYOUT_DIRECTION_LTR
	art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	art.draw.connect(func() -> void:
		art.draw_style_box(Look.box(sheets.pal["well"], 7), Rect2(0, 0, 82, 44))
		for k in line["dice"]:
			var x: float = 21.0 if line["dice"] == 1 else 2.0 + k * 38.0
			Pictures.die(art, pair[k], k, Rect2(x, 2, 40, 40)))
	row.add_child(art)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 2)
	row.add_child(words)
	var what: String = I18n.t("Nothing makes %d.") % line["total"] if line["down"] == 0 else "%d = %s" % [line["total"], Words.added(line["down"])] if line["down"] & (line["down"] - 1) else str(line["total"])
	Look.label(words, what, host.f_ui_bold, 18, sheets.pal["ink"])
	if line["by_dice"] > 0.005:
		sheets.text(words, I18n.t("Better: %s. This cost %s.") % [I18n.t("One die") if line["best_dice"] == 1 else I18n.t("Two dice"), I18n.one_decimal(maxf(0.1, line["by_dice"]))], 18)
	if line["cost"] - line["by_dice"] > 0.005:
		sheets.text(words, I18n.t("Better: %s. This cost %s.") % [Words.added(line["best"]), I18n.one_decimal(maxf(0.1, line["cost"] - line["by_dice"]))], 18)


func open_dial() -> void:
	var host = sheets.host
	var v: VBoxContainer = sheets._sheet("DialSheet", host.help_btn)
	var size: int = host.box["size"]
	sheets.heading(v, "The forecast", 24)
	if host.mode == "known":
		sheets.text(v, I18n.t("With known rolls there is no chance. The dial counts the points that still stand."))
	elif host.over:
		sheets.text(v, I18n.t("The box is over. The dial shows what you leave."))
	else:
		var up: int = host.up
		if Box.waiting(host.box):
			up ^= Rules.best_way(size, up, Box.total(host.box))
		var shuts := 100.0 * Rules.shut_chance(size, up)
		# One paragraph, because both halves speak of the same way to play.
		sheets.text(v, I18n.t("When you take the best way from here, %s points stay up on average.") % I18n.one_decimal(host.forecast()) + " "
			+ I18n.t("The box shuts %s times in 100.") % ("< " + I18n.one_decimal(0.1) if shuts > 0.0 and shuts < 0.1 else I18n.one_decimal(shuts))).name = "DialLine"
		sheets.text(v, I18n.t("It is worked out exactly from every possible roll. It knows no more about the next dice than you do."))
	sheets.text(v, I18n.t("The sky in the lid shows the same: the clearer, the fewer points."))
	var close: Button = sheets.button(v, I18n.t("Close"), sheets.close_and_return, true)
	close.name = "CloseButton"
	sheets.focus_later(close, true)
