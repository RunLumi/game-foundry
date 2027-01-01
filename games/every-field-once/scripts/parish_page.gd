extends RefCounted
## All field maps: six parishes, one under the other, each a stretch of country with its own landmark and a lane
## that winds past its thirty plots (parish_lane.gd). Finishing a map lays the piece of lane that leads to it.
## Any plot can be opened at any time.

const Parish = preload("res://scripts/parish.gd")
const Save = preload("res://scripts/save.gd")
const Clerk = preload("res://scripts/clerk.gd")
const PlotThumb = preload("res://scripts/plot_thumb.gd")
const ParishLane = preload("res://scripts/parish_lane.gd")
const Landmark = preload("res://scripts/landmark.gd")
const Layout = preload("res://scripts/layout.gd")
const Look = preload("res://scripts/kit/skin.gd")
const I18n = preload("res://scripts/i18n.gd")

var pages = null


func _init(p) -> void:
	pages = p


func open() -> void:
	var v: VBoxContainer = pages.page("ParishPage", "All field maps", pages.host.place_btn)
	v.add_theme_constant_override("separation", 0)
	pages.text(v, I18n.t("Every map is open. A tick marks a finished road."), 16).name = "ParishKey"
	var current: Button = null
	for p in Parish.PARISHES.size():
		var here := _parish(v, p)
		current = here if here != null else current
	pages.focus_later(current)


## One parish; gives back the plot of the open map when it is here.
func _parish(v: Control, p: int) -> Button:
	var host = pages.host
	var lane := ParishLane.new()
	lane.name = "Strip_%d" % p
	lane.pal = pages.pal
	lane.plot_high = 62.0 + Layout.shown(16) * 1.5
	lane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var current: Button = null
	for k in Parish.EACH:
		var b := _plot(p * Parish.EACH + k)
		lane.add_child(b)
		lane.finished.append(b.finished)
		if b.here:
			current = b
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	var sign_ := Landmark.new()
	sign_.parish = p
	sign_.pal = pages.pal
	sign_.custom_minimum_size = Vector2(60, 60)
	sign_.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(sign_)
	var first = Parish.board(p * Parish.EACH)
	var head: Label = pages.heading(row, Parish.PARISHES[p])
	head.text = "%s · %d\u00a0×\u00a0%d · %d\u00a0/\u00a0%d" % [I18n.t(Parish.PARISHES[p]), first.w, first.h, lane.finished.count(true), Parish.EACH]
	head.name = "Parish_%d" % p
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.add_child(lane)
	lane.arrange()
	return current


func _plot(i: int) -> Button:
	var host = pages.host
	var b := PlotThumb.new()
	b.name = "Plot_%d" % i
	b.board = Parish.board(i)
	b.crops = Parish.crops(i)
	b.road = host.road if i == host.index and host.laid() > 0 else Save.road(host.data["roads"].get(str(i)), i)
	b.finished = not b.road.is_empty() and b.board.is_done(b.road)
	b.here = i == host.index
	b.number = Parish.number(i)
	b.pal = pages.pal
	b.font = host.f_ui_bold
	b.number_px = Layout.shown(16)
	b.accessibility_name = "%s, %s" % [Clerk.place(i).replace(" · ", " "), Clerk.standing(b.finished, not b.road.is_empty())]
	for st in ["normal", "disabled"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	for st in ["hover", "pressed"]:
		b.add_theme_stylebox_override(st, Look.box(pages.pal["panel"], 6, pages.pal["ink"], 1))
	b.add_theme_stylebox_override("focus", Look.focus_ring(pages.pal["ink"], 6))
	b.pressed.connect(func() -> void:
		pages.close()
		host.open_map(i)
		host.place_btn.grab_focus(not host.using_keys))
	return b
