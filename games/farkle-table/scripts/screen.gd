extends RefCounted
## Draws the two places of the game: the table and the score pad for real dice. Reads the state of `g`
## (main.gd); changes nothing in it. Layout and look: DESIGN.md.

const R = preload("res://scripts/rules.gd")
const P = preload("res://scripts/palette.gd")
const Words = preload("res://scripts/words.gd")
const I18n = preload("res://scripts/i18n.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Display = preload("res://scripts/kit/display.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Bone = preload("res://scripts/bone.gd")
const Paper = preload("res://scripts/paper.gd")
const Signs = preload("res://scripts/signs.gd")
const CLEAR := Color(0, 0, 0, 0)
const ROLL_S := 0.6
const WIDEST := 560.0
const TYPED := [50, 100, 500, 1000]

static var face: Font = null

var g: Control
var scroll: ScrollContainer
var box: MarginContainer
var page: VBoxContainer
var title: Label
var help_button: Button
var menu_button: Button
var tabs: Array = []
var sheet: Paper
var sheet_button: Button
var tray: PanelContainer
var tray_row: HFlowContainer
var tray_note: Label
var tray_total: Label
var felt: Control
var dice: Array = []
var faces_row: HBoxContainer
var faces: Array = []
var typed_row: HBoxContainer
var steps: HBoxContainer
var roll_on: Button
var typing: Button
var undo: Button
var gap: Control
var readout: Label
var hint_key: Button
var key_main: Button
var key_side: Button
var keys: HBoxContainer
var show_typing := false
var _count: Tween


func _init(owner: Control) -> void:
	g = owner
	face = g.f_bold


# ── building ────────────────────────────────────────────────────────────────
func build() -> void:
	var back := ColorRect.new()
	back.color = P.FELT
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.add_child(back)
	var lamp := TextureRect.new()
	lamp.texture = _lamp()
	lamp.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lamp.stretch_mode = TextureRect.STRETCH_SCALE
	lamp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	lamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.add_child(lamp)
	Look.texture_layer(g, Look.grain(Color.BLACK, 0.10, 128, 5))
	scroll = ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	g.add_child(scroll)
	box = MarginContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("margin_top", 6)
	box.add_theme_constant_override("margin_bottom", 10)
	scroll.add_child(box)
	page = VBoxContainer.new()
	page.add_theme_constant_override("separation", 7)
	box.add_child(page)
	SafeArea.attach(scroll)
	_header()
	sheet = Paper.new()
	sheet.setup(g.f_bold, g.f_display)
	page.add_child(sheet)
	sheet_button = Button.new()
	sheet_button.flat = true
	sheet_button.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sheet_button.accessibility_name = I18n.t("Score sheet")
	for k in ["normal", "hover", "pressed", "disabled"]:
		sheet_button.add_theme_stylebox_override(k, StyleBoxEmpty.new())
	sheet_button.add_theme_stylebox_override("focus", Look.focus_ring(P.IVORY, 6))
	sheet_button.pressed.connect(func() -> void: g.sheets.open_sheet())
	sheet.add_child(sheet_button)
	_tray()
	_felt()
	_entry()
	readout = Look.label(page, "", g.f_text, 18, P.IVORY, HORIZONTAL_ALIGNMENT_CENTER)
	readout.name = "Readout"
	readout.custom_minimum_size.y = 50
	readout.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_keys()


## Light from one lamp above the table.
func _lamp() -> GradientTexture2D:
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(1.0, 0.93, 0.70, 0.20), Color(1.0, 0.93, 0.70, 0.0), Color(0, 0.03, 0.02, 0.34)])
	fade.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	var t := GradientTexture2D.new()
	t.gradient = fade
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.42)
	t.fill_to = Vector2(0.5, 1.12)
	t.width = 128
	t.height = 256
	return t


