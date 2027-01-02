extends Control
## The play screen: a beech table seen from above. All twenty cards are on it the whole time,
## each one a node that travels: from the talon to a hand, from a hand to the trick, from the
## trick to a pile. The slate's edge along the top carries the two countdown numbers.
##
## The rules have already been applied when anything moves here: `play_steps` only shows, one
## event at a time, what bout.gd has done. A tap while cards are still travelling jumps to the
## end first, so the screen can never be ahead of or behind the hand.
const Chalk = preload("res://scripts/chalk.gd")
const CardView = preload("res://scripts/card.gd")
const DeckArt = preload("res://scripts/deck_art.gd")
const Glyph = preload("res://scripts/glyph.gd")
const Words = preload("res://scripts/words.gd")
const I18n = preload("res://scripts/i18n.gd")
const Bout = preload("res://scripts/bout.gd")
const Rules = preload("res://scripts/rules.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")

signal home_pressed
signal help_pressed
signal hand_finished
signal moved            ## the hand changed: time to save
signal hint_given(hint: Dictionary)
signal coach_step(done: int)

const ME := 0
const THEM := 1
const MOVE_S := 0.26
## Every mark this screen can show besides the cards themselves. The help sheet must explain
## each one (tests/test_help_sheet.gd compares this list with the sheet's key).
const MARKS := ["slate", "hint", "marriage", "swap", "close", "claim", "ring", "dim", "turn", "closer", "shown", "seen", "trump", "left", "points"]
#i18n>
const SUITS := ["hearts", "diamonds", "spades", "clubs"]
#<i18n

var bout: Bout
var single_tap := false
var four_colour := false:
	set(v):
		four_colour = v
		for c in cards:
			c.four_colour = v
var reduce_motion := false
var coach := 3              ## 0..2: the coach line showing; 3: done
## 1.0 plays at the table's own speed; 0.0 shows every result at once (tests, captures).
var pace := 1.0

var cards: Array[CardView] = []
var layer: Control
var header: PanelContainer
var home_btn: Button
var help_btn: Button
var hint_btn: Button
var name_me: Label
var num_me: Label
var name_them: Label
var num_them: Label
var points_lbl: Label       ## the player's card points, chalked on the pile of the player's tricks
var trump_mark: Control     ## the trump suit, in the header for the whole hand
var pack_count: PanelContainer   ## how many cards are left to draw, on the pack (a slate disc)
var pack_count_lbl: Label
var points_tag: PanelContainer
var note: Panel
var status: Label
var actions: HBoxContainer
var their_marks: VBoxContainer
var ink: Control

var lifted := -1
var announce := -1          ## the suit whose king and queen the player is about to show
var with_claim := false
var confirm := ""           ## "", "close" or "claim"
var hinted := {}            ## the action the hint marked
var aside := ""             ## what just happened, said before the prompt
var model := {}
var _frames: Array = []
var _timer: Timer
var _tween: Tween
var _cw := 375.0
var _x0 := 0.0
var _spots := {}
var _sealing := false       ## the squared pack lies on the table and no card has been shown yet


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()
	resized.connect(_relayout)
	_timer = Timer.new()
	_timer.one_shot = true
	_timer.timeout.connect(_next_frame)
	add_child(_timer)


