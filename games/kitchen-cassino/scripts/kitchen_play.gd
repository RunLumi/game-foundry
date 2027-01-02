extends "res://scripts/screen.gd"
## A hand in play. From the top: the relative across the table, the slip that writes the last
## move as a sum, the cards and pegged builds on the cloth, your four cards and the button that
## makes the move. Tapping a card never moves it: the table shows what it can do, and the
## button says it in words and numbers.

const Words = preload("res://scripts/words.gd")
const Rules = preload("res://scripts/rules.gd")
const SeatView = preload("res://scripts/seat_view.gd")
const CardArt = preload("res://scripts/card_art.gd")
const CardView = preload("res://scripts/card_view.gd")
const BuildView = preload("res://scripts/build_view.gd")
const FeltLayout = preload("res://scripts/felt_layout.gd")
const SumRow = preload("res://scripts/sum_row.gd")
const ActionKey = preload("res://scripts/action_key.gd")
const Paint = preload("res://scripts/paint.gd")
const Peg = preload("res://scripts/peg.gd")
const Coach = preload("res://scripts/coach.gd")
const BuildPeek = preload("res://scripts/build_peek.gd")
const Recipe = preload("res://scripts/recipe_card.gd")

const THINK := [1.0, 0.6, 0.25]
const FIRST_CARD := 2.6
const KEY_GAP := 6.0
## The lamp and the gap beside it.
const LAMP := 68.0
const SHOW := [1.9, 1.2, 0.55]

## The hand card picked up, or -1; the table cards and builds marked for it.
var sel := -1
var sel_loose: Array = []
var sel_builds: Array = []
## A line for the slip that a tap asked for; cleared by the next tap.
var message := ""
## The build whose cards are laid out on the slip, or -1.
var peek := -1
var move := {}
var busy := false
## The computer's chosen move while it is being shown: {"action", "move"}.
var preview := {}

var _token := 0
## The things on the table, rebuilt after every change.
var _dyn: Control
## Passing things (cards flying to a pile, the stamp, a notice): each removes itself, so a
## rebuild of the table leaves them to finish.
var _fx: Control
var _at := {}
var _views := {}
var _build_views := {}
## Where the move buttons above your cards were last time: new ones are held for a moment.
var _upper: Array = []


func build() -> void:
	_token += 1
	busy = false
	preview = {}
	_dyn = Control.new()
	_dyn.name = "Things"
	_dyn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(_dyn, Rect2(Vector2.ZERO, size))
	_fx = Control.new()
	_fx.name = "Fx"
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(_fx, Rect2(Vector2.ZERO, size))
	if move.is_empty():
		move = app.game.last_move()
	refresh()
	_next_turn.call_deferred()


## The drawer or the recipe card was put away.
func resumed() -> void:
	rebuild()


func _my_turn() -> bool:
	return app.game.in_hand() and int(app.game.hand["turn"]) == 0 and not busy


func _hint_fresh() -> bool:
	var h: Dictionary = app.last_hint
	return not h.is_empty() and app.game.in_hand() and h["seed"] == app.game.hand["seed"] \
		and h["at"] == (app.game.hand["log"] as Array).size()


## The moves the buttons offer for what is selected now.
func actions() -> Array:
	if sel < 0 or not _my_turn():
		return []
	var offered: Array = Rules.action_for_selection(app.game.hand, sel, sel_loose, sel_builds)
	var out: Array = []
	for type in ["capture", "build", "trail"]:
		out.append_array(offered.filter(func(a: Dictionary) -> bool: return a["type"] == type))
	return out


## The take marked when a card is picked up: the most points, then spades, then cards.
static func best_take(state: Dictionary, takes: Array) -> Dictionary:
	var best := {}
	var most: Array = []
	for take in takes:
		var got: Array = (take["loose"] as Array).duplicate()
		for id in take["builds"]:
			got.append_array(Words.build_of(state, int(id)).get("cards", []))
		var points := 0
		var spades := 0
		for c in got:
			if int(c) == Rules.BIG_CASINO:
				points += 2
			elif int(c) == Rules.LITTLE_CASINO or Rules.rank(int(c)) == 0:
				points += 1
			if Rules.suit(int(c)) == 3:
				spades += 1
		if bool(state["options"].get("sweeps", true)) and (take["loose"] as Array).size() == (state["table"] as Array).size() \
				and (take["builds"] as Array).size() == (state["builds"] as Array).size():
			points += 1
		var worth: Array = [points, spades, got.size()]
		if best.is_empty() or worth > most:
			best = take
			most = worth
	return best


## Why the selection does nothing, in one line; "" when it does something.
func refusal() -> String:
	if sel < 0 or not _my_turn() or not actions().is_empty():
		return ""
	var state: Dictionary = app.game.hand
	var code: String = Rules.why_not(state, sel, sel_loose, sel_builds)
	var value := Rules.value(sel)
	var meant := _refused(state, code)
	return Words.why(code, value, int(meant.get("value", value)), bool(meant.get("raising", false)))


