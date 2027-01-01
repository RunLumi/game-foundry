extends RefCounted
## The "?" page. One large piece of land teaches the rules: five milestones under it, and the land and the one
## sentence change with the milestone that is pressed. Below it the key of the map, as signs only: the sign that is
## pressed is named. Last, why the last hint named its stretch. So no more than two rules or signs are ever in
## words at once. No paragraph is longer than 25 words.

const FieldMap = preload("res://scripts/field_map.gd")
const GuideArt = preload("res://scripts/guide_art.gd")
const Rules = preload("res://scripts/rules.gd")
const Clerk = preload("res://scripts/clerk.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Layout = preload("res://scripts/layout.gd")
const I18n = preload("res://scripts/i18n.gd")

## The land of the drawings: three by three, four fields, and its one road round the outside.
const LAND := {"w": 3, "h": 3, "f": "aaabbcddd", "n": [3, 1, -1, -1], "road": "110011101101", "t": 0}
## Two by two, for the key: one field, or two side by side.
const ONE := {"w": 2, "h": 2, "f": "aaaa", "n": [-1], "road": "1111", "t": 0}
const TWO := {"w": 2, "h": 2, "f": "abab", "n": [2, -1], "road": "1111", "t": 0}

const STEPS := [
	["drag", "Drag from square to square to lay the road. Drag back along a stretch, or tap it between two squares, to lift it."],
	["ring", "The road is one ring through the middles of squares. It never forks and never crosses itself."],
	["once", "The road goes into every field once and comes out of it once."],
	["stone", "A milestone says how many squares of its field the road passes through. No milestone: any number, but at least one."],
	["facing", "Two squares that face each other across a hedge are never both left empty."],
]
const KEY := [
	["post", "A post: the middle of a square. The road runs from post to post."],
	["hedge", "A hedge: the border between two fields. Every crop has its own pattern."],
	["gate", "A gate is a place where the road can cross a hedge."],
	["lane", "The road you have laid."],
	["number", "A milestone: the road passes through this many squares of the field."],
	["tick", "A dark milestone with a tick: the field has its number."],
	["dashed", "A broken line or a broken ring: a rule is broken there. The line under the map says which."],
	["gem", "Diamonds on the road: this ring closed too early."],
	["band", "A band round two squares: the stretch the hint means."],
	["chosen", "A ring round a post: the square you chose. Tap a square beside it."],
	["fingerpost", "Hint: first it shows a stretch and says why. Asked again, it lays the stretch for you."],
	["back", "One step back."],
	["bare", "The map with no road. Undo brings the road back."],
	["place", "The name of the map opens the parish map. You can begin anywhere."],
	["plot", "On the parish map, a tick marks a finished road."],
	["cart", "A finished road: the cart drives once round it."],
	["bar", "Fields called at: %d of %d."],
]
const WHY := [
	"The hint names only a stretch that the four rules leave no way round. It reasons from the stretches of yours that are right.",
	"Sometimes it must suppose the road without a stretch and follow that to a dead end. Then it says so.",
	"If your road is one its reasoning cannot go on from, it still names a right stretch, and says only that the road runs there.",
]
const WHY_NONE := "Ask for a hint, and its reason is written here."
const WHERE := "Between row %d, column %d and row %d, column %d."
const NOTES := [
	"Every map has exactly one road, and it can be reasoned out.",
	"Nothing is refused and there is no clock. A map stays as you leave it.",
]

const ACROSS := 4  # signs in a row of the key
const PICTURE := 232.0

var pages = null
var _stage: Control  # where the land of the steps stands
var _said := {}  # "step" and "key": the label with the sentence of the pressed one


func _init(p) -> void:
	pages = p


func open() -> void:
	var host = pages.host
	var v: VBoxContainer = pages.page("HelpPage", "How to play", host.help_btn)
	pages.help_root = v
	_stage = CenterContainer.new()
	_stage.name = "Stage"
	v.add_child(_stage)
	var stones := HBoxContainer.new()
	stones.name = "Steps"
	stones.add_theme_constant_override("separation", 6)
	v.add_child(stones)
	for k in STEPS.size():
		var b: Button = Layout.button(host, str(k + 1), "", 52)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_mark(b, "help_step", STEPS[k][0], "%d. %s" % [k + 1, I18n.t(STEPS[k][1])])
		b.pressed.connect(_show.bind("step", k))
		stones.add_child(b)
	_said["step"] = _sentence(v, "StepLine", STEPS)
	pages.heading(v, "Key")
	_said["key"] = _sentence(v, "KeyLine", KEY)
	var grid := GridContainer.new()
	grid.name = "Legend"
	grid.columns = ACROSS
	for side in ["h_separation", "v_separation"]:
		grid.add_theme_constant_override(side, 8)
	v.add_child(grid)
	for k in KEY.size():
		var b: Button = Layout.button(host, "", "", 64)
		b.custom_minimum_size = Vector2(64, 76)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_mark(b, "help_key", KEY[k][0], line_of(KEY[k]))
		var art := picture(KEY[k][0], pages.pal, host.f_ui_bold)
		art.name = "Art_" + KEY[k][0]
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
		b.add_child(art)
		b.pressed.connect(_show.bind("key", k))
		grid.add_child(b)
	_show("step", 0)
	_show("key", 0)
	pages.heading(v, "Why this stretch?").name = "WhyHeading"
	if not host.last_hint.is_empty() and not host.done:
		pages.text(v, where(host.board, host.last_hint) + " " + Clerk.reason(host.last_hint)).name = "WhyNow"
	else:
		pages.text(v, I18n.t(WHY_NONE)).name = "WhyNone"
	for line in WHY:
		pages.text(v, I18n.t(line)).add_to_group("help_why")
	for note in NOTES:
		pages.text(v, I18n.t(note), 18)
	var close: Button = pages.button(v, I18n.t("Close"), pages.close_and_return, true)
	close.name = "CloseBelow"
	pages.focus_later(host.page_layer.find_child("CloseButton", true, false), true)


## Where the hint's stretch lies, in words.
static func where(b, h: Dictionary) -> String:
	var e := int(h.get("edge", 0))
	var a: int = b.ends[e].x
	var c: int = b.ends[e].y
	return I18n.t(WHERE) % [a / b.w + 1, a % b.w + 1, c / b.w + 1, c % b.w + 1]


## The sentence of a row in the language that is set. The bar is shown with two of four fields called at.
static func line_of(row: Array) -> String:
	return I18n.t(row[1]) % [2, 4] if row[0] == "bar" else I18n.t(row[1])


func _mark(b: Button, group: String, kind: String, spoken: String) -> void:
	b.name = ("Step_" if group == "help_step" else "Key_") + kind
	b.accessibility_name = spoken
	b.set_meta("kind", kind)
	b.add_to_group(group)


## The label for the sentence. It always has the room of the longest one, so nothing under it jumps.
func _sentence(v: Control, node_name: String, rows: Array) -> Label:
	var l: Label = pages.text(v, "")
	l.name = node_name
	l.accessibility_live = AccessibilityServer.LIVE_POLITE
	var at_width := [0.0]
	var size_it := func() -> void:
		if absf(at_width[0] - l.size.x) < 0.5:
			return
		at_width[0] = l.size.x
		var shown := l.text
		var most := 0.0
		for row in rows:  # the label itself knows best how it breaks its lines
			l.text = line_of(row)
			most = maxf(most, l.get_minimum_size().y)
		l.text = shown
		l.custom_minimum_size.y = most
	l.resized.connect(size_it)
	return l


## Presses milestone or sign `k`: its sentence, its picture, and the pressed look.
func _show(what: String, k: int) -> void:
	var rows: Array = STEPS if what == "step" else KEY
	_said[what].text = line_of(rows[k])
	for b in pages.host.get_tree().get_nodes_in_group("help_" + what):
		if b.is_queued_for_deletion() or not pages.help_root.is_ancestor_of(b):
			continue
		var on: bool = b.get_meta("kind") == rows[k][0]
		b.set_meta("on", on)
		if what == "step":
			Layout.dress(pages.host, b, on, 20, 4)
		else:
			for st in ["normal", "hover", "pressed"]:
				b.add_theme_stylebox_override(st, Look.box(pages.pal["panel"], 0, pages.pal["ink"] if on else pages.pal["guide"], 4 if on else 1))
			b.add_theme_stylebox_override("focus", Look.focus_ring(pages.pal["ink"], 0))
	if what == "step":
		for old in _stage.get_children():
			_stage.remove_child(old)
			old.queue_free()
		var land := picture(rows[k][0], pages.pal, pages.host.f_ui_bold)
		land.name = "Art_" + rows[k][0]
		land.custom_minimum_size = Vector2(PICTURE, PICTURE)
		_stage.add_child(land)


## The drawing for a step or a key row: a piece of land in the state the row talks about, or a sign.
static func picture(kind: String, pal: Dictionary, font: Font) -> Control:
	if kind in ["back", "fingerpost", "bare", "place", "plot", "cart", "bar"]:
		var art := GuideArt.new()
		art.kind = kind
		art.pal = pal
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return art
	var land: Dictionary = LAND if kind in ["drag", "ring", "once", "stone", "facing"] else ONE if kind in ["post", "lane", "band", "chosen", "gem"] else TWO
	var b = Rules.read(land)
	var m := FieldMap.new()
	m.plain = true
	m.edge = 2.0
	m.pal = pal
	m.font = font
	var crops := PackedInt32Array([1, 0, 3, 4])
	crops.resize(b.number.size())
	var road: Array = []
	road.resize(b.ne)
	road.fill(false)
	match kind:
		"drag":
			m.coach = 4
		"ring":
			_lay(b, road, [])
		"once":
			_lay(b, road, [])
			m.outline_field = 0
		"stone":
			_lay(b, road, [[0, 1], [1, 2]])
		"facing":
			_lay(b, road, [[0, 1], [1, 4], [4, 3], [3, 0]])
			m.trouble = [{"kind": "facing", "squares": [5, 8]}]
		"lane":
			_lay(b, road, [[0, 1], [1, 3]])
		"gate":
			_lay(b, road, [[0, 1]])
		"tick":
			_lay(b, road, [[0, 2]])
		"dashed":
			m.trouble = [{"kind": "gates", "squares": [0]}]
		"gem":
			_lay(b, road, [])
			m.trouble = [{"kind": "ring", "squares": [0, 1, 2, 3]}]
		"band":
			m.pointing = 0
		"chosen":
			m.selected = 0
	m.open(b, crops, road)
	m.refresh()
	return m


## Lays the stretches between the given pairs of squares; with no pairs, the whole road of the land.
static func _lay(b, road: Array, pairs: Array) -> void:
	if pairs.is_empty():
		for e in b.ne:
			road[e] = b.answer[e] == Rules.ON
	for pair in pairs:
		road[b.between(pair[0], pair[1])] = true
