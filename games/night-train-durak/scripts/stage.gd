extends Control
## The play screen, top to bottom: the window with the route lamps, the other players' tea
## glasses on the far edge of the table, the table, one status line, the hand, three buttons.
## Built once; show() only moves and repaints what is there.
const Pal = preload("res://scripts/palette.gd")
const Fonts = preload("res://scripts/fonts.gd")
const Ui = preload("res://scripts/ui.gd")
const I18n = preload("res://scripts/i18n.gd")
const Cards = preload("res://scripts/cards.gd")
const Fly = preload("res://scripts/fly.gd")
const IconButton = preload("res://scripts/icon_button.gd")
const WindowStrip = preload("res://scripts/window_strip.gd")
const GlassView = preload("res://scripts/glass_view.gd")
const TableView = preload("res://scripts/table_view.gd")
const HandView = preload("res://scripts/hand_view.gd")
const Display = preload("res://scripts/kit/display.gd")

var strip: Control
var help_btn: Button
var menu_btn: Button
var table_fill: ColorRect
var table: Control
var glasses: Array = []
var status: Label
var got_it: Button
var hand: Control
var hint_btn: Button
var main_btn: Button
var last_btn: Button
var ghosts: Control
var players := 2
var hand_count := 6
var squeeze := 0          # 0 roomy; 1 and 2: the window and the glasses are made lower for the table
var _last_pairs: Array = []
var _laid := ""           # what the last layout was made for

const RIM_ROOM := 12.0    # the table's metal rim and its round corners: nothing is drawn over them
var _last_sig := ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip = WindowStrip.new()
	add_child(strip)
	table_fill = ColorRect.new()
	table_fill.color = Pal.TABLE
	table_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(table_fill)
	table = TableView.new()
	add_child(table)
	for seat in [1, 2, 3]:
		var g: Control = GlassView.new()
		g.seat = seat
		add_child(g)
		glasses.append(g)
	status = Ui.text(self, "", 17, Pal.INK, 520, HORIZONTAL_ALIGNMENT_CENTER)
	status.name = "Status"
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status.size_flags_horizontal = Control.SIZE_FILL
	got_it = Ui.button(self, I18n.k("Got it"), "paper")
	got_it.name = "GotIt"
	got_it.autowrap_mode = TextServer.AUTOWRAP_OFF
	hand = HandView.new()
	add_child(hand)
	hint_btn = IconButton.make("lamp", tr("Hint"), Pal.PAPER, Pal.INK, 50.0)
	hint_btn.name = "HintButton"
	add_child(hint_btn)
	last_btn = IconButton.make("last", tr("Last bout"), Pal.PAPER, Pal.INK, 50.0)
	last_btn.name = "LastBoutButton"
	add_child(last_btn)
	main_btn = Ui.button(self, I18n.k("Take"), "night")
	main_btn.name = "MainButton"
	main_btn.autowrap_mode = TextServer.AUTOWRAP_OFF
	main_btn.clip_text = true
	main_btn.add_theme_font_size_override("font_size", 20)
	menu_btn = IconButton.make("ticket", tr("Ticket"), Pal.NIGHT_FAR, Pal.LAMP, 48.0)
	menu_btn.name = "TicketButton"
	add_child(menu_btn)
	help_btn = IconButton.make("help", "Help", Pal.NIGHT_FAR, Pal.LAMP, 48.0)
	help_btn.name = "HelpButton"
	add_child(help_btn)
	ghosts = Control.new()
	ghosts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ghosts)
	resized.connect(layout)
	set_process(true)


## Larger text, High contrast and the size of the screen all move things: watch them cheaply.
func _process(_delta: float) -> void:
	var sig := "%s|%s|%s|%d|%d" % [size, Display.large_text, Display.high_contrast, status.get_theme_font_size("font_size"), status.text.length()]
	if sig != _last_sig:
		_last_sig = sig
		layout()
		for node in [strip, table, table.discard, hint_btn, last_btn, menu_btn, help_btn] + glasses + hand.get_children():
			(node as CanvasItem).queue_redraw()


