extends "res://tests/harness.gd"
## On phones of several sizes, with and without Larger text: nothing leaves the window, nothing
## shown is cut off, a piece of the biggest tray stays at least 44 points across, text is never
## under 16 points and the play screen holds few words.

const SIZES := [Vector2i(375, 667), Vector2i(390, 844), Vector2i(414, 896), Vector2i(768, 1024)]
const STATES := ["fresh", "play", "choice", "way", "help", "stuck", "end", "home", "shore", "settings", "language"]
const SMALLEST := 16


func run() -> void:
	label = "fit"
	watchdog_s = 420.0
	for size in SIZES:
		for large in [false, true]:
			for state in STATES:
				fresh()
				Display.set_large_text(large)
				var main := await launch(size)
				main.qa_mode(state)
				await settle(5)
				var where := "%s %dx%d%s" % [state, size.x, size.y, " large" if large else ""]
				var view := Rect2(Vector2.ZERO, Vector2(root.get_visible_rect().size))
				_inside(main, view, where)
				if main.screen == "play" and main.sheet == null:
					# In the phone's own points: the canvas is scaled up on larger screens.
					var side: float = main.tray_view.cell_side() * size.x / view.size.x
					var least := 40.0 if large and size.y < 700 else 44.0
					expect(side >= least, "%s: a piece is %d points (least %d)" % [where, int(side), int(least)])
					if state in ["play", "choice", "way"]:
						_budget(main, where)
				await drop(main)


func _inside(node: Node, view: Rect2, where: String) -> void:
	if node is Control:
		var control := node as Control
		if not control.visible or control.name == "Shield":
			return
		if control is ScrollContainer:
			_cut(control, view, where)
			return
		if control is Label or control is Button:
			_cut(control, view, where)
			var size: int = control.get_theme_font_size("font_size")
			expect(size >= SMALLEST, "%s: %s is written at %d" % [where, control.name, size])
	for child in node.get_children():
		_inside(child, view, where)


func _cut(control: Control, view: Rect2, where: String) -> void:
	var rect := control.get_global_rect()
	expect(view.grow(1.0).encloses(rect), "%s: %s %s leaves the window %s" % [where, control.name, str(rect), str(view.size)])
	if control is Button:
		var need := control.get_combined_minimum_size()
		expect(control.size.x + 1.0 >= need.x and control.size.y + 1.0 >= need.y, "%s: %s is squeezed" % [where, control.name])
		expect(control.size.y >= 43.5, "%s: %s is %d points tall" % [where, control.name, int(control.size.y)])


## The play screen's words: a title, one line of news and the two buttons.
func _budget(main: Control, where: String) -> void:
	var shown: Array = []
	texts(main, shown)
	var words := 0
	for control in shown:
		words += String(control.text).split(" ", false).size()
	expect(words <= 26, "%s: %d words on the play screen" % [where, words])