## Of the build moves this selection could be (the ones Rules.why_not weighs), the one the
## rules refused with `code`, the largest number first: {"value", "raising"}, or {}.
func _refused(state: Dictionary, code: String) -> Dictionary:
	var tries: Array = []  # [the build built on or -1, the number made]
	if sel_builds.is_empty():
		for v in range(10, 0, -1):
			tries.append([-1, v])
	elif sel_builds.size() == 1:
		var old := int(Words.build_of(state, int(sel_builds[0])).get("value", 0))
		tries = [[int(sel_builds[0]), old + Rules.value(sel)], [int(sel_builds[0]), old]]
	elif sel_builds.size() == 2:
		for pair in [[0, 1], [1, 0]]:
			tries.append([int(sel_builds[pair[0]]), int(Words.build_of(state, int(sel_builds[pair[1]])).get("value", 0))])
	for entry in tries:
		var move := {"type": "build", "card": sel, "loose": sel_loose, "onto": entry[0], "value": entry[1]}
		if Rules.check(state, move) == code:
			var old := int(Words.build_of(state, entry[0]).get("value", 0))
			return {"value": entry[1], "raising": entry[0] >= 0 and entry[1] != old}
	return {}


# ---- taps ---------------------------------------------------------------------------------------

func pick(card: int) -> void:
	if not _my_turn():
		return
	app.sound("tap")
	message = ""
	peek = -1
	app.last_hint = {}
	sel_loose = []
	sel_builds = []
	if sel == card:
		sel = -1
	else:
		sel = card
		var takes: Array = Rules.captures_for(app.game.hand, card)
		if not takes.is_empty():
			var first := best_take(app.game.hand, takes)
			sel_loose = (first["loose"] as Array).duplicate()
			sel_builds = (first["builds"] as Array).duplicate()
		if int(app.game.settings["coach"]) == 0:
			app.game.settings["coach"] = 1
			app.game.save()
	refresh()
	if refusal() != "":
		_shake(_views.get(card))


func touch_loose(card: int) -> void:
	peek = -1
	_toggle(sel_loose, card, _views.get(card))


## A tap on a build lays its cards out on the slip, and with a card held marks the build too.
func touch_build(id: int) -> void:
	if not app.game.in_hand():
		return
	peek = id
	if not _my_turn() or sel < 0:
		message = ""
		app.sound("tap")
		refresh()
		return
	_toggle(sel_builds, id, _build_views.get(id))


func _toggle(list: Array, item: int, node: Variant) -> void:
	if not _my_turn():
		return
	message = ""
	if sel < 0:
		message = I18n.t("Tap one of your cards first.")
		app.sound("error")
		refresh()
		return
	app.last_hint = {}
	if list.has(item):
		list.erase(item)
	else:
		list.append(item)
		list.sort()
	app.sound("tap")
	refresh()
	if refusal() != "":
		_shake(_build_views.get(item) if list == sel_builds else _views.get(item))


func hint() -> void:
	if not _my_turn():
		return
	var found: Dictionary = app.game.hint()
	var action: Dictionary = found.get("action", {})
	if action.is_empty():
		return
	sel = int(action["card"])
	sel_loose = (action.get("loose", []) as Array).duplicate()
	sel_builds = []
	if action["type"] == "capture":
		sel_builds = (action.get("builds", []) as Array).duplicate()
	elif action["type"] == "build" and int(action.get("onto", -1)) >= 0:
		sel_builds = [int(action["onto"])]
	message = ""
	peek = -1
	app.last_hint = {"reason": found.get("reason", ""), "action": action.duplicate(true),
		"cards": (found.get("cards", []) as Array).duplicate(), "seed": app.game.hand["seed"],
		"at": (app.game.hand["log"] as Array).size()}
	app.track("hint_used", {"level": app.game.level() + 1})
	app.sound("tap")
	refresh()


func act(action: Dictionary) -> void:
	if not _my_turn():
		return
	var before := _positions()
	var result: Dictionary = app.game.play(action)
	if result.has("error"):
		message = Words.why(result["error"], Rules.value(int(action["card"])), int(action.get("value", 0)))
		app.sound("error")
		refresh()
		return
	var coach := int(app.game.settings["coach"])
	if coach > 0 and coach < 3:
		app.game.settings["coach"] = coach + 1
		app.game.save()
		if coach + 1 == 3:
			app.track("tutorial_complete")
	sel = -1
	sel_loose = []
	sel_builds = []
	message = ""
	peek = -1
	app.last_hint = {}
	_after(result, before)


func skip_coach() -> void:
	app.game.settings["coach"] = 3
	app.game.save()
	refresh()


# ---- turns ---------------------------------------------------------------------------------------

func _next_turn() -> void:
	if not is_inside_tree() or app.screen != self or app.overlay != null or busy or app.frozen:
		return
	if app.game.hand_over():
		_finish()
	elif int(app.game.hand["turn"]) != 0:
		_computer()


func _alive(token: int) -> bool:
	return token == _token and is_inside_tree() and app.screen == self and app.overlay == null


func _computer() -> void:
	# Whatever was being looked at makes way for their move.
	peek = -1
	busy = true
	_token += 1
	var token := _token
	if app.instant:
		_computer_plays.call_deferred(token, {})
		return
	# Only the button bar changes while they think: the cards just moved are still moving.
	_keys_again()
	var speed := int(app.game.settings["speed"])
	# When they lead a new pack, its mark stays up long enough to be read.
	var pause: float = FIRST_CARD if (app.game.hand["log"] as Array).is_empty() else THINK[speed]
	await get_tree().create_timer(pause).timeout
	if not _alive(token):
		return
	var action: Dictionary = app.game.computer_action()
	preview = {"action": action, "move": app.game.describe(app.game.hand, action)}
	refresh()
	await get_tree().create_timer(SHOW[speed]).timeout
	if not _alive(token):
		return
	_computer_plays(token, action)


