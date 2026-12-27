extends RefCounted
## Euchre Table layout: your hand in one row under the table, the four trick
## spots around the centre, the turned card, seat chips, the trump badge and the calling row. Visual
## only: reads the host's state and never changes it. Cards glide between spots
## unless a snap is asked for (resize) or Reduce motion is on.

const R = preload("res://scripts/rules.gd")
const CardFace = preload("res://scripts/kit/card_face.gd")
const Display = preload("res://scripts/kit/display.gd")

## The table takes whatever height is left on the page; `table` is its floor. Short windows, and
## Larger text in them, get smaller cards so that nothing scrolls.
const CHIP_W := 108.0
const LIFT := 12.0  # the winning card rises this far; it must clear the chip above it
const FULL := {"hand": Vector2(74, 104), "area": 138.0, "trick": Vector2(60, 84), "gap": 6.0, "table": 300.0, "top": 22.0}
const SMALL := {"hand": Vector2(64, 90), "area": 118.0, "trick": Vector2(48, 66), "gap": 6.0, "table": 220.0, "top": 20.0}
const TINY := {"hand": Vector2(60, 84), "area": 110.0, "trick": Vector2(42, 58), "gap": 3.0, "table": 198.0, "top": 13.0}
const SMALL_BELOW_H := 760.0
const TINY_BELOW_H := 700.0
const GAP := 8.0
const GAP_TIGHT := 3.0
const GLIDE_S := 0.22
const COLLECT_S := 0.35

var host = null
var hand_area: Control
var cards: Dictionary = FULL
var fitted_large := false  # the text size the cards were picked for
var snap := false
var flying: Dictionary = {}


func _init(h) -> void:
	host = h


func snap_place() -> void:
	snap = true
	place_all()
	snap = false


func _tw() -> float:
	var t: Control = host.table
	return t.size.x if t != null and t.size.x > 1.0 else 386.0


func _th() -> float:
	var t: Control = host.table
	return t.size.y if t != null and t.size.y > 1.0 else table_min()


## Picks the largest card sizes that leave the page unscrolled. Called at every redraw, so it only
## touches what changes. `text_h` is what the page needs besides the table and the hand.
func fit() -> void:
	var page: VBoxContainer = host.page
	var h: float = host.scroll.size.y if host.scroll.size.y > 1.0 else host.get_viewport_rect().size.y
	fitted_large = Display.large_text
	var first := 0 if h >= SMALL_BELOW_H + (90.0 if fitted_large else 0.0) else (2 if fitted_large and h < TINY_BELOW_H else 1)
	if page.size.x <= 1.0:  # not laid out yet: wrapped text has no height to measure
		_use([FULL, SMALL, TINY][first], false)
		return
	var title: Label = host.hud.title
	var text_h: float = page.get_combined_minimum_size().y - host.table.custom_minimum_size.y - hand_area.custom_minimum_size.y
	if not title.visible:
		text_h += _spared()
	for size in [FULL, SMALL, TINY].slice(first):
		if text_h + size["table"] + size["area"] <= h + 0.5:
			_use(size, false)
			return
	_use(TINY, true)  # the last resort: the name and the gaps make room for the cards


## Height the page saves without the game's name and with narrow gaps.
func _spared() -> float:
	var name_h: float = (host.hud.title as Label).get_combined_minimum_size().y
	var sub_h: float = (host.hud.title_sub as Label).get_combined_minimum_size().y
	var rows: int = (host.page as VBoxContainer).get_children().filter(func(c: Node) -> bool: return (c as Control).visible).size()
	return maxf(48.0, name_h + sub_h - 2.0) - maxf(48.0, sub_h) + (GAP - GAP_TIGHT) * (rows - 1)


func _use(size: Dictionary, tight: bool) -> void:
	cards = size
	host.table.custom_minimum_size.y = table_min()
	hand_area.custom_minimum_size.y = hand_area_h()
	if host.hud.title.visible == tight:
		host.hud.title.visible = not tight
		host.page.add_theme_constant_override("separation", int(GAP_TIGHT if tight else GAP))


