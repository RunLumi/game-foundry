extends SceneTree
## Pictures of several states in one run, windowed: Godot --path games/daily-fill-in --script res://dev/shots.gd --
##   <folder> <width>x<height> <scale> <look> <lang> <large 0|1> <state> [state ...]
var vp: SubViewport


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var size := Vector2i(int(a[1].split("x")[0]), int(a[1].split("x")[1]))
	var k := int(a[2])
	for f in ["user://daily_fill_in_v2.json", "user://feedback.json", "user://display.json"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	var Display := load("res://scripts/kit/display.gd")
	Display.set_large_text(a[5] == "1")
	load("res://scripts/words.gd").region = "en_US"
	vp = SubViewport.new()
	vp.size = size * k
	vp.size_2d_override = size
	vp.size_2d_override_stretch = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var app: Node = load("res://scenes/main.tscn").instantiate()
	vp.add_child(app)
	await process_frame
	app.data["look"] = a[3]
	app.data["lang"] = a[4]
	app.instant = true
	app.rebuild()
	for state in a.slice(6):
		app.sheets.close_sheets()
		app.qa_mode(state)
		for i in 14:
			_no_desktop_insets(app)
			await process_frame
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		img.save_png("%s/%s.png" % [a[0], state])
	quit()


## The Mac's own safe area leaks into the picture; a phone's is added by the store script instead.
func _no_desktop_insets(app: Node) -> void:
	for side in ["left", "top", "right", "bottom"]:
		app.scroll.set("offset_" + side, 0.0)
		app.sheet_layer.set("offset_" + side, 0.0)