func _computer_plays(token: int, chosen: Dictionary) -> void:
	if not _alive(token):
		return
	var action: Dictionary = chosen if not chosen.is_empty() else app.game.computer_action()
	preview = {}
	var before := _positions()
	var result: Dictionary = app.game.play(action)
	if result.has("error"):
		push_error("FAIL: the computer chose an illegal move: %s %s" % [result["error"], action])
		result = app.game.play(Rules.legal_actions(app.game.hand)[0])
	busy = false
	_after(result, before)


func _after(result: Dictionary, before: Dictionary) -> void:
	move = result["move"]
	busy = false
	refresh()
	_animate(before, result["events"])
	_next_turn.call_deferred()


func _finish() -> void:
	busy = true
	_token += 1
	var token := _token
	app.hand_finished()
	refresh()
	if move.get("sweep", false):
		_stamp()
	if app.still():
		if app.instant:
			app.show_receipt.call_deferred()
			return
	await get_tree().create_timer(2.0 if move.get("sweep", false) else 1.4).timeout
	if _alive(token):
		app.show_receipt(true)


# ---- drawing the table ---------------------------------------------------------------------------

## Where everything goes for the size this screen has.
func geometry() -> Dictionary:
	var w := size.x
	var h := size.y
	var m := 6.0 if w < 360.0 else 8.0
	var top := Rect2(m, m, w - m * 2.0, 52)
	var slip := Rect2(m, top.end.y + 6.0, w - m * 2.0, Tokens.px(18) * 1.35 + 44.0)
	var keys_h := _bar_height()
	var keys := Rect2(m, h - m - keys_h, w - m * 2.0, keys_h)
	var pile_w := 48.0
	var hw := floorf((w - m * 2.0 - pile_w - 4.0 - 18.0) / 4.0)
	hw = clampf(hw, 56.0, 86.0)
	if h < 620.0:
		hw = minf(hw, 62.0)
	var hh := roundf(hw * FeltLayout.RATIO)
	var hand := Rect2(m, keys.position.y - 8.0 - hh, w - m * 2.0 - pile_w - 4.0, hh)
	var table := Rect2(m, slip.end.y + 8.0, w - m * 2.0, hand.position.y - 14.0 - slip.end.y - 8.0)
	var rows := _key_rows(actions(), w - m * 2.0)
	var upper := 0.0
	for i in range(1, rows.size()):
		upper += float(rows[i]["h"]) + KEY_GAP
	table.size.y -= upper
	var coach := Rect2()
	if _coaching():
		var coach_h := Tokens.px(18) * 2.4 + 14.0
		coach = Rect2(m, table.end.y - coach_h + 2.0, table.size.x, coach_h)
		table.size.y -= coach_h + 4.0
	# The rows above your cards stop where a picked-up card rises to.
	var above := Rect2(m, hand.position.y - 12.0 - upper, w - m * 2.0, upper)
	return {"m": m, "top": top, "slip": slip, "table": table, "coach": coach, "hand": hand,
		"pile": Rect2(w - m - pile_w, hand.position.y, pile_w, hh), "card": Vector2(hw, hh), "keys": keys,
		"rows": rows, "above": above}


func _bar_height() -> float:
	return 72.0 if Tokens.large else 64.0


## Where the move buttons go: up to two beside the lamp, the rest in rows above your cards, so
## the cards in your hand never move. A button that cannot hold its words in the bar goes up
## too, where its row may be as tall as it needs. Row 0 is the bar: {"items", "h"}.
func _key_rows(offered: Array, across: float) -> Array:
	var bar := _bar_height()
	var labels: Array = offered.map(func(a: Dictionary) -> String: return Words.action_label(app.game.hand, a))
	var beside := across - LAMP
	var low := 0
	for k in [2, 1]:
		if k <= labels.size() and _fits(labels.slice(0, k), (beside - KEY_GAP * (k - 1)) / k, bar):
			low = k
			break
	var rows: Array = [{"items": range(low), "h": bar}]
	var i := low
	while i < labels.size():
		var count := mini(2, labels.size() - i)
		if count == 2 and not _fits(labels.slice(i, i + 2), (across - KEY_GAP) / 2.0, bar):
			count = 1
		var wide := (across - KEY_GAP * (count - 1)) / count
		var tall := bar
		for j in range(i, i + count):
			tall = maxf(tall, ActionKey.height_for(labels[j], wide))
		rows.append({"items": range(i, i + count), "h": tall})
		i += count
	# A build's cards have the slip: the reason a selection does nothing gets a row of its own.
	if labels.is_empty() and not _peeked().is_empty() and refusal() != "":
		var text := Tokens.ui_font().get_multiline_string_size(refusal(), HORIZONTAL_ALIGNMENT_CENTER, across - 16.0, Tokens.px(18))
		rows.append({"items": [], "h": maxf(bar, ceilf(text.y) + 16.0)})
	return rows


func _fits(labels: Array, wide: float, tall: float) -> bool:
	return labels.all(func(words: String) -> bool: return ActionKey.height_for(words, wide) <= tall)


func _coaching() -> bool:
	return int(app.game.settings["coach"]) < 3 and _my_turn()


func refresh() -> void:
	if _dyn == null or not app.game.hand.size() > 0:
		return
	for child in _dyn.get_children():
		_dyn.remove_child(child)
		child.queue_free()
	# With nothing moving, the stamp stays until the table next changes.
	var stamp := _fx.get_node_or_null("SweepStamp")
	if stamp != null and app.still():
		_fx.remove_child(stamp)
		stamp.queue_free()
	_views = {}
	_build_views = {}
	_at = geometry()
	_top_bar()
	_slip()
	_table()
	_hand()
	_my_pile()
	_keys()
	_coach()


