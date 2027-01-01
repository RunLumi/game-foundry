extends RefCounted
## Counting checks: every test file prints one line with the number of them, so that a test that ran nothing is seen.

var count := 0
var failed := 0


func that(ok: bool, what: String) -> void:
	count += 1
	if not ok:
		failed += 1
		if failed <= 20:
			print("FAIL: ", what)


func finish(tree: SceneTree, name: String) -> void:
	print("%s: %d checks, %d failed" % [name, count, failed])
	tree.quit(1 if failed > 0 or count == 0 else 0)