func _build() -> void:
	header = PanelContainer.new()
	header.name = "SlateEdge"
	var edge := Chalk.Look.box(Chalk.SLATE, 0, Chalk.FRAME, 0, Chalk.SHADOW, 6, Vector2(0, 3), Vector4(8, 6, 8, 6))
	edge.border_width_bottom = 6
	header.add_theme_stylebox_override("panel", edge)
	add_child(header)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	header.add_child(row)
	home_btn = Glyph.make("slate", I18n.t("The slate"))
	home_btn.name = "SlateButton"
	home_btn.pressed.connect(func() -> void: home_pressed.emit())
	row.add_child(home_btn)
	var score := HBoxContainer.new()
	score.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	score.alignment = BoxContainer.ALIGNMENT_CENTER
	score.add_theme_constant_override("separation", 10)
	row.add_child(score)
	name_me = Chalk.mark(score, Words.YOU, 17, Chalk.CHALK_SOFT, false)
	num_me = Chalk.mark(score, "7", 40, Chalk.CHALK)
	num_me.name = "CountMe"
	# Between the two numbers: the trump suit of this hand, as its own shape on a paper disc. It
	# stays when the trump card is turned over (closed) or drawn (talon used up).
	trump_mark = Control.new()
	trump_mark.name = "TrumpMark"
	trump_mark.custom_minimum_size = Vector2(44, 40)
	trump_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	trump_mark.draw.connect(_draw_trump_mark)
	score.add_child(trump_mark)
	num_them = Chalk.mark(score, "7", 40, Chalk.CHALK)
	num_them.name = "CountThem"
	name_them = Chalk.mark(score, "", 17, Chalk.CHALK_SOFT, false)
	name_them.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	help_btn = Glyph.make("help", I18n.t("Help"))
	help_btn.name = "HelpButton"
	help_btn.pressed.connect(func() -> void: help_pressed.emit())
	row.add_child(help_btn)

	their_marks = VBoxContainer.new()
	their_marks.add_theme_constant_override("separation", 4)
	their_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(their_marks)

	layer = Control.new()
	layer.name = "Cards"
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(layer)
	for id in 20:
		var c: CardView = CardView.new()
		c.setup(id, false)
		c.name = "Card%d" % id
		c.size = Vector2(60, 84)
		c.tapped.connect(_on_card_tapped)
		c.flicked.connect(_on_card_flicked)
		c.dropped.connect(_on_card_dropped)
		c.resized.connect(func() -> void: c.pivot_offset = c.size * 0.5)
		layer.add_child(c)
		cards.append(c)

	# Two numbers chalked on small slate discs that lie on the cards they count: the cards left
	# in the pack, and the player's card points on the pile of the player's own tricks.
	pack_count = _disc("PackCount")
	pack_count_lbl = pack_count.get_child(0)
	# The pack can be reached with the keyboard and by a screen reader: it says how many cards
	# are left and which suit is trumps, also when the trump card itself can no longer be seen.
	pack_count.focus_mode = Control.FOCUS_ALL
	pack_count.draw.connect(func() -> void:
		if pack_count.has_focus():
			pack_count.draw_arc(pack_count.size * 0.5, pack_count.size.x * 0.5 + 2.0, 0.0, TAU, 32, Chalk.BRASS, 3.0, true))
	pack_count.focus_entered.connect(pack_count.queue_redraw)
	pack_count.focus_exited.connect(pack_count.queue_redraw)
	points_tag = _disc("MyPointsDisc")
	points_lbl = points_tag.get_child(0)
	points_lbl.name = "MyPoints"

	# The note sits under the cards in the tree, so a lifted card is never hidden by it.
	note = Panel.new()
	note.name = "Note"
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(note)
	move_child(note, layer.get_index())
	status = Chalk.write(note, "", 18, Chalk.WOOD_INK, false, HORIZONTAL_ALIGNMENT_CENTER)
	status.name = "Status"
	status.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
	status.add_theme_font_override("font", Chalk.sans(600))
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	# What happens at the table is said in this one line; a screen reader reads each change
	# when it has finished what it was saying (Control.accessibility_live, Godot 4.5 and later).
	status.accessibility_live = AccessibilityServer.LIVE_POLITE

	actions = HBoxContainer.new()
	actions.name = "Actions"
	actions.add_theme_constant_override("separation", 8)
	add_child(actions)
	hint_btn = Glyph.make("hint", I18n.t("Hint"), true)
	hint_btn.name = "HintButton"
	hint_btn.pressed.connect(_on_hint)
	add_child(hint_btn)

	ink = Control.new()
	ink.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ink.draw.connect(_draw_ink)
	add_child(ink)


## A number on a small slate disc, lying on the cards it counts.
func _disc(node_name: String) -> PanelContainer:
	var disc := PanelContainer.new()
	disc.name = node_name
	disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	disc.add_theme_stylebox_override("panel", Chalk.Look.box(Chalk.SLATE, 15, Chalk.FRAME, 2, Chalk.SHADOW, 3, Vector2(0, 1), Vector4(6, 0, 6, 2)))
	disc.visible = false
	add_child(disc)
	var l := Chalk.mark(disc, "", 20, Chalk.CHALK)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return disc


func _draw_trump_mark() -> void:
	if bout == null or not bout.has_hand() or _sealing:
		return
	var suit := int(bout.hand["trump_suit"])
	var c := trump_mark.size * 0.5
	trump_mark.draw_circle(c, 17.0, Chalk.PAPER, true, -1.0, true)
	trump_mark.draw_arc(c, 17.0, 0.0, TAU, 40, Chalk.BRASS, 2.0, true)
	DeckArt.pip(trump_mark, c, 22.0, suit, DeckArt.suit_ink(suit, four_colour))


static func suit_name(suit: int) -> String:
	return I18n.t(SUITS[clampi(suit, 0, 3)])


# --- what the table shows ------------------------------------------------------------------

## Where every card is, read from a hand state.
static func arrange(state: Dictionary) -> Dictionary:
	var m := {"mine": [], "theirs": [], "talon": [], "trump": -1, "closed": false, "trick": [], "pile": [[], []], "shown": [], "trump_suit": 0}
	if state.is_empty():
		return m
	m["mine"] = (state["hands"][ME] as Array).duplicate()
	m["theirs"] = (state["hands"][THEM] as Array).duplicate()
	m["talon"] = (state["talon"] as Array).duplicate()
	m["trump"] = int(state["trump_card"])
	m["closed"] = bool(state["closed"])
	m["trump_suit"] = int(state["trump_suit"])
	# A card led stays on the table, also when the hand ended with it (a marriage that went out).
	if int(state["lead_card"]) >= 0:
		m["trick"] = [[int(state["lead_card"]), int(state["leader"])]]
	m["pile"] = [(state["won"][ME] as Array).duplicate(), (state["won"][THEM] as Array).duplicate()]
	m["shown"] = (state["shown"][THEM] as Array).duplicate()
	return m


## The player's hand as it is held: suits together, red and black alternating, trumps on the
## right, each suit from low to high.
static func sorted_hand(hand: Array, trump_suit: int) -> Array:
	var order := [0, 2, 1, 3]   # hearts, spades, diamonds, clubs
	order.erase(trump_suit)
	order.append(trump_suit)
	var out := hand.duplicate()
	out.sort_custom(func(a: int, b: int) -> bool:
		var sa := order.find(a / 5)
		var sb := order.find(b / 5)
		return a % 5 < b % 5 if sa == sb else sa < sb)
	return out


