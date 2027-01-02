extends VBoxContainer
## "Open the pack": the twenty cards of the finished hand in the order they lay before the
## first card was dealt. They first lie in one row, place 1 to place 20; then each card slides
## to where it went: the player's five, the other side's five, the card turned up as trump, and
## the talon in the order it was drawn, with who drew each card. Every card keeps its place
## number over it, so the order can still be read after the cards have moved.
const Chalk = preload("res://scripts/chalk.gd")
const CardView = preload("res://scripts/card.gd")
const I18n = preload("res://scripts/i18n.gd")

const ME := 0

var four_colour := false
var animate := true
var cards: Array = []       ## CardView, by pack place
var slots: Array = []       ## Control, by pack place: where that card ends up
var captions: Array = []    ## the words under each talon card
var layer: Control
var _row: Control
const GAP := 4.0
var _card := Vector2(56, 78)
var _cell := 64.0
var _settled := false


func _ready() -> void:
	add_theme_constant_override("separation", 4)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# When the slate lays itself out again (a turn of the phone, larger text) the cards follow their places.
	sort_children.connect(func() -> void:
		if _settled:
			settle.call_deferred())


## `report` is Deal.report(state): twenty entries in pack order. Three groups, five cards to a
## row, so that all twenty with their place numbers fit one phone screen: the player's five,
## the other side's five, and the trump card (place 7) followed by the talon (places 12 to 20)
## in the order it was drawn, each with who got it.
func show_pack(report: Array, them: String) -> void:
	slots.resize(20)
	captions.resize(20)
	var w: float = maxf(200.0, (get_parent() as Control).custom_minimum_size.x if get_parent() is Control else 320.0)
	_cell = floorf((w - 4.0 * GAP) / 5.0)
	var cw: float = clampf(_cell - 10.0, 36.0, 56.0)
	_card = Vector2(cw, round(cw * 1.4))
	# The row of twenty.
	_row = Control.new()
	_row.name = "RowOfTwenty"
	_row.custom_minimum_size = Vector2(w, _card.y + 4.0)
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_row)
	var mine: Array = []
	var theirs: Array = []
	var talon: Array = []
	for e: Dictionary in report:
		match str(e["dest"]):
			"trump":
				talon.push_front(e)
			"talon":
				talon.append(e)
			_:
				(mine if int(e["seat"]) == ME else theirs).append(e)
	_group(I18n.t("Dealt to you"), mine, them, false)
	_group(I18n.t("Dealt to %s") % them, theirs, them, false)
	_group(I18n.t("Trump card, then the talon"), talon, them, true)
	layer = Control.new()
	layer.name = "PackCards"
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.top_level = false
	add_child(layer)
	layer.custom_minimum_size = Vector2.ZERO
	cards.clear()
	for e: Dictionary in report:
		var c: CardView = CardView.new()
		c.setup(int(e["card"]), true)
		c.four_colour = four_colour
		c.name = "Place%d" % int(e["pos"])
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.focus_mode = Control.FOCUS_NONE
		c.custom_minimum_size = Vector2.ZERO
		c.size = _card
		c.spoken = I18n.t("Place %d: %s") % [int(e["pos"]), CardView.name_of(int(e["card"]))]
		layer.add_child(c)
		cards.append(c)
	_in_a_row()
	# The slots have a position only after the slate has laid itself out.
	_deal_out.call_deferred()


func _group(title: String, entries: Array, them: String, with_words: bool) -> void:
	var head := Chalk.write(self, title, 22, Chalk.BRASS, true)
	head.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", int(GAP))
	flow.add_theme_constant_override("v_separation", 6)
	flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(flow)
	for e: Dictionary in entries:
		var place := int(e["pos"])
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", 0)
		cell.custom_minimum_size.x = _cell
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		flow.add_child(cell)
		var num := Chalk.mark(cell, str(place), 20, Chalk.BRASS if str(e["dest"]) == "trump" else Chalk.CHALK)
		num.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		num.accessibility_name = I18n.t("Place %d") % place
		var slot := Control.new()
		slot.custom_minimum_size = _card
		slot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(slot)
		slots[place - 1] = slot
		if with_words:
			var cap := Chalk.write(cell, where_to(e, them), Chalk.TEXT_SMALL, Chalk.CHALK_SOFT, false, HORIZONTAL_ALIGNMENT_CENTER)
			cap.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			cap.custom_minimum_size.x = _cell
			cap.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			captions[place - 1] = cap


## Makes the cards smaller so that the page loses `over` pixels of height (four rows of cards).
func shrink_by(over: float) -> void:
	var h := maxf(50.0, _card.y - ceilf(over / 4.0))
	_card = Vector2(roundf(h / 1.4), h)
	for slot: Variant in slots:
		if slot != null:
			(slot as Control).custom_minimum_size = _card
	for c: Variant in cards:
		(c as Control).size = _card
	if _settled:
		settle.call_deferred()


## Who ended up with a talon card or the trump card, in one or two words.
static func where_to(e: Dictionary, them: String) -> String:
	var seat := int(e["seat"])
	var who := I18n.t("you") if seat == ME else them
	match str(e["how"]):
		"draw":
			return who
		"deal":
			return who
		"last":
			return I18n.t("last: %s") % who
		"exchange":
			return I18n.t("for the jack: %s") % who
	return I18n.t("stayed")


func _in_a_row() -> void:
	var w := _row.custom_minimum_size.x
	var step := (w - _card.x) / 19.0
	for i in cards.size():
		var c: CardView = cards[i]
		c.position = _row.position + Vector2(i * step, 2.0)
		c.size = _card


func _deal_out() -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if not is_inside_tree():
		return
	_in_a_row()
	var origin := layer.global_position
	var tw: Tween = null
	if animate:
		tw = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	for i in cards.size():
		var slot: Control = slots[i]
		if slot == null:
			continue
		var to := slot.global_position - origin
		if tw != null:
			tw.tween_property(cards[i], "position", to, 0.5).set_delay(0.7 + i * 0.045)
		else:
			(cards[i] as Control).position = to
	if tw != null:
		tw.chain().tween_callback(_close_row)
	else:
		_close_row()


## The row of twenty is empty once the cards have gone: its room is given back.
func _close_row() -> void:
	_settled = true
	_row.custom_minimum_size.y = 0.0
	settle.call_deferred()


## Puts every card on its slot at once (after a resize, or when motion is reduced).
func settle() -> void:
	if layer == null or not is_inside_tree():
		return
	var origin := layer.global_position
	for i in cards.size():
		if slots[i] != null:
			(cards[i] as Control).position = (slots[i] as Control).global_position - origin
	_settled = true
