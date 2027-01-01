extends SceneTree
## Paints the icon with the game's own land: five fields from the air, their hedges, and the pale lane looping
## through them, all drawn by scripts/field_map.gd in the day colours of scripts/palette.gd. No letters, no
## numbers. Writes icon.png and the two layers of the Android icon, icon_bg.png (the land) and icon_fg.png (the
## lane alone, kept to the middle). Run windowed from the repo root:
##   Godot --path games/every-field-once --script res://art/pictures.gd
const Palette = preload("res://scripts/palette.gd")
const Rules = preload("res://scripts/rules.gd")
const FieldMap = preload("res://scripts/field_map.gd")
const Look = preload("res://scripts/kit/skin.gd")
const SIDE := 1024
## Five by five squares, of which the icon shows the middle; five fields, none with a milestone.
const LAND := {"w": 5, "h": 5, "f": "aaabbaacbbdcccbddeeeddeee", "n": [-1, -1, -1, -1, -1], "road": "0000000000000000000000000000000000000000", "t": 0}
const LOOP := [6, 7, 8, 13, 18, 17, 16, 11, 6]
const CROPS := [1, 3, 0, 2, 4]


func _initialize() -> void:
	_run.call_deferred()


func _picture(layers: int, k: float) -> Control:
	var b = Rules.read(LAND)
	var road: Array = []
	road.resize(b.ne)
	road.fill(false)
	for i in LOOP.size() - 1:
		road[b.between(LOOP[i], LOOP[i + 1])] = true
	var m := FieldMap.new()
	m.plain = true
	m.edge = -170.0
	m.most_cell = 400.0
	m.layers = layers
	m.posts = false
	m.pal = Palette.DAY
	m.font = Look.font("res://fonts/SofiaSans-Variable.ttf", 750)
	m.size = Vector2(SIDE, SIDE)
	m.pivot_offset = Vector2(SIDE, SIDE) * 0.5
	m.scale = Vector2(k, k)
	m.open(b, PackedInt32Array(CROPS), road)
	m.refresh()
	return m


func _run() -> void:
	for job in [["icon.png", 3, 1.0, false], ["icon_bg.png", 1, 1.0, false], ["icon_fg.png", 2, 0.62, true]]:
		var vp := SubViewport.new()
		vp.size = Vector2i(SIDE * 2, SIDE * 2)
		vp.size_2d_override = Vector2i(SIDE, SIDE)
		vp.size_2d_override_stretch = true
		vp.transparent_bg = job[3]
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(vp)
		vp.add_child(_picture(job[1], job[2]))
		for _k in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		img.resize(SIDE, SIDE, Image.INTERPOLATE_LANCZOS)  # drawn at twice the size: smooth edges without MSAA
		if not job[3]:
			img.convert(Image.FORMAT_RGB8)
		img.save_png("res://" + job[0])
		vp.queue_free()
	quit()
