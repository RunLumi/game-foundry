extends RefCounted
## Parts of the page: the outlined button, the raised key for what to do next, full-screen
## layers, and clearing the page before it is built again in another language.

const Display = preload("res://scripts/kit/display.gd")
const Look = preload("res://scripts/kit/skin.gd")


static func ghost(host, text: String, a11y: String, w: float) -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = a11y
	b.custom_minimum_size = Vector2(w, 48)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var pad := Vector4(8, 6, 8, 6)
	Look.dress(b, {"normal": Look.box(Color(0, 0, 0, 0), 24, host.ON_TABLE.darkened(0.25), 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad),
		"hover": Look.box(host.SLOT, 24, host.ON_TABLE, 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad),
		"pressed": Look.box(host.GOLD, 24, host.GOLD_EDGE, 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad),
		"disabled": Look.box(Color(0, 0, 0, 0), 24, host.ON_TABLE.darkened(0.6), 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad),
		"focus": Look.focus_ring(host.GOLD, 24), "ink": host.ON_TABLE, "ink_disabled": host.ON_TABLE.darkened(0.45)}, host.f_ui_bold, 18)
	return b


static func key(host, text: String, a11y: String, w: float) -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = a11y
	b.custom_minimum_size = Vector2(w, 52)
	var pad := Vector4(8, 6, 8, 6)
	var normal := Look.key(host.GOLD, 14, host.GOLD_EDGE, 4)
	var hover := Look.key(host.GOLD.lightened(0.08), 14, host.GOLD_EDGE, 4)
	for sb in [normal, hover]:
		(sb as StyleBoxFlat).content_margin_left = pad.x
		(sb as StyleBoxFlat).content_margin_right = pad.z
	Look.dress(b, {"normal": normal, "hover": hover, "pressed": Look.box(host.GOLD_EDGE, 14, host.GOLD_EDGE, 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad),
		"disabled": Look.box(host.SLOT, 14, host.SLOT, 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad),
		"focus": Look.focus_ring(host.ON_TABLE, 14), "ink": host.INK, "ink_disabled": host.SLOT_EDGE}, host.f_ui_bold, 18)
	return b


static func layer(host) -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(c)
	return c


static func clear(host) -> void:
	var gone: Array[Node] = []
	for c in host.get_children():
		if c.name != "FeedbackAudio":
			gone.append(c)
	# The kit binds viewport signals to controls (safe area); those connections outlive the
	# controls, so drop the ones bound to anything we are about to free.
	var resized := (host as Node).get_viewport().size_changed
	for conn in resized.get_connections():
		var cb: Callable = conn["callable"]
		for arg in cb.get_bound_arguments():
			if arg is Node and gone.any(func(n: Node) -> bool: return n == arg or n.is_ancestor_of(arg)):
				resized.disconnect(cb)
				break
	for c in gone:
		host.remove_child(c)
		c.queue_free()


## Do the names of the games fit side by side? Long words (Russian, Armenian) get a line each.
static func two_columns(host) -> bool:
	var f: Font = host.f_ui_bold
	var px := 18.0 * (1.25 if Display.large_text else 1.0)
	var room: float = (host.get_viewport_rect().size.x - 20.0 - 40.0 - 24.0 - 8.0) / 2.0 - 26.0
	for m in host.GAMES:
		for word in (host.mode_name(m) + "\u00a0✓").split(" "):
			if f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, ceili(px)).x > room:
				return false
	return true