func _header() -> void:
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	page.add_child(head)
	title = Look.label(head, "Farkle Table", g.f_display, 27, P.IVORY, HORIZONTAL_ALIGNMENT_LEFT, false)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title.clip_text = false
	help_button = button(head, "?", func() -> void: g.sheets.open_help(), "plain", 21)
	help_button.accessibility_name = I18n.t("Help")
	help_button.custom_minimum_size = Vector2(46, 46)
	help_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	help_button.autowrap_mode = TextServer.AUTOWRAP_OFF
	menu_button = button(head, I18n.t("Menu"), func() -> void: g.sheets.open_menu(), "plain", 17)
	menu_button.custom_minimum_size = Vector2(84, 46)
	menu_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	menu_button.autowrap_mode = TextServer.AUTOWRAP_OFF
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	page.add_child(row)
	tabs = [button(row, I18n.t("Play"), func() -> void: g.show_pad(false), "tab", 17),
		button(row, I18n.t("Score real dice"), func() -> void: g.show_pad(true), "tab", 17)]
	for t in tabs:
		t.custom_minimum_size.y = 44
		t.autowrap_mode = TextServer.AUTOWRAP_OFF


func _tray() -> void:
	tray = PanelContainer.new()
	tray.add_theme_stylebox_override("panel", Look.box(P.WALNUT, 11, P.WALNUT_DARK, 3, P.SHADOW, 5, Vector2(0, 3), Vector4(11, 5, 11, 5)))
	page.add_child(tray)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	tray.add_child(row)
	tray_row = HFlowContainer.new()
	tray_row.add_theme_constant_override("h_separation", 3)
	tray_row.add_theme_constant_override("v_separation", 2)
	tray_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tray_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tray_row.custom_minimum_size.y = 34
	tray_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(tray_row)
	tray_note = Look.label(row, "", g.f_text, 16, P.CHALK)
	tray_note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tray_total = Look.label(row, "0", g.f_display, 27, P.IVORY, HORIZONTAL_ALIGNMENT_RIGHT, false)
	tray_total.size_flags_horizontal = Control.SIZE_SHRINK_END
	tray_total.size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _felt() -> void:
	felt = Control.new()
	felt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(felt)
	felt.size_flags_vertical = Control.SIZE_EXPAND_FILL
	felt.resized.connect(_place_dice)
	for i in 6:
		var d := Bone.new()
		d.show_value(P.REST_FACES[i])
		d.tilt = P.TILT[i]
		d.pressed.connect(func() -> void: g.pick(i))
		felt.add_child(d)
		dice.append(d)


func _entry() -> void:
	faces_row = HBoxContainer.new()
	faces_row.add_theme_constant_override("separation", 5)
	page.add_child(faces_row)
	for v in range(1, 7):
		var d := Bone.new()
		d.show_value(v)
		d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		d.pressed.connect(func() -> void: g.pad_add(v))
		faces_row.add_child(d)
		faces.append(d)
	typed_row = HBoxContainer.new()
	typed_row.add_theme_constant_override("separation", 6)
	page.add_child(typed_row)
	for points in TYPED:
		button(typed_row, P.mark_ltr() + "+" + P.fmt(points), func() -> void: g.pad_type(points), "plain", 18).custom_minimum_size.y = 54
	steps = HBoxContainer.new()
	steps.add_theme_constant_override("separation", 7)
	page.add_child(steps)
	roll_on = button(steps, I18n.t("Next roll"), func() -> void: g.pad_roll_on(), "plain", 17)
	typing = button(steps, "", func() -> void:
		show_typing = not show_typing
		render(), "plain", 17)
	undo = button(steps, "", func() -> void: g.pad_undo(), "plain", 17)
	undo.accessibility_name = I18n.t("Undo")
	undo.custom_minimum_size = Vector2(56, 46)
	undo.size_flags_horizontal = Control.SIZE_SHRINK_END
	Signs.on(undo, "undo", P.IVORY)


func _keys() -> void:
	keys = HBoxContainer.new()
	keys.add_theme_constant_override("separation", 8)
	page.add_child(keys)
	hint_key = button(keys, "", func() -> void: g.show_hint(), "plain", 18)
	hint_key.accessibility_name = I18n.t("Hint")
	hint_key.custom_minimum_size = Vector2(54, 60)
	hint_key.size_flags_horizontal = Control.SIZE_SHRINK_END
	Signs.on(hint_key, "bulb", P.IVORY)
	key_side = button(keys, "", func() -> void: g.side_key(), "ivory", 19)
	key_side.custom_minimum_size.y = 60
	key_main = button(keys, "", func() -> void:
		if g.on_pad or Time.get_ticks_msec() - g.passed_at > 400:
			g.main_key(), "primary", 21)
	key_main.custom_minimum_size.y = 60
	key_main.size_flags_stretch_ratio = 1.3