func dims() -> Dictionary:
	return cards


func table_min() -> float:
	return cards["table"]


func hand_area_h() -> float:
	return cards["area"]


## Side chips sit in the top corners when the table is narrow or short, or while you call, so
## they never sit under a played card.
func side_chips_up() -> bool:
	return cards != FULL or _tw() < 450.0 or (host.hud != null and host.hud.call_row != null and host.hud.call_row.visible)


## Lower edge of the seat chips at the top of the table.
func chips_h() -> float:
	return 4.0 + (host.hud.chips[2]["box"] as Control).get_combined_minimum_size().y


func center() -> Vector2:
	var th := _th()
	var tsz: Vector2 = dims()["trick"]
	# Partner's card must clear Partner's chip at the top of the table.
	var gap: float = cards["gap"]
	var y := maxf(th * 0.5 + 2.0, chips_h() + LIFT + tsz.y + gap)
	return Vector2(_tw() * 0.5, y)


## Where a seat's played card sits, and where its cards come from.
func trick_spot(seat: int) -> Vector2:
	var c := center()
	var t: Vector2 = dims()["trick"]
	var side := t.x + 8.0
	match seat:
		0:
			return c + Vector2(-t.x * 0.5, cards["gap"])
		1:
			return c + Vector2(-t.x * 0.5 - side, -t.y * 0.5)
		2:
			return c + Vector2(-t.x * 0.5, -t.y - cards["gap"])
		_:
			return c + Vector2(-t.x * 0.5 + side, -t.y * 0.5)


func seat_origin(seat: int) -> Vector2:
	var tw := _tw()
	var t: Vector2 = dims()["trick"]
	var side_y: float = 4.0 if side_chips_up() else center().y - t.y * 0.5
	match seat:
		0:
			return Vector2(tw * 0.5 - t.x * 0.5, _th() + 20)
		1:
			return Vector2(6, side_y)
		2:
			return Vector2(tw * 0.5 - t.x * 0.5, 0)
		_:
			return Vector2(tw - t.x - 6, side_y)


func _hand_offset() -> Vector2:
	if hand_area == null:
		return Vector2(0, _th() + 46)
	return hand_area.position - (host.table as Control).position


func place_all() -> void:
	var table: Control = host.table
	if table == null or not host.is_inside_tree():
		return
	_place_calls()
	var place: Dictionary = {}
	_place_hand(place)
	_place_trick(place)
	_place_up(place)
	for c in place:
		_apply(c, place[c])
	for c in host.faces:
		if not place.has(c) and not flying.has(c):
			var f: CardFace = host.faces[c]
			f.visible = false
			f.mouse_filter = Control.MOUSE_FILTER_IGNORE
			f.focus_mode = Control.FOCUS_NONE
	_place_fixtures()


func _place_hand(place: Dictionary) -> void:
	var hand: Array = host.hands[0]
	var n := hand.size()
	if n == 0:
		return
	var aw := _tw()
	var hsz: Vector2 = dims()["hand"]
	var live: bool = (host.phase == "play" or host.phase == "discard") and host.turn == 0
	var legal: Array = R.legal(hand, host.trick, host.trump) if host.phase == "play" and live else hand.duplicate()
	var off := _hand_offset()
	var step := minf(hsz.x - 8.0, (aw - hsz.x) / maxf(1.0, n - 1.0))
	var x0 := (aw - (hsz.x + step * (n - 1))) * 0.5
	for i in n:
		var c: int = hand[i]
		var y: float = off.y + cards["top"]
		var dim: bool = live and not c in legal
		if dim:
			y += 8.0
		var lifted: bool = c == host.selected
		place[c] = {"pos": Vector2(x0 + i * step, y), "size": hsz, "lifted": lifted,
			"dimmed": dim, "live": live, "z": 2 + i, "rot": deg_to_rad((i - (n - 1) * 0.5) * 1.4)}


