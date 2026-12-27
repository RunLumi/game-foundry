extends RefCounted
## Language switch for main.gd: saves the choice, then rebuilds the whole screen in place.
## The hand in progress is kept, so play carries on in the new language.

const R = preload("res://scripts/rules.gd")
const I18n = preload("res://scripts/i18n.gd")
const Display = preload("res://scripts/kit/display.gd")
const Hud = preload("res://scripts/hud.gd")
const Sheets = preload("res://scripts/sheets.gd")
const TableLayout = preload("res://scripts/table.gd")


## Switches to `code` ("" follows the device) and saves it.
static func switch(host, code: String) -> void:
	host.lang = code if I18n.is_known(code) else ""
	host.persist()
	I18n.apply(host.lang)
	# Lines already on screen were written in the old language; the next move writes new ones.
	host.note = ""
	host.why_text = ""
	host.hint_card = -1
	var waiting: bool = host.step_timer != null and not host.step_timer.is_stopped()
	var gone: Array[Node] = []
	for c in host.get_children():
		if c.name != "FeedbackAudio":
			gone.append(c)
	# The kit binds viewport signals to controls (safe area); those connections outlive the
	# controls, so drop the ones bound to anything we are about to free.
	var resized: Signal = host.get_viewport().size_changed
	for conn in resized.get_connections():
		var cb: Callable = conn["callable"]
		for arg in cb.get_bound_arguments():
			if arg is Node and gone.any(func(n: Node) -> bool: return n == arg or n.is_ancestor_of(arg)):
				resized.disconnect(cb)
				break
	for c in gone:
		host.remove_child(c)
		c.queue_free()
	host._fonts()
	host.faces = {}  # the card faces lived in the table, which was just freed
	host.layout = TableLayout.new(host)
	host.sheets = Sheets.new(host)
	host.hud = Hud.new(host)
	host._build()
	Display.apply(host)
	host._layout()
	if host.phase == "hand_end" and not host.result.is_empty():  # its lines were written in the old language
		host.result["lines"] = R.score_hand(host.bids, host.tricks, host.bags_before)["lines"]
		host.hud.stamp_hand(host.result)
	host.sheets.open_menu(true)  # back in the menu, so that the player sees the change
	if waiting:
		host._pump()
	relayout_soon(host)


## The new containers sort on the next frame; place the cards and seat chips again then, or they
## keep the sizes measured before the page had a width.
static func relayout_soon(host) -> void:
	await host.get_tree().process_frame
	if is_instance_valid(host) and host.is_inside_tree():
		host._layout()
