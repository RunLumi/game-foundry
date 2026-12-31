extends RefCounted
## The end of a game, and the log book: how often everybody's claims were too big, how often the player's own
## calls were right, and every number that ever lay under a mug, so that nobody has to take it on trust that the dice are fair.

const Seat = preload("res://scripts/seat.gd")
const Words = preload("res://scripts/words.gd")
const Art = preload("res://scripts/art.gd")
const Look = preload("res://scripts/kit/skin.gd")
const I18n = preload("res://scripts/i18n.gd")

var sheets = null


func _init(s) -> void:
	sheets = s


func open() -> void:
	var host = sheets.host
	if not host.game.is_over():
		return
	host.seen_result()
	var v: VBoxContainer = sheets._sheet("ResultSheet", host.go_btn)
	Look.label(v, Words.outcome(host), host.f_title, 26, sheets.pal["ink"])
	var c: Array = host.game.claim()
	sheets.text(v, I18n.t("Last claim: %d. On the table: %d.") % [c[0], host.game.result["actual"]])
	sheets.text(v, I18n.t("Games won: %d of %d.") % [host.data["won"], host.data["played"]])
	var next: Button = sheets.button(v, I18n.t("Next game"), func() -> void:
		sheets.close_sheets()
		host.new_game(), true)
	next.name = "NextButton"
	sheets.button(v, I18n.t("Look at the table"), sheets.close_and_return).name = "CloseButton"
	_book(v)
	sheets.focus_later(next, true)


func open_log() -> void:
	var host = sheets.host
	var v: VBoxContainer = sheets._sheet("LogSheet", host.log_btn)
	sheets.heading(v, "Log book", 26)
	_book(v)
	sheets.text(v, I18n.t("Games won: %d of %d.") % [host.data["won"], host.data["played"]])
	var close: Button = sheets.button(v, I18n.t("Close"), sheets.close_and_return, true)
	close.name = "CloseButton"
	sheets.focus_later(close, true)


func _book(v: Control) -> void:
	var host = sheets.host
	var log: Dictionary = host.data["log"]
	sheets.heading(v, "Fish that were too big")
	for w in ["you"] + Seat.WHO:
		var row: Array = log["big"][w]
		_bar(v, I18n.t("You") if w == "you" else Seat.NAMES[w], row[1], row[0])
	sheets.text(v, I18n.t("Of all claims, once the mugs were up."), 16)
	sheets.heading(v, "Your calls that were right")
	_bar(v, I18n.t("Doubt it"), log["doubts"][1], log["doubts"][0])
	_bar(v, I18n.t("Exactly"), log["exact"][1], log["exact"][0])
	sheets.heading(v, "Every die so far")
	_dice(v, log)
	sheets.text(v, I18n.t("Out of 100 dice, this many showed each number. Fair dice come close to 17 each."), 16)


## A name, a bar and "3 of 12".
func _bar(v: Control, label: String, part: int, all: int) -> void:
	var pal: Dictionary = sheets.pal
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	var l: Label = Look.label(row, label, sheets.host.f_ui_bold, 18, pal["ink"])
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_stretch_ratio = 1.1
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var bar := Control.new()
	bar.custom_minimum_size = Vector2(60, 22)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.draw.connect(func() -> void:
		bar.draw_rect(Rect2(Vector2.ZERO, bar.size), pal["panel"])
		if all > 0:
			bar.draw_rect(Rect2(0, 0, bar.size.x * part / all, bar.size.y), pal["fish"])
		bar.draw_rect(Rect2(Vector2.ZERO, bar.size), pal["ink"], false, 1.5))
	row.add_child(bar)
	var n: Label = Look.label(row, I18n.t("%d of %d") % [part, all], sheets.host.f_ui, 18, pal["ink"], HORIZONTAL_ALIGNMENT_RIGHT)
	n.autowrap_mode = TextServer.AUTOWRAP_OFF
	n.custom_minimum_size.x = 84


## One column for each number: the die, and the shares under the player's mug and the others'.
func _dice(v: Control, log: Dictionary) -> void:
	var grid := GridContainer.new()
	grid.name = "DiceTable"
	grid.columns = 7
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 6)
	v.add_child(grid)
	_cell(grid, "")
	for f in range(1, 7):
		var d := Control.new()
		d.custom_minimum_size = Vector2(30, 32)
		d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		d.accessibility_name = str(f)
		d.draw.connect(func() -> void: Art.die(d, Rect2(d.size.x / 2.0 - 14.0, 1, 28, 28), f, false))
		grid.add_child(d)
	for row in [["You", log["mine"]], ["Others", log["theirs"]]]:
		var sum: int = row[1].reduce(func(a: int, b: int) -> int: return a + b, 0)
		_cell(grid, "%s\n%d" % [I18n.t(row[0]), sum])  # so few dice prove little: say how many there were
		for n in row[1]:
			_cell(grid, "–" if sum == 0 else str(roundi(100.0 * n / sum)))


func _cell(grid: Control, value: String) -> void:
	var first: bool = grid.get_child_count() % 7 == 0
	var l: Label = Look.label(grid, value, sheets.host.f_ui_bold if first else sheets.host.f_ui, 16 if first else 18, sheets.pal["ink"], HORIZONTAL_ALIGNMENT_LEFT if first else HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if first else TextServer.AUTOWRAP_OFF
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.custom_minimum_size.x = 74.0 if first else 28.0
