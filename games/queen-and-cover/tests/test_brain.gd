extends SceneTree
## The regulars and the hint (scripts/brain.gd): a stroke that is promised goes in; the board itself is not touched;
## the same seed thinks the same; an open piece is found; the hint's words come true; each regular is better than the
## one before on the same boards; and whole boards come to an end.

const Sim = preload("res://scripts/sim.gd")
const Table = preload("res://scripts/table.gd")
const Brain = preload("res://scripts/brain.gd")

var checks := 0
var failures := 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures < 30:
			print("FAIL: ", what)


func _initialize() -> void:
	create_timer(140.0).timeout.connect(func() -> void:
		push_error("brain test watchdog")
		quit(1))
	easy_ones()
	both_sides_alike()
	keeps_hands_off()
	words_come_true()
	whole_boards()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


static func think(t, who: Dictionary, seed_value: int) -> Object:
	var b := Brain.new()
	b.begin(t, who, seed_value)
	while not b.is_done():
		b.step()
	return b


static func play(t, who: Dictionary, seed_value: int) -> void:
	var b = think(t, who, seed_value)
	var s: Array = b.stroke()
	t.strike(s[0], s[1], s[2])
	t.sim.finish()
	t.settle()


func easy_ones() -> void:
	for side in 2:
		var t = Table.new()
		t.start(side)
		t.strokes = 9
		for i in range(1, 20):
			t.sim.on[i] = 0
		t.sim.on[2] = 1
		t.sim.on[3] = 1
		t.sim.on[12] = 1
		t.sim.on[19] = 1
		t.sim.pos[2] = Vector2(12, 12) if side == 0 else Vector2(62, 62)
		t.sim.pos[3] = Vector2(37, 37)
		t.sim.pos[12] = Vector2(60, 40)
		t.sim.pos[19] = Vector2(30, 50)
		var b = think(t, Brain.HINT, 1)
		expect(not b.best.is_empty() and (b.best_does["own"] >= 1 or b.best_does["queen"] == "up"), "side %d finds an open piece" % side)


## The same position turned round gives the other side the same stroke, turned round.
func both_sides_alike() -> void:
	var t = Table.new()
	t.start(0)
	for k in 6:
		play(t, Brain.WHO["tara"], k)
	t.turn = 0
	t.queen = Table.ON_BOARD
	t.queen_by = -1
	t.sim.bring_back(Sim.QUEEN)
	var u = Table.new()
	u.start(1)
	u.strokes = t.strokes
	u.turn = 1
	for i in range(1, Sim.COUNT):
		u.sim.on[i] = t.sim.on[i]
		u.sim.pos[i] = Vector2(Sim.SIZE, Sim.SIZE) - t.sim.pos[i]
	var a = think(t, Brain.HINT, 1)
	var b = think(u, Brain.HINT, 1)
	expect(absf(a.best[0] + b.best[0] - Sim.SIZE) < 0.01 and absf(a.best[1] - b.best[1]) < 0.001, "both seats see the same stroke (%s, %s)" % [str(a.best), str(b.best)])


func keeps_hands_off() -> void:
	var t = Table.new()
	t.start(0)
	play(t, Brain.WHO["homi"], 5)
	var before := str(t.to_dict())
	var a = think(t, Brain.HINT, 7)
	var b = think(t, Brain.HINT, 7)
	expect(str(t.to_dict()) == before, "thinking moves nothing on the board")
	expect(a.best == b.best and a.stroke() == b.stroke(), "the same board and seed, the same stroke")
	expect(a.stroke().slice(0, 1) == [a.best[0]], "the hint has a steady hand")


## What the hint says will happen is what happens.
func words_come_true() -> void:
	var potted := 0
	var n := 0
	for k in 12:
		var t = Table.new()
		t.start(k % 2)
		for m in 9:
			if t.over:
				break
			var b = think(t, Brain.HINT, k * 100 + m)
			var said: Dictionary = b.best_does
			var s: Array = [b.best[0], b.best[1], b.best[2]]
			t.strike(s[0], s[1], s[2])
			t.sim.finish()
			t.settle()
			n += 1
			potted += 1 if t.last["own"] > 0 else 0
			for key in t.last:
				expect(said[key] == t.last[key], "board %d, stroke %d: %s was foreseen" % [k, m, key])
			expect(said["won"] == (t.over and t.winner == t.last["side"]), "and the end too")
	expect(potted * 2 > n, "most hints pocket a piece (%d of %d)" % [potted, n])


func whole_boards() -> void:
	var order := ["nilu", "homi", "tara"]
	for k in 2:
		var won := 0
		var boards := 10
		for n in boards:
			var t = Table.new()
			var strong := n % 2
			t.start((n / 2) % 2)
			var guard := 0
			while not t.over and guard < 400:
				play(t, Brain.WHO[order[k + 1] if t.turn == strong else order[k]], n * 1000 + guard)
				guard += 1
			expect(t.over, "%s and %s finish board %d (%d strokes)" % [order[k + 1], order[k], n, guard])
			won += 1 if t.winner == strong else 0
		print("%s against %s: %d of %d" % [order[k + 1], order[k], won, boards])
		expect(won * 2 > boards, "%s is stronger than %s (%d of %d)" % [order[k + 1], order[k], won, boards])
