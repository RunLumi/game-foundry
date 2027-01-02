extends "res://scripts/page.gd"
## The Ticket: the rules you play by, each a switch with a drawn example, then players, level,
## display and sound, language, statistics, reminders and privacy. Drawn as a paper ticket with
## a perforated stub.
const Fonts = preload("res://scripts/fonts.gd")
const I18n = preload("res://scripts/i18n.gd")
const PageArt = preload("res://scripts/page_art.gd")
const Words = preload("res://scripts/words.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Telemetry = preload("res://scripts/telemetry/telemetry.gd")

var host: Node
var rule_switches := {}
var player_btns: Array = []
var level_btns: Array = []
var motion_toggle: CheckButton
var four_toggle: CheckButton
var punch_toggle: CheckButton
var nudge_open: CheckButton
var nudge_station: CheckButton
var lang_btn: Button
var lang_list: VBoxContainer
var stats_label: Label
var examples: Array = []
var notes: VBoxContainer
var journey_btn: Button
var journey_armed := false
var _journey_timer: Timer

const JOURNEY_SECONDS := 4.0


func setup(main: Node) -> void:
	host = main
	name = "TicketPage"
	build(Pal.PAPER, Pal.PAPER, Pal.INK)
	Ui.title(body, I18n.k("Ticket"), 30)
	Ui.text(body, I18n.k("The rules you play by are on the ticket. Changes count from the next hand."), 16, Pal.INK_SOFT)
	_rule("transfer", "TransferToggle", I18n.k("Transfer: pass an attack on with a card of the same rank"), "rule_transfer")
	_rule("neighbours_only", "NeighboursToggle", I18n.k("Only the two neighbours throw in"), "rule_neighbours")
	_rule("first_five", "FirstFiveToggle", I18n.k("First bout: five cards at most"), "rule_five")
	_heading(I18n.k("Players"))
	var pr := Ui.row(body, 8)
	for n in [2, 3, 4]:
		var b := Ui.button(pr, str(n), "paper")
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.accessibility_name = tr("%d players") % n
		b.pressed.connect(func() -> void: host.set_players(n))
		player_btns.append(b)
	_heading(I18n.k("Level"))
	var lr := Ui.row(body, 8)
	for i in 3:
		var b := Ui.button(lr, Words.LEVELS[i], "paper")
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 16)
		b.pressed.connect(func() -> void: host.set_level(i))
		level_btns.append(b)
	var deal := Ui.button(body, I18n.k("Deal a new hand"), "paper")
	deal.name = "DealButton"
	deal.pressed.connect(func() -> void: host.deal_new())
	_heading(I18n.k("Display and sound"))
	motion_toggle = Ui.switch(body, I18n.k("Reduce motion"), false, "ReduceMotionToggle")
	motion_toggle.toggled.connect(func(on: bool) -> void: host.set_flag("reduce_motion", on))
	four_toggle = Ui.switch(body, I18n.k("Four-colour deck"), false, "FourColourToggle")
	four_toggle.toggled.connect(func(on: bool) -> void: host.set_flag("four_colour", on))
	punch_toggle = Ui.switch(body, I18n.k("Punch beaten cards on the ticket"), true, "PunchToggle")
	punch_toggle.toggled.connect(func(on: bool) -> void: host.set_flag("punch", on))
	_heading(I18n.k("Language"))
	lang_btn = Ui.button(body, "", "paper")
	lang_btn.name = "LanguageButton"
	lang_btn.pressed.connect(func() -> void: lang_list.visible = not lang_list.visible)
	lang_list = Ui.column(body, 6)
	lang_list.visible = false
	_language("", I18n.k("Device language"))
	for pair in I18n.LANGS:
		_language(pair[0], pair[1])
	_heading(I18n.k("This journey"))
	stats_label = Ui.text(body, "", 17)
	var again := Ui.button(body, I18n.k("Start a new journey"), "paper")
	again.name = "NewJourneyButton"
	again.pressed.connect(_ask_new_journey)
	journey_btn = again
	_journey_timer = Timer.new()
	_journey_timer.one_shot = true
	_journey_timer.timeout.connect(disarm_journey)
	add_child(_journey_timer)
	# Notes: only in a build that can send one. Without the native bridge the whole section stays hidden.
	notes = Ui.column(body, 10)
	notes.name = "Notes"
	_heading(I18n.k("Notes from the conductor"), notes)
	nudge_open = Ui.switch(notes, I18n.k("When a hand is left open"), true, "NudgeOpenToggle")
	nudge_open.toggled.connect(func(on: bool) -> void: host.set_nudge("open", on))
	nudge_station = Ui.switch(notes, I18n.k("When the next station is due"), true, "NudgeStationToggle")
	nudge_station.toggled.connect(func(on: bool) -> void: host.set_nudge("station", on))
	Ui.text(notes, I18n.k("At most one a day and three a week, never between 21:00 and 09:00."), 16, Pal.INK_SOFT)
	notes.visible = false
	_heading(I18n.k("Privacy"))
	var links := Ui.row(body, 8)
	var privacy := Ui.button(links, I18n.k("Privacy policy"), "paper")
	privacy.name = "PrivacyButton"
	privacy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	privacy.pressed.connect(func() -> void: host.open_link(Pal.PRIVACY_URL))
	var terms := Ui.button(links, I18n.k("Terms of Service"), "paper")
	terms.name = "TermsButton"
	terms.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	terms.pressed.connect(func() -> void: host.open_link(Pal.TERMS_URL))
	Ui.text(body, I18n.k("No ads, no account. Plays offline. Sends anonymous usage statistics (you can switch this off)."), 16, Pal.INK_SOFT)
	# Sound, Vibration, Larger text, High contrast (and the statistics switch, in a build that
	# sends any) are added by the kits right after Reduce motion.
	Feedback.attach_toggles(self)
	var contrast := body.get_node_or_null("DisplayHighContrastToggle") as BaseButton
	if contrast != null:
		Telemetry.switch_after(contrast)


