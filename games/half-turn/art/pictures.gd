extends SceneTree
## Paints the icon with the game's own cork, paper and pin (scripts/art.gd): icon.png, and the two layers of the
## Android icon, icon_bg.png and icon_fg.png. Run windowed from the repo root:
##   Godot --path games/half-turn --script res://art/pictures.gd
const Art = preload("res://scripts/art.gd")
const Palette = preload("res://scripts/palette.gd")
const SIDE := 1024


class Picture extends Control:
	var ground := true
	var paper := true
	var k := 1.0  # the Android foreground keeps to the middle two thirds
	func _draw() -> void:
		var pal := Palette.DAY
		if ground:
			Art.cork(self, Rect2(0, 0, SIDE, SIDE), pal["cork"], pal["grain"], 64)
			draw_rect(Rect2(0, 0, SIDE, 26), Color(0, 0, 0, 0.14))
		if not paper:
			return
		var c := Vector2(SIDE, SIDE) / 2.0
		var s := 206.0 * k
		# The paper at rest, as a faint mark on the cork, and the same paper a little way into its half turn.
		for pass_ in 2:
			draw_set_transform(c + (Vector2(10, 16) * k if pass_ == 0 else Vector2.ZERO), 0.0 if pass_ == 0 else -0.42)
			# An S of six squares, symmetric about the middle: two on top to the right, two in the middle, two below to the left.
			var outline := PackedVector2Array([Vector2(-0.5, -1.5), Vector2(1.5, -1.5), Vector2(1.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 1.5), Vector2(-1.5, 1.5), Vector2(-1.5, 0.5), Vector2(-0.5, 0.5)])
			for i in outline.size():
				outline[i] *= s
			if pass_ == 0:
				draw_colored_polygon(outline, Color(0, 0, 0, 0.22))
			else:
				draw_colored_polygon(outline, pal["papers"][0])
				var closed := outline.duplicate()
				closed.append(outline[0])
				draw_polyline(closed, Art.EDGE, 16.0 * k, true)
				for p in outline:
					draw_circle(p, 8.0 * k, Art.EDGE, true, -1.0, true)
		draw_set_transform(Vector2.ZERO)
		Art.pin(self, c, 84.0 * k, pal["pin"])


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for job in [["icon.png", true, true, 1.0], ["icon_bg.png", true, false, 1.0], ["icon_fg.png", false, true, 0.62]]:
		var vp := SubViewport.new()
		vp.size = Vector2i(SIDE, SIDE)
		vp.transparent_bg = not job[1]
		vp.msaa_2d = Viewport.MSAA_4X
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(vp)
		var pic := Picture.new()
		pic.ground = job[1]
		pic.paper = job[2]
		pic.k = job[3]
		pic.size = Vector2(SIDE, SIDE)
		vp.add_child(pic)
		for _k in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		if job[1]:
			img.convert(Image.FORMAT_RGB8)
		img.save_png("res://" + job[0])
		vp.queue_free()
	quit()