static func _copy(m: Dictionary) -> Dictionary:
	return m.duplicate(true)


## One event of the engine, applied to the picture. Returns the line to say, or "".
func _advance(m: Dictionary, ev: Dictionary) -> String:
	var seat := int(ev.get("seat", -1))
	var hand_key := "mine" if seat == ME else "theirs"
	var who := "me" if seat == ME else "them"
	match str(ev["type"]):
		"exchange":
			(m[hand_key] as Array).erase(int(ev["jack"]))
			(m[hand_key] as Array).append(int(ev["took"]))
			m["trump"] = int(ev["jack"])
			if seat == THEM:
				(m["shown"] as Array).append(int(ev["took"]))
			return Words.event("swap_" + who, bout.level)
		"close":
			m["closed"] = true
			return Words.event("close_" + who, bout.level)
		"marriage":
			if seat == THEM:
				for r in [Rules.RANK_Q, Rules.RANK_K]:
					var c: int = int(ev["suit"]) * 5 + r
					if not (m["shown"] as Array).has(c):
						(m["shown"] as Array).append(c)
			return Words.event("show_%s_%d" % [who, int(ev["value"])], bout.level)
		"play":
			(m[hand_key] as Array).erase(int(ev["card"]))
			(m["shown"] as Array).erase(int(ev["card"]))
			(m["trick"] as Array).append([int(ev["card"]), seat])
			# The computer's card is named: a player who listens must know what lies there.
			if seat == THEM:
				return Words.event_card("leads_them" if (m["trick"] as Array).size() == 1 else "plays_them", bout.level, CardView.name_of(int(ev["card"])))
			return ""
		"trick":
			var winner := int(ev["winner"])
			for c: int in ev["cards"]:
				(m["pile"][winner] as Array).append(c)
			m["trick"] = []
			return Words.event("trick_me" if winner == ME else "trick_them", bout.level)
		"draw":
			var c2 := int(ev["card"])
			if str(ev["from"]) == "trump":
				m["trump"] = -1
				if seat == THEM:
					(m["shown"] as Array).append(c2)
			else:
				(m["talon"] as Array).erase(c2)
			(m[hand_key] as Array).append(c2)
			# The player's own new card is named; the other side's draw stays a card back.
			if seat == ME:
				return I18n.t(Words.DRAW_ME) % CardView.name_of(c2)
		"talon_empty":
			return I18n.t(Words.TALON_EMPTY)
		"claim":
			return Words.event("claim_" + who, bout.level)
	return ""


## Shows what bout.act() or bout.answer() returned, event by event.
func play_steps(steps: Array) -> void:
	flush()
	_queue(steps, model)
	_next_frame()


## Turns engine steps into pictures to show one after the other, starting from the picture `from`.
func _queue(steps: Array, from: Dictionary) -> void:
	var m := _copy(from)
	for step: Dictionary in steps:
		for ev: Dictionary in step["events"]:
			var kind := str(ev["type"])
			var line := _advance(m, ev)
			var wait := 0.0
			var sound := ""
			match kind:
				"play":
					wait = 0.95 if (m["trick"] as Array).size() == 2 else 0.5
					sound = "place"
				"trick":
					wait = 0.45
					sound = "page"
				"draw":
					wait = 0.22
				"marriage", "close", "exchange", "claim":
					wait = 1.0
					sound = "chime"
				"talon_empty":
					wait = 0.8
				"hand_over":
					wait = 0.9
			if kind in ["marriage_counted", "hand_over"] and line == "":
				if kind == "hand_over":
					_frames.append({"model": _copy(m), "line": "", "wait": wait, "sound": "solve" if int(ev["winner"]) == ME else "", "keep_line": true})
				continue
			# The other side's draw says nothing; the line before it (the player's own draw) stays.
			_frames.append({"model": _copy(m), "line": line, "wait": wait, "sound": sound, "keep_line": kind == "draw"})
	_frames.append({"model": arrange(bout.hand), "line": "", "wait": 0.0, "sound": "", "last": true, "keep_line": true})


func _next_frame() -> void:
	while not _frames.is_empty():
		var f: Dictionary = _frames.pop_front()
		model = f["model"]
		_sealing = false
		if str(f["line"]) != "":
			aside = f["line"]
		elif not f.get("keep_line", false):
			aside = ""
		var live := _frames.is_empty()
		if pace <= 0.0 and not live:
			continue
		if str(f["sound"]) != "":
			Feedback.play(f["sound"], self)
		_show(true, live)
		if not live:
			_timer.start(maxf(0.05, float(f["wait"]) * pace))
			return
	_settled()


## Jumps to the end of whatever is still being shown.
func flush() -> void:
	if _frames.is_empty():
		return
	_timer.stop()
	var last: Dictionary = _frames[-1]
	_frames.clear()
	model = last["model"]
	_sealing = false
	_show(false, true)
	_settled()


func busy() -> bool:
	return not _frames.is_empty()


func _settled() -> void:
	if bout.hand_over():
		hand_finished.emit()


## Puts the table in line with the hand, without any travelling (after a load, a resize, a setting).
func sync() -> void:
	_timer.stop()
	_frames.clear()
	_sealing = false
	model = arrange(bout.hand)
	lifted = -1
	announce = -1
	with_claim = false
	confirm = ""
	hinted = {}
	aside = ""
	_show(false, true)


