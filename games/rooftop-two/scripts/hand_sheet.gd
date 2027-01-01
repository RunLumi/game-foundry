extends RefCounted
## The end of a hand: everybody's cards are laid open with their price, and the same deal can be played again from
## another chair, so that nobody has to take it on trust that the cards were fair. And the score of the match.

const Words = preload("res://scripts/words.gd")
const Cards = preload("res://scripts/cards.gd")
const Look = preload("res://scripts/kit/skin.gd")
const I18n = preload("res://scripts/i18n.gd")

var sheets = null


func _init(s) -> void:
	sheets = s


func open() -> void:
	var host = sheets.host
	var g = host.game
	if not g.is_over():
		return
	var v: VBoxContainer = sheets._sheet("HandSheet", host.go_btn)
	Look.label(v, _title(), host.f_title, 24, sheets.pal["ink"])
	if host.is_replay():
		sheets.text(v, I18n.t("Played again with %s's cards. The match stays as it was.") % Words.name_of(g.chair))
	for s in _order(g.points()):
		_left(v, s)
	var next: Button
	if host.is_match_over():
		if not host.is_replay():
			sheets.heading(v, "The match")
			_points(v)
		next = sheets.button(v, I18n.t("New match"), func() -> void:
			sheets.close_sheets()
			host.new_match(), true)
	else:
		next = sheets.button(v, I18n.t("Next hand"), func() -> void:
			sheets.close_sheets()
			host.next_hand(), true)
	next.name = "NextButton"
	_chairs(v)
	sheets.button(v, I18n.t("Look at the table"), sheets.close_and_return).name = "CloseButton"
	sheets.focus_later(next, true)


func _title() -> String:
	var host = sheets.host
	if host.is_match_over() and not host.is_replay():
		var least: int = host.data["totals"].min()
		var who: Array = [0, 1, 2, 3].filter(func(s: int) -> bool: return host.data["totals"][s] == least)
		return I18n.t("You win the match.") if who == [0] else I18n.t("You share the first place.") if 0 in who else I18n.t("%s wins the match.") % Words.name_of(who[0])
	return I18n.t("You are out first.") if host.game.winner == 0 else I18n.t("%s is out first.") % Words.name_of(host.game.winner)


static func _order(points: Array) -> Array:
	var order := [0, 1, 2, 3]
	order.sort_custom(func(a: int, b: int) -> bool: return points[a] < points[b] if points[a] != points[b] else a < b)
	return order


## Name, the cards still held, and what they cost.
func _left(v: Control, s: int) -> void:
	var host = sheets.host
	var g = host.game
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.add_to_group("left_row")
	v.add_child(row)
	var name_: Label = Look.label(row, Words.name_of(s), host.f_ui_bold, 18, sheets.pal["ink"])
	name_.custom_minimum_size.x = 64
	name_.autowrap_mode = TextServer.AUTOWRAP_OFF
	name_.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var art := Control.new()
	art.custom_minimum_size = Vector2(120, 46)
	art.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var faces: Array = host._faces(g.hand(s))
	art.accessibility_name = ", ".join(PackedStringArray(faces.map(func(f: int) -> String: return Words.card(f))))
	art.draw.connect(func() -> void:
		var w := 27.0
		var strip := minf(w + 2.0, (art.size.x - w) / maxf(1.0, faces.size() - 1.0))
		for i in faces.size():
			Cards.draw(art, Rect2(i * strip, 1.0, w, w * Cards.RATIO), faces[i], host.f_num))
	row.add_child(art)
	_number(row, "+%d" % g.points()[s], 48)


func _number(row: Control, value: String, wide: float) -> Label:
	var l: Label = Look.label(row, value, sheets.host.f_num, 20, sheets.pal["ink"], HORIZONTAL_ALIGNMENT_RIGHT)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.text_direction = Control.TEXT_DIRECTION_LTR
	l.custom_minimum_size.x = wide
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l


