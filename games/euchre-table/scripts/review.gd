extends RefCounted
## "See how it was played": the finished hand, one page at a time. Page 0 shows all four hands as
## dealt and who named trump; pages 1 to 5 show a trick each, every card with the reason the
## computer had for it. Only for a finished hand: before that a reason would give cards away.

const R = preload("res://scripts/rules.gd")
const Look = preload("res://scripts/kit/skin.gd")
const HandLog = preload("res://scripts/hand_log.gd")
const I18n = preload("res://scripts/i18n.gd")

const INK := Color("#1C2230")
const SOFT_INK := Color("#455170")


static func build(sheets, v: VBoxContainer, at: int) -> void:
	var host = sheets.host
	var log: Dictionary = host.hand_log
	var last: int = log["tricks"].size()
	at = clampi(at, 0, last)
	v.name = "ReviewSheet"
	Look.label(v, I18n.t("The deal") if at == 0 else I18n.t("Trick %d of %d") % [at, last], host.f_title, 28, INK)
	if at == 0:
		_deal(sheets, v, log)
	else:
		_trick(sheets, v, log["tricks"][at - 1])
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	var before: Button = sheets.button(row, I18n.t("Before"), func() -> void: sheets.open_review(at - 1))
	before.name = "ReviewBefore"
	before.disabled = at == 0
	var after: Button = sheets.button(row, I18n.t("After"), func() -> void: sheets.open_review(at + 1), at < last)
	after.name = "ReviewAfter"
	after.disabled = at == last
	var done: Button = sheets.button(v, I18n.t("Back"), sheets.back, at == last)
	sheets.focus_later(after if at < last else done)


static func _deal(sheets, v: VBoxContainer, log: Dictionary) -> void:
	var host = sheets.host
	for s in 4:
		_cards_row(sheets, v, host.seat_name(s), R.sorted_hand(log["hands"][s]))
	_cards_row(sheets, v, I18n.t("Turned card"), [log["kitty"][0]])
	for c in log["calls"]:
		if int(c[1]) >= 0:
			Look.label(v, host.call_line(int(c[0]), int(c[1]), int(c[2]) == 1), host.f_ui_bold, 18, INK)


static func _cards_row(sheets, v: VBoxContainer, title: String, cards: Array) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	v.add_child(row)
	var l := Look.label(row, title, sheets.host.f_ui_bold, 16, INK)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for c in cards:
		row.add_child(sheets.mini_card(c))


static func _trick(sheets, v: VBoxContainer, t: Dictionary) -> void:
	var host = sheets.host
	for i in t["cards"].size():
		var seat: int = t["seats"][i]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		v.add_child(row)
		var card: Control = sheets.mini_card(t["cards"][i], seat == t["winner"])
		card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(card)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 0)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(col)
		Look.label(col, host.seat_name(seat), host.f_ui_bold, 16, INK)
		var why := HandLog.why_text(t["why"][i])
		if why != "":
			Look.label(col, why, host.f_ui, 16, SOFT_INK)
	Look.label(v, sheets.won_by(t["winner"]), host.f_ui_bold, 18, INK, HORIZONTAL_ALIGNMENT_CENTER)
