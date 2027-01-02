extends Control
## The slate: the home of the game. In a tavern the score of a Bummerl is chalked on a slate,
## so everything that is not the table itself is written here in chalk: the score and the chalk
## dots, who sits across, the rule switches, the result of a hand, the opened pack, the tally,
## the settings and the languages. One slate, wiped and written again for each of them.
const Chalk = preload("res://scripts/chalk.gd")
const Glyph = preload("res://scripts/glyph.gd")
const Words = preload("res://scripts/words.gd")
const I18n = preload("res://scripts/i18n.gd")
const Rules = preload("res://scripts/rules.gd")
const Tally = preload("res://scripts/tally.gd")
const PackView = preload("res://scripts/pack_view.gd")
const Display = preload("res://scripts/kit/display.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Telemetry = preload("res://scripts/telemetry/telemetry.gd")

const ME := 0
const THEM := 1
const PRODUCT := "Chalk Sixty-Six"

var app: Node                 ## main.gd
var kind := ""                ## which writing is on the slate now
var scroll: ScrollContainer
var page: VBoxContainer
var back_btn: Button
var _came_from := ""
var _tween: Tween


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	var wood := ColorRect.new()
	wood.color = Chalk.FRAME
	wood.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(wood)
	var face := ColorRect.new()
	face.name = "SlateFace"
	face.color = Chalk.SLATE
	face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	add_child(face)
	var grain := Chalk.Look.texture_layer(face, Chalk.slate_texture())
	grain.modulate.a = 0.6
	face.draw.connect(func() -> void:
		# Brass corner fittings, as on a school slate.
		for corner: Vector2 in [Vector2.ZERO, Vector2(face.size.x, 0), face.size, Vector2(0, face.size.y)]:
			face.draw_circle(corner, 5.0, Chalk.BRASS, true, -1.0, true))
	scroll = ScrollContainer.new()
	scroll.name = "SlateScroll"
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		pad.add_theme_constant_override("margin_" + side, 16)
	pad.add_theme_constant_override("margin_top", 12)
	pad.add_theme_constant_override("margin_bottom", 24)
	scroll.add_child(pad)
	var centre := CenterContainer.new()
	centre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_child(centre)
	page = VBoxContainer.new()
	page.name = "Writing"
	page.add_theme_constant_override("separation", 12)
	centre.add_child(page)
	resized.connect(_fit)
	_fit()


func _fit() -> void:
	page.custom_minimum_size.x = clampf(size.x - 48.0, 200.0, 520.0)


func is_open() -> bool:
	return visible


func open(what: String, from: String = "", quiet: bool = false) -> void:
	_came_from = from
	kind = what
	_wipe()
	match what:
		"home":
			_home()
		"result":
			_result()
		"pack":
			_pack()
		"tally":
			_tally()
		"settings":
			_settings()
		"languages":
			_languages()
		"wipe":
			_wipe_question()
	var was_open := visible
	visible = true
	if quiet:
		return
	scroll.scroll_vertical = 0
	if _tween != null and _tween.is_valid():
		_tween.kill()
	position = Vector2.ZERO
	if not was_open and not app.reduce_motion and app.pace > 0.0:
		# The slate is set down on the table from above.
		position.y = -size.y
		_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_tween.tween_property(self, "position:y", 0.0, 0.32)
	Feedback.play("page", self)
	for node in page.find_children("*", "BaseButton", true, false):
		if not (node as BaseButton).disabled:
			Chalk.focus_later(node as Control)
			break


func close() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	visible = false
	kind = ""
	position = Vector2.ZERO


## The same writing again after a setting changed: no sound, no sliding, and the keyboard
## focus stays on the control that was used.
func rewrite() -> void:
	if not visible or kind == "":
		return
	var at := scroll.scroll_vertical
	var held := get_viewport().gui_get_focus_owner()
	var held_name := str(held.name) if held != null and page.is_ancestor_of(held) else ""
	open(kind, _came_from, true)
	scroll.set_deferred("scroll_vertical", at)
	if held_name != "":
		var again := page.find_child(held_name, true, false) as Control
		if again != null:
			Chalk.focus_later(again)


func _wipe() -> void:
	page.add_theme_constant_override("separation", 12)
	for child in page.get_children():
		page.remove_child(child)
		child.queue_free()


# --- pieces --------------------------------------------------------------------------------

## The heading of a writing, with the way back to the left of it.
func _head(title: String, back_to: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	page.add_child(row)
	back_btn = Glyph.make("back", I18n.t("Back"))
	back_btn.name = "BackButton"
	back_btn.pressed.connect(func() -> void:
		if back_to == "table":
			app.back_to_table()
		else:
			open(back_to))
	row.add_child(back_btn)
	var t := Chalk.write(row, title, Chalk.TITLE, Chalk.CHALK, true, HORIZONTAL_ALIGNMENT_CENTER)
	t.name = "Title"
	var balance := Control.new()
	balance.custom_minimum_size = Vector2(Chalk.TOUCH, Chalk.TOUCH)
	row.add_child(balance)
	_rule()


func _rule() -> void:
	var line := Control.new()
	line.custom_minimum_size.y = 6
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.draw.connect(func() -> void:
		line.draw_line(Vector2(2, 3), Vector2(line.size.x - 2, 2), Color(Chalk.CHALK, 0.7), 2.5, true))
	page.add_child(line)


func _say(text: String, soft: bool = false, size: int = Chalk.TEXT) -> Label:
	return Chalk.write(page, text, size, Chalk.CHALK_SOFT if soft else Chalk.CHALK)


func _sub(text: String) -> Label:
	var l := Chalk.write(page, text, 26, Chalk.BRASS, true)
	return l


## A switch: the words on the left, a chalked box on the right with a tick when it is on.
func _switch(text: String, on: bool, changed: Callable, node_name: String, about: String = "") -> Button:
	var b := Button.new()
	b.name = node_name
	b.text = text
	b.toggle_mode = true
	b.button_pressed = on
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Chalk.dress_switch(b)
	b.accessibility_name = text
	b.accessibility_description = about
	b.draw.connect(func() -> void:
		var box := Rect2(b.size.x - 44.0, (b.size.y - 28.0) * 0.5, 28.0, 28.0)
		b.draw_rect(box, Chalk.CHALK, false, 2.5)
		if b.button_pressed:
			Glyph.paint(b, "tick", box.grow(3.0), Chalk.BRASS))
	b.toggled.connect(func(v: bool) -> void:
		Feedback.play("tap", b)
		changed.call(v)
		b.queue_redraw())
	page.add_child(b)
	if about != "":
		_say(about, true, Chalk.TEXT_SMALL)
	return b


func _button(text: String, pressed_cb: Callable, node_name: String, main_action: bool = false, parent: Node = null) -> Button:
	var b := Chalk.brass_button(text) if main_action else Chalk.chalk_button(text)
	b.name = node_name
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(pressed_cb)
	(parent if parent != null else page).add_child(b)
	return b


## The two countdown numbers, big, with the names over them.
func _numbers(scores: Array, from: Array = []) -> void:
	var row := HBoxContainer.new()
	row.name = "Countdown"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	page.add_child(row)
	for seat in 2:
		if seat == 1:
			# A chalk stroke down the middle of the slate, as scorers draw it.
			var stroke := Control.new()
			stroke.custom_minimum_size = Vector2(6, 96)
			stroke.mouse_filter = Control.MOUSE_FILTER_IGNORE
			stroke.draw.connect(func() -> void:
				stroke.draw_line(Vector2(3, 4), Vector2(2, stroke.size.y - 4), Color(Chalk.CHALK, 0.7), 2.5, true))
			row.add_child(stroke)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", -6)
		col.custom_minimum_size.x = 120
		row.add_child(col)
		var who := Chalk.mark(col, I18n.t(Words.YOU) if seat == ME else Words.opponent(app.bout.level), 20, Chalk.CHALK_SOFT, false)
		who.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		var line := HBoxContainer.new()
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		line.add_theme_constant_override("separation", 14)
		col.add_child(line)
		if from.size() == 2 and int(from[seat]) != int(scores[seat]):
			# The old number stays on the slate, struck through, as a scorer leaves it.
			var old := Chalk.mark(line, str(int(from[seat])), 44, Chalk.CHALK_SOFT)
			old.name = "Old%d" % seat
			old.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			old.accessibility_name = I18n.t("Before: %d") % int(from[seat])
			old.draw.connect(func() -> void:
				old.draw_line(Vector2(-3, old.size.y * 0.66), Vector2(old.size.x + 3, old.size.y * 0.36), Chalk.CHALK, 3.0, true))
		var n := Chalk.mark(line, str(int(scores[seat])), 64, Chalk.CHALK)
		n.name = "Number%d" % seat
		n.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED


## Chalk dots: one for every Bummerl lost, two for a Schneider.
func _dots() -> void:
	var s: Dictionary = app.settings
	var mine := int(s["dots_me"])
	var theirs := int(s["dots_them"])
	if mine + theirs == 0:
		return
	var row := HBoxContainer.new()
	row.name = "Dots"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 28)
	page.add_child(row)
	for count: int in [mine, theirs]:
		var strip := Control.new()
		strip.custom_minimum_size = Vector2(120, 24)
		strip.accessibility_name = I18n.t("Chalk dots: %d") % count
		strip.draw.connect(func() -> void:
			var shown := mini(count, 8)
			var start := strip.size.x * 0.5 - (shown - 1) * 7.0
			for i in shown:
				strip.draw_circle(Vector2(start + i * 14.0, 12.0), 5.0, Chalk.CHALK, true, -1.0, true))
		row.add_child(strip)
	if maxi(mine, theirs) > 8:
		_say(I18n.t("Chalk dots: you %d, the computer %d.") % [mine, theirs], true, Chalk.TEXT_SMALL).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


# --- the writings --------------------------------------------------------------------------

func _home() -> void:
	var title := Chalk.write(page, PRODUCT, 44, Chalk.CHALK, true, HORIZONTAL_ALIGNMENT_CENTER)
	title.name = "Title"
	title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_rule()
	var bout: RefCounted = app.bout
	_numbers(bout.game.get("scores", [7, 7]))
	_dots()
	if bout.has_hand() and not bout.hand_over():
		# The fingerprint of the pack on the table: shown before the first card, and here for
		# as long as the hand lasts.
		var mark := _say(I18n.t("Fingerprint of this hand's sealed pack: %s") % bout.fingerprint(), true, Chalk.TEXT_SMALL)
		mark.name = "PackPrint"
		mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mark.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		_button("Back to the hand", app.back_to_table, "ContinueButton", true)
		_button("New Bummerl", app.ask_new_bummerl, "NewBummerlButton")
	elif bout.has_game():
		_button("Next hand", app.next_hand, "ContinueButton", true)
		_button("New Bummerl", app.ask_new_bummerl, "NewBummerlButton")
	else:
		_button("New Bummerl", app.new_bummerl, "NewBummerlButton", true)
	# What is written on the slate: the opened pack and the tally first.
	_sub("On the slate")
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	page.add_child(grid)
	var pack := _button("Open the pack", func() -> void: open("pack", "home"), "PackButton", false, grid)
	pack.disabled = bout.last_hand.is_empty()
	_button("The tally", func() -> void: open("tally", "home"), "TallyButton", false, grid)
	_button("How to play", app.open_help, "HelpLink", false, grid)
	_button("Settings", func() -> void: open("settings", "home"), "SettingsButton", false, grid)
	# Who sits across.
	_sub("Across the table")
	var seats := HBoxContainer.new()
	seats.name = "Levels"
	seats.add_theme_constant_override("separation", 8)
	page.add_child(seats)
	for i in 3:
		var b := Chalk.chalk_button("%s\n%s" % [Words.OPPONENTS[i], I18n.t(Words.TEMPERS[i])], Chalk.TEXT_SMALL)
		b.name = "Level%d" % i
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		b.toggle_mode = true
		b.button_pressed = int(app.settings["level"]) == i
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 60
		b.accessibility_name = "%s, %s" % [Words.OPPONENTS[i], I18n.t(Words.TEMPERS[i])]
		var lit := Chalk.Look.box(Chalk.SLATE_DEEP, 10, Chalk.BRASS, 3, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(8, 6, 8, 6))
		b.add_theme_stylebox_override("pressed", lit)
		b.add_theme_stylebox_override("hover_pressed", lit)
		b.pressed.connect(func() -> void: app.set_setting("level", i))
		seats.add_child(b)
	if bout.has_hand() and int(app.settings["level"]) != int(bout.level):
		# The hand on the table is finished with the player who began it.
		var later := _say(I18n.t("%s sits down with the next deal.") % Words.opponent(int(app.settings["level"])), true, Chalk.TEXT_SMALL)
		later.name = "LevelNote"
		later.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	# The rule card.
	_sub("House rules")
	_switch("Count my points for me", bool(app.settings["count_points"]), func(v: bool) -> void: app.set_setting("count_points", v), "CountSwitch",
		I18n.k("Off: you call 66 yourself. A wrong call loses the hand, and a 66 nobody calls counts for nothing: the last trick then wins 1 game point. Changes with the next deal."))
	_switch("Four-colour suits", bool(app.settings["four_colour"]), func(v: bool) -> void: app.set_setting("four_colour", v), "FourColourSwitch",
		I18n.k("Diamonds blue and clubs green, so the suits differ by more than shape."))
	_language_button("home")
	_footer()


## Does this build send usage statistics? Only a build that carries the statistics settings
## file does (scripts/telemetry/telemetry.gd: available()); the others send nothing.
static func sends_statistics() -> bool:
	var t := Telemetry.instance()
	return t != null and bool(t.available())


## What the game does and does not do, in one line. The sentence about statistics is shown only
## by a build that really sends them.
static func footer_text(sends: bool) -> String:
	return I18n.k("No ads, no account. Plays offline. Sends anonymous usage statistics (you can switch this off).") if sends \
		else I18n.k("No ads, no account. Plays offline.")


func _footer() -> void:
	var foot := _say(footer_text(sends_statistics()), true, Chalk.TEXT_SMALL)
	foot.name = "Footer"


## Starting a new Bummerl while one is running: asked once, because the chalk cannot be put back.
func _wipe_question() -> void:
	_head("New Bummerl", "home")
	_numbers(app.bout.game.get("scores", [7, 7]))
	_say("This Bummerl is not finished. Starting a new one wipes it off the slate.")
	_button("Wipe it and deal", app.new_bummerl, "WipeButton", true)
	_button("Keep this Bummerl", func() -> void: open("home"), "KeepButton")


func _result() -> void:
	var bout: RefCounted = app.bout
	var r: Dictionary = bout.result()
	var g: Dictionary = bout.game
	var them := Words.opponent(bout.level)
	var won := int(r.get("winner", -1)) == ME
	var bummerl_over := bool(g.get("over", false))
	var title := ""
	if bummerl_over:
		title = I18n.t("The Bummerl is yours.") if int(g["winner"]) == ME else I18n.t("%s wins the Bummerl.") % them
	else:
		title = I18n.t("Your hand.") if won else I18n.t("%s takes the hand.") % them
	var t := Chalk.write(page, title, 40, Chalk.CHALK, true, HORIZONTAL_ALIGNMENT_CENTER)
	t.name = "Title"
	t.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_rule()
	var why := _say(_reason(r, them))
	why.name = "Reason"
	why.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	why.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var pts: Array = r.get("points", [0, 0])
	var line := _say(I18n.t("Card points: you %d, %s %d.") % [int(pts[ME]), them, int(pts[THEM])], true)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var gp := int(r.get("game_points", 0))
	var gl := Chalk.write(page, I18n.t("Game points: %d") % gp, 28, Chalk.BRASS, true, HORIZONTAL_ALIGNMENT_CENTER)
	gl.name = "GamePoints"
	gl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_numbers(g.get("scores", [7, 7]), bout.before)
	if bummerl_over:
		var loser_me := int(g["winner"]) != ME
		var key := ""
		if bool(g.get("schneider", false)):
			key = I18n.k("Schneider: two chalk dots for you.") if loser_me else I18n.k("Schneider: two chalk dots for %s.")
		else:
			key = I18n.k("A chalk dot for you.") if loser_me else I18n.k("A chalk dot for %s.")
		var dl := _say(I18n.t(key) % them if I18n.t(key).contains("%s") else I18n.t(key))
		dl.name = "DotLine"
		dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		_dots()
		_button("New Bummerl", app.new_bummerl, "NextButton", true)
	else:
		_button("Next hand", app.next_hand, "NextButton", true)
	_button("Open the pack", func() -> void: open("pack", "result"), "PackButton")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	page.add_child(row)
	_button("The tally", func() -> void: open("tally", "result"), "TallyButton", false, row)
	_button("The slate", func() -> void: open("home"), "HomeButton", false, row)


#i18n>
const REASONS := {
	"claim_me": "You went out with %d.",
	"claim_them": "%s went out with %d.",
	"wrong_claim_me": "You called 66 with %d.",
	"wrong_claim_them": "%s called 66 with %d.",
	"last_trick_me": "Nobody called 66. You took the last trick.",
	"last_trick_them": "Nobody called 66. %s took the last trick.",
	"close_failed_me": "You closed the talon and did not go out.",
	"close_failed_them": "%s closed the talon and did not go out.",
	"close_beaten_me": "%s closed the talon. You went out first.",
	"close_beaten_them": "You closed the talon. %s went out first.",
}
#<i18n


## One true sentence about how the hand ended.
func _reason(r: Dictionary, them: String) -> String:
	var winner := int(r.get("winner", -1))
	var pts: Array = r.get("points", [0, 0])
	var reason := str(r.get("reason", ""))
	match reason:
		"claim":
			return I18n.t(REASONS["claim_me"]) % int(pts[ME]) if winner == ME else I18n.t(REASONS["claim_them"]) % [them, int(pts[THEM])]
		"wrong_claim":
			# The one who called wrongly is the loser.
			return I18n.t(REASONS["wrong_claim_me"]) % int(pts[ME]) if winner == THEM else I18n.t(REASONS["wrong_claim_them"]) % [them, int(pts[THEM])]
		"last_trick":
			return I18n.t(REASONS["last_trick_me"]) if winner == ME else I18n.t(REASONS["last_trick_them"]) % them
		"close_failed":
			return I18n.t(REASONS["close_failed_me"]) if winner == THEM else I18n.t(REASONS["close_failed_them"]) % them
		"close_beaten":
			return I18n.t(REASONS["close_beaten_me"]) % them if winner == ME else I18n.t(REASONS["close_beaten_them"]) % them
	return ""


func _pack() -> void:
	_head("The pack, as it lay", _came_from if _came_from != "" else "home")
	var bout: RefCounted = app.bout
	if bout.last_hand.is_empty():
		_say("No hand has been finished yet.", true)
		return
	# The sentence below is a promise about this very pack. It is written only when the hand,
	# dealt again from its shuffle number and played through the rules, gives this record.
	if not bout.last_hand_checked():
		var refused := _say("The record of this hand did not pass its check. It is not shown.", true)
		refused.name = "PackRefused"
		return
	app.mark_pack_seen()
	page.add_theme_constant_override("separation", 6)
	var promise := _say("Shuffled once, before the first card was dealt. The order was not touched again.", true, Chalk.TEXT_SMALL)
	promise.name = "PackPromise"
	var view: PackView = PackView.new()
	view.name = "PackView"
	view.four_colour = bool(app.settings["four_colour"])
	view.animate = not app.reduce_motion and app.pace > 0.0
	page.add_child(view)
	view.show_pack(bout.report(), Words.opponent(bout.level))
	# The same eight characters the table showed before the first card of that hand.
	var print_line := _say(I18n.t("Fingerprint: %s") % bout.print_of(bout.last_hand), true, Chalk.TEXT_SMALL)
	print_line.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	print_line.name = "PrintLine"
	var seed_line := _say(I18n.t("Shuffle number: %s") % str(bout.last_hand["seed"]), true, Chalk.TEXT_SMALL)
	seed_line.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	seed_line.name = "SeedLine"
	_fit_pack.call_deferred()


## All twenty cards belong on one screen: if the page has come out taller than the slate, the
## cards are made smaller by what is missing (never under 36 px wide; then the page scrolls).
func _fit_pack() -> void:
	for i in 2:
		if not is_inside_tree():
			return
		await get_tree().process_frame
	var view := page.find_child("PackView", true, false) as PackView
	if kind != "pack" or view == null:
		return
	var over := page.size.y + 36.0 - scroll.size.y
	if over > 0.0:
		view.shrink_by(over)


#i18n>
const TALLY_ROWS := ["Hands dealt", "Ace of trumps held", "King and queen of a suit", "Of those, in trumps", "Card points, on average"]
#<i18n


func _tally() -> void:
	_head("The tally", _came_from if _came_from != "" else "home")
	_say("What each side was dealt in its first five cards, counted since this game was installed.", true)
	var t: Dictionary = app.bout.tally
	var grid := GridContainer.new()
	grid.name = "TallyGrid"
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	page.add_child(grid)
	var head := func(text: String) -> void:
		var l := Chalk.write(grid, text, 22, Chalk.BRASS, true, HORIZONTAL_ALIGNMENT_RIGHT)
		l.size_flags_horizontal = Control.SIZE_SHRINK_END
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
	var first := Chalk.write(grid, "", Chalk.TEXT, Chalk.CHALK)
	first.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.call(Words.YOU)
	head.call(I18n.k("Computer"))
	var rows := [
		[TALLY_ROWS[0], str(int(t["hands"][ME])), str(int(t["hands"][THEM]))],
		[TALLY_ROWS[1], str(int(t["trump_aces"][ME])), str(int(t["trump_aces"][THEM]))],
		[TALLY_ROWS[2], str(int(t["marriages"][ME])), str(int(t["marriages"][THEM]))],
		[TALLY_ROWS[3], str(int(t["royal_marriages"][ME])), str(int(t["royal_marriages"][THEM]))],
		[TALLY_ROWS[4], I18n.two_decimals(Tally.mean_points(t, ME)), I18n.two_decimals(Tally.mean_points(t, THEM))],
	]
	for i in rows.size():
		var row: Array = rows[i]
		var l := Chalk.write(grid, row[0], Chalk.TEXT, Chalk.CHALK)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for seat in 2:
			var n := Chalk.write(grid, row[1 + seat], 30, Chalk.CHALK, true, HORIZONTAL_ALIGNMENT_RIGHT)
			n.name = "Tally_%d_%d" % [i, seat]
			n.size_flags_horizontal = Control.SIZE_SHRINK_END
			n.autowrap_mode = TextServer.AUTOWRAP_OFF
			n.custom_minimum_size.x = 64
			n.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_say("These are counts, nothing more. Over a few hands they differ by chance; over many they come close.", true, Chalk.TEXT_SMALL)


func _settings() -> void:
	_head("Settings", _came_from if _came_from != "" else "home")
	Feedback.load_settings()
	Display.load_settings()
	_switch("Sound", Feedback.sound_on, Feedback.set_sound, "SoundSwitch")
	_switch("Vibration", Feedback.haptics_on, Feedback.set_haptics, "VibrationSwitch")
	_switch("Larger text", Display.large_text, func(v: bool) -> void: app.set_display("large_text", v), "LargeTextSwitch")
	_switch("High contrast", Display.high_contrast, func(v: bool) -> void: app.set_display("high_contrast", v), "HighContrastSwitch")
	_switch("Four-colour suits", bool(app.settings["four_colour"]), func(v: bool) -> void: app.set_setting("four_colour", v), "FourColourSwitch")
	_switch("Reduce motion", bool(app.settings["reduce_motion"]), func(v: bool) -> void: app.set_setting("reduce_motion", v), "ReduceMotionSwitch")
	_switch("Play a card with one tap", bool(app.settings["single_tap"]), func(v: bool) -> void: app.set_setting("single_tap", v), "SingleTapSwitch",
		I18n.k("Off: the first tap lifts a card, the second plays it."))
	_language_button("settings")
	_sub("Privacy")
	var box := VBoxContainer.new()
	box.name = "PrivacyBox"
	box.add_theme_constant_override("separation", 8)
	page.add_child(box)
	# In a store build the statistics switch appears here; a build without the settings file
	# sends nothing and shows no switch.
	var share := Telemetry.switch_in(box)
	if share != null:
		Chalk.dress_switch(share)
	var privacy := _button("Privacy policy", func() -> void: app.open_link(Chalk.PRIVACY_URL), "PrivacyButton", false, box)
	privacy.accessibility_name = I18n.t("Privacy policy")
	_button("Terms of Service", func() -> void: app.open_link(Chalk.TERMS_URL), "TermsButton", false, box)
	_footer()
	var ver := _say(I18n.t("Version %s") % str(ProjectSettings.get_setting("application/config/version")), true, Chalk.TEXT_SMALL)
	ver.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED


## The way to the languages, saying which one is set. It is on the slate itself as well as in
## the settings, so that a player in the wrong language finds it.
func _language_button(from: String) -> void:
	var lang := _button("", func() -> void: open("languages", from), "LanguageButton")
	lang.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var chosen := str(app.settings["lang"])
	lang.text = "%s: %s" % [I18n.t("Language"), I18n.name_of(chosen) if chosen != "" else I18n.t("Same as the device")]
	lang.accessibility_name = lang.text


func _languages() -> void:
	_head("Language", _came_from if _came_from in ["home", "settings"] else "settings")
	var chosen := str(app.settings["lang"])
	var entries: Array = [["", I18n.t("Same as the device")]]
	entries.append_array(I18n.LANGS)
	for pair: Array in entries:
		var code: String = pair[0]
		var b := Chalk.chalk_button(pair[1])
		b.name = "Lang_%s" % (code if code != "" else "device")
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.toggle_mode = true
		b.button_pressed = code == chosen
		if code == chosen:
			var lit := Chalk.Look.box(Chalk.SLATE_DEEP, 10, Chalk.BRASS, 3, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(14, 8, 14, 8))
			b.add_theme_stylebox_override("pressed", lit)
			b.add_theme_stylebox_override("hover_pressed", lit)
		b.pressed.connect(func() -> void: app.set_language(code))
		page.add_child(b)
