extends RefCounted
## Where everything on the table lies: the computer's hand at the top, the count in the middle
## with the starter and the crib beside it, the cards played, and your hand. The crib lies under
## the name of the player it belongs to. The table takes the height the page has left, and the
## cards grow with it. Visual only: it reads the host's state and never changes it.

const R = preload("res://scripts/rules.gd")
const I18n = preload("res://scripts/i18n.gd")
const CardFace = preload("res://scripts/card.gd")

const MIN_H := 250.0
const TIGHT_H := 214.0  # with Larger text on the smallest phones
const Hud = preload("res://scripts/hud.gd")
const LIFT := 12.0
const TAG_H := 24.0
const GLIDE_S := 0.22
const BOARD_H := 100.0
const BOARD_TIGHT_H := 78.0
const BOARD_TALL_H := 128.0
const TALL_PAGE := 760.0
const GAP := 8
const GAP_TIGHT := 4

var host = null
var snap := false


func _init(h) -> void:
	host = h


## Gives the board and the gaps the size that leaves the table enough room.
func fit() -> void:
	var h: float = host.scroll.size.y
	var page: VBoxContainer = host.page
	if h <= 1.0 or page.size.x <= 1.0:
		return
	var rest: float = page.get_combined_minimum_size().y - host.table.custom_minimum_size.y - host.board.custom_minimum_size.y \
		- page.get_theme_constant("separation") * (page.get_child_count() - 1)
	var edges: float = host.PAGE_TOP + host.PAGE_BOTTOM
	var rows := page.get_child_count() - 1
	var tight := rest + edges + BOARD_H + MIN_H + GAP * rows > h
	var board_h := BOARD_TIGHT_H if tight else (BOARD_TALL_H if h >= TALL_PAGE else BOARD_H)
	page.add_theme_constant_override("separation", GAP_TIGHT if tight else GAP)
	host.board.custom_minimum_size.y = board_h
	host.table.custom_minimum_size.y = TIGHT_H if tight else MIN_H


func tw() -> float:
	return host.table.size.x if host.table.size.x > 1.0 else 347.0


func th() -> float:
	return maxf(host.table.size.y, TIGHT_H)


## Everything measured from the height at hand: card sizes and the lines they lie on.
func dims() -> Dictionary:
	var h := th()
	# The computer's cards, the count, the cards played and your hand stand one above the other.
	var k := clampf((h - 27.0) / 266.0, 0.7, 1.5)
	var hand := Vector2(68, 96) * k
	var play := Vector2(50, 70) * k
	var pile := Vector2(50, 70) * minf(k, 1.3)
	var opp := Vector2(28, 40) * k
	var disc := Vector2(minf(168.0, tw() - 2.0 * pile.x - 24.0), 60.0 * k)
	var hand_y := h - hand.y - 3.0
	var play_y := hand_y - LIFT - play.y - 4.0
	var pile_y := TAG_H
	var disc_y := (opp.y + play_y - disc.y) * 0.5
	return {"hand": hand, "play": play, "pile": pile, "opp": opp, "disc": disc,
		"hand_y": hand_y, "play_y": play_y, "pile_y": pile_y, "disc_y": disc_y}


## Re-lays the table after a size change without gliding cards across the old layout.
func snap_place() -> void:
	snap = true
	place_all()
	snap = false


func place_all() -> void:
	if host.table == null or not host.is_inside_tree():
		return
	var d := dims()
	var place: Dictionary = {}  # in drawing order: a later card lies on an earlier one
	var them: Array = host.hands[1] if host.phase == "discard" or host.phase == "peg" else []
	var step := minf(d["opp"].x * 0.5, 20.0)
	var x0: float = (tw() - (d["opp"].x + step * (them.size() - 1))) * 0.5
	for i in them.size():
		place[them[i]] = {"pos": Vector2(x0 + i * step, 1.0), "size": d["opp"], "back": true, "name": I18n.t("Computer's hand")}
	if host.phase == "counted" and host.count_steps.size() > 0:
		_place_count(place, d)
	elif host.phase != "finished" or host.count_steps.is_empty():
		_place_play(place, d)
	else:
		_place_count(place, d)
	for c in place:
		_apply_card(c, place[c])
	for c in host.faces:
		if not place.has(c):
			host.faces[c].visible = false
			host.faces[c].mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place_centre(d)