func _place_trick(place: Dictionary) -> void:
	var trick: Array = host.trick
	var wi := R.winning_index(trick, host.trump)
	for i in trick.size():
		var seat: int = host.trick_seats[i]
		place[trick[i]] = {"pos": trick_spot(seat), "size": dims()["trick"], "from": seat_origin(seat),
			"lifted": i == wi and trick.size() > 1, "z": 1 + i, "rot": deg_to_rad([-3.0, 2.0, -1.5, 3.0][seat])}


## The turned card sits face up in the middle while trump is being called.
func _place_up(place: Dictionary) -> void:
	if not host.calling() or host.up < 0:
		return
	var t: Vector2 = dims()["trick"]
	place[host.up] = {"pos": _call_spot(), "size": t, "from": seat_origin(host.dealer),
		"lifted": false, "z": 1, "rot": 0.0, "dimmed": host.phase == "call2"}


## The width a call button wants: its text on one line, no wider than `cap` (then it wraps).
func _call_width(b: Button, cap: float) -> float:
	if b.text == "":
		return 52.0
	var f := b.get_theme_font("font")
	return clampf(f.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x + 30.0, 64.0, cap)


## Sizes the call buttons: one line when they fit, else two lines beside the turned card.
func _fit_calls() -> bool:
	var hud = host.hud
	var tw := _tw()
	var one := 0.0
	for line in hud.call_lines:
		for b in line.get_children():
			if b.visible:
				one += _call_width(b, 1000.0) + 6.0
	var single := one - 6.0 <= tw - 16.0
	var room: float = 1000.0 if single else tw - dims()["trick"].x - 46.0
	for b in hud.call_lines[0].get_children():
		b.custom_minimum_size.x = _call_width(b, room)
	var pass_w := _call_width(hud.pass_btn, 1000.0) if hud.pass_btn.visible else -6.0
	var alone_w := _call_width(hud.alone_btn, 1000.0)
	if pass_w + 6.0 + alone_w > room:  # the longer word takes a second line
		if pass_w > alone_w:
			pass_w = maxf(room - 6.0 - alone_w, room * 0.4)
		alone_w = minf(alone_w, room - 6.0 - pass_w)
	hud.pass_btn.custom_minimum_size.x = pass_w
	hud.alone_btn.custom_minimum_size.x = alone_w
	return single


## Where the turned card lies: above one line of buttons, or left of two lines.
func _call_spot() -> Vector2:
	var t: Vector2 = dims()["trick"]
	var row: Control = host.hud.call_row
	if row.visible and not row.get_meta("single", true):
		return Vector2(16.0, row.position.y + (row.size.y - t.y) * 0.5)
	var c := center()
	var y: float = c.y - t.y - 8.0
	if row.visible:  # tall buttons rise on a short table; the card stays clear of them
		y = minf(y, row.position.y - t.y - 3.0)
	return Vector2(c.x - t.x * 0.5, y)


func _place_calls() -> void:
	var row: Control = host.hud.call_row
	if not row.visible:
		return
	var single := _fit_calls()
	row.set_meta("single", single)
	var a: Control = host.hud.call_lines[0]
	var b: Control = host.hud.call_lines[1]
	a.size = a.get_combined_minimum_size()
	b.size = b.get_combined_minimum_size()
	var th := _th()
	if single:
		var h := maxf(a.size.y, b.size.y)
		a.size.y = h
		b.size.y = h
		a.position = Vector2.ZERO
		b.position = Vector2(a.size.x + 6.0, 0)
		row.size = Vector2(a.size.x + 6.0 + b.size.x, h)
		row.position = Vector2((_tw() - row.size.x) * 0.5, minf(th - h - 6.0, center().y + 8.0))
	else:
		a.position = Vector2.ZERO
		b.position = Vector2(0, a.size.y + 6.0)
		row.size = Vector2(maxf(a.size.x, b.size.x), a.size.y + 6.0 + b.size.y)
		var left: float = dims()["trick"].x + 32.0
		row.position = Vector2(left + maxf(0.0, (_tw() - left - 10.0 - row.size.x) * 0.5),
			maxf(chips_h() + 4.0, (chips_h() + th - row.size.y) * 0.5))


