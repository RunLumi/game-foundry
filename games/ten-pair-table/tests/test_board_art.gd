extends SceneTree
## Drawn lines of sight and the pair wall, pure and headless: every legal pair's line starts and ends
## on its tiles, stays inside the grid width, and a pair round the end of a row is drawn as horizontal
## stretches only; the pair wall has one brick per pair, each equal or making ten, and always fits.
const R = preload("res://scripts/rules.gd")
const Board = preload("res://scripts/board.gd")
const PairWall = preload("res://scripts/pair_wall.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(100.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: board art watchdog")
		print("test_board_art: %d checks, %d failures" % [checks, failures + 1])
		quit(1))
	call_deferred("_run")


func _near(a: Vector2, b: Vector2) -> bool:
	return a.distance_to(b) < 0.01


func _run() -> void:
	_lines()
	_wall()
	print("test_board_art: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _lines() -> void:
	# Geometry as the game lays it out: tiles 40 px apart, rows 50 px, grid starts at x 12.
	var board = Board.new(null)
	board.x0 = 12.0
	board.pitch = 40.0
	board.cell_h = 50.0
	var right_edge: float = board.x0 + R.COLS * board.pitch
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var pairs_seen := 0
	var wraps := 0
	var gap_boards := 0
	for i in 60:
		var st: Dictionary = R.deal(1 + i * 197)
		for k in rng.randi_range(0, 12):
			var legal: Array = R.legal_pairs(st["cells"])
			if legal.is_empty():
				break
			var p: Array = legal[rng.randi_range(0, legal.size() - 1)]
			st = R.take(st, p[0], p[1])
		var cells: Array = st["cells"]
		if cells.has(0):
			gap_boards += 1
		for p in R.legal_pairs(cells):
			var lo: int = p[0]
			var hi: int = p[1]
			pairs_seen += 1
			var lines: Array = board.sight_lines(cells, lo, hi, 0.0)
			expect(not lines.is_empty(), "a legal pair has a line (%d, %d)" % [lo, hi])
			if lines.is_empty():
				continue
			expect(_near(lines[0][0], board.centre(lo)), "the line starts at the lower tile (%d, %d)" % [lo, hi])
			expect(_near(lines[lines.size() - 1][1], board.centre(hi)), "the line ends at the other tile (%d, %d)" % [lo, hi])
			var inside := true
			for seg in lines:
				for pt in seg:
					inside = inside and pt.x >= board.x0 - 0.01 and pt.x <= right_edge + 0.01
			expect(inside, "every point of the line is inside the grid width (%d, %d)" % [lo, hi])
			if lines.size() > 1:
				wraps += 1
				for seg in lines:
					expect(absf(seg[0].y - seg[1].y) < 0.01, "a stretch round the end of a row is horizontal (%d, %d)" % [lo, hi])
	expect(gap_boards >= 30, "coverage: %d boards with gaps" % gap_boards)
	expect(pairs_seen > 100, "coverage: %d legal pairs drawn" % pairs_seen)
	expect(wraps > 0, "coverage: %d pairs go round the end of a row" % wraps)


func _wall() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in 40:
		var number := 1 + i * 301
		var st: Dictionary = R.deal(number)
		var moves: Array = []
		for k in rng.randi_range(0, 30):
			if R.won(st):
				break
			var legal: Array = R.legal_pairs(st["cells"])
			if legal.is_empty() or rng.randf() < 0.1:
				if R.can_add(st):
					st = R.add_rows(st)
					moves.append([R.ADD, R.ADD])
				else:
					break
			else:
				var p: Array = legal[rng.randi_range(0, legal.size() - 1)]
				st = R.take(st, p[0], p[1])
				moves.append(p)
		var pairs: Array = PairWall.from_moves(R, number, moves)
		var played := 0
		for m in moves:
			if int(m[0]) >= 0:
				played += 1
		expect(pairs.size() == played, "one brick per pair played (board %d: %d of %d)" % [number, pairs.size(), played])
		for p in pairs:
			expect(p[0] == p[1] or p[0] + p[1] == 10, "a brick is equal or makes ten (%s)" % str(p))
	for area in [Vector2(315, 128), Vector2(355, 190)]:
		for n in range(1, 401):
			var fit: Dictionary = PairWall.plan(n, area)
			var cols: int = fit["cols"]
			var rows: int = fit["rows"]
			var brick: Vector2 = fit["brick"]
			expect(rows * (brick.y + PairWall.GAP) + 12.0 <= area.y, "the wall fits the height: %d bricks in %s" % [n, str(area)])
			expect((cols + 0.5) * (brick.x + PairWall.GAP) + 12.0 <= area.x + 4.0, "the wall fits the width: %d bricks in %s" % [n, str(area)])
