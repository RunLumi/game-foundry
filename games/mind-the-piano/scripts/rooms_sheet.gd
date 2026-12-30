extends RefCounted
## The list of rooms is the sheet music: six pieces, ten phrases each. A cleared room shows its bar,
## printed; the others show empty lines. A piece can be played as far as it is printed.

const R = preload("res://scripts/rules.gd")
const Stave = preload("res://scripts/stave.gd")
const Words = preload("res://scripts/words.gd")
const Look = preload("res://scripts/kit/skin.gd")
const I18n = preload("res://scripts/i18n.gd")

var sheets = null


func _init(s) -> void:
	sheets = s


func open() -> void:
	var host = sheets.host
	var v: VBoxContainer = sheets._sheet("RoomsSheet", host.menu_btn)
	sheets.heading(v, "Rooms", 26)
	sheets.text(v, I18n.t("Six pieces of music, ten rooms each. Every room you clear prints a bar. Choose any."), 16)
	var focus: Button = null
	for ch in Words.TITLES.size():
		var first := _piece(v, ch)
		if ch == int(host.room["ch"]):
			focus = first
	var close: Button = sheets.button(v, I18n.t("Close"), func() -> void:
		host.hush()
		sheets.open_menu("RoomsButton"), true)
	close.name = "CloseButton"
	sheets.focus_later(focus)


## One piece of music; returns the button of its first room.
func _piece(v: Control, ch: int) -> Button:
	var host = sheets.host
	sheets.heading(v, Words.TITLES[ch], 24)
	Look.label(v, Words.COMPOSERS[ch], host.f_ui, 16, sheets.pal["soft"])
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	v.add_child(grid)
	var first: Button = null
	for k in R.PER_CHAPTER:
		var b := _bar(grid, ch, k)
		if first == null:
			first = b
	var done: int = host.done_in(ch)
	if done > 0:
		var words := I18n.t("Play the whole piece") if done == R.PER_CHAPTER else I18n.t("Play what is printed")
		sheets.button(v, words, func() -> void: host.play_piece(ch)).name = "Play_%d" % ch
	return first


func _bar(grid: Control, ch: int, k: int) -> Button:
	var host = sheets.host
	var i := ch * R.PER_CHAPTER + k
	var done: bool = host.is_done(i)
	var b: Button = sheets.button(grid, "", func() -> void:
		sheets.close_sheets()
		host.hush()
		if i != int(host.room["i"]) or host.cleared():
			host.open_room(i)
		else:
			host.render()
		host.menu_btn.grab_focus(true), false, false, false)
	b.name = "Room%d" % i
	b.custom_minimum_size = Vector2(120, 84)
	b.clip_contents = true
	b.accessibility_name = I18n.t("Room %d, cleared") % (k + 1) if done else I18n.t("Room %d") % (k + 1)
	var s := Stave.new()
	s.pal = sheets.pal
	s.clef = false
	s.music_font = host.f_music
	s.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	s.offset_left = 5
	s.offset_right = -5
	s.offset_top = 5
	s.offset_bottom = -27
	s.show_phrase(ch, k, Stave.ALL if done else 0.0)
	b.add_child(s)
	var n := Look.label(b, str(k + 1), host.f_num, 18, sheets.pal["ink"], HORIZONTAL_ALIGNMENT_CENTER, false)
	n.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	n.offset_top = -27
	n.offset_bottom = -1
	n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return b