## A new hand. Before any card is shown the squared pack lies face down with its fingerprint in
## the note (the hand, and the fingerprint with it, are already saved: main.gd saves before it
## calls this). Then the cards go to their places and the line stays until the first move.
func deal_out() -> void:
	sync()
	if not bout.has_hand():
		return
	aside = I18n.t(Words.SEALED) % bout.fingerprint()
	if pace <= 0.0:
		# Tests and captures: no waiting, the dealt hand with the line standing.
		_show(false, true)
		return
	var dealt := model
	model = arrange({})
	model["talon"] = (bout.hand["pack"] as Array).duplicate()
	model["trump_suit"] = int(bout.hand["trump_suit"])
	_sealing = true
	_show(false, false)
	Feedback.play("page", self)
	_frames = [{"model": dealt, "line": aside, "wait": 0.0, "sound": "", "last": true}]
	_timer.start(maxf(0.05, (0.6 if reduce_motion else 0.5) * pace))


## The language changed: what was said in the old one is said again or taken back.
func reword() -> void:
	var sealed := bout.has_hand() and aside.contains(bout.fingerprint())
	aside = I18n.t(Words.SEALED) % bout.fingerprint() if sealed else ""
	for f: Dictionary in _frames:
		if str(f["line"]) != "":
			f["line"] = aside
	refresh()


## Steps to show once the deal itself has been shown (the computer's first lead).
func after_deal(steps: Array) -> void:
	if _frames.is_empty():
		play_steps(steps)
		return
	var dealt: Dictionary = _frames[0]["model"]
	_frames[0] = {"model": dealt, "line": aside, "wait": 0.7, "sound": ""}
	_queue(steps, dealt)


func refresh() -> void:
	_show(false, _frames.is_empty())


# --- layout --------------------------------------------------------------------------------

func _relayout() -> void:
	if is_inside_tree() and bout != null:
		_show(false, _frames.is_empty())


func _metrics() -> Dictionary:
	var w := size.x
	var h := size.y
	_cw = minf(w, 460.0)
	_x0 = (w - _cw) * 0.5
	header.position = Vector2.ZERO
	header.size = Vector2(w, 0)
	header.size.y = header.get_combined_minimum_size().y
	var top := header.size.y + 8.0
	# Room for three lines: the longest sentence in the longest language at the larger text size.
	var note_h: float = ceilf(status.get_theme_font("font").get_height(status.get_theme_font_size("font_size")) * 3.0) + 14.0
	var big := clampf(_cw * 0.232, 80.0, 104.0)
	# The hand, the pack, the other hand, the note and the action row share the height. On a short
	# screen (a tablet, a phone on its side, larger text) the cards on the table shrink first;
	# the player's own hand keeps its size until the table's cards are at their smallest.
	var rest := h - top - note_h - 104.0
	big = minf(big, maxf(64.0, (rest - 2.55 * 48.0) / 1.4))
	var mid: float = round(clampf((rest - big * 1.4) / 2.55, 48.0, big * 0.84))
	var small: float = round(mid * 0.62)
	var hand_y := h - 22.0 - big * 0.7
	var act_y := h - 22.0 - big * 1.4 - 24.0 - Chalk.TOUCH
	var note_y := act_y - note_h - 4.0
	var opp_y := top + small * 0.7
	var zone_top := top + small * 1.4 + 6.0
	var mid_y := (zone_top + note_y) * 0.5
	return {"w": w, "h": h, "top": top, "big": big, "mid": mid, "small": small, "hand_y": hand_y, "act_y": act_y,
		"note_y": note_y, "note_h": note_h, "opp_y": opp_y, "mid_y": mid_y}


static func _card_size(width: float) -> Vector2:
	return Vector2(round(width), round(width * 1.4))