func _draw() -> void:
	# The seat below the table: oxblood leather with a stitched seam.
	var top := table_fill.position.y + table_fill.size.y - 24.0
	draw_rect(Rect2(0, top, size.x, size.y - top), Pal.LEATHER)
	var y := hand.position.y + hand.size.y + 2.0
	draw_rect(Rect2(0, y, size.x, size.y - y), Pal.LEATHER_DARK)
	draw_line(Vector2(0, y), Vector2(size.x, y), Pal.LEATHER_LIGHT, 1.5)
	var x := 6.0
	while x < size.x:
		draw_line(Vector2(x, y + 5.0), Vector2(x + 7.0, y + 5.0), Color(Pal.LAMP, 0.45), 1.5)
		x += 13.0


func column() -> Rect2:
	var w := minf(size.x, Pal.MAX_COLUMN)
	return Rect2((size.x - w) * 0.5, 0.0, w, size.y)


func layout() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	_laid = "%d|%d" % [players, hand_count]
	var col := column()
	var h := size.y
	var buttons_h := 66.0
	hand.tall = h
	var hand_h: float = HandView.height_for(hand_count, col.size.x, h)
	var px := status.get_theme_font_size("font_size")
	var text_w := col.size.x - 40.0 - (got_it.size.x + 8.0 if got_it.visible else 0.0)
	var lines_h := status.get_theme_font("font").get_multiline_string_size(status.text, HORIZONTAL_ALIGNMENT_LEFT, text_w, px).y
	# A large hand on a small screen: the window, the glasses and the status line give room to the table, so
	# its cards never get narrower than 44 px.
	var strip_h := 0.0
	var head := 0.0
	var foot := 0.0
	var t := Rect2()
	squeeze = 0
	while true:
		strip_h = minf(clampf(round(h * 0.15), 84.0, 132.0), [132.0, 72.0, 60.0][squeeze])
		foot = maxf(px * (2.7 if squeeze == 0 else 1.45) + 8.0, lines_h + 12.0)
		if got_it.visible:
			foot = maxf(foot, 56.0)
		var table_h := h - strip_h - buttons_h - hand_h - 4.0
		head = minf(clampf(table_h * 0.2, 56.0, 92.0), [92.0, 50.0, 44.0][squeeze])
		t = Rect2(col.position.x + 4.0, strip_h, col.size.x - 8.0, table_h)
		if squeeze == 2 or float(TableView.fit(Vector2(t.size.x - 24.0, t.size.y - head - foot - 10.0), squeeze > 0)[0]) >= 46.0:
			break
		squeeze += 1
	strip.position = Vector2.ZERO
	strip.size = Vector2(size.x, strip_h)
	help_btn.position = Vector2(col.end.x - 8.0 - help_btn.size.x, minf(8.0, (strip_h - 6.0 - help_btn.size.y) * 0.5))
	menu_btn.position = Vector2(help_btn.position.x - 8.0 - menu_btn.size.x, help_btn.position.y)
	table_fill.position = t.position
	table_fill.size = t.size
	table.head = head
	table.foot = foot
	table.tight = squeeze > 0
	table.position = t.position
	table.size = t.size
	table.arrange()
	# The glasses stand inside the rim, each in its own share of the far edge.
	var seats := players - 1
	var slot := (t.size.x - RIM_ROOM * 2.0) / maxf(1.0, seats)
	for i in 3:
		var g: Control = glasses[i]
		g.visible = i < seats
		g.size = Vector2(minf(slot, 150.0), head - 6.0)
		g.position = Vector2(t.position.x + RIM_ROOM + slot * (i + 0.5) - g.size.x * 0.5, strip_h + 2.0)
	var band := Rect2(t.position.x + 16.0, t.end.y - foot - 8.0, t.size.x - 32.0, foot)
	got_it.size = Vector2(maxf(72.0, got_it.get_minimum_size().x), 46.0)
	got_it.position = Vector2(band.end.x - got_it.size.x, band.position.y + (band.size.y - 46.0) * 0.5)
	status.position = band.position
	status.size = Vector2(text_w, band.size.y)
	hand.position = Vector2(col.position.x, t.end.y + 2.0)
	hand.size = Vector2(col.size.x, hand_h)
	hand.arrange()
	var by := h - buttons_h + 8.0
	hint_btn.position = Vector2(col.position.x + 12.0, by)
	last_btn.position = Vector2(col.end.x - 12.0 - last_btn.size.x, by)
	main_btn.position = Vector2(hint_btn.position.x + hint_btn.size.x + 12.0, by - 1.0)
	main_btn.size = Vector2(last_btn.position.x - 12.0 - main_btn.position.x, 52.0)
	ghosts.size = size
	queue_redraw()