func _top_bar() -> void:
	var top: Rect2 = _at["top"]
	var home := icon_button("home", I18n.t("Home"), Rect2(top.position, Vector2(52, 52)), _dyn)
	home.name = "HomeButton"
	home.pressed.connect(func() -> void:
		app.sound("tap")
		app.show_home())
	var help := Tokens.paper_button("?", 26)
	help.name = "HelpButton"
	help.accessibility_name = I18n.t("Help")
	help.add_theme_font_override("font", Tokens.title_font())
	for k in ["normal", "hover", "disabled", "pressed", "hover_pressed"]:
		var round_box := Tokens.flat(Tokens.PAPER, 26, Tokens.BUTTER if _hint_fresh() else Tokens.PAPER.darkened(0.3),
			4 if _hint_fresh() else 1, 3, 0)
		help.add_theme_stylebox_override(k, round_box)
	place(help, Rect2(top.end.x - 52.0, top.position.y, 52, 52), _dyn)
	help.pressed.connect(func() -> void:
		app.sound("page")
		app.open_recipe(Recipe.WHY if _hint_fresh() else Recipe.TAKE))

	var view: Dictionary = SeatView.of(app.game.hand, 0)
	var left := int(view["pack_left"])
	var last := int(app.game.hand["deal_no"]) >= 6
	var pack := Button.new()
	pack.name = "PackButton"
	pack.text = I18n.t("Last deal") if last else str(left)
	pack.accessibility_name = I18n.t("Last deal") if last else I18n.t("Cards left in the pack: {n}").format({"n": left})
	pack.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for k in ["normal", "hover", "disabled", "pressed", "hover_pressed"]:
		var box := Tokens.flat(Tokens.PAPER, 8, Tokens.PAPER.darkened(0.3), 1, 2, 2)
		box.content_margin_left = 26.0
		pack.add_theme_stylebox_override(k, box)
	var ring := StyleBoxFlat.new()
	ring.draw_center = false
	ring.border_color = Tokens.BUTTER
	ring.set_border_width_all(3)
	ring.set_corner_radius_all(8)
	pack.add_theme_stylebox_override("focus", ring)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		pack.add_theme_color_override(k, Tokens.INK)
	pack.add_theme_font_override("font", Tokens.title_font())
	pack.add_theme_font_size_override("font_size", Tokens.px(16))
	pack.add_theme_constant_override("line_spacing", -4)
	place(pack, Rect2(top.position.x + 58.0, top.position.y, 70, 52), _dyn)
	pack.draw.connect(func() -> void:
		for k in 3:
			CardArt.draw_back(pack, Rect2(6.0 + k * 2.0, 9.0 + k * 1.5, 19, 28), 0.0)
		pack.draw_set_transform_matrix(Transform2D.IDENTITY))
	pack.pressed.connect(func() -> void:
		app.sound("tap")
		message = I18n.t("Pack mark {mark}. Cards left: {n}.").format({"mark": app.game.fingerprint(), "n": left})
		refresh())

	_opponent(Rect2(top.position.x + 134.0, top.position.y, top.size.x - 134.0 - 58.0, 52))


## The relative across the table: name, the backs of their cards and their pile.
func _opponent(rect: Rect2) -> void:
	var holder := Control.new()
	holder.name = "Opponent"
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(holder, rect, _dyn)
	var state: Dictionary = app.game.hand
	var count: int = (state["hands"][1] as Array).size()
	var taken: int = (state["taken"][1] as Array).size()
	var sweeps: int = int(state["sweeps"][1])
	var back := Panel.new()
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_theme_stylebox_override("panel", Tokens.flat(Tokens.PAPER, 4, Color(0, 0, 0, 0), 0, 2, 0))
	place(back, Rect2(0, 0, rect.size.x, 24), holder)
	var who := Words.opponent(app.game.level())
	if Tokens.bold_font().get_string_size(who, HORIZONTAL_ALIGNMENT_LEFT, -1, Tokens.px(16)).x > rect.size.x - 8.0:
		who = Words.tag(app.game.level())
	var name_label := Tokens.label(who, 16, Tokens.ENAMEL_BLUE, Tokens.bold_font(), HORIZONTAL_ALIGNMENT_CENTER, false)
	name_label.name = "TheirName"
	name_label.clip_text = true
	place(name_label, Rect2(2, 0, rect.size.x - 4.0, 24), holder)
	# Their backs, closer together on a narrow screen so that they stay clear of the pile.
	var apart := minf(14.0, (rect.size.x - 84.0) / 3.0)
	holder.draw.connect(func() -> void:
		for k in count:
			CardArt.draw_back(holder, Rect2(4.0 + k * apart, 26.0, 20, 27), 1.0)
		holder.draw_set_transform_matrix(Transform2D.IDENTITY))
	var pile := _pile("TheirPile", I18n.t("Cards in {name}'s pile: {n}").format({"name": Words.opponent(app.game.level()), "n": taken}),
		Rect2(rect.size.x - 58.0, 26, 58, 27), taken, sweeps, holder, true)
	pile.set_meta("count", taken)


