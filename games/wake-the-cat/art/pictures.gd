extends SceneTree
## Paints the pictures outside the game with the game's own paper (scripts/art.gd): the two halves of the icon.
## pictures.py puts them together. Run windowed: HOME=<tmp> Godot --path games/wake-the-cat --script res://art/pictures.gd -- <folder>
const Art = preload("res://scripts/art.gd")
const Palette = preload("res://scripts/palette.gd")
const SIDE := 1024


class Half extends Control:
	var awake := false
	func _draw() -> void:
		var tiles := 4
		var s := SIDE / float(tiles)
		for y in tiles:
			for x in tiles:
				var c := Palette.floor_of(0, (x + y) % 2 == 1, false)
				if awake:
					c = Color("#FFC24A") if (x + y) % 2 == 1 else Color("#FFCF63")
				draw_rect(Rect2(x * s, y * s, s, s), c)
		var lit := 1.0 if awake else 0.0
		var h := Vector2(512, 606)
		draw_colored_polygon(Art.oval(h + Vector2(0, 40), 398, 330), Color(0.06, 0.03, 0.12, 0.30))
		Art.head(self, h, 1830.0, 24.0, Art.dim(Art.GINGER, lit), Art.dim(Art.STRIPE, lit), lit)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	Art.fine = 200
	var folder: String = OS.get_cmdline_user_args()[0]
	for awake in [false, true]:
		var vp := SubViewport.new()
		vp.size = Vector2i(SIDE * 2, SIDE * 2)
		vp.size_2d_override = Vector2i(SIDE, SIDE)
		vp.size_2d_override_stretch = true
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(vp)
		var half := Half.new()
		half.awake = awake
		half.size = Vector2(SIDE, SIDE)
		vp.add_child(half)
		for _k in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png("%s/half-%s.png" % [folder, "awake" if awake else "asleep"])
	quit()
