extends RefCounted
## The shelf: every picture as a box, at one of three sizes. A finished box carries a mark for each size.
## With "title only" the lid of an unfinished picture is plain wood.

const Cut = preload("res://scripts/cut.gd")
const Gallery = preload("res://scripts/gallery.gd")
const I18n = preload("res://scripts/i18n.gd")
const Box = preload("res://scripts/box.gd")

var sheets = null


func _init(s) -> void:
	sheets = s


func open(size_name: String, refocus: String) -> void:
	var host = sheets.host
	var v: VBoxContainer = sheets._sheet("ShelfSheet", host.shelf_btn)
	sheets.heading(v, "Shelf", 24)
	sheets.heading(v, "Pieces")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	for s in Cut.ORDER:
		var b: Button = sheets.button(row, str(Cut.count(s)), func() -> void: sheets.open_shelf(s, "size_" + s), false, s == size_name)
		b.name = "size_" + s
		b.accessibility_name = I18n.t("%d pieces") % Cut.count(s) if s != size_name else I18n.t("%s, selected") % (I18n.t("%d pieces") % Cut.count(s))
	var grid: GridContainer = sheets.pairs(v)
	for i in Gallery.count():
		grid.add_child(_box(i, size_name))
	var close: Button = sheets.button(v, I18n.t("Close"), sheets.close_and_return, true)
	close.name = "CloseButton"
	var target := v.find_child(refocus if refocus != "" else "box_%d" % host.index(), true, false) as Button
	sheets.focus_later(target if target != null else close, refocus != "")


func _box(i: int, size_name: String) -> Button:
	var host = sheets.host
	var b := Box.new()
	b.name = "box_%d" % i
	b.pal = sheets.pal
	b.font = host.f_ui_bold
	b.title = I18n.t(Gallery.PICTURES[i]["title"])
	b.here = i == host.index()
	b.marks = Cut.ORDER.map(func(s: String) -> bool: return host.times_done(i, s) > 0)
	var open: Dictionary = (host.data["open"] as Dictionary).get(host.key(i, size_name), {})
	b.part = float((open["set"] as Array).size()) / Cut.count(size_name) if not open.is_empty() else 0.0
	if host.data["lid"] or b.marks.has(true):
		b.tex = Gallery.thumb(i)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.accessibility_name = b.title if not b.marks.has(true) else I18n.t("%s, finished") % b.title
	b.pressed.connect(func() -> void:
		sheets.close_and_return()
		host.open_picture(i, size_name))
	return b