## Where each card belongs for the current picture: centre, size, turn, face, and whether it
## can be touched.
func _targets(k: Dictionary) -> Dictionary:
	var out := {}
	var order: Array = []
	var talon_c := Vector2(_x0 + _cw * 0.19, k["mid_y"])
	var talon: Array = model["talon"]
	var closable := _frames.is_empty() and bout.can("close")
	var trump := int(model["trump"])
	var trump_spot := {"c": talon_c + Vector2(k["mid"] * 0.62, 0), "s": _card_size(k["mid"]), "r": PI * 0.5, "up": true, "live": closable, "drag": closable,
		"focus": true, "say": I18n.t("Trump card: %s") % CardView.name_of(maxi(trump, 0))}
	if trump >= 0 and not model["closed"]:
		out[trump] = trump_spot
		order.append(trump)
	for i in range(talon.size() - 1, -1, -1):
		# The next card to draw lies on top.
		var depth := float(talon.size() - 1 - i)
		out[int(talon[i])] = {"c": talon_c - Vector2(depth * 0.45, depth * 0.6), "s": _card_size(k["mid"]), "r": 0.0, "up": false,
			"live": closable and i == 0, "drag": false}
		order.append(int(talon[i]))
	if trump >= 0 and model["closed"]:
		# Closed: the trump card lies face down across the pack.
		var lift := float(talon.size()) * 0.6
		out[trump] = {"c": talon_c - Vector2(0, lift), "s": _card_size(k["mid"]), "r": PI * 0.5, "up": false, "live": false, "drag": false}
		order.append(trump)
	_spots["talon"] = Rect2(talon_c - _card_size(k["mid"]) * 0.5, _card_size(k["mid"]))
	for seat in 2:
		var pile: Array = model["pile"][seat]
		var pc := Vector2(_x0 + _cw - k["small"] * 0.62 - 8.0, k["mid_y"] + (k["mid"] * 0.48 if seat == ME else -k["mid"] * 0.48))
		if seat == ME:
			_spots["pile_me"] = pc
		for i in pile.size():
			out[int(pile[i])] = {"c": pc - Vector2(0, minf(i, 12) * 0.5), "s": _card_size(k["small"] * 0.92), "r": PI * 0.5, "up": false, "live": false, "drag": false}
			order.append(int(pile[i]))
	var theirs: Array = model["theirs"]
	var n := theirs.size()
	var step_t: float = k["small"] * 0.62
	for i in n:
		var off := i - (n - 1) * 0.5
		var c := int(theirs[i])
		out[c] = {"c": Vector2(_x0 + _cw * 0.5 + off * step_t, k["opp_y"] - absf(off) * absf(off) * 1.2), "s": _card_size(k["small"]),
			"r": -off * 0.05, "up": (model["shown"] as Array).has(c), "live": false, "drag": false}
		order.append(c)
	for entry: Array in model["trick"]:
		var by := int(entry[1])
		var at := Vector2(_x0 + _cw * 0.56, k["mid_y"] + k["mid"] * 0.12) if by == ME else Vector2(_x0 + _cw * 0.66, k["mid_y"] - k["mid"] * 0.14)
		out[int(entry[0])] = {"c": at, "s": _card_size(k["mid"]), "r": -0.09 if by == ME else 0.07, "up": true, "live": false, "drag": false,
			"focus": true, "say": (I18n.t("You played: %s") % CardView.name_of(int(entry[0])) if by == ME
				else I18n.t("%s played: %s") % [Words.opponent(bout.level), CardView.name_of(int(entry[0]))])}
		order.append(int(entry[0]))
	var mine: Array = sorted_hand(model["mine"], int(model["trump_suit"]))
	n = mine.size()
	var room: float = _cw - 20.0 - k["big"]
	var step_m: float = minf(k["big"] * 0.8, room / maxf(1.0, n - 1))
	var may_act := _frames.is_empty() and bout.my_turn()
	for i in n:
		var off := i - (n - 1) * 0.5
		var c := int(mine[i])
		var up := 20.0 if c == lifted else (12.0 if int(hinted.get("card", -1)) == c else 0.0)
		# What a listener needs to know about a card in hand: its name, whether it is a trump,
		# whether it is lifted, and whether it may be played now.
		var said: PackedStringArray = [CardView.name_of(c)]
		if c / 5 == int(model["trump_suit"]):
			said.append(I18n.t("trump"))
		if c == lifted:
			said.append(I18n.t("lifted"))
		if may_act and not bout.can_play(c):
			said.append(I18n.t("not playable now"))
		out[c] = {"say": ", ".join(said), "c": Vector2(_x0 + _cw * 0.5 + off * step_m, k["hand_y"] + absf(off) * absf(off) * 1.6 - up), "s": _card_size(k["big"]),
			"r": off * 0.035, "up": true, "live": true, "drag": false, "dim": may_act and not bout.can_play(c),
			"marked": int(hinted.get("card", -1)) == c}
		order.append(c)
	out["order"] = order
	return out


func _show(travel: bool, live: bool) -> void:
	if bout == null or not is_inside_tree():
		return
	var k := _metrics()
	var t := _targets(k)
	if _tween != null and _tween.is_valid():
		_tween.kill()
	var glide := travel and not reduce_motion and pace > 0.0
	if glide:
		_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var any := false
	var order: Array = t["order"]
	for i in order.size():
		var id: int = order[i]
		var c := cards[id]
		var spot: Dictionary = t[id]
		c.visible = true
		layer.move_child(c, i)
		c.face_up = spot["up"]
		c.lifted = id == lifted
		c.dim = spot.get("dim", false)
		c.marked = spot.get("marked", false)
		c.draggable = spot["drag"]
		c.mouse_filter = Control.MOUSE_FILTER_STOP if spot["live"] else Control.MOUSE_FILTER_IGNORE
		# The trump card and the cards in the trick can be reached and are read out, also when
		# they cannot be pressed.
		c.focus_mode = Control.FOCUS_ALL if (spot["live"] or spot.get("focus", false)) and not _sealing else Control.FOCUS_NONE
		c.spoken = str(spot.get("say", "")) if bool(spot["up"]) else ""
		var sz: Vector2 = spot["s"]
		var pos: Vector2 = (spot["c"] as Vector2) - sz * 0.5
		if glide and (c.position.distance_to(pos) > 0.5 or c.size.distance_to(sz) > 0.5 or absf(c.rotation - float(spot["r"])) > 0.001):
			any = true
			_tween.tween_property(c, "position", pos, MOVE_S)
			_tween.tween_property(c, "size", sz, MOVE_S)
			_tween.tween_property(c, "rotation", float(spot["r"]), MOVE_S)
		else:
			c.size = sz
			c.position = pos
			c.rotation = spot["r"]
		c.pivot_offset = sz * 0.5
	for id in 20:
		if not order.has(id):
			cards[id].visible = false
	if glide and not any:
		_tween.kill()
	_write(k, live)
	ink.queue_redraw()


