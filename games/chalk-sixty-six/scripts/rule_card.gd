extends Control
## The help sheet behind the "?" button: a printed rule card laid on the table. Three drawn
## steps, a key to every mark the table uses, the rules that decide a hand and that the steps
## leave out (each with its mark), how to check a pack, and "Why?" for the last hint. One tap closes it.
const Chalk = preload("res://scripts/chalk.gd")
const Glyph = preload("res://scripts/glyph.gd")
const DeckArt = preload("res://scripts/deck_art.gd")
const I18n = preload("res://scripts/i18n.gd")
const Words = preload("res://scripts/words.gd")
const Reasons = preload("res://scripts/reasons.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")

signal closed

#i18n>
const STEPS := [
	["Beat the card", "You each play one card. The higher card of the suit that was led wins, but any trump beats another suit. Ace 11, ten 10, king 4, queen 3, jack 2."],
	["Draw, until the pack is gone", "The card under the pack shows trumps. While the pack lasts you may play any card, and you both draw. Once it is used up or closed, you must follow suit and beat the card if you can, or else trump."],
	["Reach 66", "King and queen of one suit count 20, in trumps 40: show them when you lead one of the two. The first to 66 wins the hand and takes 1, 2 or 3 off the 7 on the slate. At 0 the Bummerl is won."],
]
## [id, mark, text]: every mark the table can show. The ids are checked against Table marks.
const KEY := [
	["slate", "slate", "The slate: score, house rules, the opened pack, settings."],
	["hint", "hint", "A hint. It marks a move; the reason is at the end of this card."],
	["marriage", "twenty", "Show king and queen. Tap it, then play one of the two."],
	["swap", "swap", "Take the trump card for your jack of trumps."],
	["close", "closed", "Close the talon. You can also drag the trump card onto the pack."],
	["claim", "sixtysix", "Call 66. Only shown when you count your points yourself."],
	["ring", "ring", "A brass ring: the card you lifted, or the card a hint marks."],
	["dim", "dim", "A greyed card may not be played now."],
	["turn", "turn", "A brass dot under a number: that side is to play."],
	["closer", "closer", "A red line under a name: that side closed the talon."],
	["shown", "tag", "A tag by the other cards: what the other side has shown."],
	["seen", "seen", "A face-up card across the table: one you have already seen."],
	["trump", "trump", "A suit on a paper disc between the two numbers: trumps in this hand."],
	["left", "left", "A number on the pack: the cards still to be drawn."],
	["points", "points", "A number on your tricks: your card points so far."],
	["dot", "dot", "A chalk dot on the slate: a lost Bummerl. Two for a Schneider."],
]
## [id, mark, text]: the rules the game enforces that the three steps leave out.
const FINE_TITLE := "Rules that decide a hand"
const FINE := [
	["wait", "twenty", "King and queen count only once you have won a trick. Win one later and they count from then. Win none and they count for nothing."],
	["jack", "swap", "On your lead, before you play, you may swap the jack of trumps for the trump card, as long as the talon is open and a face-down card is left."],
	["close", "closed", "You may close on your lead while two or more cards lie face down. Closing is a promise to reach 66 with the cards in hand. If you do not go out, the other side gets 2 game points, or 3 if it had no trick when you closed."],
	["last", "lasttrick", "If the talon is used up and nobody has gone out, the last trick wins the hand: 1 game point."],
	["points", "gamepoints", "Going out is worth 1 game point, 2 if the other side has fewer than 33 card points, 3 if it has no trick. After a close, its points and tricks count as they stood when the talon was closed."],
	["call", "sixtysix", "With Count my points for me switched off, you go out by calling 66 on your lead. A wrong call gives the other side 2 game points, or 3 if it has no trick. A 66 nobody calls counts for nothing."],
]
const SEAL_TITLE := "Checking the pack"
const SEAL := "Before the first card of a hand you see eight characters: the fingerprint of the shuffled pack. After the hand, Open the pack shows the shuffle number and the twenty cards, and anybody can work both out again. The order: cards 0 to 19 (hearts, diamonds, spades, clubs; jack, queen, king, ten, ace in each), shuffled from place 20 down to place 2, each swap with a place drawn from the top 32 bits of SplitMix64, which starts at the shuffle number and adds 0x9E3779B97F4A7C15 before each draw; a draw too large to be even for all places is thrown away. The fingerprint: the first 8 hex characters of SHA-256 over the shuffle number, a colon, and the twenty card numbers with commas between them."
const WHY_TITLE := "Why that hint?"
const WHY_EMPTY := "Ask for a hint at the table with the candle. Its reason will stand here."
#<i18n