func _place_fixtures() -> void:
	var tw := _tw()
	var c := center()
	var hud = host.hud
	var up := side_chips_up()
	for s in [1, 2, 3]:
		var box: Control = hud.chips[s]["box"]
		box.size = Vector2(CHIP_W, box.get_combined_minimum_size().y)
		var side_y: float = 4.0 if up else c.y - box.size.y * 0.5
		match s:
			1:
				box.position = Vector2(6, side_y)
			2:
				box.position = Vector2((tw - CHIP_W) * 0.5, 4)
			3:
				box.position = Vector2(tw - CHIP_W - 6, side_y)
	var badge: Control = hud.trump_badge
	badge.size = Vector2(44, 44)
	badge.position = Vector2(10, _th() - 54)
	hud.call_row.z_index = 10


func _apply(c: int, pl: Dictionary) -> void:
	var f: CardFace = host.face(c)
	var sz: Vector2 = pl["size"]
	f.custom_minimum_size = sz
	f.size = sz
	f.pivot_offset = sz * 0.5
	var was_hidden := not f.visible
	f.visible = true
	f.modulate.a = 1.0
	f.scale = Vector2.ONE
	f.face_down = false
	f.lifted = pl.get("lifted", false)
	f.dimmed = pl.get("dimmed", false)
	f.z_index = int(pl.get("z", 0))
	f.rotation = float(pl.get("rot", 0.0))
	var live: bool = pl.get("live", false)
	f.mouse_filter = Control.MOUSE_FILTER_STOP if live else Control.MOUSE_FILTER_IGNORE
	f.focus_mode = Control.FOCUS_ALL if live else Control.FOCUS_NONE
	if was_hidden and pl.has("from") and not host.reduced_motion:
		f.position = pl["from"]
		f.set_meta("placed", true)
	_move(f, pl["pos"])


func _move(f: CardFace, to: Vector2) -> void:
	var old: Variant = f.get_meta("mv") if f.has_meta("mv") else null
	if old is Tween and (old as Tween).is_valid():
		(old as Tween).kill()
	if snap or not f.has_meta("placed") or host.reduced_motion or host.instant or not host.is_inside_tree() or f.position.is_equal_approx(to):
		f.set_meta("placed", true)
		f.position = to
		return
	var tw: Tween = host.create_tween()
	f.set_meta("mv", tw)
	tw.tween_property(f, "position", to, GLIDE_S).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## Ends every slide at once; Undo may put the cards straight back.
func settle() -> void:
	for c in flying:
		var f: CardFace = host.face(c)
		var old: Variant = f.get_meta("mv") if f.has_meta("mv") else null
		if old is Tween and (old as Tween).is_valid():
			(old as Tween).kill()
		f.visible = false
		f.modulate.a = 1.0
		f.scale = Vector2.ONE
	flying.clear()


## Slides a finished trick toward its winner and fades it out.
func collect(cards: Array, winner: int) -> void:
	if host.reduced_motion or host.instant or not host.is_inside_tree():
		return
	var to := seat_origin(winner)
	for c in cards:
		var f: CardFace = host.face(c)
		flying[c] = true
		var old: Variant = f.get_meta("mv") if f.has_meta("mv") else null
		if old is Tween and (old as Tween).is_valid():
			(old as Tween).kill()
		var tw: Tween = host.create_tween().set_parallel(true)
		f.set_meta("mv", tw)
		tw.tween_property(f, "position", to, COLLECT_S).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tw.tween_property(f, "scale", Vector2(0.6, 0.6), COLLECT_S)
		tw.tween_property(f, "modulate:a", 0.0, COLLECT_S)
		tw.chain().tween_callback(func() -> void:
			flying.erase(c)
			if not c in host.trick and not c in host.hands[0]:
				f.visible = false
				f.modulate.a = 1.0
				f.scale = Vector2.ONE)
