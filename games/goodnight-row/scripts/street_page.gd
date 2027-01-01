extends RefCounted
## The row: every street with its thirty houses, drawn small. A lit house is still awake, a dark one sleeps,
## and a moon hangs over a house that went to sleep in the fewest presses. Any house can be opened at any time.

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
	for s in Houses.STREETS.size():
		var asleep := 0
		for k in Houses.EACH:
			if host.data["done"].has(str(s * Houses.EACH + k)):
				asleep += 1
		var head: Label = pages.heading(v, Houses.STREETS[s])
		head.text = "%s · %d / %d" % [I18n.t(Houses.STREETS[s]), asleep, Houses.EACH]
		head.name = "Street_%d" % s
		var row: HFlowContainer = pages.flow(v)
		row.add_theme_constant_override("h_separation", 6)
		row.add_theme_constant_override("v_separation", 6)
		for k in Houses.EACH:
			var i := s * Houses.EACH + k
			var b := HouseThumb.new()
			b.name = "House_%d" % i
			b.mask = str(Houses.all()[i]["mask"])
			b.how = int(host.data["done"].get(str(i), 0))
			var kept := Save.board(host.data["boards"].get(str(i)), i)
			if not kept.is_empty() and Lights.lights(Houses.all()[i]["front"], Houses.all()[i]["start"], kept[0]) != 0:
				b.how = 0  # started again and lit: awake, whatever it was before
			b.here = i == host.index
			b.number = k + 1
			b.pal = pages.pal
			b.font = host.f_ui_bold
			b.number_px = Screen.shown(16)
			b.custom_minimum_size = Vector2(58, 64 + Screen.shown(16))
			b.accessibility_name = "%s, %s" % [Words.place(i).replace(" · ", " "), Words.standing(b.how)]
			var plain := Look.box(pages.pal["panel"], 10, pages.pal["guide"], 1)
			for st in ["normal", "hover", "pressed", "disabled"]:
				b.add_theme_stylebox_override(st, plain)
			b.add_theme_stylebox_override("focus", Look.focus_ring(pages.pal["ink"], 10))
			b.pressed.connect(func() -> void:
				pages.close()
				host.open_house(i)
				host.sign_btn.grab_focus(not host.using_keys))
			row.add_child(b)
			if b.here:
				current = b
	pages.focus_later(current)
