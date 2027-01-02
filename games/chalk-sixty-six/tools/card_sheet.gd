extends SceneTree
## Every face of the deck and the back on one sheet, to look at. Run windowed:
##   Godot --path games/chalk-sixty-six --script res://tools/card_sheet.gd -- <out.png> [card width] [four]
const CardView = preload("res://scripts/card.gd")
const Chalk = preload("res://scripts/chalk.gd")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var out: String = a[0] if a.size() > 0 else "user://cards.png"
	var w := float(a[1]) if a.size() > 1 else 84.0
	var four := a.size() > 2 and a[2] == "four"
	var h: float = round(w * 1.4)
	var gap := 10.0
	var k := 2
	var vp := SubViewport.new()
	var canvas := Vector2i(int(5 * (w + gap) + gap + w + gap), int(4 * (h + gap) + gap))
	vp.size = canvas * k
	vp.size_2d_override = canvas
	vp.size_2d_override_stretch = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var bg := ColorRect.new()
	bg.color = Chalk.BEECH
	bg.size = Vector2(canvas)
	vp.add_child(bg)
	for id in 20:
		var c := CardView.new()
		c.setup(id)
		c.four_colour = four
		c.position = Vector2(gap + (id % 5) * (w + gap), gap + (id / 5) * (h + gap))
		c.size = Vector2(w, h)
		vp.add_child(c)
	var back := CardView.new()
	back.setup(0, false)
	back.position = Vector2(gap + 5 * (w + gap), gap)
	back.size = Vector2(w, h)
	vp.add_child(back)
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.save_png(out)
	quit()
