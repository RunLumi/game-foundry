extends SceneTree
## Google Play header, 1024 x 500, drawn with the game's own cards, fonts and colours: your hand,
## the computer's hand turned over, and the two arrows that change them.
## Run WINDOWED from the repository root:
##   Godot --path games/gin-rummy-table --script res://tools/make_header.gd -- <out.png>
const Main = preload("res://scripts/main.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Card = preload("res://scripts/card.gd")
const Marks = preload("res://scripts/marks.gd")
const Mark = preload("res://scripts/meld_mark.gd")
const QA = preload("res://scripts/qa_hooks.gd")
const K := 2
var vp: SubViewport
var look := {"paper": Main.CREAM, "ink": Main.INK, "red": Main.CARD_RED, "back": Main.CARD_BACK, "back_ink": Color("#E8D2A0"),
	"edge": Color(0, 0, 0, 0.3), "select": Main.BRASS, "radius": 9, "font": load("res://fonts/IBMPlexSerif-Bold.ttf")}


func _initialize() -> void:
	call_deferred("_run")


func _fan(parent: Control, codes: String, at: Vector2, w: float, step: float, tilt: float) -> void:
	var cards := QA.hand(codes)
	for i in cards.size():
		var f := Card.new()
		f.show_card(cards[i], look)
		f.custom_minimum_size = Vector2(w, w * 1.4)
		f.size = f.custom_minimum_size
		var t := i - (cards.size() - 1) / 2.0
		f.pivot_offset = Vector2(w / 2.0, w * 1.4)
		f.position = at + Vector2(t * step, absf(t) * absf(t) * 3.0)
		f.rotation_degrees = t * tilt
		parent.add_child(f)


func _run() -> void:
	vp = SubViewport.new()
	vp.size = Vector2i(1024, 500) * K
	vp.size_2d_override = Vector2i(1024, 500)
	vp.size_2d_override_stretch = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var page := Control.new()
	page.size = Vector2(1024, 500)
	vp.add_child(page)
	var bg := ColorRect.new()
	bg.color = Main.FELT
	bg.size = page.size
	page.add_child(bg)
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel", Look.box(Color(Main.FELT_DEEP, 0.45), 36, Color(Main.BRASS, 0.4), 2))
	panel.position = Vector2(492, 24)
	panel.size = Vector2(508, 452)
	page.add_child(panel)
	_fan(page, "8C 8D 8S QC", Vector2(702, 62), 92, 66, 5.0)
	_fan(page, "5H 6H 7H JD", Vector2(702, 298), 92, 66, 5.0)
	var swap := Marks.Icon.new("swap", Main.BRASS)
	page.add_child(swap)
	swap.set_anchors_preset(Control.PRESET_TOP_LEFT)
	swap.size = Vector2(40, 40)
	swap.pivot_offset = Vector2(20, 20)
	swap.scale = Vector2(2, 2)
	swap.rotation_degrees = 90
	swap.position = Vector2(727, 232)
	var name_font: Font = load("res://fonts/IBMPlexSerif-Bold.ttf")
	for line in [["Gin Rummy", 150.0], ["Table", 226.0]]:
		var l := Look.label(page, line[0], name_font, 70, Main.ON_FELT, HORIZONTAL_ALIGNMENT_LEFT, false)
		l.position = Vector2(44, line[1] - 60)
	var bar := Panel.new()
	bar.add_theme_stylebox_override("panel", Look.box(Main.BRASS, 3))
	bar.position = Vector2(48, 284)
	bar.size = Vector2(72, 6)
	page.add_child(bar)
	var tag := Look.label(page, "Was it the cards?\nPlay the other hand.", load("res://fonts/AtkinsonHyperlegible-Bold.ttf"), 30, Main.ON_FELT, HORIZONTAL_ALIGNMENT_LEFT, false)
	tag.position = Vector2(46, 304)
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.resize(1024, 500, Image.INTERPOLATE_LANCZOS)
	img.save_png(OS.get_cmdline_user_args()[0])
	quit()
