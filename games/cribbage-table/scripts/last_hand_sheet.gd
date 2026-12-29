extends RefCounted
## The last-hand sheet: your throw among the fifteen possible ones, then every hand that was
## counted, line by line. It names the place and the better cards and passes no judgment.

const R = preload("res://scripts/rules.gd")
const Look = preload("res://scripts/kit/skin.gd")
const I18n = preload("res://scripts/i18n.gd")
const Hud = preload("res://scripts/hud.gd")
const LastHand = preload("res://scripts/last_hand.gd")
const CountLines = preload("res://scripts/count_lines.gd")
const INK := Color("#2A1E17")
const SOFT_INK := Color("#5A4636")
const PALE := Color("#F3DFC0")
const EDGE := Color("#B98B52")
const COLUMN := 58.0
const SHOWN := 3


static func build(s, v: VBoxContainer, h: Dictionary) -> void:
	var host = s.host
	Look.label(v, I18n.t("Your throw"), host.f_title, 28, INK)
	var report := LastHand.throw_report(h)
	var place: int = report["place"]
	var verdict := I18n.t("The best of the 15 throws.") if place == 1 else I18n.t("Number %d of the 15 throws.") % place
	Look.label(v, verdict, host.f_ui_bold, 20, INK).name = "Verdict"
	_throws(s, v, report, h["dealer"] == 0)
	var stages := [[h["kept"][1 - h["dealer"]], 1 - h["dealer"]], [h["kept"][h["dealer"]], h["dealer"]], [h["crib"], h["dealer"]]]
	for stage in int(h["counts"]):
		var p: int = stages[stage][1]
		_hand(s, v, Hud.whose_crib(p) if stage == 2 else Hud.whose_hand(p), stages[stage][0], h["starter"], stage == 2)
	s.focus_later(s.button(v, I18n.t("Close"), s._close_and_return, true))


## The three best throws and yours, with what each is worth on average.
static func _throws(s, v: VBoxContainer, report: Dictionary, own: bool) -> void:
	var host = s.host
	var head := HBoxContainer.new()
	v.add_child(head)
	var first := Look.label(head, "", host.f_ui, 16, SOFT_INK)
	first.custom_minimum_size.x = 88
	first.size_flags_horizontal = Control.SIZE_FILL
	for name in [I18n.t("Hand"), I18n.t("Crib"), I18n.t("Total")]:
		var l := _cell(head, name, host.f_ui_bold, 16, SOFT_INK)
		Hud.fit_text(l, name, 16, (host.page.size.x - 145.0) / 3.0)
	var rows: Array = range(mini(SHOWN, report["options"].size()))
	if not report["at"] in rows:
		rows.append(report["at"])
	for i in rows:
		var o: Dictionary = report["options"][i]
		var box := PanelContainer.new()
		var mine: bool = i == report["at"]
		box.add_theme_stylebox_override("panel", Look.box(PALE if mine else Color(0, 0, 0, 0), 10, EDGE if mine else Color(0, 0, 0, 0), 2 if mine else 0,
			Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(4, 4, 4, 4)))
		v.add_child(box)
		var row := HBoxContainer.new()
		box.add_child(row)
		var cards: HBoxContainer = s.cards_row([[o["throw"][0], false], [o["throw"][1], false]], 38)
		cards.custom_minimum_size.x = 84
		row.add_child(cards)
		_cell(row, "%.1f" % o["hand"], host.f_ui, 18, INK)
		_cell(row, ("+%.1f" if own else "-%.1f") % o["crib"], host.f_ui, 18, INK)
		_cell(row, "%.1f" % o["net"], host.f_ui_bold, 18, INK)
		if mine:
			box.accessibility_name = I18n.t("Your throw")
	Look.label(v, I18n.t("Average points over every starter that can be cut. Your throw has a frame. A crib counts for its owner, so the computer's is taken off."), host.f_ui, 16, SOFT_INK)


static func _cell(row: HBoxContainer, text: String, f: Font, px: int, col: Color) -> Label:
	var l := Look.label(row, text, f, px, col, HORIZONTAL_ALIGNMENT_CENTER, false)
	l.custom_minimum_size.x = COLUMN
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.accessibility_name = text
	if text.length() > 0 and text.unicode_at(0) < 0x3A:
		l.text_direction = Control.TEXT_DIRECTION_LTR  # a minus stays before its number in Arabic
	return l


static func _hand(s, v: VBoxContainer, name: String, cards: Array, starter: int, crib: bool) -> void:
	var host = s.host
	Look.label(v, "%s: %d" % [name, int(R.hand_points(cards, starter, crib)["total"])], host.f_title, 22, INK)
	var sorted := cards.duplicate()
	sorted.sort_custom(func(a: int, b: int) -> bool: return a % 13 < b % 13 if a % 13 != b % 13 else a < b)
	var row: HBoxContainer = s.cards_row(sorted.map(func(c: int) -> Array: return [c, false]), 46)
	var gap := Control.new()
	gap.custom_minimum_size.x = 8
	row.add_child(gap)
	row.add_child(s.mini_card(starter, false, false, 46))
	v.add_child(row)
	for ln in CountLines.lines(cards, starter, crib):
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		v.add_child(line)
		Look.label(line, ln["label"], host.f_ui, 18, INK)
		var n := Look.label(line, str(ln["pts"]), host.f_ui_bold, 18, INK, HORIZONTAL_ALIGNMENT_RIGHT, false)
		n.size_flags_horizontal = Control.SIZE_SHRINK_END