## kind: "primary" (brass), "ivory", "plain" (dark felt), "chosen" and "tab".
func button(parent: Node, text: String, cb: Callable, kind: String = "plain", px: int = 18) -> Button:
	var b := make_button(text, kind, px)
	b.pressed.connect(func() -> void:
		g.motion.press(b)
		cb.call())
	parent.add_child(b)
	return b


static func make_button(text: String, kind: String, px: int) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(46, 46)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dress(b, kind, px)
	return b


static func dress(b: Button, kind: String, px: int) -> void:
	var fill := P.BRASS
	var edge := P.BRASS_EDGE
	var ink := P.PIP
	match kind:
		"ivory":
			fill = P.IVORY
			edge = Color("#B9A77E")
		"plain", "tab":
			fill = P.FELT_DEEP
			edge = P.CHALK.darkened(0.45)
			ink = P.IVORY
	var pad := Vector4(8, 5, 8, 5)
	var states := {"focus": Look.focus_ring(P.IVORY, 12), "ink": ink, "ink_disabled": P.CHALK.darkened(0.2)}
	if kind == "tab":
		states.merge({"normal": Look.box(CLEAR, 0, CLEAR, 0), "hover": Look.box(Color(1, 1, 1, 0.05), 0, CLEAR, 0),
			"pressed": Look.box(Color(1, 1, 1, 0.08), 0, CLEAR, 0), "disabled": Look.box(CLEAR, 0, CLEAR, 0)})
	else:
		var up := Look.key(fill, 12, edge, 3)
		for s in [up]:
			s.content_margin_left = 8
			s.content_margin_right = 8
		states.merge({"normal": up, "hover": up, "pressed": Look.box(fill.darkened(0.08), 12, edge, 1, CLEAR, 0, Vector2.ZERO, pad),
			"disabled": Look.box(P.FELT_DEEP.darkened(0.2), 12, P.CHALK.darkened(0.55), 1, CLEAR, 0, Vector2.ZERO, pad)})
	Look.dress(b, states, face, px)


# ── drawing the state ───────────────────────────────────────────────────────
func render() -> void:
	var view: Vector2 = g.get_viewport_rect().size
	var side := maxf(14.0, (view.x - WIDEST) / 2.0)
	box.add_theme_constant_override("margin_left", int(side))
	box.add_theme_constant_override("margin_right", int(side))
	for i in 2:
		_tab(tabs[i], (i == 1) == g.on_pad)
	for c in [felt, hint_key]:
		c.visible = not g.on_pad
	for c in [steps]:
		c.visible = g.on_pad
	faces_row.visible = g.on_pad and not show_typing
	typed_row.visible = g.on_pad and show_typing
	readout.size_flags_vertical = Control.SIZE_EXPAND_FILL if g.on_pad else Control.SIZE_FILL
	if g.on_pad:
		_render_pad(view)
	else:
		_render_table(view)


func _tab(t: Button, on: bool) -> void:
	var line := Look.box(CLEAR, 0, P.BRASS if on else P.CHALK.darkened(0.55), 0)
	line.border_width_bottom = 4 if on else 1
	line.content_margin_left = 4
	line.content_margin_right = 4
	for k in ["normal", "hover"]:
		t.add_theme_stylebox_override(k, line)
	t.accessibility_description = I18n.t("chosen") if on else ""


func _render_table(view: Vector2) -> void:
	var m: RefCounted = g.game
	sheet.refresh(m, g.names(), 1 if view.y < 740.0 else (2 if view.y < 860.0 else 3))
	# Two rows of three dice; on a tall phone they grow.
	var die := clampf(minf((minf(view.x, WIDEST) - 28.0) / 3.0 - 22.0, (view.y - (480.0 if Display.large_text else 430.0)) / 2.9), 66.0, 104.0)
	felt.custom_minimum_size.y = die * 2.0 + 34.0
	for d in dice:
		d.size = Vector2(die, die)
	_place_dice()
	_fill_tray([m.kept] if not m.kept.is_empty() else [], P.fmt(m.points))
	tray_note.text = "" if not m.kept.is_empty() or m.points > 0 else I18n.t("This turn")
	var live: bool = g.is_live()
	var shown: Array = m.dice if not m.dice.is_empty() else (g.lost_dice if not g.lost_dice.is_empty() else P.REST_FACES.slice(0, m.left))
	var scoring: Array = R.scoring(shown, m.house) if live else []
	for i in 6:
		var d: Bone = dice[i]
		d.visible = i < shown.size()
		if not d.visible:
			continue
		d.disabled = not live
		d.focus_mode = Control.FOCUS_ALL if live else Control.FOCUS_NONE
		d.held = live and g.mask & (1 << i) != 0
		d.marked = live and g.hint_mask & (1 << i) != 0 and not d.held
		d.dull = (live and not scoring[i]) or (m.dice.is_empty() and not g.lost_dice.is_empty())
		if g.show_roll:
			d.roll(shown[i], 0.0 if g.reduced_motion else ROLL_S, i * 0.03)
		else:
			d.show_value(shown[i])
			if not live and m.dice.is_empty():
				d.settle()
	if g.show_roll:
		g.show_roll = false
	_table_keys(m, live)


