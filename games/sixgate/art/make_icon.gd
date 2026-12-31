extends SceneTree
## Draws the icon and the layout guides for the store art from the game's own painters.
## Run windowed from the repo root (a headless renderer draws nothing):
##   Godot --path games/sixgate --script res://art/make_icon.gd -- <out_dir>
## Writes icon-1024.png (the app icon), guide-header.png (3840x1646) and guide-search.png (1920x1280).
const Board = preload("res://scripts/board.gd")
const Die = preload("res://scripts/die.gd")
const Palette = preload("res://scripts/palette.gd")


class Art:
	extends Control
	var kind := "icon"
	var pal: Dictionary = Palette.DAY

	func _box(r: Rect2, fill: Color, radius: float, edge: Color, w: float) -> void:
		var b := StyleBoxFlat.new()
		b.bg_color = fill
		b.set_corner_radius_all(int(radius))
		b.border_color = edge
		b.set_border_width_all(int(w))
		b.anti_aliasing = true
		draw_style_box(b, r)

	## One yard with its gate open at the bottom right, a strip of path below it, and a
	## pawn stepping out. `u` is one square of the path.
	func _yard(at: Vector2, u: float, side: int, pawn_side: int, with_die: bool) -> void:
		var wall := Rect2(at, Vector2(u * 6.0, u * 6.0))
		_box(wall, pal["side%d" % side], u * 0.8, pal["rim"], u * 0.06)
		var lawn := wall.grow(-u * 0.62)
		_box(lawn, pal["lawn"], u * 0.5, pal["rim"], u * 0.05)
		for c in [Vector2(0.13, 0.13), Vector2(0.87, 0.13), Vector2(0.13, 0.87)]:
			var p: Vector2 = lawn.position + lawn.size * c
			draw_circle(p, u * 0.36, pal["lawn_deep"], true, -1.0, true)
			draw_circle(p - Vector2(u, u) * 0.09, u * 0.17, pal["lawn"].lerp(pal["lawn_deep"], 0.45), true, -1.0, true)
		for c in [Vector2(0.3, 0.3), Vector2(0.7, 0.3), Vector2(0.3, 0.7)]:
			var bed: Vector2 = lawn.position + lawn.size * c
			draw_circle(bed, u * 0.66, pal["tile"], true, -1.0, true)
			draw_arc(bed, u * 0.66, 0.0, TAU, 64, pal["tile_edge"], u * 0.05, true)
		Board.paint_token(self, lawn.position + lawn.size * Vector2(0.3, 0.3), u * 0.5, side, pal)
		Board.paint_token(self, lawn.position + lawn.size * Vector2(0.7, 0.3), u * 0.5, side, pal)
		# The path under the yard.
		for i in range(-1, 8):
			var t := Rect2(at + Vector2(u * i, u * 6.25), Vector2(u, u)).grow(-u * 0.04)
			_box(t, pal["side%d" % side].lerp(pal["tile"], 0.12) if i == 4 else pal["tile"], u * 0.16, pal["tile_edge"], u * 0.04)
			if i == 1:
				Board.paint_star(self, t.get_center(), u * 0.34, pal["star"])
		# The gate: a gap in the bottom wall above the start square, the leaf swung open.
		var hinge := at + Vector2(u * 4.0, u * 6.0)
		var latch := at + Vector2(u * 5.0, u * 6.0)
		draw_colored_polygon(PackedVector2Array([hinge + Vector2(0, u * 0.05), latch + Vector2(0, u * 0.05), latch - Vector2(0, u * 0.7), hinge - Vector2(0, u * 0.7)]), pal["tile"])
		var pivot := hinge - Vector2(0, u * 0.33)
		var tip := pivot + Vector2(u * 0.94, 0).rotated(deg_to_rad(-78.0))
		draw_line(pivot, tip, pal["rim"], u * 0.2, true)
		draw_line(pivot, tip, pal["side%d" % side].lerp(pal["tile"], 0.25), u * 0.1, true)
		for post in [pivot, latch - Vector2(0, u * 0.33)]:
			draw_circle(post, u * 0.18, pal["rim"], true, -1.0, true)
		# The pawn that has just come through, on the start square.
		Board.paint_token(self, at + Vector2(u * 4.5, u * 6.72), u * 0.62, pawn_side, pal)
		if with_die:
			Die.paint(self, Rect2(at + Vector2(u * 6.6, u * 3.7), Vector2(u * 1.7, u * 1.7)), 6, pal["die"], pal["pip"], pal["rim"], u * 0.08)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), pal["court"])
		match kind:
			"icon":
				# Close on the gate: the corner of a yard fills the picture, the pawn sits in the middle.
				var u := size.x / 5.5
				var at := Vector2(size.x * 0.5 - u * 4.5, size.y * 0.6 - u * 6.72)
				_yard(at, u, 1, 0, false)
				Die.paint(self, Rect2(at + Vector2(u * 2.15, u * 7.5), Vector2(u * 1.5, u * 1.5)), 6, pal["die"], pal["pip"], pal["rim"], u * 0.07)
			"header":
				draw_rect(Rect2(Vector2.ZERO, size), pal["ground"])
				var u := 661.0 / 7.6
				_yard(Vector2(1097.0 + 300.0, 493.0 + 20.0), u, 1, 0, true)
			"search":
				draw_rect(Rect2(Vector2.ZERO, size), pal["ground"])
				var u := 515.0 / 7.6
				_yard(Vector2(418.0 + 250.0, 382.0 + 20.0), u, 1, 0, true)


func _initialize() -> void:
	call_deferred("_run")


func _shot(kind: String, w: int, h: int, path: String) -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(w, h)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var a := Art.new()
	a.kind = kind
	a.size = Vector2(w, h)
	vp.add_child(a)
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.save_png(path)
	vp.queue_free()


func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	await _shot("icon", 1024, 1024, out + "/icon-1024.png")
	await _shot("header", 3840, 1646, out + "/guide-header.png")
	await _shot("search", 1920, 1280, out + "/guide-search.png")
	quit()
