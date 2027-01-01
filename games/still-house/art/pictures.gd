extends SceneTree
## Paints the icon with the game's own floor, screen and wind (scripts/art.gd): icon.png, and the two layers of
## the Android icon, icon_bg.png and icon_fg.png. Run windowed from the repo root:
##   Godot --path games/still-house --script res://art/pictures.gd
const Art = preload("res://scripts/art.gd")
const Palette = preload("res://scripts/palette.gd")
const SIDE := 1024


class Picture extends Control:
	var ground := true
	var things := true
	var k := 1.0  # the Android foreground keeps to the middle two thirds
	func _draw() -> void:
		var pal := Palette.DAY
		if ground:
			# Two rooms: boards along in one, across in the other, and the wall between them.
			draw_rect(Rect2(0, 0, SIDE, SIDE * 0.5), pal["floor"])
			draw_rect(Rect2(0, SIDE * 0.5, SIDE, SIDE * 0.5), pal["floor2"])
			for i in range(1, 8):
				draw_line(Vector2(i * 128.0, 0), Vector2(i * 128.0, SIDE * 0.5), Color(0, 0, 0, 0.10), 5.0)
			for i in range(1, 4):
				draw_line(Vector2(0, SIDE * 0.5 + i * 128.0), Vector2(SIDE, SIDE * 0.5 + i * 128.0), Color(0, 0, 0, 0.10), 5.0)
			draw_line(Vector2(0, SIDE * 0.5), Vector2(SIDE, SIDE * 0.5), pal["wall"], 30.0)
		if not things:
			return
		var c := Vector2(SIDE, SIDE) / 2.0
		# The wind comes in from the left and curls up against the screen.
		_wind(c + Vector2(-500, -150) * k, 330.0 * k, 34.0 * k, 0.4)
		_wind(c + Vector2(-440, 120) * k, 250.0 * k, 26.0 * k, 2.6)
		var s := 470.0 * k
		var box := Rect2(c + Vector2(-s * 0.18, -s * 0.5), Vector2(s, s))
		draw_rect(Rect2(box.position + Vector2(16, 24) * k, box.size), Color(0, 0, 0, 0.30))
		draw_rect(box, pal["screen"])
		for f in [1.0 / 3.0, 2.0 / 3.0]:
			draw_line(box.position + Vector2(s * f, 0), box.position + Vector2(s * f, s), Color(pal["lattice"], 0.8), 18.0 * k)
			draw_line(box.position + Vector2(0, s * f), box.position + Vector2(s, s * f), Color(pal["lattice"], 0.8), 18.0 * k)
		draw_rect(box.grow(-13.0 * k), pal["lattice"], false, 26.0 * k)
		draw_rect(box, Art.EDGE, false, 9.0 * k)

	## A smooth streak of wind, `length` long from `a`, that ends in a curl.
	func _wind(a: Vector2, length: float, wide: float, phase: float) -> void:
		var pal := Palette.DAY
		var pts := PackedVector2Array()
		for i in 61:
			var f := i / 60.0
			pts.append(a + Vector2(length * f, sin(f * 5.2 - phase) * wide * 1.3 * minf(1.0, f * 4.0)))
		var end := pts[pts.size() - 1]
		var r := wide * 2.1
		for i in range(1, 41):
			var ang := i / 40.0 * PI * 1.65
			var shrink := 1.0 - 0.35 * i / 40.0
			pts.append(end + Vector2(sin(ang) * r * shrink, (1.0 - cos(ang)) * r * shrink))
		draw_polyline(pts, pal["wind_edge"], wide + 16.0 * k, true)
		draw_polyline(pts, pal["wind"], wide, true)
		for p in [pts[0], pts[pts.size() - 1]]:
			draw_circle(p, (wide + 16.0 * k) / 2.0, pal["wind_edge"], true, -1.0, true)
			draw_circle(p, wide / 2.0, pal["wind"], true, -1.0, true)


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
		pic.things = job[2]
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