func _table_keys(m: RefCounted, live: bool) -> void:
	var faces_held := R.subset(m.dice, g.mask) if live else []
	var points: int = R.score(faces_held, m.house) if live else 0
	hint_key.visible = live
	key_side.visible = not m.over() and not m.is_computer()
	key_main.disabled = false
	dress(key_main, "primary", 21)
	dress(key_side, "ivory", 19)
	if m.over():
		key_main.text = I18n.t("Result")
		readout.text = g.note
	elif m.is_computer():
		key_main.text = I18n.t("Skip ahead")
		dress(key_main, "plain", 19)
		readout.text = g.note if g.note != "" else I18n.t("%s is rolling.") % g.name_of(m.seat)
	elif not live:
		key_main.text = I18n.t("Roll %d dice") % m.left if m.left > 1 else I18n.t("Roll one die")
		key_side.text = _bank_text(m.points)
		key_side.disabled = not m.can_bank(m.points)
		readout.text = g.note if g.note != "" else _opening(m)
	else:
		var total: int = m.points + points
		key_main.text = I18n.t("Keep and roll %d") % R.remaining(m.dice.size(), faces_held.size()) if points > 0 else I18n.t("Keep and roll")
		key_main.disabled = points == 0
		key_side.text = _bank_text(total if points > 0 else 0)
		key_side.disabled = points == 0 or not m.can_bank(total)
		readout.text = g.note
		if g.note == "":
			if points > 0:
				readout.text = Words.sum(faces_held, m.house)
			elif not faces_held.is_empty():
				readout.text = I18n.t("Every die you keep must score.")
			elif g.coach == 1:
				readout.text = I18n.t("Tap dice that score: a 1 is 100, a 5 is 50.")
			else:
				readout.text = I18n.t("Bright dice score.")
	if g.coach == 2 and points > 0 and g.note == "":
		readout.text += "\n" + I18n.t("Roll the rest, or bank what you have.")


func _bank_text(points: int) -> String:
	return I18n.t("Bank %s") % P.fmt(points) if points > 0 else I18n.t("Bank")


## What stands before a turn: the number to beat, the opening score, or whose turn it is.
func _opening(m: RefCounted) -> String:
	if m.is_final():
		return I18n.t("Last turn. Beat {points}.").format({"points": P.fmt(m.seats[m.leader()]["score"])})
	if g.coach == 0:
		return I18n.t("Roll the six dice.")
	if g.people_here() > 1:
		return I18n.t("%s, your turn.") % g.name_of(m.seat)
	if m.needed() > 0:
		return I18n.t("{points} in one turn gets you on the board.").format({"points": P.fmt(m.needed())})
	return I18n.t("First to {points} wins.").format({"points": P.fmt(m.house["goal"])}) if m.seats[0]["turns"] == 0 else I18n.t("Your turn.")


