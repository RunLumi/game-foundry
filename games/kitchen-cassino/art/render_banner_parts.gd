extends SceneTree
## Renders the game's own cards and peg as large transparent PNGs, for the store banners.
## godot --path . --script res://art/render_banner_parts.gd -- <out dir>

const CardArt = preload("res://scripts/card_art.gd")
const Peg = preload("res://scripts/peg.gd")

const CARDS := {"8s": 46, "5d": 17, "3c": 2, "10d": 22, "2s": 40, "jh": 36, "qs": 50, "kd": 25, "ac": 0, "9h": 34}
const BASE := Vector2i(100, 140)
const SCALE := 8


func _initialize() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	for name in CARDS:
		await _shot(out + "/card-%s.png" % name, BASE, func(ci: CanvasItem) -> void:
			CardArt.draw_face(ci, Rect2(Vector2.ZERO, Vector2(BASE)), CARDS[name], false, 0.0))
	await _shot(out + "/peg.png", Vector2i(40, 100), func(ci: CanvasItem) -> void:
		Peg.draw(ci, Rect2(0, 0, 40, 100), true, 0, false))
	quit()


func _shot(path: String, base: Vector2i, paint: Callable) -> void:
	var view := SubViewport.new()
	view.transparent_bg = true
	view.size = base * SCALE
	view.size_2d_override = base
	view.size_2d_override_stretch = true
	view.msaa_2d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var node := Node2D.new()
	node.draw.connect(func() -> void: paint.call(node))
	view.add_child(node)
	root.add_child(view)
	for i in 4:
		await process_frame
	view.get_texture().get_image().save_png(path)
	view.queue_free()
