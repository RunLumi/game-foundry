extends PanelContainer
## One side above the board: its token, its name and a pip for each token, filled when that
## token is home. A heavy border and a small pointer mark whose turn it is.

const Board = preload("res://scripts/board.gd")
const Look = preload("res://scripts/kit/skin.gd")
const R = preload("res://scripts/rules.gd")

var host = null
var side := 0
var name_label: Label
var art: Control


class Art:
	extends Control
	var side := 0
	var host = null

	func _draw() -> void:
		var pal: Dictionary = host.pal
		var st: Dictionary = host.st
		var r := minf(size.y / 2.0 - 2.0, 13.0)
		var rtl := is_layout_rtl()
		var x := size.x - r - 1.0 if rtl else r + 1.0
		Board.paint_token(self, Vector2(x, size.y / 2.0), r, side, pal)
		# Pips: one per token; filled when it is home.
		var n: int = st["n"]
		var home := R.home_count(st, side)
		var step := minf(11.0, (size.x - 2.0 * r - 8.0) / n)
		for i in n:
			var px_ := 2.0 * r + 9.0 + i * step
			var c := Vector2(size.x - px_ if rtl else px_, size.y / 2.0)
			if i < home:
				draw_circle(c, 4.0, pal["ink"], true, -1.0, true)
			else:
				draw_arc(c, 3.5, 0.0, TAU, 16, pal["soft"], 1.5, true)


func setup(h, which: int) -> void:
	host = h
	side = which
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", -2)
	add_child(col)
	var a := Art.new()
	a.side = side
	a.host = host
	a.custom_minimum_size = Vector2(0, 28)
	a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(a)
	art = a
	name_label = Look.label(col, "", host.f_ui_bold, 16, host.pal["ink"], HORIZONTAL_ALIGNMENT_LEFT, false)
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED


func refresh() -> void:
	var st: Dictionary = host.st
	var active: bool = st["turn"] == side and not R.is_over(st)
	var pal: Dictionary = host.pal
	# The width is kept in the padding, so a turn change never moves the text.
	var w := 3 if active else 1
	var pad := 7.0 - w
	add_theme_stylebox_override("panel", Look.box(pal["panel"], 10, pal["ink"] if active else pal["guide"], w,
		Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(pad, pad - 2.0, pad, pad - 3.0)))
	name_label.text = host.side_name(side)
	art.queue_redraw()
	accessibility_name = "%s. %s%s" % [name_label.text, tr("%d of %d home.") % [R.home_count(st, side), st["n"]],
		(" " + tr("To play.")) if active else ""]
