extends RefCounted
## The row: every street as one picture of its thirty houses, standing side by side in terraces. Each window is lit
## or dark as the player left it, so the street itself goes to sleep house by house; a moon hangs over a house that
## went to sleep in the fewest presses. Any house can be opened at any time.

const Houses = preload("res://scripts/houses.gd")
const Lights = preload("res://scripts/lights.gd")
const Save = preload("res://scripts/save.gd")
const Words = preload("res://scripts/words.gd")
const HouseThumb = preload("res://scripts/house_thumb.gd")
const Screen = preload("res://scripts/screen.gd")
const Look = preload("res://scripts/kit/skin.gd")
const I18n = preload("res://scripts/i18n.gd")

var pages = null


func _init(p) -> void:
	pages = p


func open() -> void:
	var host = pages.host
	var v: VBoxContainer = pages.page("HousesPage", "All houses", host.sign_btn)
	pages.text(v, I18n.t("Lit: awake. Dark: asleep. A moon: asleep in the fewest presses."), 16).name = "HousesKey"
	var current: Button = null
	var rows: Array[GridContainer] = []
	for s in Houses.STREETS.size():
		var asleep := 0
		var head: Label = pages.heading(v, Houses.STREETS[s])
		head.name = "Street_%d" % s
		var row := GridContainer.new()
		row.columns = across(host.page_layer.size.x)
		row.add_theme_constant_override("h_separation", 0)
		row.add_theme_constant_override("v_separation", 8)
		v.add_child(row)
		rows.append(row)
		for k in Houses.EACH:
			var i := s * Houses.EACH + k
			var b := HouseThumb.new()
			b.name = "House_%d" % i
			b.index = i
			b.mask = str(Houses.all()[i]["mask"])
			var kept := Save.board(host.data["boards"].get(str(i)), i)
			# As it stands now: no saved presses means the house as it first stood, also when it slept before.
			b.lit = Lights.lights(Houses.all()[i]["front"], Houses.all()[i]["start"], kept[0] if not kept.is_empty() else 0)
			if b.lit == 0:
				asleep += 1
				b.how = int(host.data["done"].get(str(i), Save.FEWEST if kept[1] <= int(Houses.all()[i]["par"]) else Save.ALONE))
			b.here = i == host.index
			b.number = k + 1
			b.pal = pages.pal
			b.font = host.f_ui_bold
			b.number_px = Screen.shown(16)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.accessibility_name = "%s, %s" % [Words.place(i).replace(" · ", " "), Words.standing(b.how)]
			var plain := StyleBoxEmpty.new()  # the picture is the button
			for st in ["normal", "hover", "pressed", "disabled"]:
				b.add_theme_stylebox_override(st, plain)
			b.add_theme_stylebox_override("focus", Look.box(Color(0, 0, 0, 0), 2, pages.pal["main"], 5))
			b.pressed.connect(func() -> void:
				pages.close()
				host.open_house(i)
				host.sign_btn.grab_focus(not host.using_keys))
			row.add_child(b)
			if b.here:
				current = b
		head.text = "%s · %d / %d" % [I18n.t(Houses.STREETS[s]), asleep, Houses.EACH]
	var fit := func() -> void:
		for r in rows:
			if is_instance_valid(r):
				_fit(r, host.page_layer.size.x)
	host.page_layer.resized.connect(fit)
	v.tree_exiting.connect(func() -> void:
		if host.page_layer.resized.is_connected(fit):
			host.page_layer.resized.disconnect(fit))
	fit.call()
	pages.focus_later(current)


## Houses side by side: 5 on a phone, 6 where there is room. Thirty fills every terrace.
static func across(wide: float) -> int:
	return 5 if wide < 480.0 else 6


## Every house is as high as its street needs at the width it gets.
func _fit(row: GridContainer, layer_wide: float) -> void:
	row.columns = across(layer_wide)
	var wide := (minf(layer_wide - 28.0, pages.WIDEST) - 12.0) / row.columns
	for b in row.get_children():
		var front: Dictionary = Houses.all()[b.index]["front"]
		b.custom_minimum_size = Vector2(44, HouseThumb.height_for(int(front["w"]), int(front["h"]), wide, b.number_px))