## The words and buttons: the slate's numbers, the note, the action row.
func _write(k: Dictionary, live: bool) -> void:
	var g := bout.game
	var scores: Array = g.get("scores", [7, 7])
	num_me.text = str(int(scores[ME]))
	num_them.text = str(int(scores[THEM]))
	num_me.accessibility_name = I18n.t("You need %d") % int(scores[ME])
	num_them.accessibility_name = I18n.t("%s needs %d") % [Words.opponent(bout.level), int(scores[THEM])]
	name_them.text = Words.opponent(bout.level)
	# Spoken names follow the language, which may have changed since the buttons were made.
	for pair: Array in [[home_btn, "The slate"], [help_btn, "Help"], [hint_btn, "Hint"]]:
		(pair[0] as Button).accessibility_name = I18n.t(pair[1])
		(pair[0] as Button).tooltip_text = I18n.t(pair[1])
	_write_counts(k)
	# The other side's shown marriages, as small slate tags beside its cards: one under the other,
	# because a second one beside the first would lie under the cards.
	for child in their_marks.get_children():
		child.queue_free()
	if bout.has_hand():
		for m: Dictionary in bout.hand["marriages"]:
			if int(m["seat"]) == THEM:
				their_marks.add_child(_tag(int(m["value"]), int(m["suit"])))
	their_marks.position = Vector2(_x0 + 8.0, k["top"] + 2.0)
	their_marks.size = Vector2.ZERO
	# The note.
	var text := ""
	var on_slate := false
	if confirm == "close":
		text = I18n.t(Words.ASK_CLOSE)
	elif confirm == "claim":
		text = I18n.t(Words.ASK_CLAIM)
	elif live and bout.my_turn():
		var prompt := I18n.t(Words.PROMPT_LEAD if bout.hand["phase"] == "lead" else Words.PROMPT_FOLLOW)
		if coach < 3:
			text = I18n.t(Words.COACH[coach])
			on_slate = true
		elif announce >= 0:
			text = I18n.t(Words.MARRIAGE_READY)
		elif not hinted.is_empty():
			text = I18n.t(Words.HINT_SHOWN)
		else:
			text = (aside + " " + prompt).strip_edges()
	else:
		text = aside
	status.text = text
	status.add_theme_color_override("font_color", Chalk.CHALK if on_slate else Chalk.WOOD_INK)
	note.add_theme_stylebox_override("panel", Chalk.Look.box(Chalk.SLATE, 10, Chalk.FRAME, 2, Chalk.SHADOW, 4, Vector2(0, 2), Vector4(12, 6, 12, 6))
		if on_slate else StyleBoxEmpty.new())
	note.position = Vector2(_x0 + 10.0, k["note_y"])
	note.size = Vector2(_cw - 20.0, k["note_h"])
	_fill_actions(live)
	actions.position = Vector2(_x0 + 10.0, k["act_y"])
	actions.size = Vector2(_cw - 20.0 - Chalk.TOUCH - 8.0, Chalk.TOUCH)
	hint_btn.position = Vector2(_x0 + _cw - 10.0 - Chalk.TOUCH, k["act_y"])
	hint_btn.size = Vector2(Chalk.TOUCH, Chalk.TOUCH)
	hint_btn.disabled = not (live and bout.my_turn() and confirm == "")


## The trump mark in the header and the two numbers that lie on cards.
func _write_counts(_k: Dictionary) -> void:
	var has := bout.has_hand()
	var trumps := suit_name(int(bout.hand["trump_suit"])) if has else ""
	trump_mark.accessibility_name = I18n.t("Trumps: %s") % trumps if has and not _sealing else ""
	trump_mark.tooltip_text = trump_mark.accessibility_name
	trump_mark.queue_redraw()
	# The pack: cards left to draw, the face-up one included (10, 8, ... 2).
	var left: int = (model["talon"] as Array).size() + (1 if int(model["trump"]) >= 0 else 0)
	var disc := Vector2(30, 30)
	pack_count.visible = has and left > 0
	pack_count_lbl.text = str(left)
	if _sealing:
		pack_count.accessibility_name = I18n.t("The pack: %d cards, sealed.") % left
	elif bool(model["closed"]):
		pack_count.accessibility_name = I18n.t("The talon is closed. Trumps: %s.") % trumps
	else:
		pack_count.accessibility_name = I18n.t("The pack: %d cards left. Trumps: %s.") % [left, trumps]
	pack_count_lbl.accessibility_name = pack_count.accessibility_name
	var talon_spot: Rect2 = _spots.get("talon", Rect2())
	pack_count.size = disc
	pack_count.position = talon_spot.position + Vector2(-6.0, talon_spot.size.y - disc.y + 6.0)
	# The player's card points, on the pile of the player's own tricks (only while the game counts them).
	var pts := ""
	if has and bout.counting():
		pts = str(Rules.score(bout.hand, ME))
		var waiting := int(bout.hand["marriage_points"][ME]) if int(bout.hand["tricks"][ME]) == 0 else 0
		if waiting > 0:
			pts += " +%d" % waiting
	points_lbl.text = pts
	# Before the first trick there is nothing to count and no pile for the number to lie on.
	var counted: bool = has and (int(bout.hand["tricks"][ME]) > 0 or int(bout.hand["marriage_points"][ME]) > 0)
	points_tag.visible = pts != "" and counted and not _sealing
	points_lbl.accessibility_name = I18n.t("Your card points: %s") % pts if pts != "" else ""
	points_tag.accessibility_name = points_lbl.accessibility_name
	points_tag.size = Vector2(maxf(disc.x, points_tag.get_combined_minimum_size().x), disc.y)
	var pile: Vector2 = _spots.get("pile_me", Vector2.ZERO)
	points_tag.position = pile - points_tag.size * 0.5