## A pile of taken cards: a small stack, the number, and a card turned sideways per sweep.
func _pile(node_name: String, said: String, rect: Rect2, count: int, sweeps: int, parent: Control, across: bool) -> Control:
	var holder := Control.new()
	holder.name = node_name
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.accessibility_name = said
	place(holder, rect, parent)
	var stack := Rect2(2, 1, 18, 25) if across else Rect2((rect.size.x - 32.0) / 2.0, 4, 32, 44)
	var shown := int(app.game.hand["options"].get("sweeps", true)) * sweeps
	holder.draw.connect(func() -> void:
		if count == 0:
			holder.draw_rect(stack, Color(Tokens.PAPER, 0.4), false, 1.0)
		for k in clampi(ceili(count / 6.0), 0, 5):
			CardArt.draw_back(holder, Rect2(stack.position + Vector2(k * 0.8, -k * 1.2), stack.size), 1.0)
		holder.draw_set_transform_matrix(Transform2D.IDENTITY)
		for k in mini(shown, 4):
			# The kitchen way to mark a sweep: one card left sticking out sideways.
			var mark := Rect2(stack.position + Vector2(-7.0, 3.0 + k * 9.0), Vector2(stack.size.x + 14.0, 8.0))
			holder.draw_rect(mark, Tokens.CARD_WHITE)
			holder.draw_rect(mark, Tokens.INK, false, 1.2)
			holder.draw_circle(mark.position + Vector2(5, 4), 2.0, Tokens.ENAMEL_RED, true, -1.0, true))
	var number := str(count)
	var chip := Rect2(23, 2, 34, 23) if across else Rect2(4, stack.end.y + 6.0, rect.size.x - 8.0, 24)
	var back := Panel.new()
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_theme_stylebox_override("panel", Tokens.flat(Tokens.PAPER, 10, Color(0, 0, 0, 0), 0, 0, 0))
	place(back, chip, holder)
	var label := Tokens.label(number, 16, Tokens.INK, Tokens.title_font(), HORIZONTAL_ALIGNMENT_CENTER, false)
	label.name = "Count"
	place(label, chip, holder)
	return holder


func _slip() -> void:
	var rect: Rect2 = _at["slip"]
	var slip := Control.new()
	slip.name = "Slip"
	slip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(slip, rect, _dyn)
	slip.draw.connect(func() -> void:
		Paint.paper(slip, Rect2(Vector2.ZERO, slip.size), Tokens.PAPER, false, true, 17))
	var back := Panel.new()
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_theme_stylebox_override("panel", Tokens.flat(Tokens.PAPER, 2, Color(0, 0, 0, 0), 0, 0, 0))
	place(back, Rect2(2, 1, rect.size.x - 4.0, rect.size.y - 7.0), slip)
	var inner := Rect2(8, 2, rect.size.x - 16.0, rect.size.y - 9.0)
	var peeked := _peeked()
	if not peeked.is_empty() and message == "" and preview.is_empty():
		var cards := BuildPeek.new()
		cards.name = "Peek"
		place(cards, inner, slip)
		var marks := {"v": Words.num(int(peeked["value"])), "name": Words.opponent(app.game.level())}
		cards.setup(peeked["cards"], app.game.settings["four"],
			I18n.t("Your build of {v}").format(marks) if int(peeked["owner"]) == 0 else I18n.t("{name}'s build of {v}").format(marks))
		return
	var line := message if message != "" else refusal()
	var shown: Dictionary = preview.get("move", {}) if not preview.is_empty() else move
	if line == "" and _hint_fresh():
		line = I18n.t("Marked for you. Tap ? to see why.")
	var second := ""
	if line == "" and shown.is_empty():
		line = I18n.t("New pack, mark {mark}.").format({"mark": app.game.fingerprint()})
		second = I18n.t("You play first.") if int(app.game.hand["turn"]) == 0 else \
			I18n.t("{name} plays first.").format({"name": Words.opponent(app.game.level())})
	if line != "":
		var label := Tokens.label(line, 18, Tokens.INK, null, HORIZONTAL_ALIGNMENT_CENTER)
		label.name = "SlipLine"
		if second == "":
			_fit(label, inner.size)
			place(label, inner, slip)
		else:
			label.add_theme_font_override("font", Tokens.bold_font())
			_fit(label, Vector2(inner.size.x, inner.size.y / 2.0))
			place(label, Rect2(inner.position, Vector2(inner.size.x, inner.size.y / 2.0)), slip)
			var next := Tokens.label(second, 18, Tokens.INK, null, HORIZONTAL_ALIGNMENT_CENTER)
			next.name = "SlipSecond"
			_fit(next, Vector2(inner.size.x, inner.size.y / 2.0))
			place(next, Rect2(inner.position + Vector2(0, inner.size.y / 2.0), Vector2(inner.size.x, inner.size.y / 2.0)), slip)
		return
	var mine := int(shown["seat"]) == 0
	var head := Tokens.label(Words.move_line(shown, app.game.level()), 18,
		Tokens.ENAMEL_RED if mine else Tokens.ENAMEL_BLUE, Tokens.bold_font(), HORIZONTAL_ALIGNMENT_CENTER, false)
	head.name = "SlipLine"
	head.clip_text = true
	var head_h := Tokens.px(18) * 1.3
	place(head, Rect2(inner.position, Vector2(inner.size.x, head_h)), slip)
	var row := SumRow.new()
	row.name = "SlipSum"
	row.setup(SumRow.of_move(shown), app.game.settings["four"])
	place(row, Rect2(inner.position + Vector2(0, head_h), Vector2(inner.size.x, inner.size.y - head_h)), slip)


func _peeked() -> Dictionary:
	return Words.build_of(app.game.hand, peek) if peek >= 0 and app.game.in_hand() else {}


