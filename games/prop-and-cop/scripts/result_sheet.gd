extends RefCounted
## The end of a journey, and the score: points by seat, which contracts were made, and what was dealt to whom, so
## that nobody has to take it on trust that the cards are fair.

const Hand = preload("res://scripts/hand.gd")
const Words = preload("res://scripts/words.gd")
const TableView = preload("res://scripts/table_view.gd")
const Palette = preload("res://scripts/palette.gd")
const Look = preload("res://scripts/kit/skin.gd")
const I18n = preload("res://scripts/i18n.gd")

const ROWS := [Hand.PROP, Hand.SOLO, Hand.MISERE, Hand.ABUNDANCE, Hand.OPEN, Hand.DECLARED]

var sheets = null


func _init(s) -> void:
	sheets = s


func open() -> void:
	var host = sheets.host
	if not host.is_journey_over():
		return
	var v: VBoxContainer = sheets._sheet("ResultSheet", host.go_btn)
	var best: int = host.data["totals"].max()
	var who: Array = [0, 1, 2, 3].filter(func(s: int) -> bool: return host.data["totals"][s] == best)
	var line: String = I18n.t("You win the journey.") if who == [0] else I18n.t("You share the first place.") if 0 in who else I18n.t("%s wins the journey.") % Words.name_of(who[0])
	Look.label(v, line, host.f_title, 26, sheets.pal["ink"])
	_points(v)
	var next: Button = sheets.button(v, I18n.t("Next journey"), func() -> void:
		sheets.close_sheets()
		host.new_journey(), true)
	next.name = "NextButton"
	sheets.button(v, I18n.t("Look at the table"), sheets.close_and_return).name = "CloseButton"
	sheets.text(v, I18n.t("Journeys won: %d of %d.") % [host.data["won"], host.data["played"]])
	_book(v)
	sheets.focus_later(next, true)


func open_score() -> void:
	var host = sheets.host
	var v: VBoxContainer = sheets._sheet("ScoreSheet", host.score_btn)
	sheets.heading(v, "Score", 26)
	_points(v)
	sheets.text(v, I18n.t("Journeys won: %d of %d.") % [host.data["won"], host.data["played"]])
	_book(v)
	var close: Button = sheets.button(v, I18n.t("Close"), sheets.close_and_return, true)
	close.name = "CloseButton"
	sheets.focus_later(close, true)


## The four, best first, with a bar to the right for points won and to the left for points lost.
func _points(v: Control) -> void:
	var host = sheets.host
	var pal: Dictionary = sheets.pal
	var totals: Array = host.data["totals"]
	var order := [0, 1, 2, 3]
	order.sort_custom(func(a: int, b: int) -> bool: return totals[a] > totals[b] if totals[a] != totals[b] else a < b)
	var most := maxi(4, totals.map(func(n: int) -> int: return absi(n)).max())
	for s in order:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		v.add_child(row)
		var name_: Label = Look.label(row, Words.name_of(s), host.f_ui_bold, 18, pal["ink"])
		name_.custom_minimum_size.x = 92
		name_.autowrap_mode = TextServer.AUTOWRAP_OFF
		var bar := Control.new()
		bar.custom_minimum_size = Vector2(60, 22)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var n: int = totals[s]
		bar.draw.connect(func() -> void:
			var mid := bar.size.x / 2.0
			bar.draw_rect(Rect2(Vector2.ZERO, bar.size), pal["panel"])
			bar.draw_rect(Rect2(minf(mid, mid + mid * n / most), 3, absf(mid * n / most), bar.size.y - 6), pal["main"] if n > 0 else pal["guide"])
			bar.draw_line(Vector2(mid, 0), Vector2(mid, bar.size.y), pal["ink"], 2.0)
			bar.draw_rect(Rect2(Vector2.ZERO, bar.size), pal["ink"], false, 1.5))
		row.add_child(bar)
		var l: Label = Look.label(row, Words.signed(n), host.f_num, 20, pal["ink"], HORIZONTAL_ALIGNMENT_RIGHT)
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		l.text_direction = Control.TEXT_DIRECTION_LTR
		l.custom_minimum_size.x = 52


func _book(v: Control) -> void:
	var host = sheets.host
	sheets.heading(v, "Contracts made")
	var grid := _grid(v, 3, "BidTable")
	for head in ["", I18n.t("You"), I18n.t("Others")]:
		_cell(grid, head, true)
	for i in ROWS.size():
		_cell(grid, Words.bid(ROWS[i]) if i > 0 else "%s · %s" % [Words.bid(Hand.PROP), Words.bid(Hand.COP)], true)
		for k in ["you", "others"]:
			var r: Array = host.data["bids"][k][i]
			_cell(grid, "–" if r[0] == 0 else I18n.t("%d of %d") % [r[1], r[0]], false)
	sheets.heading(v, "Is the deal fair?")
	var deals: Array = host.data["deals"]
	var fair := _grid(v, 3, "DealTable")
	for head in ["", I18n.t("You"), I18n.t("Others")]:
		_cell(fair, head, true)
	for row in [["Cards of the turned-up suit", 1], ["Aces and kings", 3]]:
		_cell(fair, I18n.t(row[0]), true)
		for who in 2:
			_cell(fair, "–" if deals[0] == 0 else _average(float(deals[row[1] + who]) / deals[0] / (3.0 if who == 1 else 1.0)), false)
	sheets.text(v, I18n.t("On average in each deal. Chance gives everybody %s and %s. Deals so far: %d.") % [I18n.one_decimal(3.3), I18n.one_decimal(2.0), deals[0]], 16)


static func _average(x: float) -> String:
	return I18n.one_decimal(x)


func _grid(v: Control, cols: int, node_name: String) -> GridContainer:
	var grid := GridContainer.new()
	grid.name = node_name
	grid.columns = cols
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	v.add_child(grid)
	return grid


func _cell(grid: GridContainer, value: String, bold: bool) -> void:
	var first: bool = grid.get_child_count() % grid.columns == 0
	var l: Label = Look.label(grid, value, sheets.host.f_ui_bold if bold else sheets.host.f_ui, 18 if not bold or first else 16, sheets.pal["ink"], HORIZONTAL_ALIGNMENT_LEFT if first else HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_stretch_ratio = 1.7 if first else 1.0
	l.custom_minimum_size.x = 60.0
