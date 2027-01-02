extends SceneTree
## Paints the icon with the game's own midnight colours (scripts/palette.gd) and its window, curtains and flower
## pot as scripts/house_view.gd draws them: icon.png, and the three layers of the Android icon: icon_bg.png,
## icon_fg.png and icon_mono.png (themed icons; without it a phone shows the robot of the engine).
## Launchers show only the middle two thirds of a layer, often as a circle, so the gable is drawn smaller there.
## Run windowed from the repo root ("-- layers" leaves icon.png alone):
##   Godot --path games/goodnight-row --script res://art/pictures.gd -- layers
const Palette = preload("res://scripts/palette.gd")
const SIDE := 1024
const LAYER_PX := 432
const REACH := 390.0  # how far the gable goes on outside the picture, for the smaller drawing
const GABLE := 0.68  # its size in the Android background


class Picture extends Control:
	var ground := true
	var things := true
	var mono := false  # white shapes on black; black becomes clear
	var house := 1.0  # the size of sky and gable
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
		if mono:
			draw_rect(Rect2(0, 0, SIDE, SIDE), Color.BLACK)
			_window_shape(Vector2(SIDE * 0.5, SIDE * 0.5), 470.0 * k)
			return
		if ground:
			draw_rect(Rect2(0, 0, SIDE, SIDE), pal["sky_top"])
			draw_set_transform(Vector2(SIDE, SIDE) * 0.5 * (1.0 - house), 0.0, Vector2(house, house))
			# the night sky, then the gable of one house with its bricks
			for i in 64:
				var f := i / 63.0
				draw_rect(Rect2(-REACH, f * eave, SIDE + REACH * 2.0, eave / 63.0 + 1.0), (pal["sky_top"] as Color).lerp(pal["sky_low"], f))
			for s: Vector2 in [Vector2(70, 60), Vector2(190, 150), Vector2(60, 230), Vector2(330, 40), Vector2(700, 50), Vector2(965, 250), Vector2(770, 150)]:
				draw_circle(s, 6.0, pal["star"], true, -1.0, true)
			var end := peak.y + (eave - peak.y) * (SIDE * 0.5 + REACH) / (SIDE * 0.5 + 90.0)
			var wall := PackedVector2Array([peak, Vector2(SIDE + REACH, end), Vector2(SIDE + REACH, SIDE + REACH), Vector2(-REACH, SIDE + REACH), Vector2(-REACH, end)])
			draw_colored_polygon(wall, pal["wall"])
			_bricks(peak, eave)
			# the roof: two dark boards along the gable
			for side: float in [-1.0, 1.0]:
				var low := Vector2(SIDE * 0.5 + side * (SIDE * 0.5 + REACH), end)
				var up: Vector2 = (peak - low).normalized().orthogonal() * side * 58.0
				draw_colored_polygon(PackedVector2Array([peak + Vector2(0, -8), low, low + up, peak + up + Vector2(0, -8)]), pal["roof"], PackedVector2Array(), null)
			if house == 1.0:
				_moon(Vector2(880, 108), 78.0)  # a round mask would cut it, so the layer does without
			draw_set_transform(Vector2.ZERO)
			if not things:
				_glow(Vector2(SIDE * 0.5, SIDE * 0.5 + 92.0 * k), 470.0 * k)  # the light falls on the wall, not on the splash screen
		if not things:
			return
		_window(Vector2(SIDE * 0.5, SIDE * 0.5 + 92.0 * k), 470.0 * k)

	func _bricks(peak: Vector2, eave: float) -> void:
		var line: Color = (Palette.DUSK["wall_line"] as Color)
		line.a = 0.6
		var row := 0
		var y := 120.0
		while y < SIDE + REACH:
			# how far the wall reaches at this height, under the gable
			var half: float = minf(900.0, (y - peak.y) / (eave - peak.y) * (SIDE * 0.5 + 90.0) - 70.0)
			if half > 40.0:
				draw_line(Vector2(SIDE * 0.5 - half, y), Vector2(SIDE * 0.5 + half, y), line, 6.0)
				var x := -40.0 - 128.0 * 3.0 + (64.0 if row % 2 == 0 else 0.0)
				while x < SIDE + REACH:
					if absf(x - SIDE * 0.5) < half:
						draw_line(Vector2(x, y), Vector2(x, y + 58.0), line, 6.0)
					x += 128.0
			y += 58.0
			row += 1

	func _glow(c: Vector2, wide: float) -> void:
		var cell := wide / 0.7
		var f := Rect2(c.x - wide * 0.5, c.y - wide * 0.56, wide, wide * 1.12)
		var g: Color = Palette.DUSK["glow"]
		# many thin layers, each a little smaller: the light falls off smoothly, with no band to see
		g.a = 0.008
		for i in 64:
			var out := cell * 0.24 * (1.0 - i / 64.0)
			_rr(f.grow(out), g, cell * 0.07 + out)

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
		if ground:
			_glow(c, wide)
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

	## The same window for themed icons: one colour, so what was colour is now shape and gap.
	func _window_shape(c: Vector2, wide: float) -> void:
		var cell := wide / 0.7
		var f := Rect2(c.x - wide * 0.5, c.y - wide * 0.62, wide, wide * 1.12)
		_rr(f, Color.WHITE, cell * 0.07)
		var pane := f.grow(-cell * 0.06)
		_rr(pane, Color.BLACK, cell * 0.03)
		var bar := cell * 0.05
		draw_rect(Rect2(pane.get_center().x - bar * 0.5, pane.position.y, bar, pane.size.y), Color.WHITE)
		draw_rect(Rect2(pane.position.x, pane.get_center().y - bar * 0.5, pane.size.x, bar), Color.WHITE)
		draw_rect(Rect2(f.position.x - cell * 0.08, f.end.y + cell * 0.03, f.size.x + cell * 0.16, cell * 0.08), Color.WHITE)
		var foot := Vector2(f.position.x + f.size.x * 0.33, f.end.y - cell * 0.06)
		var u := cell * 0.115
		draw_colored_polygon(PackedVector2Array([foot + Vector2(-u * 1.5, -u * 1.8), foot + Vector2(u * 1.5, -u * 1.8), foot + Vector2(u * 1.45, 0), foot + Vector2(-u * 1.15, 0)]), Color.BLACK)
		var blooms: Array[Vector2] = [Vector2(-u * 0.95, -u * 2.35), Vector2(u * 0.95, -u * 2.35), Vector2(0, -u * 3.15)]
		for b in blooms:
			draw_circle(foot + b, u * 0.98, Color.BLACK, true, -1.0, true)
		for b in blooms:
			draw_circle(foot + b, u * 0.68, Color.WHITE, true, -1.0, true)
			draw_circle(foot + b, u * 0.22, Color.BLACK, true, -1.0, true)
		draw_colored_polygon(PackedVector2Array([foot + Vector2(-u * 1.15, -u * 1.5), foot + Vector2(u * 1.15, -u * 1.5), foot + Vector2(u * 0.8, -u * 0.2), foot + Vector2(-u * 0.8, -u * 0.2)]), Color.WHITE)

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
	# name, ground, things, size of the window, size of the gable
	for job in [["icon.png", true, true, 1.0, 1.0], ["icon_bg.png", true, false, 0.62, GABLE], ["icon_fg.png", false, true, 0.62, 1.0], ["icon_mono.png", false, false, 0.7, 1.0]]:
		if job[0] == "icon.png" and "layers" in OS.get_cmdline_user_args():
			continue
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
		pic.house = job[4]
		pic.mono = not job[1] and not job[2]
		pic.size = Vector2(SIDE, SIDE)
		vp.add_child(pic)
		for _k in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		var px := SIDE if job[0] == "icon.png" else LAYER_PX
		img.resize(px, px, Image.INTERPOLATE_LANCZOS)  # drawn at twice the size: smooth edges without MSAA
		if job[1]:
			img.convert(Image.FORMAT_RGB8)
		if pic.mono:
			img.convert(Image.FORMAT_RGBA8)
			for y in px:
				for x in px:
					img.set_pixel(x, y, Color(1, 1, 1, img.get_pixel(x, y).r))
		img.save_png("res://" + job[0])
		vp.queue_free()
	quit()
