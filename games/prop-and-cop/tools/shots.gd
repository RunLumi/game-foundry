extends SceneTree
## Many states in one picture each, in one run (tools/qa_shot.gd at the top of the repo takes one at a time).
## Usage, in a window: Godot --path games/prop-and-cop --script res://tools/shots.gd -- <folder> <width> <height> <mode> ...
## A mode is what scripts/qa_stage.gd knows, with "lang=de" in front for a language: "lang=de+night+mid".


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var size_ := Vector2i(a[1].to_int(), a[2].to_int())
	var vp := SubViewport.new()
	vp.size = size_ * 2
	vp.size_2d_override = size_
	vp.size_2d_override_stretch = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var app: Node = load("res://scenes/main.tscn").instantiate()
	vp.add_child(app)
	app.instant = true
	for _k in 4:
		await process_frame
	for i in range(3, a.size()):
		app.data["look"] = "day"
		app.data["lang"] = ""
		app.data["four_colors"] = false
		preload("res://scripts/kit/display.gd").set_large_text(false)
		var mode := a[i]
		if mode.begins_with("lang="):
			app.data["lang"] = mode.get_slice("+", 0).trim_prefix("lang=")
			mode = mode.substr(mode.find("+") + 1)
		app.rebuild()
		app.qa_mode(mode)
		for _k in 6:
			await process_frame
		for side in ["left", "top", "right", "bottom"]:
			app.scroll.set("offset_" + side, 0.0)  # the desktop's own safe area
		for _k in 6:
			await process_frame
		RenderingServer.force_draw()
		var img := vp.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		img.save_png("%s/%02d-%s.png" % [a[0], i - 2, a[i].replace("+", "-").replace("=", "-")])
	quit()
