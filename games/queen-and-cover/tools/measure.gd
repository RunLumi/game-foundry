extends SceneTree
## How the regulars do against each other: boards with changing breaks, and how long they think.
## Usage: Godot --headless --path games/queen-and-cover --script res://tools/measure.gd -- <first seed> <boards> <tries,hand,touch of A> <the same of B>

const Table = preload("res://scripts/table.gd")
const Brain = preload("res://scripts/brain.gd")


static func _who(text: String) -> Dictionary:
	if Brain.WHO.has(text):
		return Brain.WHO[text]
	var p := text.split(",")
	return {"tries": p[0].to_int(), "hand": p[1].to_float(), "touch": p[2].to_float()}


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var who := [_who(a[2]), _who(a[3])]
	var won := 0
	var boards := a[1].to_int()
	var strokes := 0
	var down := [0, 0]
	var shots := [0, 0]
	var slowest := 0
	var clock := 0
	for n in boards:
		var t = Table.new()
		t.start(n % 2)
		while not t.over and t.strokes < 500:
			var me: int = t.turn
			var b := Brain.new()
			b.begin(t, who[me], hash([a[0].to_int() + n, t.strokes]))
			while not b.is_done():
				var from := Time.get_ticks_usec()
				b.step()
				var took := Time.get_ticks_usec() - from
				slowest = maxi(slowest, took)
				clock += took
			var s: Array = b.stroke()
			t.strike(s[0], s[1], s[2])
			t.sim.finish()
			t.settle()
			shots[me] += 1
			down[me] += 1 if t.last["own"] > 0 else 0
			strokes += 1
		won += 1 if t.winner == 0 else 0
	print("A %s wins %d of %d against B %s; strokes a board %.0f; pockets with %.0f %% and %.0f %% of strokes; a tried stroke takes %.1f ms, at most %.1f; %d" % [a[2], won, boards, a[3], float(strokes) / boards, 100.0 * down[0] / maxi(1, shots[0]), 100.0 * down[1] / maxi(1, shots[1]), clock / 1000.0 / maxi(1, strokes), slowest / 1000.0, strokes])
	quit()
