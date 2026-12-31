extends SceneTree
## No word is drawn from two fonts: in each of the 37 languages every letter of a word is in the
## main font, or none is (then the whole word comes from the fallback). Found on a capture:
## Vietnamese words had single letters from another font.
const I18n = preload("res://scripts/i18n.gd")
const Save = preload("res://scripts/save.gd")
## Scripts neither bundled Latin font has; whole words come from a bundled or device font.
const OTHER_SCRIPTS := ["ar", "he", "hi", "ja", "ko", "th", "zh"]
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(90.0).timeout.connect(func() -> void:
		push_error("one font watchdog")
		quit(1))
	call_deferred("_run")


func _wipe() -> void:
	for path in [Save.PATH, Save.PATH + ".tmp", "user://foundry_review_gate.json"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


static func _letter(c: int) -> bool:
	return String.chr(c).to_upper() != String.chr(c).to_lower()


func _run() -> void:
	_wipe()
	var s: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(s)
	await process_frame
	for l in I18n.LANGS:
		s.data["lang"] = l[0]
		s.rebuild()
		var words := I18n.translated_sample_words()
		for f in [s.f_ui, s.f_ui_bold, s.f_title]:
			var bare: Font = (f as Font).duplicate()
			bare.fallbacks = []
			var mixed: Array = []
			var own := 0
			for w in words:
				var have := 0
				var miss := 0
				for i in w.length():
					var c: int = w.unicode_at(i)
					if _letter(c):
						if bare.has_char(c):
							have += 1
						else:
							miss += 1
				own += 1 if have > 0 else 0
				if have > 0 and miss > 0:
					mixed.append(w)
			expect(mixed.is_empty(), "%s: words from two fonts: %s" % [l[0], ", ".join(mixed.slice(0, 5))])
			if not l[0].get_slice("_", 0) in OTHER_SCRIPTS:
				expect(own * 2 > words.size(), "%s: the main font draws the words (%d of %d)" % [l[0], own, words.size()])
	s.queue_free()
	await process_frame
	_wipe()
	print("one font checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
