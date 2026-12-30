extends SceneTree
## Colour contrast of the papers (palette.gd): the cut line and the page on every paper, the
## pieces against each other, and the text on ink, cobalt, the page and the alternate page.
## The grey value of each paper is printed for the record and not checked.
const Display = preload("res://scripts/display.gd")
const P = preload("res://scripts/palette.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(20.0)
	watchdog.timeout.connect(func() -> void:
		push_error("papers watchdog")
		quit(1))
	call_deferred("_run")


## Grey value of a colour in 0 to 255 (Rec. 709 luma of the sRGB values), for the record only.
func _grey(c: Color) -> int:
	return roundi((0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b) * 255.0)


func _run() -> void:
	for index in P.PAPERS.size():
		var paper: Dictionary = P.PAPERS[index]
		var name := "paper %d" % index
		var ink: Color = paper["paper"]
		var thread: Color = paper["thread"]
		var light: Color = paper["light"]
		var thread_ratio := Display.ratio(thread, ink)
		var page_ratio := Display.ratio(P.PAGE, ink)
		var pieces := Display.ratio(ink, light)
		expect(thread_ratio >= 3.0, "%s: the thread is at least 3:1 on the paper (%.2f)" % [name, thread_ratio])
		expect(page_ratio >= 3.0, "%s: the page is at least 3:1 against the paper (%.2f)" % [name, page_ratio])
		expect(pieces >= 1.5, "%s: the paper is at least 1.5:1 against the light piece (%.2f)" % [name, pieces])
		print("%s grey: paper %d, light piece %d, thread %d (ratios: thread %.2f, page %.2f, pieces %.2f)" % [
			name, _grey(ink), _grey(light), _grey(thread), thread_ratio, page_ratio, pieces])

	var white_ink := Display.ratio(P.WHITE, P.INK)
	expect(white_ink >= 4.5, "white on ink is at least 4.5:1 (%.2f)" % white_ink)
	var white_cobalt := Display.ratio(P.WHITE, P.COBALT)
	expect(white_cobalt >= 4.5, "white on cobalt is at least 4.5:1 (%.2f)" % white_cobalt)
	for ground in [P.PAGE, P.PAGE_ALT]:
		var ink_text := Display.ratio(P.INK, ground)
		expect(ink_text >= 4.5, "ink on the page %s is at least 4.5:1 (%.2f)" % [ground.to_html(), ink_text])
		var muted_text := Display.ratio(P.MUTED, ground)
		expect(muted_text >= 4.5, "muted on the page %s is at least 4.5:1 (%.2f)" % [ground.to_html(), muted_text])

	print("papers checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