## The same deal from another chair, with what the player has got in each so far.
func _chairs(v: Control) -> void:
	var host = sheets.host
	sheets.heading(v, "The same deal, other cards")
	sheets.text(v, I18n.t("Change cards with a neighbor and see if you do better."), 16)
	var tried: Array = host.data["chairs"]
	for s in 4:
		var label: String = I18n.t("Your own cards") if s == 0 else I18n.t("%s's cards") % Words.name_of(s)
		if tried[s] >= 0:
			label += ": +%d" % tried[s]
		if s == 0:
			var l: Label = sheets.text(v, label)
			l.name = "Chair_0"
		else:
			sheets.button(v, label, func() -> void:
				sheets.close_sheets()
				host.take_chair(s)).name = "Chair_%d" % s


# ── the score ───────────────────────────────────────────────────────────────
func open_score() -> void:
	var host = sheets.host
	var v: VBoxContainer = sheets._sheet("ScoreSheet", host.score_btn)
	sheets.heading(v, "Score", 26)
	sheets.text(v, I18n.t("Fewest points win. The match ends at %d.") % host.data["target"])
	_points(v)
	sheets.text(v, I18n.t("Matches won: %d of %d.") % [host.data["won"], host.data["played"]])
	sheets.text(v, I18n.t("Out first in %d of %d hands.") % host.data["first"])
	_fair(v)
	var close: Button = sheets.button(v, I18n.t("Close"), sheets.close_and_return, true)
	close.name = "CloseButton"
	sheets.focus_later(close, true)


## The four, best first; a bar for each grows towards the end of the match.
func _points(v: Control) -> void:
	var host = sheets.host
	var pal: Dictionary = sheets.pal
	var totals: Array = host.data["totals"]
	var most: float = maxf(host.data["target"], totals.max())
	for s in _order(totals):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		v.add_child(row)
		var name_: Label = Look.label(row, Words.name_of(s), host.f_ui_bold, 18, pal["ink"])
		name_.custom_minimum_size.x = 64
		name_.autowrap_mode = TextServer.AUTOWRAP_OFF
		var bar := Control.new()
		bar.custom_minimum_size = Vector2(60, 22)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var n: int = totals[s]
		bar.draw.connect(func() -> void:
			bar.draw_rect(Rect2(Vector2.ZERO, bar.size), pal["panel"])
			bar.draw_rect(Rect2(0, 3, bar.size.x * n / most, bar.size.y - 6), pal["walls"][s])
			bar.draw_rect(Rect2(0, 3, bar.size.x * n / most, bar.size.y - 6), pal["ink"], false, 1.0)
			bar.draw_rect(Rect2(Vector2.ZERO, bar.size), pal["ink"], false, 1.5))
		row.add_child(bar)
		_number(row, str(n), 44)


func _fair(v: Control) -> void:
	var host = sheets.host
	sheets.heading(v, "Is the deal fair?")
	var d: Array = host.data["dealt"]
	var grid := GridContainer.new()
	grid.name = "DealTable"
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	v.add_child(grid)
	for head in ["", I18n.t("You"), I18n.t("Others")]:
		_cell(grid, head, true)
	for row in [["Twos in each deal", 1], ["Aces in each deal", 3]]:
		_cell(grid, I18n.t(row[0]), true)
		for who in 2:
			_cell(grid, "–" if d[0] == 0 else I18n.two_decimals(float(d[row[1] + who]) / d[0] / (3.0 if who == 1 else 1.0)), false)
	_cell(grid, I18n.t("Fours of a kind so far"), true)
	for who in 2:
		_cell(grid, str(d[5 + who]), false)
	sheets.text(v, I18n.t("Others: the average of the three. Chance gives everybody %s. Deals so far: %d.") % [I18n.two_decimals(1.0), d[0]], 16)


func _cell(grid: GridContainer, value: String, bold: bool) -> void:
	var first: bool = grid.get_child_count() % grid.columns == 0
	var l: Label = Look.label(grid, value, sheets.host.f_ui_bold if bold else sheets.host.f_ui, 18 if not bold or first else 16, sheets.pal["ink"], HORIZONTAL_ALIGNMENT_LEFT if first else HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_stretch_ratio = 1.7 if first else 1.0
	l.custom_minimum_size.x = 60.0
