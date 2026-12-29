extends RefCounted
## Language switch for main.gd: saves the choice, then rebuilds the whole screen in place.
## The hand in progress is kept, so play carries on in the new language.

const I18n = preload("res://scripts/i18n.gd")
const Display = preload("res://scripts/kit/display.gd")
const CountLines = preload("res://scripts/count_lines.gd")
const Hud = preload("res://scripts/hud.gd")
const Sheets = preload("res://scripts/sheets.gd")
const TableLayout = preload("res://scripts/table.gd")


## Switches to `code` ("" follows the device) and saves it.
static func switch(host, code: String) -> void:
	host.lang = code if I18n.is_known(code) else ""
	host.persist()
	I18n.apply(host.lang)
	# Lines already on screen were written in the old language; the next move writes new ones.
	host.news = []
	host.why_text = ""
	host.hinted = false
	var waiting: bool = not host.count_timer.is_stopped()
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
	_count_again(host)
	Display.apply(host)
	host._sync_board(true)
	host._layout()
	host.sheets.open_menu(true)  # back in the menu, so that the player sees the change
	if waiting:
		host.count_timer.start()
	relayout_soon(host)


## The names of the counted lines, in the new language. Their number and points do not change.
static func _count_again(host) -> void:
	var at := 0
	for stage in 3:
		if at >= host.count_steps.size():
			return
		for ln in CountLines.lines(host.layout.stage_cards(stage), host.starter, stage == 2):
			host.count_steps[at]["label"] = ln["label"]
			at += 1


## Containers sort on the next frame; the page is laid out again then, once, however often this
## is asked for in between. (After a language switch the cards would otherwise keep the sizes
## measured before the page had a width.)
static func relayout_soon(host) -> void:
	if host.layout_due or not host.is_inside_tree():
		return
	host.layout_due = true
	await host.get_tree().process_frame
	if is_instance_valid(host):
		host.layout_due = false
		if host.is_inside_tree():
			host._layout()
