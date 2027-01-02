extends SceneTree
## Dev tool: every face and the back on one sheet, to look at the drawing.
##   Godot --path games/night-train-durak --script res://tools/card_sheet.gd -- <out.png> [card width] [four 0|1] [hc 0|1]
const Cards = preload("res://scripts/cards.gd")
const Display = preload("res://scripts/kit/display.gd")


class Sheet extends Control:
	var w := 90.0
	var four := false
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#E9DFC8"))
		var h := w * 1.4
		for card in 36:
			var at := Vector2(12 + (card % 9) * (w + 10), 12 + (card / 9) * (h + 10))
			Cards.face(self, Rect2(at, Vector2(w, h)), card, four)
		Cards.back(self, Rect2(Vector2(12, 12 + 4 * (h + 10)), Vector2(w, h)))
		Cards.place(self, Rect2(Vector2(22 + w, 12 + 4 * (h + 10)), Vector2(w, h)), Color("#1E2430"))
		for i in 6:
			Cards.face(self, Rect2(Vector2(40 + 2 * w + i * 44, 12 + 4 * (h + 10)), Vector2(36, 50)), 5 + i * 6, four)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var w := 90.0 if a.size() < 2 else float(a[1])
	Display.high_contrast = a.size() > 3 and a[3] == "1"
	var k := 2
	var vp := SubViewport.new()
	var canvas := Vector2i(int(24 + 9 * (w + 10)), int(24 + 5 * (w * 1.4 + 10)))
	vp.size = canvas * k
	vp.size_2d_override = canvas
	vp.size_2d_override_stretch = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var sheet := Sheet.new()
	sheet.w = w
	sheet.four = a.size() > 2 and a[2] == "1"
	sheet.size = Vector2(canvas)
	vp.add_child(sheet)
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(a[0])
	quit()
