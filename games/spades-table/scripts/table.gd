extends RefCounted
## Spades Table layout: your hand in two rows under the table, the four trick
## spots around the centre, seat chips, the spades badge and the bid pad. Visual
## only: reads the host's state and never changes it. Cards glide between spots
## unless a snap is asked for (resize) or Reduce motion is on.

const R = preload("res://scripts/rules.gd")
const CardFace = preload("res://scripts/kit/card_face.gd")
const Display = preload("res://scripts/kit/display.gd")

## The table takes whatever height is left on the page; `table` is its floor, and
## _floor() raises it so the seat chips, both trick cards and the bid pad always fit.
## Short windows, and Larger text in them, get smaller cards so that nothing scrolls.
const CHIP_W := 104.0
const LIFT := 12.0  # the winning card rises this far; it must clear the chip above it
const BID_H := 95.0  # the bid pad at its smallest: two rows of 46 px with a 3 px gap
const BADGE := 36.0  # the spades badge, at the lower left; hidden during the bids
const BID_NEED := 8.0 + BID_H + 10.0  # the pad with room above and below
## Floors with chips of about 60 px: FULL 252 (chips + LIFT + both trick cards), SMALL 216,
## TINY 194. The chips and the bid pad raise the floor at run time (see _floor).
const FULL := {"hand": Vector2(68, 96), "row": 62.0, "area": 186.0, "trick": Vector2(60, 84), "gap": 6.0, "table": 300.0, "top": 14.0}
const SMALL := {"hand": Vector2(58, 82), "row": 50.0, "area": 154.0, "trick": Vector2(48, 66), "gap": 6.0, "table": 216.0, "top": 12.0}
const TINY := {"hand": Vector2(52, 74), "row": 42.0, "area": 136.0, "trick": Vector2(42, 58), "gap": 3.0, "table": 194.0, "top": 11.0}
## Tall tables have room to spare: the played cards and the bid buttons grow into it.
const TALL_TABLE := 370.0
const TRICK_TALL := Vector2(76, 106)
const BID_TALL := 60.0
const BID_ROW := 52.0  # three rows of five large buttons need this much each; else two rows of seven
const SMALL_BELOW_H := 760.0
const TINY_BELOW_H := 680.0
const EDGES := [8, 10]  # the margins above and below the page
const EDGES_TIGHT := [4, 5]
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
	h -= EDGES[0] + EDGES[1]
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
		if text_h + _floor(size) + size["area"] <= h + 0.5:
			_use(size, false)
			return
	_use(TINY, true)  # the last resort: the name and the gaps make room for the cards


## Height the page saves without the game's name and with narrow gaps.
func _spared() -> float:
	var name_h: float = (host.hud.title as Label).get_combined_minimum_size().y
	var sub_h: float = (host.hud.title_sub as Label).get_combined_minimum_size().y
	var rows: int = (host.page as VBoxContainer).get_children().filter(func(c: Node) -> bool: return (c as Control).visible).size()
	return maxf(52.0, name_h + sub_h - 2.0) - maxf(52.0, sub_h) + (GAP - GAP_TIGHT) * (rows - 1)


func _use(size: Dictionary, tight: bool) -> void:
	cards = size
	host.table.custom_minimum_size.y = table_min()
	hand_area.custom_minimum_size.y = hand_area_h()
	if host.hud.title.visible == tight:
		host.hud.title.visible = not tight
		host.hud.title_sub.max_lines_visible = 1 if tight else -1
		host.page.add_theme_constant_override("separation", int(GAP_TIGHT if tight else GAP))
		var edges: Array = EDGES_TIGHT if tight else EDGES
		host.margin.add_theme_constant_override("margin_top", edges[0])
		host.margin.add_theme_constant_override("margin_bottom", edges[1])


func dims() -> Dictionary:
	return cards


func trick_size() -> Vector2:
	return TRICK_TALL if cards == FULL and _th() >= TALL_TABLE else cards["trick"]


## The table's floor for the current cards: the trick floor, and the bid pad floor.
func table_min() -> float:
	return _floor(cards)


