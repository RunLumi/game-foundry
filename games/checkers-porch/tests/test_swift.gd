extends SceneTree
## The fast search (scripts/swift.gd) plays by the rules of rules.gd: its counts of positions
## match the published ones for English draughts (perft 7, 49, 302, 1469, 7361, 36768, 179740),
## and along random games, with jumps required and optional, both give the same positions.
const R = preload("res://scripts/rules.gd")
const Swift = preload("res://scripts/swift.gd")
const KNOWN := [7, 49, 302, 1469, 7361, 36768, 179740]
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(300.0).timeout.connect(quit.bind(1))
	call_deferred("_run")


func _run() -> void:
	var s := Swift.new()
	var b := Swift.bits(R.start())
	for d in KNOWN.size():
		var n := s.perft(b[0], b[1], b[2], R.DARK, d + 1)
		expect(n == KNOWN[d], "perft %d is %d (got %d)" % [d + 1, KNOWN[d], n])
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var kings := 0
	var positions := 0
	for g in 240:
		s.jumps_required = g % 2 == 0
		var board := R.start()
		var side := R.DARK
		for ply in 150:
			var moves := R.legal_moves(board, side, s.jumps_required)
			var want: Array = moves.map(func(m: Dictionary) -> String: return str(Swift.bits(R.apply(board, m))))
			var me := Swift.bits(board)
			var got: Array = []
			var kids := s.after(me[0] if side > 0 else me[1], me[1] if side > 0 else me[0], me[2], side)
			for i in range(0, kids.size(), 3):
				got.append(str([kids[i], kids[i + 1], kids[i + 2]] if side > 0 else [kids[i + 1], kids[i], kids[i + 2]]))
			want.sort()
			got.sort()
			expect(want == got, "game %d ply %d: the same moves" % [g, ply])
			positions += 1
			kings += 1 if me[2] != 0 else 0
			if moves.is_empty():
				break
			board = R.apply(board, moves[rng.randi() % moves.size()])
			side = -side
	expect(kings > 1000, "kings are on the board in many of them (%d)" % kings)
	for x in [0, 1, 0x80000000, 0xFFFFFFFF, 0x12345678]:
		var n := 0
		for i in 32:
			n += (x >> i) & 1
		expect(Swift.pop(x) == n, "%x has %d bits" % [x, n])
	print("test_swift positions=%d with_kings=%d checks=%d failures=%d" % [positions, kings, checks, failures])
	quit(1 if failures > 0 else 0)
