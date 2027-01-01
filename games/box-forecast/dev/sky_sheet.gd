extends SceneTree
## Looks at the sky: six forecasts by day and night on one sheet. Windowed: --script res://dev/sky_sheet.gd -- out.png
func _initialize() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(1120, 1145)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	for i in 12:
		var r := ColorRect.new()
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/sky.gdshader")
		r.size = Vector2(550, 180)
		r.position = Vector2(5 + (i % 2) * 560, 5 + (i / 2) * 190)
		m.set_shader_parameter("storm", [0.0, 0.2, 0.4, 0.6, 0.8, 1.0][i / 2])
		m.set_shader_parameter("night", float(i % 2))
		m.set_shader_parameter("area", Vector2(360, 118))
		m.set_shader_parameter("clock", 3.0)
		r.material = m
		vp.add_child(r)
	for _i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	quit()
