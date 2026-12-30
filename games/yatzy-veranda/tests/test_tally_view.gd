extends SceneTree
## Tally checks: shares sum to one, bar heights clamp at 1.6 times one in six, and odd input
## (empty lists, 500 counts, a zero opponent) sets up without error.
const Tally = preload("res://scripts/tally_view.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_check_shares()
	_check_bar_frac()
	_check_setup_odd_input()
	print("test_tally_view checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _check_shares() -> void:
	var even: PackedFloat32Array = Tally.shares([1, 1, 1, 1, 1, 1])
	expect(even.size() == 6, "six shares for six counts")
	expect(absf(even[0] - 1.0 / 6.0) < 0.0001, "even counts give one in six")
	var odd: PackedFloat32Array = Tally.shares([3, 1])
	expect(absf(odd[0] - 0.75) < 0.0001 and absf(odd[1] - 0.25) < 0.0001, "3 and 1 give 0.75 and 0.25")
	var none: PackedFloat32Array = Tally.shares([])
	expect(none.is_empty(), "an empty list gives no shares")
	var zeros: PackedFloat32Array = Tally.shares([0, 0, 0])
	expect(zeros.size() == 3 and zeros[0] == 0.0 and zeros[2] == 0.0, "no dice gives zero shares")
	var big: Array = []
	for i in 500:
		big.append((i * 7) % 5)
	var sum := 0.0
	for s in Tally.shares(big):
		sum += s
	expect(absf(sum - 1.0) < 0.0001, "shares of 500 counts sum to one")
	var uneven: PackedFloat32Array = Tally.shares([5, 0, 2, 9, 0, 1])
	var usum := 0.0
	for s in uneven:
		usum += s
	expect(absf(usum - 1.0) < 0.0001, "shares of an uneven roll sum to one")


func _check_bar_frac() -> void:
	expect(absf(Tally.bar_frac(1, 6) - 0.6) < 0.0001, "one in six sits at 0.6 of the bar space")
	expect(absf(Tally.bar_frac(6, 6) - 0.96) < 0.0001, "a face that takes everything clamps at 1.6 times one in six")
	expect(absf(Tally.bar_frac(2, 6) - 0.96) < 0.0001, "two in six already clamps")
	expect(Tally.bar_frac(0, 6) == 0.0, "no count, no bar")
	expect(Tally.bar_frac(3, 0) == 0.0, "no total, no bar")


func _check_setup_odd_input() -> void:
	var t: Tally = Tally.new()
	t.size = Vector2(330, 150)
	t.setup([], [], null, 14)
	expect(t.mine.size() == 6 and t.theirs.size() == 6, "empty input becomes six zeros")
	expect(t.custom_minimum_size == Vector2(0, 150), "minimum height is 150")
	var big: Array = []
	for i in 500:
		big.append(i % 4)
	t.setup(big, [0, 0, 0, 0, 0, 0], null, 14)
	expect(t.mine.size() == 6, "500 counts are read as six faces")
	expect(t.theirs.size() == 6 and int(t.theirs[0]) == 0, "zero opponent is kept as zeros")
	t.setup([0, 0, 0, 0, 0, 0], [3, 0, 1, 0, 2, 0], null, 0)
	expect(t.px == 8, "font size has a floor of 8")
	t.free()
