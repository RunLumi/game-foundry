extends RefCounted
## The page's button styles.

const Look = preload("res://scripts/kit/skin.gd")


## An outlined button for the header and the action row.
static func ghost(host, text: String, a11y: String, w: float) -> Button:
	var on_felt: Color = host.ON_FELT
	var b := Button.new()
	b.text = text
	b.accessibility_name = a11y
	b.custom_minimum_size = Vector2(w, 48)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Look.dress(b, {"normal": Look.box(Color(0, 0, 0, 0), 24, on_felt.darkened(0.25), 2),
		"hover": Look.box(host.SLOT, 24, on_felt, 2), "pressed": Look.box(host.AMBER, 24, host.AMBER_EDGE, 2),
		"disabled": Look.box(Color(0, 0, 0, 0), 24, on_felt.darkened(0.6), 2),
		"focus": Look.focus_ring(host.AMBER, 24), "ink": on_felt, "ink_disabled": on_felt.darkened(0.45)}, host.f_ui_bold, 18)
	return b


## Next deal leads, unless Go back is on the table: then that is the button to notice.
static func dress_key(host, b: Button, leads: bool) -> void:
	var amber: Color = host.AMBER
	Look.dress(b, {"normal": Look.key(amber, 14, host.AMBER_EDGE, 4), "hover": Look.key(amber.lightened(0.08), 14, host.AMBER_EDGE, 4),
		"pressed": Look.box(amber, 14, host.AMBER_EDGE, 1), "focus": Look.focus_ring(host.ON_FELT, 14), "ink": host.INK} if leads else {
		"normal": Look.box(host.SLOT, 14, host.SLOT_EDGE, 2), "hover": Look.box(host.SLOT.lightened(0.06), 14, host.ON_FELT, 2),
		"pressed": Look.box(host.FELT_DEEP, 14, host.SLOT_EDGE, 2), "focus": Look.focus_ring(amber, 14), "ink": host.ON_FELT}, host.f_ui_bold, 18)


## Drops the viewport signals the kit bound to controls that are about to go.
static func unhook(resized: Signal, gone: Array[Node]) -> void:
	for conn in resized.get_connections():
		var cb: Callable = conn["callable"]
		for arg in cb.get_bound_arguments():
			if arg is Node and gone.any(func(n: Node) -> bool: return n == arg or n.is_ancestor_of(arg)):
				resized.disconnect(cb)
				break
