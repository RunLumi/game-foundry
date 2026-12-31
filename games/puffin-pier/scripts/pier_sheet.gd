extends RefCounted
## The map of the pier: five stretches, each with the bird who plays there and six lamps. A lit lamp is
## a table you have won. Any table can be opened at any time.

const Pier = preload("res://scripts/pier.gd")
const Words = preload("res://scripts/words.gd")
const HelpArt = preload("res://scripts/help_art.gd")
const Look = preload("res://scripts/kit/skin.gd")
const I18n = preload("res://scripts/i18n.gd")

var sheets = null


func _init(s) -> void:
	sheets = s


func open() -> void:
	var host = sheets.host
	var v: VBoxContainer = sheets._sheet("PierSheet", host.pier_btn)
	var lamps := (host.data["won"] as Dictionary).size()
	sheets.heading(v, "The pier", 24)
	sheets.text(v, I18n.t("Lamps lit: %d of %d. Play any table, in any order.") % [lamps, Pier.count()]).name = "LampsLabel"
	var target: Button = null
	for s in Pier.STRETCHES:
		_stretch(v, s)
		for k in Pier.PER_STRETCH:
			var i: int = s * Pier.PER_STRETCH + k
			if i == int(host.data["table"]):
				target = v.find_child("Table_%d" % i, true, false)
	var close: Button = sheets.button(v, I18n.t("Close"), sheets.close_and_return, true)
	close.name = "CloseButton"
	sheets.focus_later(target if target != null else close)


func _stretch(v: Control, s: int) -> void:
	var host = sheets.host
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	var face := HelpArt.new()
	face.kind = "bird%d" % (s + 1)
	face.pal = sheets.pal
	face.custom_minimum_size = Vector2(52, 52)
	row.add_child(face)
	var names := VBoxContainer.new()
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.add_theme_constant_override("separation", 0)
	row.add_child(names)
	sheets.heading(names, Words.TITLES[s], 18)
	sheets.text(names, Words.FOES[s], 16)
	var grid := GridContainer.new()
	grid.columns = Pier.PER_STRETCH
	grid.add_theme_constant_override("h_separation", 5)
	v.add_child(grid)
	for k in Pier.PER_STRETCH:
		var i := s * Pier.PER_STRETCH + k
		var won: bool = host.is_won(i)
		var b := LampButton.new()
		b.name = "Table_%d" % i
		b.text = str(i + 1)
		b.lit = won
		b.pal = sheets.pal
		b.accessibility_name = (I18n.t("Table %d, lamp lit") if won else I18n.t("Table %d, lamp out")) % (i + 1)
		b.custom_minimum_size = Vector2(45, 66)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var here: bool = i == int(host.data["table"])
		var pal: Dictionary = sheets.pal
		var pad := Vector4(2, 30, 2, 2)
		var none := Color(0, 0, 0, 0)
		Look.dress(b, {"normal": Look.box(pal["panel"], 12, pal["leaf"] if here else pal["guide"], 3 if here else 1, none, 0, Vector2.ZERO, pad),
			"hover": Look.box(pal["panel"], 12, pal["ink"], 2, none, 0, Vector2.ZERO, pad),
			"pressed": Look.box(pal["ground"], 12, pal["ink"], 2, none, 0, Vector2.ZERO, pad),
			"focus": Look.focus_ring(pal["ink"], 12), "ink": pal["ink"]}, host.f_ui_bold, 17)
		b.pressed.connect(func() -> void:
			host.motion.press(b)
			sheets.close_and_return()
			host.open_table(i, false))
		grid.add_child(b)


## A numbered button with a lamp above the number: a glowing disc when lit, an empty ring when not.
class LampButton extends Button:
	var lit := false
	var pal: Dictionary = {}

	func _draw() -> void:
		var c := Vector2(size.x / 2.0, 20.0)
		draw_line(Vector2(c.x, 5), Vector2(c.x, 11), pal["soft"], 2.0)
		if lit:
			draw_circle(c, 14.0, Color(pal["lamp_on"], 0.35), true, -1.0, true)
			draw_circle(c, 9.0, pal["lamp_on"], true, -1.0, true)
			draw_circle(c, 9.0, pal["ink"], false, 1.6, true)
		else:
			draw_circle(c, 8.0, pal["soft"], false, 2.0, true)