var app: Node
var paper: PanelContainer
var scroll: ScrollContainer
var body: VBoxContainer
var close_btn: Button
var why: Label
var _return_to: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	var shade := Button.new()
	shade.name = "Shade"
	shade.flat = true
	shade.focus_mode = Control.FOCUS_NONE
	shade.accessibility_name = I18n.t("Close")
	shade.add_theme_font_size_override("font_size", 16)
	var dark := StyleBoxFlat.new()
	dark.bg_color = Color(0, 0, 0, 0.5)
	for k in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
		shade.add_theme_stylebox_override(k, dark)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.pressed.connect(close)
	add_child(shade)
	paper = PanelContainer.new()
	paper.name = "RuleCard"
	paper.add_theme_stylebox_override("panel", Chalk.Look.box(Chalk.PAPER, 14, Color("#B9B09A"), 1, Chalk.SHADOW, 10, Vector2(0, 3), Vector4(14, 10, 14, 10)))
	add_child(paper)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	paper.add_child(scroll)
	body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	scroll.add_child(body)
	resized.connect(_fit)
	_fit()


func _fit() -> void:
	var w := minf(size.x - 16.0, 520.0)
	paper.position = Vector2((size.x - w) * 0.5, 28.0)
	paper.size = Vector2(w, size.y - 28.0 - 10.0)


func is_open() -> bool:
	return visible


func open(hint: Dictionary = {}) -> void:
	_return_to = get_viewport().gui_get_focus_owner()
	_write(hint)
	visible = true
	scroll.scroll_vertical = 0
	Feedback.play("page", self)
	Chalk.focus_later(close_btn)


func close() -> void:
	if not visible:
		return
	visible = false
	if is_instance_valid(_return_to) and _return_to.is_inside_tree() and _return_to.is_visible_in_tree():
		_return_to.grab_focus()
	closed.emit()


