extends "res://scripts/screen.gd"
## The receipt pad off the table: the game being played, and plain counts of what has been
## dealt and swept since the game was installed. Counts only.

const Words = preload("res://scripts/words.gd")
const Paint = preload("res://scripts/paint.gd")


func build() -> void:
	var w := size.x
	var h := size.y
	var m := 10.0
	var foot_h := 60.0 if not Tokens.large else 68.0
	var scroll := ScrollContainer.new()
	scroll.name = "PadScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	place(scroll, Rect2(m, m, w - m * 2.0, h - foot_h - m * 3.0))
	var paper := PanelContainer.new()
	paper.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := Tokens.flat(Tokens.PAPER, 0, Color(0, 0, 0, 0), 0, 0, 0)
	style.content_margin_left = 16.0
	style.content_margin_right = 16.0
	style.content_margin_top = 22.0
	style.content_margin_bottom = 20.0
	paper.add_theme_stylebox_override("panel", style)
	scroll.add_child(paper)
	paper.draw.connect(func() -> void:
		paper.draw_rect(Rect2(0, 0, paper.size.x, 12), Tokens.ENAMEL_RED)
		var x := 8.0
		while x < paper.size.x:
			paper.draw_circle(Vector2(x, 14), 2.2, Tokens.OILCLOTH, true, -1.0, true)
			x += 13.0)
	var column := VBoxContainer.new()
	column.layout_direction = I18n.direction()
	column.add_theme_constant_override("separation", 6)
	paper.add_child(column)

	var game = app.game
	var them := Words.tag(game.level())
	_text(column, I18n.t("Score and tally"), 24, Tokens.title_font())
	if game.match_state.is_empty():
		_text(column, I18n.t("No game yet. Tap the deck on the table to deal one."), 18)
	else:
		var points: Array = game.points()
		var now := _grid(column, "Game")
		_row(now, ["", I18n.t("You"), them], true)
		_row(now, [I18n.t("Game to {t}").format({"t": game.target()}), str(points[0]), str(points[1])])
	_rule(column)
	_text(column, I18n.t("Since you installed"), 20, Tokens.title_font())
	var tally: Dictionary = game.tally
	_text(column, I18n.t("Hands finished: {n}").format({"n": int(tally["hands"])}), 18).name = "Hands"
	var grid := VBoxContainer.new()
	grid.name = "Tally"
	grid.add_theme_constant_override("separation", 2)
	column.add_child(grid)
	_pair(grid, I18n.t("You"), I18n.t("Computer"), true)
	for entry in [["big", I18n.t("Dealt the ten of diamonds")], ["little", I18n.t("Dealt the two of spades")],
			["aces", I18n.t("Aces dealt")], ["sweeps", I18n.t("Sweeps made")]]:
		_text(grid, entry[1], 16, Tokens.bold_font())
		_pair(grid, str(tally[entry[0]][0]), str(tally[entry[0]][1]))

	var back := Tokens.paper_button(I18n.t("Back to the table"), 18, Tokens.BUTTER)
	back.name = "BackButton"
	place(back, Rect2(m, h - foot_h - m, w - m * 2.0, foot_h))
	back.pressed.connect(func() -> void:
		app.sound("tap")
		app.show_home())


func _text(column: Control, words: String, size_px: int, font: Font = null) -> Label:
	var l := Tokens.label(words, size_px, Tokens.INK, font, HORIZONTAL_ALIGNMENT_CENTER)
	column.add_child(l)
	return l


func _rule(column: Control) -> void:
	var rule := Control.new()
	rule.custom_minimum_size.y = 14.0
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rule.draw.connect(func() -> void:
		var x := 0.0
		while x < rule.size.x:
			rule.draw_line(Vector2(x, 7), Vector2(minf(x + 6.0, rule.size.x), 7), Tokens.SPRING, 1.5)
			x += 10.0)
	column.add_child(rule)


## Yours and the computer's side by side.
func _pair(column: Control, mine: String, theirs: String, head: bool = false) -> void:
	var row := HBoxContainer.new()
	column.add_child(row)
	for words in [mine, theirs]:
		var l := Tokens.label(words, 16 if head else 22, Tokens.INK, Tokens.bold_font() if head else Tokens.title_font(),
			HORIZONTAL_ALIGNMENT_CENTER)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)


func _grid(column: Control, node_name: String) -> GridContainer:
	var grid := GridContainer.new()
	grid.name = node_name
	grid.columns = 3
	grid.add_theme_constant_override("v_separation", 8)
	column.add_child(grid)
	return grid


func _row(grid: GridContainer, cells: Array, head: bool = false) -> void:
	var narrow := 78.0 if not Tokens.large else 92.0
	for c in 3:
		var l := Tokens.label(cells[c], 16 if head or c == 0 else 22, Tokens.INK,
			Tokens.bold_font() if head or c == 0 else Tokens.title_font(),
			HORIZONTAL_ALIGNMENT_LEFT if c == 0 else HORIZONTAL_ALIGNMENT_RIGHT, c == 0)
		if c == 0:
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		else:
			l.custom_minimum_size.x = narrow
			l.clip_text = true
		grid.add_child(l)
