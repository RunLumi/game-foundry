extends RefCounted
## Card travel: a card that has just appeared arrives from where it came (160 ms), or fades in
## with Reduce motion. Only the drawn offset moves; layout and touch areas stay where they are.
const Pal = preload("res://scripts/palette.gd")


static func arrive(node: Control, from_centre: Vector2, still: bool, delay: float = 0.0) -> void:
	if DisplayServer.get_name() == "headless" or not node.is_inside_tree():
		return
	var old: Variant = node.get_meta(&"_fly") if node.has_meta(&"_fly") else null
	if old is Tween and (old as Tween).is_valid():
		(old as Tween).kill()
	var tw := node.create_tween()
	node.set_meta(&"_fly", tw)
	node.offset_transform_enabled = true
	if still:
		node.offset_transform_position = Vector2.ZERO
		node.modulate.a = 0.0
		tw.tween_property(node, "modulate:a", 1.0, Pal.TRAVEL_MS / 1000.0).set_delay(delay)
		return
	node.modulate.a = 1.0
	node.offset_transform_position = from_centre - node.get_global_rect().get_center()
	tw.tween_property(node, "offset_transform_position", Vector2.ZERO, Pal.TRAVEL_MS / 1000.0) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_delay(delay)


static func settle(node: Control) -> void:
	var old: Variant = node.get_meta(&"_fly") if node.has_meta(&"_fly") else null
	if old is Tween and (old as Tween).is_valid():
		(old as Tween).kill()
	node.offset_transform_position = Vector2.ZERO
	node.modulate.a = 1.0