func _write(hint: Dictionary) -> void:
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	var top := HBoxContainer.new()
	body.add_child(top)
	var title := Chalk.write(top, "How to play", 34, Chalk.PAPER_INK, true)
	title.name = "Title"
	close_btn = Glyph.make("cross", I18n.t("Close"))
	close_btn.name = "CloseButton"
	(close_btn as Control).set("surface", Chalk.PAPER_INK)
	close_btn.pressed.connect(close)
	top.add_child(close_btn)
	for i in STEPS.size():
		var row := HBoxContainer.new()
		row.name = "Step%d" % (i + 1)
		row.add_theme_constant_override("separation", 12)
		body.add_child(row)
		var art := Control.new()
		art.name = "Picture"
		art.custom_minimum_size = Vector2(104, 96)
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art.draw.connect(_draw_step.bind(art, i))
		row.add_child(art)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 2)
		row.add_child(col)
		Chalk.write(col, "%d. %s" % [i + 1, I18n.t(STEPS[i][0])], 24, Chalk.PAPER_INK, true).auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		Chalk.write(col, STEPS[i][1], Chalk.TEXT, Chalk.PAPER_INK)
	Chalk.write(body, "What the marks mean", 26, Chalk.PAPER_INK, true)
	for entry: Array in KEY:
		var row := HBoxContainer.new()
		row.name = "Key_%s" % entry[0]
		row.add_theme_constant_override("separation", 12)
		body.add_child(row)
		var mark := Control.new()
		mark.custom_minimum_size = Vector2(48, 44)
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mark.draw.connect(_draw_mark.bind(mark, str(entry[1])))
		row.add_child(mark)
		Chalk.write(row, entry[2], Chalk.TEXT, Chalk.PAPER_INK).vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var fine_title := Chalk.write(body, FINE_TITLE, 26, Chalk.PAPER_INK, true)
	fine_title.name = "FineTitle"
	for entry: Array in FINE:
		var row := HBoxContainer.new()
		row.name = "Rule_%s" % entry[0]
		row.add_theme_constant_override("separation", 12)
		body.add_child(row)
		var mark := Control.new()
		mark.name = "Picture"
		mark.custom_minimum_size = Vector2(48, 44)
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mark.draw.connect(_draw_mark.bind(mark, str(entry[1])))
		row.add_child(mark)
		Chalk.write(row, entry[2], Chalk.TEXT, Chalk.PAPER_INK).vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var seal_title := Chalk.write(body, SEAL_TITLE, 26, Chalk.PAPER_INK, true)
	seal_title.name = "SealTitle"
	var seal := Chalk.write(body, SEAL, Chalk.TEXT_SMALL, Chalk.PAPER_INK)
	seal.name = "Seal"
	var why_title := Chalk.write(body, WHY_TITLE, 26, Chalk.PAPER_INK, true)
	why_title.name = "WhyTitle"
	var sentence := Reasons.sentence(hint)
	var cards_row := Control.new()
	cards_row.name = "WhyCards"
	var shown: Array = Reasons.cards_of(hint) if sentence != "" else []
	cards_row.custom_minimum_size = Vector2(0, 78 if not shown.is_empty() else 0)
	cards_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cards_row.draw.connect(func() -> void:
		for i in shown.size():
			DeckArt.draw_face(cards_row, Rect2(Vector2(i * 58.0, 2.0), Vector2(52, 73)), int(shown[i]), bool(app.settings["four_colour"])))
	body.add_child(cards_row)
	why = Chalk.write(body, sentence if sentence != "" else I18n.t(WHY_EMPTY), Chalk.TEXT, Chalk.PAPER_INK)
	why.name = "Why"
	why.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var done := Chalk.brass_button("Back to the table")
	done.name = "DoneButton"
	done.pressed.connect(close)
	body.add_child(done)


func _draw_step(art: Control, step: int) -> void:
	var four := bool(app.settings["four_colour"]) if app != null else false
	var cs := Vector2(50, 70)
	match step:
		0:
			# A ten led, the ace of the suit on it: the ace wins (ringed).
			DeckArt.draw_face(art, Rect2(Vector2(4, 18), cs), 3, four)
			DeckArt.draw_face(art, Rect2(Vector2(46, 6), cs), 4, four)
			art.draw_arc(Vector2(46, 6) + cs * 0.5, 44.0, 0.0, TAU, 40, Chalk.BRASS.darkened(0.25), 3.0, true)
		1:
			# The pack lying across the trump card.
			DeckArt.draw_turned(art, Vector2(62, 52), cs, PI * 0.5, 12, four)
			for i in 3:
				DeckArt.draw_back(art, Rect2(Vector2(8 - i, 14 - i * 1.5), cs))
		2:
			# King and queen side by side, and the number they count.
			DeckArt.draw_face(art, Rect2(Vector2(2, 20), cs), 1, four)
			DeckArt.draw_face(art, Rect2(Vector2(36, 12), cs), 2, four)
			var font := Chalk.hand(700)
			art.draw_circle(Vector2(84, 20), 19.0, Chalk.SLATE, true, -1.0, true)
			art.draw_string(font, Vector2(69, 29), "20", HORIZONTAL_ALIGNMENT_CENTER, 30, 26, Chalk.CHALK)