func _tag(value: int, suit: int) -> Control:
	var tag := PanelContainer.new()
	tag.add_theme_stylebox_override("panel", Chalk.Look.box(Chalk.SLATE, 8, Chalk.FRAME, 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(8, 2, 28, 2)))
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := Chalk.mark(tag, str(value), 24, Chalk.CHALK)
	l.accessibility_name = I18n.t("%s showed %d") % [Words.opponent(bout.level), value]
	var ink_colour := DeckArt.suit_ink(suit, four_colour)
	tag.draw.connect(func() -> void:
		# The pip sits on a paper dot so that a black suit shows on the slate.
		var at := Vector2(tag.size.x - 15.0, tag.size.y * 0.5)
		tag.draw_circle(at, 11.0, Chalk.PAPER, true, -1.0, true)
		DeckArt.pip(tag, at, 14.0, suit, ink_colour))
	return tag


func _chip(text: String, spoken: String, glyph: String = "", lit: bool = false) -> Button:
	var b := Chalk.brass_button(text, 20) if lit else Chalk.wood_button(text, 20)
	b.custom_minimum_size = Vector2(Chalk.TOUCH + (22.0 if glyph != "" and text != "" else 0.0), Chalk.TOUCH)
	b.accessibility_name = spoken
	b.tooltip_text = spoken
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	if glyph != "":
		if text != "":
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var colour := Chalk.BRASS_INK if lit else Chalk.CHALK
		b.draw.connect(func() -> void:
			var side := 22.0
			var at := Vector2(b.size.x - side - 10.0, (b.size.y - side) * 0.5 - 1.0) if text != "" else (b.size - Vector2(side + 4, side + 4)) * 0.5 - Vector2(0, 1)
			var box := Rect2(at, Vector2(side, side) if text != "" else Vector2(side + 4, side + 4))
			if glyph.begins_with("suit"):
				b.draw_circle(box.get_center(), side * 0.62, Chalk.PAPER, true, -1.0, true)
				DeckArt.pip(b, box.get_center(), side * 0.8, int(glyph.trim_prefix("suit")), DeckArt.suit_ink(int(glyph.trim_prefix("suit")), four_colour))
			else:
				Glyph.paint(b, glyph, box, colour))
	actions.add_child(b)
	return b


func _fill_actions(live: bool) -> void:
	for child in actions.get_children():
		actions.remove_child(child)
		child.queue_free()
	if not live or not bout.my_turn():
		return
	if confirm != "":
		var yes := _chip(I18n.t(Words.YES_CLOSE if confirm == "close" else Words.YES_CLAIM), "", "", true)
		yes.name = "ConfirmYes"
		yes.pressed.connect(_on_confirm.bind(true))
		var no := _chip(I18n.t(Words.NOT_NOW), "")
		no.name = "ConfirmNo"
		no.pressed.connect(_on_confirm.bind(false))
		return
	for suit: int in bout.marriage_suits():
		var value := 40 if suit == int(bout.hand["trump_suit"]) else 20
		var b := _chip(str(value), I18n.t("Show king and queen for %d") % value, "suit%d" % suit, announce == suit or _hint_is("marriage", suit))
		b.name = "Marriage%d" % suit
		b.pressed.connect(_on_marriage_chip.bind(suit))
	if bout.can("exchange"):
		var swap := _chip("", I18n.t("Take the trump card for your jack"), "swap", _hint_is("exchange"))
		swap.name = "SwapButton"
		swap.pressed.connect(_on_swap)
	if bout.can("close"):
		var close := _chip("", I18n.t("Close the talon"), "closed", _hint_is("close"))
		close.name = "CloseButton"
		close.pressed.connect(_ask.bind("close"))
	if bout.can("claim"):
		var call := _chip("66", I18n.t("Call 66"), "", with_claim or _hint_is("claim"))
		call.name = "ClaimButton"
		call.pressed.connect(_on_claim_chip)


func _hint_is(kind: String, suit: int = -1) -> bool:
	return str(hinted.get("type", "")) == kind and (suit < 0 or int(hinted.get("suit", -1)) == suit)


func _draw_ink() -> void:
	if bout == null or not bout.has_hand():
		return
	# A red chalk line under the name of whoever closed the talon.
	var closer := int(bout.hand["closer"])
	if bool(model.get("closed", false)) and closer >= 0:
		var l: Label = name_me if closer == ME else name_them
		var r := l.get_global_rect()
		var origin := ink.get_global_rect().position
		var y := r.end.y - origin.y + 1.0
		ink.draw_line(Vector2(r.position.x - origin.x - 2.0, y), Vector2(r.end.x - origin.x + 2.0, y - 1.5), Chalk.RED_CHALK, 3.0, true)
	# A brass dot beside the number of whoever is to play.
	if not bout.hand_over() and _frames.is_empty():
		var n: Label = num_me if int(bout.hand["turn"]) == ME else num_them
		var nr := n.get_global_rect()
		var o := ink.get_global_rect().position
		ink.draw_circle(Vector2(nr.get_center().x - o.x, nr.end.y - o.y - 2.0), 3.5, Chalk.BRASS, true, -1.0, true)


# --- the player's hands --------------------------------------------------------------------

