extends SceneTree
## Paints the icon with the game's own midnight colours (scripts/palette.gd) and its window, curtains and flower
## pot as scripts/house_view.gd draws them: icon.png, and the two layers of the Android icon, icon_bg.png and
## icon_fg.png. Run windowed from the repo root:
##   Godot --path games/goodnight-row --script res://art/pictures.gd
const Palette = preload("res://scripts/palette.gd")
const SIDE := 1024


class Picture extends Control:
	var ground := true
	var things := true
	var k := 1.0  # the Android foreground keeps to the middle two thirds
	var _box := StyleBoxFlat.new()

	func _rr(r: Rect2, fill: Color, radius: float) -> void:
		_box.bg_color = fill
		_box.set_corner_radius_all(int(radius))
		_box.anti_aliasing = true
		draw_style_box(_box, r)

	func _draw() -> void:
		var pal := Palette.DUSK
		var peak := Vector2(SIDE * 0.5, 36.0)
		var eave := 330.0
		if ground:
			# the night sky, then the gable of one house with its bricks
			for i in 64:
				var f := i / 63.0
				draw_rect(Rect2(0, f * eave, SIDE, eave / 63.0 + 1.0), (pal["sky_top"] as Color).lerp(pal["sky_low"], f))
			for s: Vector2 in [Vector2(70, 60), Vector2(190, 150), Vector2(60, 230), Vector2(330, 40), Vector2(700, 50), Vector2(965, 250), Vector2(770, 150)]:
				draw_circle(s, 6.0, pal["star"], true, -1.0, true)
			var wall := PackedVector2Array([peak, Vector2(SIDE + 90.0, eave), Vector2(SIDE + 90.0, SIDE), Vector2(-90.0, SIDE), Vector2(-90.0, eave)])
			draw_colored_polygon(wall, pal["wall"])
			_bricks(peak, eave)
			# the roof: two dark boards along the gable
			for side: float in [-1.0, 1.0]:
				var low := Vector2(SIDE * 0.5 + side * (SIDE * 0.5 + 90.0), eave)
				var up: Vector2 = (peak - low).normalized().orthogonal() * side * 58.0
				draw_colored_polygon(PackedVector2Array([peak + Vector2(0, -8), low, low + up, peak + up + Vector2(0, -8)]), pal["roof"], PackedVector2Array(), null)
			_moon(Vector2(880, 108), 78.0)
		if not things:
			return
		_window(Vector2(SIDE * 0.5, SIDE * 0.5 + 92.0 * k), 470.0 * k)

	func _bricks(peak: Vector2, eave: float) -> void:
		var line: Color = (Palette.DUSK["wall_line"] as Color)
		line.a = 0.6
		var row := 0
		var y := 120.0
		while y < SIDE:
			# how far the wall reaches at this height, under the gable
			var half: float = float(SIDE) if y >= eave else (y - peak.y) / (eave - peak.y) * (SIDE * 0.5 + 90.0) - 70.0
			if half > 40.0:
				draw_line(Vector2(maxf(0.0, SIDE * 0.5 - half), y), Vector2(minf(SIDE, SIDE * 0.5 + half), y), line, 6.0)
				var x := -40.0 + (64.0 if row % 2 == 0 else 0.0)
				while x < SIDE:
					if absf(x - SIDE * 0.5) < half:
						draw_line(Vector2(x, y), Vector2(x, y + 58.0), line, 6.0)
					x += 128.0
			y += 58.0
			row += 1

	func _moon(c: Vector2, r: float) -> void:
		var pal := Palette.DUSK
		draw_circle(c, r, pal["moon"], true, -1.0, true)
		# the bite out of it is the sky again, line by line, so that no disc shows against the gradient
		var bite := c + Vector2(r * 0.46, -r * 0.28)
		var br := r * 0.84
		var y := maxf(0.0, bite.y - br)
		while y < bite.y + br:
			var half := sqrt(maxf(0.0, br * br - (y + 0.5 - bite.y) * (y + 0.5 - bite.y)))
			draw_rect(Rect2(bite.x - half, y, half * 2.0, 1.0), (pal["sky_top"] as Color).lerp(pal["sky_low"], clampf(y / 330.0, 0.0, 1.0)))
			y += 1.0

	## One lit window as the game draws it: glow, frame, pane, curtains, the cross bar, the sill and a pot.
	func _window(c: Vector2, wide: float) -> void:
		var pal := Palette.DUSK
		var cell := wide / 0.7
		var f := Rect2(c.x - wide * 0.5, c.y - wide * 0.56, wide, wide * 1.12)
		var g: Color = pal["glow"]
		# many thin layers, each a little smaller: the light falls off smoothly, with no band to see
		g.a = 0.008
		for i in 64:
			var out := cell * 0.24 * (1.0 - i / 64.0)
			_rr(f.grow(out), g, cell * 0.07 + out)
		_rr(f, pal["frame"], cell * 0.07)
		var pane := f.grow(-cell * 0.05)
		_rr(pane, pal["lit"], cell * 0.035)
		draw_colored_polygon(PackedVector2Array([pane.position, pane.position + Vector2(pane.size.x * 0.43, 0), pane.position + Vector2(pane.size.x * 0.1, pane.size.y * 0.5), pane.position + Vector2(0, pane.size.y * 0.7)]), pal["curtain"])
		draw_colored_polygon(PackedVector2Array([Vector2(pane.end.x, pane.position.y), Vector2(pane.end.x - pane.size.x * 0.43, pane.position.y), Vector2(pane.end.x - pane.size.x * 0.1, pane.position.y + pane.size.y * 0.5), Vector2(pane.end.x, pane.position.y + pane.size.y * 0.7)]), pal["curtain"])
		var bar := cell * 0.026
		draw_rect(Rect2(pane.get_center().x - bar * 0.5, pane.position.y, bar, pane.size.y), pal["frame"])
		draw_rect(Rect2(pane.position.x, pane.get_center().y - bar * 0.5, pane.size.x, bar), pal["frame"])
		var sill := Rect2(f.position.x - cell * 0.06, f.end.y - 2.0, f.size.x + cell * 0.12, cell * 0.075)
		draw_rect(Rect2(sill.position + Vector2(0, sill.size.y), Vector2(sill.size.x, cell * 0.02)), pal["frame"])
		draw_rect(sill, Palette.DAY["sill"])
		_pot(Vector2(f.position.x + f.size.x * 0.29, sill.position.y), cell * 0.105)

	func _pot(foot: Vector2, u: float) -> void:
		var pal := Palette.DUSK
		var blooms: Array[Vector2] = [Vector2(-u * 0.95, -u * 2.35), Vector2(u * 0.95, -u * 2.35), Vector2(0, -u * 3.15)]
		for b in blooms:
			draw_circle(foot + b, u * 0.74, pal["frame"], true, -1.0, true)
		for b in blooms:
			draw_circle(foot + b, u * 0.56, pal["bloom"], true, -1.0, true)
		for b in blooms:
			draw_circle(foot + b, u * 0.17, pal["lit"], true, -1.0, true)
		draw_colored_polygon(PackedVector2Array([foot + Vector2(-u * 1.3, -u * 1.8), foot + Vector2(u * 1.3, -u * 1.8), foot + Vector2(u * 0.9, 0), foot + Vector2(-u * 0.9, 0)]), pal["frame"])
		draw_colored_polygon(PackedVector2Array([foot + Vector2(-u * 1.08, -u * 1.62), foot + Vector2(u * 1.08, -u * 1.62), foot + Vector2(u * 0.74, -u * 0.16), foot + Vector2(-u * 0.74, -u * 0.16)]), pal["pot"])


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for job in [["icon.png", true, true, 1.0], ["icon_bg.png", true, false, 1.0], ["icon_fg.png", false, true, 0.62]]:
		var vp := SubViewport.new()
		vp.size = Vector2i(SIDE * 2, SIDE * 2)
		vp.size_2d_override = Vector2i(SIDE, SIDE)
		vp.size_2d_override_stretch = true
		vp.transparent_bg = not job[1]
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(vp)
		var pic := Picture.new()
		pic.ground = job[1]
		pic.things = job[2]
		pic.k = job[3]
		pic.size = Vector2(SIDE, SIDE)
		vp.add_child(pic)
		for _k in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		img.resize(SIDE, SIDE, Image.INTERPOLATE_LANCZOS)  # drawn at twice the size: smooth edges without MSAA
		if job[1]:
			img.convert(Image.FORMAT_RGB8)
		img.save_png("res://" + job[0])
		vp.queue_free()
	quit()