func _render_pad(view: Vector2) -> void:
	var p: RefCounted = g.pad
	var people: Array = p.seats.map(func(s: Dictionary) -> String: return s["name"])
	sheet.tight = view.y < 740.0
	# The paper takes what the rest leaves free.
	var used := 46.0 + 44 + 60 + 54 + 46 + 60 + 7 * 7 + 16 + 52
	sheet.refresh(p, people, clampi(int((view.y - used - 90.0) / sheet.line()), 2, 14))
	_fill_tray(p.rolls.filter(func(r: Array) -> bool: return not r.is_empty()), P.fmt(p.total()))
	tray_note.text = "" if p.total() > 0 or not p.rolls[0].is_empty() else I18n.t("Tap what you set aside")
	for d in faces:
		d.custom_minimum_size = Vector2(44, 54)
		d.disabled = not p.can_add()
		d.dull = d.disabled
	roll_on.disabled = not p.can_roll_on()
	typing.text = I18n.t("Dice") if show_typing else I18n.t("Number")
	typing.disabled = p.over()
	undo.disabled = p.undo.is_empty()
	key_side.visible = not p.over()
	key_side.disabled = false
	key_side.text = I18n.t("Farkle")
	key_main.disabled = not p.over() and not (p.roll_ok() and p.can_bank(p.total()))
	dress(key_main, "primary", 21)
	dress(key_side, "ivory", 19)
	key_main.text = I18n.t("New game") if p.over() else _bank_text(p.total())
	if p.over():
		readout.text = I18n.t("%s wins.") % people[p.winner]
	elif not p.roll_ok():
		readout.text = I18n.t("Every die you keep must score.")
	elif not p.rolls.back().is_empty():
		readout.text = Words.sum(p.rolls.back(), p.house)
	elif p.rolls.size() > 1:
		readout.text = I18n.t("Roll %d dice") % p.thrown() if p.thrown() > 1 else I18n.t("Roll one die")
	elif p.is_final():
		readout.text = "%s: %s" % [people[p.seat], I18n.t("Last turn. Beat {points}.").format({"points": P.fmt(p.seats[p.leader()]["score"])})]
	elif p.needed() > 0:
		readout.text = "%s: %s" % [people[p.seat], I18n.t("{points} in one turn gets you on the board.").format({"points": P.fmt(p.needed())})]
	else:
		readout.text = I18n.t("%s, your turn.") % people[p.seat]
	_fit_pad.call_deferred()


## Tall scripts and Larger text need room: the paper gives up lines before the page has to scroll.
func _fit_pad() -> void:
	if not g.on_pad or sheet.as_list() or not is_instance_valid(box):
		return
	var over := box.get_combined_minimum_size().y - scroll.size.y
	if over > 0.0 and sheet.rows > 1:
		sheet.refresh(g.pad, sheet.names, maxi(1, sheet.rows - ceili(over / sheet.line())))


## Small dice in the walnut tray, a gap between one roll and the next.
func _fill_tray(groups: Array, total: String) -> void:
	for c in tray_row.get_children():
		tray_row.remove_child(c)
		c.queue_free()
	var said := PackedStringArray()
	var many := 0
	for r in groups:
		many += r.size()
	var px := 30.0 if many <= 6 else 24.0
	for k in groups.size():
		if k > 0:
			var space := Control.new()
			space.custom_minimum_size = Vector2(6, px)
			space.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tray_row.add_child(space)
		for v in groups[k]:
			var d := Bone.new()
			d.show_value(v)
			d.custom_minimum_size = Vector2(px, px)
			d.disabled = true
			d.focus_mode = Control.FOCUS_NONE
			d.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tray_row.add_child(d)
			said.append(str(v))
	tray_row.visible = not groups.is_empty()
	tray_note.visible = groups.is_empty()
	tray_total.text = total
	tray.accessibility_name = "%s: %s. %s" % [I18n.t("This turn"), total, " ".join(said)]


func _place_dice() -> void:
	var w := felt.size.x
	var h := felt.size.y
	for i in 6:
		var d: Bone = dice[i]
		# The two rows keep together in the middle of whatever room there is.
		var apart := minf(h / 2.0, d.size.y * 1.3)
		var middle: Vector2 = Vector2(w * (i % 3 + 0.5) / 3.0, h / 2.0 + (i / 3 - 0.5) * apart) + P.JITTER[i]
		d.position = middle - d.size / 2.0


func visible_dice() -> Array:
	return dice.filter(func(d: Bone) -> bool: return d.visible)


## Lets a score run up on the paper; the state behind it is already final.
func count_up(i: int, from: int, to: int) -> void:
	if g.reduced_motion or from == to or not g.is_inside_tree():
		return
	if _count != null:
		_count.kill()
	sheet.counting = {i: from}
	_count = sheet.create_tween()
	_count.tween_method(func(v: float) -> void:
		sheet.counting = {i: roundi(v / 50.0) * 50}
		sheet.queue_redraw(), float(from), float(to), 0.6)
	_count.tween_callback(func() -> void:
		sheet.counting = {}
		sheet.queue_redraw())
