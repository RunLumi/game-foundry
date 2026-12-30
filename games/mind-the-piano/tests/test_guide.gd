extends SceneTree
## The hint table (scripts/guide.gd, data/rooms.bin) for rooms 0 to 59: the least moves to the door
## from the start, following Guide.next to the door, seeded random walks, and the number of positions
## in the file. Prints checks=N failures=M; exits 1 on any failure.

const R = preload("res://scripts/rules.gd")
const G = preload("res://scripts/guide.gd")

var checks := 0
var failures := 0
var first_room := 0
var last_room := 59
var walk_moves := 40


func _initialize() -> void:
	var started: int = Time.get_ticks_msec()
	test_table_sizes()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 77
	for i in range(first_room, last_room + 1):
		var r: Dictionary = R.room(i)
		test_door_in_least_moves(i, r)
		test_random_walks(i, r, rng)
	print("run_ms=%d" % (Time.get_ticks_msec() - started))
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: " + message)


func test_table_sizes() -> void:
	var f: FileAccess = FileAccess.open("res://data/rooms.bin", FileAccess.READ)
	expect(f != null, "rooms.bin opens")
	if f == null:
		return
	expect(f.get_buffer(4).get_string_from_ascii() == "MTP1", "rooms.bin starts with MTP1")
	expect(f.get_32() == 60, "the table holds 60 rooms")
	for i in range(first_room, last_room + 1):
		f.seek(8 + i * 8 + 4)
		var n: int = f.get_32()
		expect(n == int(R.room(i)["states"]),
			"room %d: the table has %d positions, rooms.json says %d" % [i, n, int(R.room(i)["states"])])


func test_door_in_least_moves(i: int, r: Dictionary) -> void:
	var min_moves: int = r["min"]
	var pos: PackedInt32Array = r["start"]
	expect(G.left(r, pos) == min_moves, "room %d: left(start) is %d" % [i, min_moves])
	var now := min_moves
	var steps := 0
	while not R.solved(r, pos) and steps <= min_moves:
		var nx: Dictionary = G.next(r, pos)
		expect(not nx.is_empty(), "room %d: next gives a move with %d left" % [i, now])
		if nx.is_empty():
			break
		expect(int(nx["left"]) == now, "room %d: next reports the present left" % i)
		var before: PackedInt32Array = pos
		pos = R.slide(r, before, int(nx["piece"]), int(nx["to"]))
		expect(pos != before, "room %d: the hinted move is legal" % i)
		steps += 1
		now -= 1
		expect(G.left(r, pos) == now, "room %d: left falls by one after a hint (now %d)" % [i, now])
	expect(R.solved(r, pos), "room %d: following next reaches the door" % i)
	expect(steps == min_moves, "room %d: the door is reached in exactly %d moves, took %d" % [i, min_moves, steps])
	expect(G.next(r, pos).is_empty(), "room %d: next is {} when solved" % i)
	expect(G.left(r, pos) == 0, "room %d: left is 0 when solved" % i)


func test_random_walks(i: int, r: Dictionary, rng: RandomNumberGenerator) -> void:
	var start: PackedInt32Array = r["start"]
	var total := 0
	while total < walk_moves:
		var made := 0
		var pos: PackedInt32Array = start
		var now: int = G.left(r, pos)
		while total + made < walk_moves and not R.solved(r, pos):
			var options: Array = []
			for p in pos.size():
				for t in R.reach(r, pos, p):
					options.append([p, t])
			if options.is_empty():
				break
			var pick: Array = options[rng.randi_range(0, options.size() - 1)]
			pos = R.slide(r, pos, pick[0], pick[1])
			made += 1
			var after: int = G.left(r, pos)
			expect(after != -1, "room %d: every position of a walk is in the table" % i)
			expect(absi(after - now) <= 1, "room %d: neighbours differ by at most one (%d then %d)" % [i, now, after])
			expect(G.next(r, pos) == G.next(r, pos), "room %d: the same position gives the same next" % i)
			now = after
		if made == 0:
			expect(false, "room %d: a random walk can move" % i)
			break
		total += made
