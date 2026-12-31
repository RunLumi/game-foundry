extends SceneTree
## Writes a cut as JSON for art/draw_cut.py: -- SIZE SEED OUT figure ...
const Cut = preload("res://scripts/cut.gd")


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var out := []
	for p in Cut.make(a[0], a.slice(3), int(a[1]))["pieces"]:
		var flat := []
		for q in p["poly"]:
			flat.append_array([q.x, q.y])
		out.append({"poly": flat, "figure": p["figure"]})
	FileAccess.open(a[2], FileAccess.WRITE).store_string(JSON.stringify(out))
	quit()
