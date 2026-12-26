extends RefCounted
## The Mexican Train table: one row per train, all on one screen, then the boneyard bar and
## your tiles. A row says whose train it is, how many tiles that player holds, whether it is
## open (a raised flag) or closed (a barrier), and the number the next tile must match.
## The game (train_game.gd) owns all state; this only places and draws it.

const T = preload("res://scripts/train_rules.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Tile = preload("res://scripts/domino_tile.gd")
const Marks = preload("res://scripts/train_marks.gd")
const Parts = preload("res://scripts/board.gd")
const I18n = preload("res://scripts/i18n.gd")

const GAP := 5.0
const ROW_MIN := 48.0
const ROW_MAX := 92.0
const BAR_H := 54.0
const LIFT_PAD := 18.0
const GLIDE_S := 0.22

var host = null
var game = null
var root: Control = null
var rows: Array = []
var yard = null
var yard_count: Label = null
var sort_btn: Button = null
var chip: Control = null
var chip_label: Label = null
var rails: _Rails = null
var tiles: Dictionary = {}
var spawn: Dictionary = {}


func _init(h, g) -> void:
	host = h
	game = g


func build() -> void:
	rails = _Rails.new(host)
	root.add_child(rails)
	yard = Parts._Boneyard.new(host)
	yard.pressed.connect(game.tap_boneyard)
	root.add_child(yard)
	yard_count = _number(root, I18n.t("Tiles in the boneyard"))
	sort_btn = _SortButton.new(host)
	sort_btn.pressed.connect(game.toggle_sort)
	root.add_child(sort_btn)
	chip = Control.new()
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(chip)
	chip.add_child(Parts._PipIcon.new(host))
	chip_label = _number(chip, "")
	chip_label.add_theme_color_override("font_color", host.ON_TABLE)


func _number(parent: Node, a11y: String) -> Label:
	var l := Look.label(parent, "0", host.f_num, 26, host.GOLD_TEXT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size_flags_horizontal = Control.SIZE_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.accessibility_name = a11y
	return l


func tile(t: int) -> Tile:
	if not tiles.has(t):
		var d := Tile.new()
		d.setup(game.look(), T.high(t), T.low(t))
		d.pressed.connect(game.tap_tile.bind(t))
		root.add_child(d)
		tiles[t] = d
	return tiles[t]


# ── geometry ────────────────────────────────────────────────────────────────
## How the hand is laid out: {"per", "lines", "w", "h"} for n tiles in the space left.
static func hand_plan(n: int, w: float, space: float) -> Dictionary:
	# Eight in a line at most on a phone, so that a tile never gets too narrow for a finger;
	# a very long hand takes a third line and the page scrolls on the smallest phones.
	var per := 14 if w >= 760.0 else (8 if n > 14 else 7)
	var lines := maxi(1, ceili(float(n) / per))
	var tw := minf(56.0, floorf((w - GAP * (per - 1)) / per))
	var th := clampf(floorf((space - LIFT_PAD - 8.0) / lines - GAP), 56.0, floorf(tw * 1.75))
	return {"per": per, "lines": lines, "w": tw, "h": th, "block": LIFT_PAD + lines * (th + GAP) + 8.0}


func place_all() -> void:
	if root == null or game.st.is_empty():
		return
	var st: Dictionary = game.st
	var w := maxf(root.size.x, 300.0)
	var h := root.size.y
	var n_rows := int(st["players"]) + 1
	_need_rows(n_rows)
	var hand: Array = game.hand_order()
	var rows_min := n_rows * (ROW_MIN + 4.0)
	var plan := hand_plan(hand.size(), w, h - rows_min - BAR_H - 6.0)
	root.custom_minimum_size.y = rows_min + BAR_H + LIFT_PAD + int(plan["lines"]) * (56.0 + GAP) + 14.0
	var row_h := clampf((h - BAR_H - 6.0 - float(plan["block"])) / n_rows - 4.0, ROW_MIN, ROW_MAX)
	var slack := maxf(0.0, h - BAR_H - 6.0 - float(plan["block"]) - n_rows * (row_h + 4.0))
	# The Mexican Train on top, the computers, and your own train nearest to your tiles.
	var order: Array = [n_rows - 1] + range(1, n_rows - 1) + [0]
	var tag := 0.0
	for i in n_rows:
		rows[i].fill(st, i)
		tag = maxf(tag, rows[i].tag_width())
	var y := slack / 2.0
	for i in order:
		rows[i].place(Rect2(0, y, w, row_h), tag)
		y += row_h + 4.0
	y += slack / 2.0 + 2.0
	_place_bar(w, y, st)
	_place_hand(w, y + BAR_H, hand, plan, st)
	spawn = {}


func _need_rows(n: int) -> void:
	while rows.size() < n:
		var r := _Row.new(host, game, rows.size())
		r.pressed.connect(game.tap_train.bind(rows.size()))
		root.add_child(r)
		root.move_child(r, rows.size())
		rows.append(r)
	for i in rows.size():
		rows[i].visible = i < n


func _place_bar(w: float, y: float, st: Dictionary) -> void:
	var n := (st["boneyard"] as Array).size()
	yard.size = Vector2(66, 54)
	yard.custom_minimum_size = yard.size
	yard.position = Vector2(0, y)
	yard.count = n
	yard.lit = game.can_draw_now()
	yard.hinted = game.hint_kind == "draw"
	yard.accessibility_name = I18n.t("Boneyard, %d tiles. Tap to draw one") % n if n > 0 else I18n.t("Boneyard, empty")
	yard_count.position = Vector2(72, y)
	yard_count.size = Vector2(44, BAR_H)
	yard_count.text = str(n)
	sort_btn.size = Vector2(76, 48)
	sort_btn.position = Vector2((w - 76.0) / 2.0, y + 3.0)
	sort_btn.on = game.sorted
	sort_btn.accessibility_name = I18n.t("My tiles as a train, on") if game.sorted else I18n.t("My tiles as a train, off")
	var total := T.hand_pips(st["hands"][0])
	chip_label.text = str(total)
	chip.accessibility_name = I18n.t("Pips in your hand: %d") % total
	chip.size = Vector2(104, BAR_H)
	chip.position = Vector2(w - 106.0, y)
	chip.get_child(0).position = Vector2(0, (BAR_H - 22.0) / 2.0)
	chip_label.position = Vector2(46, 0)
	chip_label.size = Vector2(58, BAR_H)


func _place_hand(w: float, y0: float, hand: Array, plan: Dictionary, st: Dictionary) -> void:
	var mine: bool = game.my_turn()
	var playable: Array = game.playable()
	var per: int = plan["per"]
	var size := Vector2(plan["w"], plan["h"])
	var spots: Array = []
	var at: int = int(st["hub"]) if game.sorted else -1
	if game.sorted:
		at = T.end_of(st, 0)
	for i in hand.size():
		var t: int = hand[i]
		var line := i / per
		var in_line := mini(per, hand.size() - line * per)
		var x := (w - in_line * size.x - (in_line - 1) * GAP) / 2.0 + (i % per) * (size.x + GAP)
		var pos := Vector2(x, y0 + LIFT_PAD + line * (size.y + GAP))
		var d := tile(t)
		var fresh := not d.visible or not d.has_meta("placed")
		d.visible = true
		d.vertical = true
		if game.sorted and i < game.plan.size():
			# Along the planned train the upper half meets the lower half of the tile before.
			d.set_pips(at, T.other(t, at))
			at = T.other(t, at)
			spots.append(Rect2(pos, size))
		else:
			d.set_pips(T.high(t), T.low(t))
		d.custom_minimum_size = size
		d.size = size
		d.pivot_offset = size / 2.0
		d.z_index = 10
		var ok := t in playable
		d.lit = ok
		d.chosen = t == game.sel
		d.hinted = t == game.hint_tile
		d.dimmed = mine and not playable.is_empty() and not ok
		var word := I18n.spoken_pair(T.high(t), T.low(t))
		var form := "%s"
		if d.chosen:
			form = I18n.t("%s, chosen")
		elif ok:
			form = I18n.t("%s, can play")
		elif mine:
			form = I18n.t("%s, no match")
		d.accessibility_name = form % word
		if fresh and spawn.has(t):
			d.position = spawn[t]
			glide(d, pos)
		elif fresh or _still():
			d.position = pos
		else:
			glide(d, pos)
		d.set_meta("placed", true)
	for t in tiles:
		if not t in hand:
			tiles[t].visible = false
			tiles[t].remove_meta("placed")
	rails.set_spots(spots)


func _still() -> bool:
	return host.reduced_motion or host.instant or not host.is_inside_tree()


func glide(d: Control, to: Vector2) -> void:
	var old: Variant = d.get_meta("mv") if d.has_meta("mv") else null
	if old is Tween and (old as Tween).is_valid():
		(old as Tween).kill()
	if _still() or d.position.is_equal_approx(to):
		d.position = to
		return
	var tw: Tween = host.create_tween()
	d.set_meta("mv", tw)
	tw.tween_property(d, "position", to, GLIDE_S).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## Where a player's tiles are, for the flight of a tile: your tile, or a computer's row.
func from_of(who: int, t: int) -> Vector2:
	if who == 0 and tiles.has(t):
		return tiles[t].position
	return rows[who].position + Vector2(20, 4) if who < rows.size() else Vector2.ZERO


## The tile just played flies to its train; the row shows it once it has landed.
func fly(t: int, train: int, from: Vector2) -> void:
	if _still():
		return
	var row: _Row = rows[train]
	var spot := row.last_spot()
	var run: Array = game.st["trains"][train]
	if run.is_empty() or not row.is_visible_in_tree():
		return
	var d := Tile.new()
	d.setup(game.look(), run[-1]["a"], run[-1]["b"])
	d.vertical = false
	d.make_inert()
	d.size = spot.size
	d.position = from
	d.z_index = 40
	root.add_child(d)
	row.hide_last = true
	var tw: Tween = host.create_tween()
	tw.tween_property(d, "position", row.position + spot.position, GLIDE_S).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		row.hide_last = false
		d.queue_free())


## One train.
class _Row extends Button:
	var host = null
	var game = null
	var index := 0
	var run: Array = []
	var number := 0
	var open := false
	var usable := false
	var lit := false
	var must := false
	var hinted := false
	var held := 0
	var fresh: Array = []
	var tag := 100.0
	var mexican := false
	var hide_last := false:
		set(v):
			hide_last = v
			queue_redraw()
	var name_label: Label
	var count_label: Label

	func _init(h, g, i: int) -> void:
		host = h
		game = g
		index = i
		text = ""
		flat = true
		var none := StyleBoxEmpty.new()
		for k in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			add_theme_stylebox_override(k, none)
		name_label = _label(h.f_ui_bold, 17, h.ON_TABLE)
		count_label = _label(h.f_num, 20, h.GOLD_TEXT)

	func _label(font: Font, px: int, col: Color) -> Label:
		var l := Look.label(self, "", font, px, col)
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return l

	func fill(st: Dictionary, i: int) -> void:
		index = i
		run = st["trains"][i]
		number = T.end_of(st, i)
		mexican = i == T.mexican(st)
		open = mexican or st["open"][i]
		usable = st["phase"] == "play" and T.may_use(st, 0, i)
		must = st["phase"] == "play" and int(st["must"]) == i
		lit = i in game.selected_trains()
		hinted = i == game.hint_train
		held = 0 if mexican else (st["hands"][i] as Array).size()
		fresh = game.recent
		name_label.text = "" if mexican else game.player_name(i)
		count_label.text = "" if mexican else str(held)
		mouse_filter = Control.MOUSE_FILTER_STOP if lit else Control.MOUSE_FILTER_IGNORE
		focus_mode = Control.FOCUS_ALL if lit else Control.FOCUS_NONE
		accessibility_name = _spoken()

	func _spoken() -> String:
		var who := I18n.t("Mexican Train") if mexican else I18n.t("%s: %d tiles left") % [game.player_name(index), held]
		var parts: Array = [who, I18n.t("open to everyone") if open else I18n.t("closed"), I18n.t("next number %d") % number]
		if must:
			parts.append(I18n.t("double to cover"))
		if lit:
			parts.append(I18n.t("tap to play here"))
		return ", ".join(parts)

	func tag_width() -> float:
		if mexican:
			return 74.0
		return 34.0 + Marks.text_w(name_label) + 8.0 + maxf(Marks.text_w(count_label), 22.0) + 8.0

	func place(r: Rect2, tag_w: float) -> void:
		position = r.position
		custom_minimum_size = r.size
		size = r.size
		tag = minf(tag_w, r.size.x * 0.5)
		var nw := Marks.text_w(name_label)
		name_label.position = Vector2(34, 0)
		name_label.size = Vector2(nw, r.size.y)
		count_label.position = Vector2(34.0 + nw + 8.0, 0)
		count_label.size = Vector2(maxf(Marks.text_w(count_label), 22.0), r.size.y)
		queue_redraw()

	func half() -> float:
		return clampf(size.y - 20.0, 24.0, minf(38.0, size.x * 0.082))

	func _slot_w() -> float:
		return half() + 8.0

	## How many of the last tiles are drawn; the rest is folded into "+n".
	func _shown() -> int:
		var room := size.x - tag - _slot_w() - 24.0
		var each := 2.0 * half() + 3.0
		if run.size() * each <= room:
			return run.size()
		return maxi(1, int((room - 34.0) / each))

	func _first_x(k: int) -> float:
		return tag + 6.0 + (34.0 if k < run.size() else 0.0)

	func _slot(k: int) -> Rect2:
		var w := _slot_w()
		return Rect2(_first_x(k) + k * (2.0 * half() + 3.0) + 2.0, (size.y - w) / 2.0, w, w)

	func last_spot() -> Rect2:
		var k := _shown()
		return Rect2(_first_x(k) + (k - 1) * (2.0 * half() + 3.0), (size.y - half()) / 2.0, 2.0 * half(), half())

	func _draw() -> void:
		var gold: Color = host.GOLD
		var ivory: Color = host.ON_TABLE
		var box := StyleBoxFlat.new()
		box.set_corner_radius_all(12)
		box.bg_color = host.SLOT if usable else Color(host.TABLE_DEEP, 0.55)
		if lit or hinted:
			box.border_color = gold
			box.set_border_width_all(3)
		elif must:
			box.border_color = ivory
			box.set_border_width_all(3)
		elif index == 0:
			box.border_color = Color(ivory, 0.5)
			box.set_border_width_all(1)
		draw_style_box(box, Rect2(Vector2.ZERO, size))
		var mid := size.y / 2.0
		if mexican:
			Marks.engine(self, Vector2(42, mid), ivory, host.TABLE_DEEP)
		if open:
			Marks.flag(self, Vector2(16, mid), gold, ivory)
		else:
			Marks.barrier(self, Vector2(16, mid), ivory)
		var k := _shown()
		var h := half()
		if k < run.size():
			_fold(Vector2(tag + 6.0, mid), run.size() - k)
		for i in k:
			if hide_last and i == k - 1:
				continue
			var link: Dictionary = run[run.size() - k + i]
			var r := Rect2(_first_x(k) + i * (2.0 * h + 3.0), mid - h / 2.0 - 1.0, 2.0 * h, h)
			Tile.paint(self, r, link["a"], link["b"], false, false, game.look(), Color(0, 0, 0, 0.35), 1)
			if link["t"] in fresh:
				draw_rect(Rect2(r.position + Vector2(r.size.x * 0.18, h + 5.0), Vector2(r.size.x * 0.64, 3.0)), gold)
		Marks.paint_end(self, _slot(k), number, lit, must, usable, host)
		if has_focus():
			var ring := Look.focus_ring(ivory, 12)
			draw_style_box(ring, Rect2(Vector2.ZERO, size))

	## Earlier tiles of a long train: a stack with their number.
	func _fold(at: Vector2, n: int) -> void:
		for i in 3:
			draw_rect(Rect2(at + Vector2(i * 4.0, -10.0), Vector2(2.0, 20.0)), Color(host.IVORY, 0.45 + i * 0.2))
		draw_string(host.f_ui_bold, at + Vector2(13, 6), str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, host.ON_TABLE)


## "Lay my tiles as a train": two linked tiles on a rail.
class _SortButton extends Button:
	var host = null
	var on := false:
		set(v):
			on = v
			queue_redraw()

	func _init(h) -> void:
		host = h
		text = ""
		custom_minimum_size = Vector2(76, 48)
		var none := StyleBoxEmpty.new()
		for k in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			add_theme_stylebox_override(k, none)

	func _draw() -> void:
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(24)
		sb.bg_color = host.GOLD if on else Color(0, 0, 0, 0)
		sb.border_color = host.ON_TABLE if has_focus() else host.ON_TABLE.darkened(0.25)
		sb.set_border_width_all(3 if has_focus() else 2)
		draw_style_box(sb, Rect2(Vector2.ZERO, size))
		var c := size / 2.0
		var ink: Color = host.INK if on else host.ON_TABLE
		for i in 3:
			var r := Rect2(c + Vector2(-25.0 + i * 17.0, -10.0), Vector2(15, 15))
			draw_rect(r, ink, false, 2.0)
			draw_circle(r.get_center(), 2.0, ink)
		draw_line(c + Vector2(-27, 10), c + Vector2(27, 10), ink, 2.0, true)

	func _notification(what: int) -> void:
		if what in [NOTIFICATION_FOCUS_ENTER, NOTIFICATION_FOCUS_EXIT]:
			queue_redraw()


## The rail under the tiles of your planned train.
class _Rails extends Control:
	var host = null
	var spots: Array = []

	func _init(h) -> void:
		host = h
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		z_index = 9

	func set_spots(s: Array) -> void:
		spots = s
		queue_redraw()

	func _draw() -> void:
		for i in spots.size():
			var r: Rect2 = spots[i]
			var joined: bool = i + 1 < spots.size() and is_equal_approx(spots[i + 1].position.y, r.position.y)
			var x2: float = spots[i + 1].position.x if joined else r.end.x
			draw_line(Vector2(r.position.x, r.end.y + 4.5), Vector2(x2, r.end.y + 4.5), host.GOLD_TEXT, 3.0)
