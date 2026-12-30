extends RefCounted
## Language switch for main.gd: saves the choice, then rebuilds the whole screen in place.
## The game in progress is kept. Shared approach with games/gin-rummy-table/scripts/language.gd.

const I18n = preload("res://scripts/i18n.gd")
const Display = preload("res://scripts/kit/display.gd")


## Switches to `code` ("" follows the device) and saves it.
static func switch(host, code: String) -> void:
	host.lang = code if I18n.is_known(code) else ""
	host.persist()
	I18n.apply(host.lang)
	# Lines already on screen were written in the old language; the next move writes new ones.
	host.note = ""
	host.last_hint_why = ""
	var gone: Array[Node] = []
	for c in host.get_children():
		if c.name != &"FeedbackAudio" and c != host.thinker:
			gone.append(c)
	# The kit binds viewport signals to controls (safe area); drop those of freed controls.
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
	host.build_page()
	Display.apply(host)
	host._layout()
	host.sheets.open_menu(false)  # back in the menu, so that the player sees the change
	relayout_soon(host)


## Containers sort on the next frame; the page is laid out again then, once.
static func relayout_soon(host) -> void:
	if host.layout_due or not host.is_inside_tree():
		return
	host.layout_due = true
	await host.get_tree().process_frame
	if is_instance_valid(host):
		host.layout_due = false
		if host.is_inside_tree():
			host._layout()
