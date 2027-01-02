extends SceneTree
## Screenshots of named states. Run WINDOWED, with a throw-away save folder:
##   APPDATA=<tmp> Godot --path games/cluster-clear --script res://tools/qa_shot.gd -- <folder> <modes> [h] [w] [scale]
## <modes> is a comma list of "launch" (a fresh first start) and states of main.qa_mode.
## [h] and [w] are the phone's size in points (896 x 414 by default); the canvas is sized as the
## game's canvas_items/expand stretch would size it. With [scale] the PNG keeps w*scale x h*scale.
## QLANG=<locale> shows the states in that language; QLARGE=1 and QCONTRAST=1 turn those on.
## The file of a state is <folder>/<mode>.png.

const BASE := Vector2(375, 600)
const Display = preload("res://scripts/kit/display.gd")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var folder: String = a[0]
	var modes := String(a[1]).split(",", false)
	var h := 896 if a.size() < 3 else int(a[2])
	var w := 414 if a.size() < 4 else int(a[3])
	var k := 1 if a.size() < 5 else int(a[4])
	var zoom := minf(w / BASE.x, h / BASE.y)
	var canvas := Vector2(w, h) / zoom
	for mode in modes:
		for f in ["user://cluster_clear.json", "user://feedback.json", "user://display.json", "user://foundry_review_gate.json"]:
			if FileAccess.file_exists(f):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
		Display.large_text = OS.get_environment("QLARGE") != ""
		Display.high_contrast = OS.get_environment("QCONTRAST") != ""
		var vp := SubViewport.new()
		vp.size = Vector2i(w * k, h * k)
		vp.size_2d_override = Vector2i(canvas.round())
		vp.size_2d_override_stretch = true
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		vp.msaa_2d = Viewport.MSAA_4X
		root.add_child(vp)
		var app: Node = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
		vp.add_child(app)
		for i in 4:
			await process_frame
		var lang := OS.get_environment("QLANG")
		if lang != "":
			app.set_language(lang)
			for i in 4:
				await process_frame
		if mode != "launch":
			app.qa_mode(mode)
		for i in 6:
			await process_frame
		await create_timer(0.5).timeout
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		img.save_png(folder.path_join(mode + ".png"))
		print("shot ", mode)
		vp.queue_free()
		await process_frame
	quit()
