extends SceneTree
## Several states of the real game in one run. Windowed:
##   Godot --path games/box-forecast --script res://dev/shots.gd -- <folder> <w> <h> <scale> <mode> [mode ...]
func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var w := int(a[1])
	var h := int(a[2])
	var k := int(a[3])
	for mode in a.slice(4):
		for f in ["user://box_forecast_v2.json", "user://feedback.json", "user://display.json"]:
			if FileAccess.file_exists(f):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
		load("res://scripts/kit/display.gd").clear_saved()
		var vp := SubViewport.new()
		vp.size = Vector2i(w * k, h * k)
		vp.size_2d_override = Vector2i(w, h)
		vp.size_2d_override_stretch = true
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(vp)
		var app: Node = load("res://scenes/main.tscn").instantiate()
		vp.add_child(app)
		app.instant = true
		await process_frame
		if mode.contains("@"):
			app.data["lang"] = mode.get_slice("@", 1)
			app.rebuild()
		app.qa_mode(mode.get_slice("@", 0))
		app.view.still = true
		app.view._clock = 6.0
		app.view._sky.material.set_shader_parameter("clock", 6.0)
		app.view._easel.render_target_update_mode = SubViewport.UPDATE_ONCE
		app.view._front.queue_redraw()
		for _i in 8:
			await process_frame
			for c in ["offset_left", "offset_top", "offset_right", "offset_bottom"]:
				app.scroll.set(c, 0.0)  # a Mac's safe area is not a phone's
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		img.save_png(a[0].path_join(mode.replace("+", "-") + "_%d.png" % h))
		vp.queue_free()
		await process_frame
	quit()