func _floor(size: Dictionary) -> float:
	if host.hud == null or not host.hud.built:
		return size["table"]
	var t: Vector2 = size["trick"]
	var chips := chips_h()
	return maxf(size["table"], maxf(chips + LIFT + 2.0 * t.y + 2.0 * size["gap"], chips + BID_NEED))


func hand_area_h() -> float:
	return cards["area"]


## Side chips sit in the top corners when the table is narrow or short, or while the
## bid pad is up, so they never sit under a played card.
func side_chips_up() -> bool:
	return cards != FULL or _tw() < 480.0 or _pad_up()


func _pad_up() -> bool:
	return host.hud != null and host.hud.built and host.hud.bid_pad.visible


## Lower edge of the seat chips at the top of the table.
func chips_h() -> float:
	return 4.0 + (host.hud.chips[2]["box"] as Control).get_combined_minimum_size().y


func center() -> Vector2:
	var th := _th()
	var tsz: Vector2 = trick_size()
	# North's card must clear North's chip at the top of the table.
	var gap: float = cards["gap"]
	var y := maxf(th * 0.5 + 2.0, chips_h() + LIFT + tsz.y + gap)
	return Vector2(_tw() * 0.5, y)


## Where a seat's played card sits, and where its cards come from.
func trick_spot(seat: int) -> Vector2:
	var c := center()
	var t: Vector2 = trick_size()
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
	var t: Vector2 = trick_size()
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
	var place: Dictionary = {}
	_place_hand(place)
	_place_trick(place)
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
	var row_gap: float = dims()["row"]
	var top_n := (n + 1) / 2
	var live: bool = host.phase == "play" and host.turn == 0
	var legal: Array = R.legal(hand, host.trick, host.broken) if live else []
	var off := _hand_offset()
	for i in n:
		var c: int = hand[i]
		var row := 0 if i < top_n else 1
		var cols := top_n if row == 0 else n - top_n
		var k := i if row == 0 else i - top_n
		var step := minf(hsz.x - 10.0, (aw - hsz.x) / maxf(1.0, cols - 1.0))
		var x0 := (aw - (hsz.x + step * (cols - 1))) * 0.5
		var y: float = off.y + cards["top"] + row * row_gap
		var dim: bool = live and not c in legal
		if dim:
			y += 8.0
		var lifted: bool = c == host.selected
		# Each card lies over its left neighbour, so that every rank shows.
		place[c] = {"pos": Vector2(x0 + k * step, y), "size": hsz, "lifted": lifted,
			"dimmed": dim, "live": live, "z": 20 + row * 10 + k, "rot": deg_to_rad((k - (cols - 1) * 0.5) * 1.2)}


func _place_trick(place: Dictionary) -> void:
	var trick: Array = host.trick
	var wi := R.winning_index(trick)
	for i in trick.size():
		var seat := R.seat_of(host.leader, i)
		place[trick[i]] = {"pos": trick_spot(seat), "size": trick_size(), "from": seat_origin(seat),
			"lifted": i == wi and trick.size() > 1, "z": 1 + i, "rot": deg_to_rad([-3.0, 2.0, -1.5, 3.0][seat])}


func _place_fixtures() -> void:
	var tw := _tw()
	var th := _th()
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
	var badge: Control = hud.spade_badge
	badge.size = Vector2(BADGE, BADGE)
	badge.position = Vector2(12, th - 48)
	var pad: Control = hud.bid_pad
	var room := th - chips_h() - 24.0
	var rows := 3 if room >= 3.0 * BID_ROW else 2
	hud.size_bids(Vector2(clampf(floorf((tw - 25.0) / (5.0 if rows == 3 else 7.0)), 46.0, 66.0),
		clampf(floorf(room / rows), 46.0, BID_TALL)), 5 if rows == 3 else 7)
	var ps := pad.get_combined_minimum_size()
	pad.size = ps
	var top := chips_h()  # the pad sits in the middle of the felt below the chips
	pad.position = Vector2((tw - ps.x) * 0.5, top + maxf(8.0, (th - top - ps.y) * 0.5))
	pad.z_index = 10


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