## Steps a label's size down (never under the floor) until it fits its box.
func _fit(label: Label, box: Vector2) -> void:
	var font := label.get_theme_font("font")
	var px := label.get_theme_font_size("font_size")
	while px > Tokens.FLOOR and font.get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_CENTER, box.x, px).y > box.y:
		px -= 1
	label.add_theme_font_size_override("font_size", px)


func _table() -> void:
	var area: Rect2 = _at["table"]
	var state: Dictionary = app.game.hand
	var builds: Array = state["builds"]
	var loose: Array = state["table"]
	var counts: Array = builds.map(func(b: Dictionary) -> int: return (b["cards"] as Array).size())
	var layout := FeltLayout.arrange(counts, loose.size(), area.size, (_at["card"] as Vector2).x)
	var card: Vector2 = layout["card"]
	var rects: Array = layout["rects"]
	var four: bool = app.game.settings["four"]
	var marked_loose := sel_loose
	var marked_builds := sel_builds
	if not preview.is_empty():
		var action: Dictionary = preview["action"]
		marked_loose = action.get("loose", [])
		marked_builds = action.get("builds", [])
		if int(action.get("onto", -1)) >= 0:
			marked_builds = [int(action["onto"])]
	# Loose cards first: they are the upper rows, and a later row lies on top.
	for j in loose.size():
		var c := int(loose[j])
		var view := CardView.new()
		view.name = "Table_%d" % c
		view.setup(c, card, four)
		var r: Rect2 = rects[builds.size() + j]
		place(view, Rect2(area.position + r.position, card), _dyn)
		view.chosen = marked_loose.has(c)
		view.pressed.connect(touch_loose.bind(c))
		_views[c] = view
	for i in builds.size():
		var view := BuildView.new()
		var id := int(builds[i]["id"])
		view.name = "Build_%d" % id
		view.setup(builds[i], card, four, app.game.level())
		place(view, Rect2(area.position + rects[i].position, rects[i].size), _dyn)
		view.chosen = marked_builds.has(id)
		view.pressed.connect(touch_build.bind(id))
		_build_views[id] = view


func _hand() -> void:
	var rect: Rect2 = _at["hand"]
	var card: Vector2 = _at["card"]
	var cards: Array = app.game.hand["hands"][0]
	var gap := 6.0
	var total := cards.size() * card.x + maxi(cards.size() - 1, 0) * gap
	var x := rect.position.x + maxf(0.0, (rect.size.x - total) / 2.0)
	for c in cards:
		var view := CardView.new()
		view.name = "Hand_%d" % int(c)
		view.setup(int(c), card, app.game.settings["four"])
		var up := 12.0 if int(c) == sel else 0.0
		place(view, Rect2(Vector2(x, rect.position.y - up), card), _dyn)
		view.chosen = int(c) == sel
		view.pressed.connect(pick.bind(int(c)))
		_views[int(c)] = view
		x += card.x + gap


func _my_pile() -> void:
	var rect: Rect2 = _at["pile"]
	var taken: int = (app.game.hand["taken"][0] as Array).size()
	var pile := _pile("MyPile", I18n.t("Cards in your pile: {n}").format({"n": taken}), rect, taken,
		int(app.game.hand["sweeps"][0]), _dyn, false)
	pile.set_meta("count", taken)


func _keys_again() -> void:
	for node_name in ["HintButton", "Actions"]:
		var node := _dyn.get_node_or_null(node_name)
		if node != null:
			_dyn.remove_child(node)
			node.queue_free()
	_keys()


func _keys() -> void:
	var rect: Rect2 = _at["keys"]
	var lamp := icon_button("hint", I18n.t("Hint"), Rect2(rect.position, Vector2(60, rect.size.y)), _dyn)
	lamp.name = "HintButton"
	lamp.pressed.connect(hint)
	var holder := Control.new()
	holder.name = "Actions"
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(holder, Rect2(Vector2.ZERO, size), _dyn)
	var beside := Rect2(rect.position.x + LAMP, rect.position.y, rect.size.x - LAMP, rect.size.y)
	if busy and app.game.in_hand():
		_bar_line("TurnLine", I18n.t("{name}'s turn").format({"name": Words.opponent(app.game.level())}), beside, holder)
		return
	if _my_turn() and sel < 0:
		# The first lesson's tag already says it.
		if not (_coaching() and int(app.game.settings["coach"]) == 0):
			_bar_line("TurnLine", I18n.t("Tap one of your cards."), beside, holder)
		_upper = []
		return
	var offered := actions()
	var rows: Array = _at["rows"]
	var above: Rect2 = _at["above"]
	if offered.is_empty():
		# The slip is showing a build's cards, so the reason goes above your cards.
		if rows.size() > 1:
			_bar_line("WhyLine", refusal(), Rect2(above.position, Vector2(above.size.x, rows[1]["h"])), holder)
		_upper = []
		return
	var upper: Array = []
	var y := above.position.y
	for r in rows.size():
		var items: Array = rows[r]["items"]
		var area := beside if r == 0 else Rect2(rect.position.x, y, rect.size.x, rows[r]["h"])
		if r > 0:
			y = area.end.y + KEY_GAP
		for n in items.size():
			var wide := (area.size.x - KEY_GAP * (items.size() - 1)) / items.size()
			var key := _move_key(int(items[n]), offered[items[n]], wide)
			place(key, Rect2(area.position.x + n * (wide + KEY_GAP), area.position.y, wide, area.size.y), holder)
			if r > 0:
				upper.append(key.get_global_rect())
	# A button that has just appeared above the cards may be under a finger still tapping.
	for place_of in upper:
		if not _upper.has(place_of):
			app.hold(place_of)
	_upper = upper