func _draw_mark(mark: Control, what: String) -> void:
	var c := mark.size * 0.5
	var box := Rect2(c - Vector2(13, 13), Vector2(26, 26))
	var on_slate := what in ["slate", "turn", "closer", "tag", "dot", "sixtysix", "twenty", "swap", "closed", "hint", "trump", "gamepoints"]
	if on_slate:
		mark.draw_circle(c, 21.0, Chalk.SLATE if what in ["slate", "turn", "closer", "tag", "dot", "trump", "gamepoints"] else Color("#4A2F18"), true, -1.0, true)
	match what:
		"trump":
			mark.draw_circle(c, 13.0, Chalk.PAPER, true, -1.0, true)
			mark.draw_arc(c, 13.0, 0.0, TAU, 32, Chalk.BRASS, 2.0, true)
			DeckArt.pip(mark, c, 17.0, 0, Chalk.CARD_RED)
		"left", "points":
			# A card back with a number on a slate disc lying on it.
			DeckArt.draw_back(mark, Rect2(c - Vector2(8, 20), Vector2(28, 40)))
			var disc := c + Vector2(-9, 9)
			mark.draw_circle(disc, 12.0, Chalk.SLATE, true, -1.0, true)
			mark.draw_arc(disc, 12.0, 0.0, TAU, 32, Chalk.FRAME, 2.0, true)
			var font := Chalk.hand(700)
			var text := "8" if what == "left" else "24"
			var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
			mark.draw_string(font, Vector2(disc.x - tw * 0.5, disc.y + 6.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Chalk.CHALK)
		"gamepoints":
			var font := Chalk.hand(700)
			var tw := font.get_string_size("1 2 3", HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
			mark.draw_string(font, Vector2(c.x - tw * 0.5, c.y + 7.0), "1 2 3", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Chalk.CHALK)
		"lasttrick":
			# The last two cards, the winning one ringed.
			DeckArt.draw_face(mark, Rect2(c - Vector2(20, 18), Vector2(26, 36)), 2, false)
			DeckArt.draw_face(mark, Rect2(c - Vector2(2, 20), Vector2(26, 36)), 4, false)
			mark.draw_rect(Rect2(c - Vector2(4, 22), Vector2(30, 40)), Chalk.BRASS.darkened(0.2), false, 3.0)
		"slate", "hint", "swap", "closed", "dot":
			Glyph.paint(mark, what, box, Chalk.CHALK)
		"twenty", "sixtysix":
			var font := Chalk.hand(700)
			var text := "20" if what == "twenty" else "66"
			var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
			mark.draw_string(font, Vector2(c.x - tw * 0.5, c.y + 8.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Chalk.CHALK)
		"ring":
			DeckArt.draw_face(mark, Rect2(c - Vector2(14, 20), Vector2(28, 40)), 14, false)
			mark.draw_rect(Rect2(c - Vector2(16, 22), Vector2(32, 44)), Chalk.BRASS.darkened(0.2), false, 3.0)
		"dim":
			DeckArt.draw_face(mark, Rect2(c - Vector2(14, 20), Vector2(28, 40)), 8, false, true)
			mark.draw_rect(Rect2(c - Vector2(14, 20), Vector2(28, 40)), Color(0, 0, 0, 0.25), true)
		"turn":
			var font := Chalk.hand(700)
			mark.draw_string(font, Vector2(c.x - 6.0, c.y + 6.0), "7", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Chalk.CHALK)
			mark.draw_circle(Vector2(c.x, c.y + 13.0), 3.5, Chalk.BRASS, true, -1.0, true)
		"closer":
			mark.draw_line(Vector2(c.x - 13, c.y - 2), Vector2(c.x + 13, c.y - 2), Color(Chalk.CHALK_SOFT, 0.7), 5.0, true)
			mark.draw_line(Vector2(c.x - 14, c.y + 8), Vector2(c.x + 14, c.y + 6.5), Chalk.RED_CHALK, 3.0, true)
		"tag":
			var font := Chalk.hand(700)
			mark.draw_string(font, Vector2(c.x - 17.0, c.y + 7.0), "20", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Chalk.CHALK)
			mark.draw_circle(Vector2(c.x + 10.0, c.y), 8.0, Chalk.PAPER, true, -1.0, true)
			DeckArt.pip(mark, Vector2(c.x + 10.0, c.y), 10.0, 0, Chalk.CARD_RED)
		"seen":
			DeckArt.draw_back(mark, Rect2(c - Vector2(20, 18), Vector2(26, 36)))
			DeckArt.draw_face(mark, Rect2(c - Vector2(4, 18), Vector2(26, 36)), 7, false)
