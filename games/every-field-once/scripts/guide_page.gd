extends RefCounted
## The "?" page: how to lay the road and the four rules, each with a small piece of land drawn by field_map.gd
## itself; a key for every mark the map can show; and why the last hint named its stretch. One tap closes it and
## gives focus back to the "?" button. No paragraph is longer than 25 words.

const FieldMap = preload("res://scripts/field_map.gd")
const GuideArt = preload("res://scripts/guide_art.gd")
const Rules = preload("res://scripts/rules.gd")
const Clerk = preload("res://scripts/clerk.gd")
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

var pages = null


func _init(p) -> void:
	pages = p


func open() -> void:
	var host = pages.host
	var v: VBoxContainer = pages.page("HelpPage", "How to play", host.help_btn)
	pages.help_root = v
	for step in STEPS:
		_row(v, "help_step", step[0], Vector2(104, 104), I18n.t(step[1]))
	pages.heading(v, "Key")
	for row in KEY:
		_row(v, "help_key", row[0], Vector2(64, 64), I18n.t(row[1]))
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


func _row(parent: Control, group: String, kind: String, dims: Vector2, line: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.add_to_group(group)
	row.set_meta("kind", kind)
	parent.add_child(row)
	var a := picture(kind, pages.pal, pages.host.f_ui_bold)
	a.name = "Art_" + kind
	a.custom_minimum_size = dims
	a.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(a)
	var l: Label = pages.text(row, line)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL


## The drawing for a step or a key row: a piece of land in the state the row talks about, or a sign.
static func picture(kind: String, pal: Dictionary, font: Font) -> Control:
	if kind in ["back", "fingerpost", "bare", "place", "plot", "cart"]:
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