## Statistics are wiped only by a second tap on the same button within a few seconds.
func _ask_new_journey() -> void:
	if journey_armed:
		disarm_journey()
		host.new_journey()
		return
	journey_armed = true
	journey_btn.text = I18n.k("Tap again to clear the journey")
	Ui.dress(journey_btn, "chosen")
	_journey_timer.start(JOURNEY_SECONDS)


func disarm_journey() -> void:
	journey_armed = false
	_journey_timer.stop()
	journey_btn.text = I18n.k("Start a new journey")
	Ui.dress(journey_btn, "paper")


func close() -> void:
	disarm_journey()
	super.close()


func _heading(words: String, into: Node = null) -> void:
	var box: Node = into if into != null else body
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 6)
	box.add_child(gap)
	var line := PageArt.make("tear", Vector2(0, 6))
	line.draw.connect(func() -> void:
		var x := 0.0
		while x < line.size.x:
			line.draw_line(Vector2(x, 3), Vector2(x + 6.0, 3), Pal.INK_SOFT, 1.5)
			x += 11.0)
	box.add_child(line)
	Ui.title(box, words, 20)


func _rule(key: String, node_name: String, words: String, example: String) -> void:
	var cb := Ui.switch(body, words, false, node_name)
	cb.toggled.connect(func(on: bool) -> void: host.set_opt(key, on))
	rule_switches[key] = cb
	var art := PageArt.make(example, Vector2(0, 62))
	art.name = "Example_" + key
	body.add_child(art)
	examples.append(art)


func _language(code: String, label: String) -> void:
	var b := Ui.button(lang_list, label, "paper")
	b.name = "Lang_" + (code if code != "" else "device")
	b.custom_minimum_size.y = 46
	b.add_theme_font_size_override("font_size", 17)
	if code != "":
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	b.pressed.connect(func() -> void:
		lang_list.visible = false
		host.set_language(code))


func paint(on: Control) -> void:
	# The stub: a row of punched holes and a tear line under the title.
	var side := float(margin.get_theme_constant("margin_left"))
	var x := side
	while x < on.size.x - side:
		on.draw_circle(Vector2(x + 4.0, 8.0 - scroll.scroll_vertical), 4.0, Pal.NIGHT, true, -1.0, true)
		x += 22.0


func refresh() -> void:
	var d: Dictionary = host.data
	for key in rule_switches:
		(rule_switches[key] as CheckButton).set_pressed_no_signal(d["opts"][key])
	for i in 3:
		Ui.dress(player_btns[i], "chosen" if int(d["players"]) == i + 2 else "paper")
		Ui.dress(level_btns[i], "chosen" if int(d["level"]) == i else "paper")
		(level_btns[i] as Button).add_theme_font_size_override("font_size", 16)
	motion_toggle.set_pressed_no_signal(d["reduce_motion"])
	four_toggle.set_pressed_no_signal(d["four_colour"])
	punch_toggle.set_pressed_no_signal(d["punch"])
	notes.visible = host.notes_available()
	nudge_open.set_pressed_no_signal(d["nudge"]["open"])
	nudge_station.set_pressed_no_signal(d["nudge"]["station"])
	var lang: String = d["lang"]
	lang_btn.text = tr("Device language") if lang == "" else I18n.name_of(lang)
	for art in examples:
		(art as Control).set_data({"four": d["four_colour"]})
	var st: Dictionary = d["stats"]
	stats_label.text = "\n".join([
		tr("Hands played: %d") % int(st["hands"]),
		tr("Stations reached: %d") % int(st["stations"]),
		tr("Times the fool: %d") % int(st["fool"]),
		tr("Draws: %d") % int(st["draws"]),
		tr("Epaulettes: %d") % int(st["epaulettes"]),
		tr("Teas owed to the carriage: %d") % int(st["teas"]),
	])