func _on_card_tapped(id: int) -> void:
	flush()
	if bout.hand_over() or not bout.has_hand():
		return
	if (model["mine"] as Array).has(id):
		if not bout.my_turn() or confirm != "":
			return
		if single_tap or lifted == id:
			_throw(id)
		else:
			lifted = id
			if announce >= 0 and (id / 5 != announce or bout.marriage_value(id) == 0):
				announce = -1
				with_claim = false
			hinted = {}
			Feedback.play("tap", self)
			_show(true, true)
	elif id == int(model["trump"]) or (model["talon"] as Array).has(id):
		if bout.can("close"):
			_ask("close")


func _on_card_flicked(id: int) -> void:
	flush()
	if (model["mine"] as Array).has(id) and bout.my_turn() and confirm == "":
		_throw(id)
	else:
		_show(true, true)


## The trump card let go over the pack closes the talon: the drag is its own confirmation.
func _on_card_dropped(id: int, at: Vector2) -> void:
	flush()
	var spot: Rect2 = _spots.get("talon", Rect2())
	spot.position += get_global_rect().position
	if id == int(model["trump"]) and bout.can("close") and spot.grow(12.0).has_point(at):
		_do({"type": "close"})
	else:
		_show(true, true)


func _throw(id: int) -> void:
	if not bout.can_play(id):
		aside = _why_not(id)
		lifted = -1
		Feedback.play("error", self)
		_show(true, true)
		return
	var action := {"type": "play", "card": id}
	if announce >= 0 and id / 5 == announce and bout.marriage_value(id) > 0:
		action = {"type": "marriage", "suit": announce, "card": id}
		if with_claim:
			action["claim"] = true
	_do(action)


func _why_not(id: int) -> String:
	var lead := int(bout.hand["lead_card"])
	if lead < 0:
		return ""
	var held: Array = bout.hand["hands"][ME]
	var same := held.filter(func(c: int) -> bool: return c / 5 == lead / 5)
	if same.any(func(c: int) -> bool: return c > lead):
		return I18n.t(Words.MUST_BEAT)
	if not same.is_empty():
		return I18n.t(Words.MUST_FOLLOW)
	return I18n.t(Words.MUST_TRUMP)


func _do(action: Dictionary) -> void:
	var before_coach := coach
	var got := bout.act(action)
	lifted = -1
	announce = -1
	with_claim = false
	confirm = ""
	hinted = {}
	if not got["ok"]:
		Feedback.play("error", self)
		_show(true, true)
		return
	aside = ""
	_coach_after(action)
	if coach != before_coach:
		coach_step.emit(coach)
	moved.emit()
	play_steps(got["steps"])


## The coach moves on when the player has really done the thing its line describes.
func _coach_after(action: Dictionary) -> void:
	if coach >= 3 or str(action["type"]) not in ["play", "marriage"]:
		return
	if coach == 0:
		coach = 1
	elif coach == 1 and int(bout.hand["trick_no"]) >= 2:
		coach = 2
	elif coach == 2 and (int(bout.hand["trick_no"]) >= 4 or bout.hand_over()):
		coach = 3
	if bout.hand_over():
		coach = 3


func _on_marriage_chip(suit: int) -> void:
	flush()
	if not bout.my_turn():
		return
	if announce == suit:
		announce = -1
		with_claim = false
		lifted = -1
	else:
		announce = suit
		hinted = {}
		# The queen is lifted; the player may lift the king instead.
		if lifted < 0 or lifted / 5 != suit or bout.marriage_value(lifted) == 0:
			lifted = suit * 5 + Rules.RANK_Q
	Feedback.play("tap", self)
	_show(true, true)


func _on_swap() -> void:
	flush()
	if bout.can("exchange"):
		_do({"type": "exchange"})


func _ask(what: String) -> void:
	flush()
	if not bout.my_turn():
		return
	confirm = what
	lifted = -1
	announce = -1
	Feedback.play("tap", self)
	_show(true, true)


func _on_claim_chip() -> void:
	flush()
	if announce >= 0:
		# With a marriage being shown, 66 is called together with it.
		with_claim = not with_claim
		_show(false, true)
	else:
		_ask("claim")


func _on_confirm(yes: bool) -> void:
	flush()
	var what := confirm
	confirm = ""
	if yes and what != "" and bout.can(what):
		_do({"type": what})
	else:
		_show(true, true)


func _on_hint() -> void:
	flush()
	if not bout.my_turn() or confirm != "":
		return
	var h := bout.hint()
	if h.is_empty() or typeof(h.get("action")) != TYPE_DICTIONARY:
		return
	hinted = (h["action"] as Dictionary).duplicate()
	lifted = -1
	announce = -1
	Feedback.play("chime", self)
	hint_given.emit(h)
	_show(true, true)


## Rectangles (in this control's own coordinates) of the index corner of each card in the
## player's hand: what must stay readable and inside the screen.
func index_rects() -> Array:
	var out: Array = []
	var zone := DeckArt.index_zone()
	for id: int in model.get("mine", []):
		var c := cards[id]
		var xf := c.get_global_transform()
		var pts := [xf * (zone.position * c.size), xf * (Vector2(zone.end.x, zone.position.y) * c.size),
			xf * (zone.end * c.size), xf * (Vector2(zone.position.x, zone.end.y) * c.size)]
		var r := Rect2(pts[0], Vector2.ZERO)
		for p: Vector2 in pts:
			r = r.expand(p)
		out.append(r)
	return out