func _bar_line(node_name: String, words: String, area: Rect2, holder: Control) -> void:
	var back := Panel.new()
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_theme_stylebox_override("panel", Tokens.flat(Tokens.PAPER_SHADE, 10, Color(0, 0, 0, 0), 0, 0, 0))
	place(back, area.grow_individual(0, -4, 0, -4), holder)
	var line := Tokens.label(words, 18, Tokens.INK, null, HORIZONTAL_ALIGNMENT_CENTER)
	line.name = node_name
	var box := area.grow_individual(-6, -4, -6, -4)
	_fit(line, box.size)
	place(line, box, holder)


func _move_key(index: int, action: Dictionary, wide: float) -> Button:
	var kind := "lay"
	var fill := Tokens.PAPER
	if action["type"] == "capture":
		kind = "take"
		fill = Tokens.BUTTER
	elif action["type"] == "build":
		kind = "build"
		fill = Tokens.BEECH
		if int(action.get("onto", -1)) >= 0:
			var old := Words.build_of(app.game.hand, int(action["onto"]))
			kind = "raise" if int(old.get("value", 0)) != int(action["value"]) else "add"
	var key := ActionKey.new()
	key.name = "Act%d" % index
	key.setup(kind, Words.action_label(app.game.hand, action), wide, fill, Tokens.INK)
	key.set_meta("action", action)
	key.pressed.connect(act.bind(action))
	return key


func _coach() -> void:
	if not _coaching():
		return
	var step := int(app.game.settings["coach"])
	var rect: Rect2 = _at["coach"]
	var texts := [I18n.t("Tap one of your cards."), I18n.t("Now press the big button to play it."),
		I18n.t("Yellow cards are the ones your move uses. Tap table cards to change them.")]
	var tag := Control.new()
	tag.name = "CoachTag"
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.set_meta("step", step)
	place(tag, rect, _dyn)
	tag.draw.connect(func() -> void:
		Paint.paper(tag, Rect2(Vector2.ZERO, tag.size), Tokens.BUTTER, false, false, 2)
		Paint.tape(tag, Vector2(10, 3), 30, 11, -0.5))
	var back := Panel.new()
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_theme_stylebox_override("panel", Tokens.flat(Tokens.BUTTER, 2, Color(0, 0, 0, 0), 0, 0, 0))
	place(back, Rect2(2, 2, rect.size.x - 4.0, rect.size.y - 4.0), tag)
	var words := Tokens.label(texts[step], 18, Tokens.INK, Tokens.bold_font(), HORIZONTAL_ALIGNMENT_CENTER)
	words.name = "CoachWords"
	var box := Vector2(rect.size.x - 68.0, rect.size.y - 6.0)
	_fit(words, box)
	place(words, Rect2(Vector2(10, 3), box), tag)
	var skip := icon_button("close", I18n.t("Skip the lesson"), Rect2(rect.size.x - 54.0, (rect.size.y - 48.0) / 2.0, 48, 48), tag)
	skip.name = "CoachSkip"
	skip.pressed.connect(skip_coach)
	var target := Vector2.ZERO
	var hand: Rect2 = _at["hand"]
	if step == 0:
		# Beside the index of the second card, so that every index stays readable.
		var cards: Array = app.game.hand["hands"][0]
		var card: Control = _views[int(cards[mini(1, cards.size() - 1)])]
		target = Vector2(card.position.x + card.size.x * 0.68, hand.position.y + 52.0)
	elif step == 1:
		var first := _dyn.find_child("Act0", true, false) as Control
		if first == null:
			return
		target = Vector2(first.position.x + first.size.x * 0.62, first.position.y + 20.0)
	else:
		return
	var finger := Coach.new()
	finger.name = "Finger"
	finger.bob = not app.still()
	place(finger, Rect2(target - Vector2(22, 54), Vector2(44, 54)), _dyn)


# ---- motion ----------------------------------------------------------------------------------------

## Where each card lies now, before a move rebuilds the table.
func _positions() -> Dictionary:
	var out := {}
	for c in _views:
		out[c] = Rect2(_views[c].position, _views[c].size)
	for id in _build_views:
		var view: Button = _build_views[id]
		var cards: Array = view.build["cards"]
		for i in cards.size():
			out[int(cards[i])] = Rect2(view.position + Vector2(i * BuildView.step(cards.size(), view.card_size.x), BuildView.OVER), view.card_size)
	return out


func _slide(node: Control, from: Vector2, ms: int) -> void:
	node.offset_transform_enabled = true
	node.offset_transform_position = from - node.position
	node.create_tween().tween_property(node, "offset_transform_position", Vector2.ZERO, ms / 1000.0) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## A card on its way to a pile: drawn over everything, then gone.
