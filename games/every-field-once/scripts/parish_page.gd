extends RefCounted
## The parish map: six strips of land, one for each parish, each with its thirty plots. A plot is its field
## map drawn small, with the road as it stands; a tick beside its number marks a finished road. Any plot can
## be opened at any time.

const Parish = preload("res://scripts/parish.gd")
const Save = preload("res://scripts/save.gd")
const Clerk = preload("res://scripts/clerk.gd")
const PlotThumb = preload("res://scripts/plot_thumb.gd")
const Layout = preload("res://scripts/layout.gd")
const Look = preload("res://scripts/kit/skin.gd")
const I18n = preload("res://scripts/i18n.gd")

var pages = null


func _init(p) -> void:
	pages = p


func open() -> void:
	var host = pages.host
	var v: VBoxContainer = pages.page("ParishPage", "All field maps", host.place_btn)
	pages.text(v, I18n.t("Every map is open. A tick marks a finished road."), 16).name = "ParishKey"
	var current: Button = null
	for p in Parish.PARISHES.size():
		var finished := 0
		for k in Parish.EACH:
			if host.data["done"].has(str(p * Parish.EACH + k)):
				finished += 1
		var strip := PanelContainer.new()
		strip.name = "Strip_%d" % p
		strip.add_theme_stylebox_override("panel", Look.box(pages.pal["strip"], 10, pages.pal["guide"], 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(8, 8, 8, 10)))
		v.add_child(strip)
		var inside := VBoxContainer.new()
		inside.add_theme_constant_override("separation", 8)
		strip.add_child(inside)
		var first = Parish.board(p * Parish.EACH)
		var head: Label = pages.heading(inside, Parish.PARISHES[p])
		head.text = "%s · %d × %d · %d / %d" % [I18n.t(Parish.PARISHES[p]), first.w, first.h, finished, Parish.EACH]
		head.name = "Parish_%d" % p
		var row: HFlowContainer = pages.flow(inside)
		row.add_theme_constant_override("h_separation", 5)
		row.add_theme_constant_override("v_separation", 6)
		for k in Parish.EACH:
			var i := p * Parish.EACH + k
			var b := PlotThumb.new()
			b.name = "Plot_%d" % i
			b.board = Parish.board(i)
			b.crops = Parish.crops(i)
			b.road = host.road if i == host.index and host.laid() > 0 else Save.road(host.data["roads"].get(str(i)), i)
			b.finished = not b.road.is_empty() and b.board.is_done(b.road)
			b.here = i == host.index
			b.number = k + 1
			b.pal = pages.pal
			b.font = host.f_ui_bold
			b.number_px = Layout.shown(16)
			b.custom_minimum_size = Vector2(56, 58 + Layout.shown(16))
			b.accessibility_name = "%s, %s" % [Clerk.place(i).replace(" · ", " "), Clerk.standing(b.finished, not b.road.is_empty())]
			var plain := Look.box(pages.pal["panel"], 6, pages.pal["guide"], 1)
			for st in ["normal", "hover", "pressed", "disabled"]:
				b.add_theme_stylebox_override(st, plain)
			b.add_theme_stylebox_override("focus", Look.focus_ring(pages.pal["ink"], 6))
			b.pressed.connect(func() -> void:
				pages.close()
				host.open_map(i)
				host.place_btn.grab_focus(not host.using_keys))
			row.add_child(b)
			if b.here:
				current = b
	pages.focus_later(current)
