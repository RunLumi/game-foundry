extends RefCounted
## "See how it was played": the finished hand, one page at a time. Page 0 shows all four hands as
## dealt, the passed cards raised; pages 1 to 13 show a trick each, every card with the reason the
## computer had for it. Only for a finished hand: before that a reason would give cards away.

const R = preload("res://scripts/rules.gd")
const Look = preload("res://scripts/kit/skin.gd")
const HandLog = preload("res://scripts/hand_log.gd")
const I18n = preload("res://scripts/i18n.gd")

const INK := Color("#2A1F24")
const SOFT_INK := Color("#5A4A50")
const CARD := Vector2(40, 56)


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
	var dir: int = log["dir"]
	Look.label(v, I18n.t("Keep your cards this hand") if dir == R.HOLD else I18n.t("Raised: the three cards passed on."), host.f_ui, 16, SOFT_INK)
	for s in 4:
		var title: String = host.seat_name(s)
		if dir != R.HOLD:
			title = I18n.t("%s, passing to %s") % [title, host.seat_name(R.pass_target(s, dir))]
		Look.label(v, title, host.f_ui_bold, 16, INK)
		var fan := Fan.new()
		v.add_child(fan)
		for c in R.sorted_hand(log["hands"][s]):
			var card: Control = sheets.mini_card(c)
			card.set_meta("raised", not log["passed"].is_empty() and c in log["passed"][s])
			card.set("lifted", card.get_meta("raised"))
			fan.add_child(card)


static func _trick(sheets, v: VBoxContainer, t: Dictionary) -> void:
	var host = sheets.host
	for i in 4:
		var seat: int = R.seat_of(t["leader"], i)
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
	Look.label(v, sheets.trick_line(t), host.f_ui_bold, 18, INK, HORIZONTAL_ALIGNMENT_CENTER)


## Thirteen small cards in one row, overlapping so that every rank and suit corner shows.
class Fan extends Container:
	func _init() -> void:
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		layout_direction = Control.LAYOUT_DIRECTION_LTR

	func _get_minimum_size() -> Vector2:
		return Vector2(0, CARD.y + 12.0)

	func _notification(what: int) -> void:
		if what != NOTIFICATION_SORT_CHILDREN:
			return
		var n := get_child_count()
		var step := minf(CARD.x + 4.0, (size.x - CARD.x - 4.0) / maxf(1.0, n - 1.0))
		for i in n:
			fit_child_in_rect(get_child(i), Rect2(Vector2(2.0 + i * step, 11.0), CARD))