func _ghost(card: int, from: Rect2, to: Vector2) -> void:
	var ghost := Control.new()
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(ghost, from, _fx)
	var four: bool = app.game.settings["four"]
	ghost.draw.connect(func() -> void:
		CardArt.draw_face(ghost, Rect2(Vector2.ZERO, ghost.size), card, four))
	ghost.pivot_offset = from.size / 2.0
	var tween := ghost.create_tween().set_parallel(true)
	tween.tween_property(ghost, "position", to - from.size / 2.0, 0.34).set_delay(0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(ghost, "scale", Vector2(0.4, 0.4), 0.34).set_delay(0.18)
	tween.chain().tween_callback(ghost.queue_free)


func _animate(before: Dictionary, events: Array) -> void:
	var seat := int(move.get("seat", 0))
	var card := int(move.get("card", -1))
	var top: Rect2 = _at["top"]
	var source := Rect2(Vector2(top.get_center().x, top.end.y - 20.0), _at["card"])
	var from: Rect2 = before.get(card, source)
	var pile: Rect2 = _at["pile"]
	var home: Vector2 = pile.get_center() if seat == 0 else Vector2(top.end.x - 90.0, top.position.y + 36.0)
	var still: bool = app.still()
	var swept := false
	var dealt := {}
	for event in events:
		match String(event["kind"]):
			"trailed":
				app.sound("place")
				if not still and _views.has(card):
					_slide(_views[card], from.position, 220)
			"captured":
				app.sound("page")
				if not still:
					for c in event["cards"]:
						if before.has(int(c)):
							_ghost(int(c), before[int(c)], home)
					_ghost(card, from, home)
			"built":
				app.sound("tap")
				var view: Variant = _build_views.get(int(event["id"]))
				if not still and view != null:
					view.offset_transform_enabled = true
					view.offset_transform_pivot_ratio = Vector2(0.5, 0.5)
					view.offset_transform_scale = Vector2(1.18, 1.18)
					view.create_tween().tween_property(view, "offset_transform_scale", Vector2.ONE, 0.18) \
						.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			"sweep":
				swept = bool(app.game.hand["options"].get("sweeps", true))
			"dealt":
				dealt = event
	if swept:
		_stamp()
	if not dealt.is_empty() and not app.instant:
		_toast(I18n.t("Last deal. Whoever takes last gets what is left.") if bool(dealt.get("last", false))
			else I18n.t("Four more cards each."))


## The signature: a cloth wipes the empty table and SWEEP is stamped on the pad.
func _stamp() -> void:
	var area: Rect2 = _at["table"]
	app.sound("chime")
	if _fx.get_node_or_null("SweepStamp") != null:
		return
	if not app.still():
		var cloth := ColorRect.new()
		cloth.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cloth.color = Color(Tokens.PAPER, 0.5)
		place(cloth, Rect2(area.position.x - 70.0, area.position.y, 70, area.size.y), _fx)
		var wipe := cloth.create_tween()
		wipe.tween_property(cloth, "position:x", area.end.x, 0.4).set_trans(Tween.TRANS_SINE)
		wipe.tween_callback(cloth.queue_free)
	var words := I18n.t("SWEEP")
	var px := Tokens.px(40)
	var width := minf(area.size.x - 20.0, Tokens.title_font().get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 48.0)
	var stamp := Control.new()
	stamp.name = "SweepStamp"
	stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(stamp, Rect2(area.get_center() - Vector2(width / 2.0, 40), Vector2(width, 80)), _fx)
	stamp.draw.connect(func() -> void:
		Paint.paper(stamp, Rect2(Vector2.ZERO, stamp.size), Tokens.PAPER, true, true, 13)
		var frame := Rect2(Vector2(8, 11), stamp.size - Vector2(16, 22))
		stamp.draw_rect(frame, Tokens.ENAMEL_RED, false, 3.0))
	var back := Panel.new()
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_theme_stylebox_override("panel", Tokens.flat(Tokens.PAPER, 0, Color(0, 0, 0, 0), 0, 0, 0))
	place(back, Rect2(11, 14, width - 22.0, 52), stamp)
	var label := Tokens.label(words, 40, Tokens.ENAMEL_RED, Tokens.title_font(), HORIZONTAL_ALIGNMENT_CENTER, false)
	label.name = "SweepWords"
	place(label, Rect2(0, 12, width, 56), stamp)
	stamp.pivot_offset = stamp.size / 2.0
	stamp.rotation = -0.12
	if not app.still():
		stamp.scale = Vector2(1.6, 1.6)
		stamp.modulate.a = 0.0
		var press := stamp.create_tween()
		press.tween_interval(0.3)
		press.tween_property(stamp, "modulate:a", 1.0, 0.06)
		press.parallel().tween_property(stamp, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		press.tween_interval(1.1)
		press.tween_property(stamp, "modulate:a", 0.0, 0.25)
		press.tween_callback(stamp.queue_free)


func _toast(words: String) -> void:
	var area: Rect2 = _at["table"]
	var width := minf(area.size.x - 12.0, 320.0)
	var toast := Panel.new()
	toast.name = "Toast"
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast.add_theme_stylebox_override("panel", Tokens.flat(Tokens.PAPER, 6, Tokens.INK, 2, 6, 0))
	var label := Tokens.label(words, 18, Tokens.INK, Tokens.bold_font(), HORIZONTAL_ALIGNMENT_CENTER)
	var height := Tokens.ui_font().get_multiline_string_size(words, HORIZONTAL_ALIGNMENT_CENTER, width - 24.0, Tokens.px(18)).y + 24.0
	place(toast, Rect2(area.position.x + (area.size.x - width) / 2.0, area.end.y - height - 4.0, width, height), _fx)
	place(label, Rect2(12, 0, width - 24.0, height), toast)
	var fade := toast.create_tween()
	fade.tween_interval(2.2)
	fade.tween_property(toast, "modulate:a", 0.0, 0.3)
	fade.tween_callback(toast.queue_free)


func _shake(node: Variant) -> void:
	app.sound("error")
	if app.still() or node == null or not is_instance_valid(node):
		return
	var control := node as Control
	control.offset_transform_enabled = true
	var tween := control.create_tween()
	for dx in [3.0, -3.0, 2.0, -2.0, 0.0]:
		tween.tween_property(control, "offset_transform_position", Vector2(dx, 0), 0.04)