## Shows one moment of the hand. vm keys: s (the state), cards, playable, picked, hint, status,
## coach (bool), main ("" hides the button), main_on, pass_on, stations, teas, four, still,
## quiet (no travel), by (seat that moved, -1 none), last (pairs of a bout to show instead).
func show_moment(vm: Dictionary) -> void:
	var s: Dictionary = vm["s"]
	var still: bool = vm["still"]
	var quiet: bool = vm["quiet"] or DisplayServer.get_name() == "headless"
	var cards: Array = vm["cards"]
	# The number of players decides which glasses are there, the number of cards how high the hand is: both
	# are laid out again whenever they change, not only when the screen does.
	players = s["players"]
	hand_count = cards.size()
	var wanted := "%d|%d" % [players, hand_count]
	var relayout := wanted != _laid
	strip.still = still
	relabel()
	strip.set_stations(vm["stations"])
	status.text = vm["status"]
	got_it.visible = vm["coach"]
	main_btn.visible = vm["main"] != ""
	if main_btn.visible:
		main_btn.text = vm["main"]
	main_btn.disabled = not vm["main_on"]
	hint_btn.disabled = not vm["hint_on"]
	last_btn.disabled = not vm["last_on"]
	last_btn.lit = not (vm["last"] as Array).is_empty()
	last_btn.queue_redraw()
	if relayout:
		layout()
	var out: Array = s["out"]
	for i in 3:
		var seat := i + 1
		if seat >= players:
			continue
		var mark := ""
		if s["phase"] != "over":
			mark = "sword" if int(s["lead"]) == seat else ("shield" if int(s["defender"]) == seat else "")
		glasses[i].show_seat(seat, (s["hands"][seat] as Array).size(), mark, out.has(seat), int(s["fool"]) == seat)
	var pairs: Array = vm["last"] if not (vm["last"] as Array).is_empty() else s["table"]
	table.still = still
	var before: Array = _last_pairs
	var fresh: Array = table.show_state(s, pairs, vm["four"], vm["teas"], vm["lead_place"], vm["tap_table"])
	table.pass_on.visible = vm["pass_on"]
	var by: int = vm["by"]
	if not quiet:
		if pairs.is_empty() and not before.is_empty() and vm.has("swept_to"):
			table.sweep(before, point_of(int(vm["swept_to"])), ghosts)
		for f in fresh:
			var node: Control = table.defence[f[0]] if f[1] else table.attack[f[0]]
			var card: int = pairs[f[0]][1 if f[1] else 0]
			Fly.arrive(node, hand.centre_of(card) if by == 0 else point_of(by), still)
	else:
		for node in table.attack + table.defence:
			Fly.settle(node)
	_last_pairs = pairs.duplicate(true)
	var arrived: Array = hand.show_hand(cards, s["trump"], vm["playable"], vm["picked"], vm["hint"], vm["four"], vm["live"])
	if not quiet:
		var from: Vector2 = table.deck_point() if before.is_empty() or not pairs.is_empty() else table.get_global_rect().get_center()
		var k := 0
		for card: int in arrived:
			Fly.arrive(hand.node_of(card), from, still, k * 0.03)
			k += 1
	queue_redraw()


## The names a screen reader says, in the language of the moment.
func relabel() -> void:
	help_btn.accessibility_name = tr("Help")
	menu_btn.accessibility_name = tr("Ticket")
	hint_btn.accessibility_name = tr("Hint")
	last_btn.accessibility_name = tr("Last bout")
	table.pass_on.accessibility_name = tr("Pass it on")


## Where a seat is on the screen: the hand for the player, a glass for the others, the pile of
## beaten cards for -1.
func point_of(seat: int) -> Vector2:
	if seat == 0:
		return hand.get_global_rect().get_center()
	if seat > 0 and seat <= 3:
		return (glasses[seat - 1] as Control).get_global_rect().get_center()
	return table.discard_point()