func _starter_x(d: Dictionary) -> float:
	return tw() - d["pile"].x - 2.0 if host.crib_owner() == 0 else 2.0


func _crib_x(d: Dictionary) -> float:
	return 2.0 if host.crib_owner() == 0 else tw() - d["pile"].x - 2.0


func _place_play(place: Dictionary, d: Dictionary) -> void:
	var crib: Array = host.crib
	for i in crib.size():
		place[crib[i]] = {"pos": Vector2(_crib_x(d) + i * 1.2, d["pile_y"] - i * 1.2), "size": d["pile"], "back": true, "name": I18n.t("Your crib") if host.crib_owner() == 0 else I18n.t("Computer's crib")}
	if host.starter >= 0:
		place[host.starter] = {"pos": Vector2(_starter_x(d), d["pile_y"]), "size": d["pile"]}
	# The cards of this count, after any that ended since your last card, each one beside the last so that every rank can be read.
	var seq: Array = host.done + host.seq
	var pw: float = d["play"].x
	var pstep := minf(pw + 4.0, (tw() - pw) / maxf(1.0, seq.size() - 1.0))
	var px: float = (tw() - (pw + pstep * (seq.size() - 1))) * 0.5
	for i in seq.size():
		place[seq[i]] = {"pos": Vector2(px + i * pstep, d["play_y"]), "size": d["play"], "back": host.held.has(seq[i]),
			"dimmed": i < host.done.size() and not host.held.has(seq[i])}
	var hand: Array = host.hands[0]
	var hw: float = d["hand"].x
	var hstep := minf(hw + 4.0, (tw() - hw - 4.0) / maxf(1.0, hand.size() - 1.0))
	var hx: float = (tw() - (hw + hstep * (hand.size() - 1))) * 0.5
	var live: bool = host.my_turn()
	for i in hand.size():
		var c: int = hand[i]
		var chosen: bool = c in host.selected
		place[c] = {"pos": Vector2(hx + i * hstep, d["hand_y"]), "size": d["hand"], "lifted": chosen, "live": live,
			"dimmed": host.phase == "peg" and host.total + R.value(c) > 31}


func stage_cards(stage: int) -> Array:
	return [host.kept[1 - host.count_dealer], host.kept[host.count_dealer], host.crib][stage]


## The four cards being counted, the starter beside them, and gold round those that score now.
func _place_count(place: Dictionary, d: Dictionary) -> void:
	var step: Dictionary = host.count_step()
	var cards: Array = stage_cards(step["stage"])
	cards = cards.duplicate()
	cards.sort_custom(func(a: int, b: int) -> bool: return a % 13 < b % 13 if a % 13 != b % 13 else a < b)
	var lit: Array = step["cards"]
	var sz: Vector2 = d["play"]
	var gap := minf(sz.x + 6.0, (tw() - sz.x - 8.0 - 4.0) / 4.0)  # 8: the space before the starter
	var x0: float = (tw() - (sz.x + gap * 4.0 + 8.0)) * 0.5
	for i in 5:
		var c: int = cards[i] if i < 4 else host.starter
		place[c] = {"pos": Vector2(x0 + i * gap + (8.0 if i == 4 else 0.0), count_y(d)), "size": sz,
			"lifted": c in lit, "dimmed": not lit.is_empty() and not c in lit}


func count_y(d: Dictionary) -> float:
	return d["disc"].y + 18.0


## The count disc, the names over the two piles, and the list of counted lines.
func _place_centre(d: Dictionary) -> void:
	var counting: bool = host.count_steps.size() > 0 and host.phase in ["counted", "finished"]
	var disc: Panel = host.disc
	disc.size = d["disc"]
	if counting:  # nothing lies beside it now
		disc.size.x = minf(240.0, tw() - 24.0)
	disc.position = Vector2((tw() - disc.size.x) * 0.5, 2.0 if counting else d["disc_y"])
	host.disc_top.position = Vector2(6, 2)
	host.disc_top.size = Vector2(disc.size.x - 12.0, disc.size.y * 0.42)
	var bare: bool = host.disc_top.text == ""  # a finished match: the score alone, in the middle
	Hud.fit_text(host.disc_top, host.disc_top.text, 16, host.disc_top.size.x, 1, disc.size.y * 0.42)
	Hud.set_screen_px(host.disc_num, clampf(disc.size.y * 0.5, 26.0, 44.0))
	host.disc_num.position = Vector2(0, 0.0 if bare else disc.size.y * 0.37)
	host.disc_num.size = Vector2(disc.size.x, disc.size.y * (0.96 if bare else 0.6))
	var on_table: bool = host.phase == "discard" or host.phase == "peg"
	# A pile's name may use the room up to the computer's cards.
	var side: float = (tw() - host.disc.size.x) * 0.5 + 16.0
	var crib_left: bool = host.crib_owner() == 0
	host.crib_tag.visible = on_table
	host.crib_peg.visible = on_table
	host.starter_tag.visible = on_table and host.starter >= 0
	host.crib_peg.set_player(0 if crib_left else 1)
	host.crib_peg.position = Vector2(2.0 if crib_left else tw() - 22.0, 1.0)
	_side(host.crib_tag, crib_left, side - 24.0, 24.0)
	_side(host.starter_tag, not crib_left, side, 0.0)
	host.crib_spot.visible = on_table and host.crib.is_empty()
	host.crib_spot.size = d["pile"]
	host.crib_spot.position = Vector2(_crib_x(d), d["pile_y"])
	host.tally.visible = counting
	host.tally.position = Vector2(8, count_y(d) + d["play"].y + 12.0)
	host.tally.size = Vector2(tw() - 16.0, maxf(0.0, th() - host.tally.position.y))


func _side(tag: Label, left: bool, w: float, inset: float) -> void:
	tag.size = Vector2(w, TAG_H - 2.0)
	tag.position = Vector2(2.0 + inset if left else tw() - w - 2.0 - inset, 0)
	Hud.fit_text(tag, tag.text, 16, w)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if left else HORIZONTAL_ALIGNMENT_RIGHT


func _apply_card(c: int, pl: Dictionary) -> void:
	var f: CardFace = host.face(c)
	var sz: Vector2 = pl["size"]
	f.move_to_front()  # taps go to the card that is seen on top
	f.custom_minimum_size = sz
	f.size = sz
	f.pivot_offset = sz * 0.5
	f.visible = true
	f.hidden_name = pl.get("name", host.who(1))
	f.face_down = pl.get("back", false)
	f.lifted = pl.get("lifted", false)
	f.dimmed = pl.get("dimmed", false)
	var live: bool = pl.get("live", false)
	f.mouse_filter = Control.MOUSE_FILTER_STOP if live else Control.MOUSE_FILTER_IGNORE
	f.focus_mode = Control.FOCUS_ALL if live else Control.FOCUS_NONE
	_move(f, pl["pos"])


func _move(f: CardFace, to: Vector2) -> void:
	var old: Variant = f.get_meta("mv") if f.has_meta("mv") else null
	if f.has_meta("to") and (f.get_meta("to") as Vector2).is_equal_approx(to) and not snap:
		if old is Tween and (old as Tween).is_valid():
			return  # already on its way there
	if old is Tween and (old as Tween).is_valid():
		(old as Tween).kill()
	f.set_meta("to", to)
	if snap or not f.has_meta("placed") or host.reduced_motion or f.position.is_equal_approx(to):
		f.set_meta("placed", true)
		f.position = to
		return
	# The card has its new size already: start the glide where all of it lies on the table.
	f.position.x = clampf(f.position.x, 0.0, maxf(0.0, tw() - f.size.x))
	var tween: Tween = host.create_tween()
	f.set_meta("mv", tween)
	tween.tween_property(f, "position", to, GLIDE_S).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
