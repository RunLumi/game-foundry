extends RefCounted
## Lays out the large boards (16 x 16 and 16 x 30) so that they never need a guess.
##
## Dealing at random and throwing away boards that need a guess works on small boards; at 99 mines
## almost every deal would be thrown away. So a deal is played by the three rules of solver.gd, and
## where they get stuck, mines the player could not have placed yet are moved: the undecided mines
## of one number go to squares that touch no opened number. Everything already decided stays true,
## so play goes on from there. The finished board is then checked again from the first dig.
##
## The same (size, mines, first dig, seed) always gives the same board. No scene, no shared state:
## one instance may work on a thread.

const DEALS := 40          # fresh deals before giving up (never needed in the audit)
const REPAIRS := 120       # moves of mines within one deal

var w := 0
var h := 0
var size := 0
var total := 0
var nb: Array[PackedInt32Array] = []
var mine := PackedByteArray()      # the layout
var num := PackedInt32Array()      # mines around each square
var open := PackedByteArray()      # opened by the solver
var marked := PackedByteArray()    # decided to be a mine
var n_open := 0
var n_marked := 0
var queue := PackedInt32Array()    # opened numbers to look at again
var queued := PackedByteArray()
var repairs := 0                   # moves made for the last board (for the audit)


func _init(width: int, height: int, mines: int) -> void:
	w = width
	h = height
	size = w * h
	total = mines
	for i in size:
		var out := PackedInt32Array()
		var x := i % w
		var y := i / w
		for ny in range(maxi(0, y - 1), mini(h, y + 2)):
			for nx in range(maxi(0, x - 1), mini(w, x + 2)):
				if nx != x or ny != y:
					out.append(ny * w + nx)
		nb.append(out)


## {"mines": sorted Array of cells, "guess_free": bool}
func make(seed_no: int, first: int) -> Dictionary:
	repairs = 0
	var fallback: Array = []
	for deal in DEALS:
		var rng := RandomNumberGenerator.new()
		rng.seed = (seed_no * 7919 + first * 104729 + deal * 1299709 + 17) & 0x7FFFFFFF
		_deal(rng, first)
		if fallback.is_empty():
			fallback = mines_list()
		if _repair_until_solved(rng, first) and solve_all(first):
			return {"mines": mines_list(), "guess_free": true}
	return {"mines": fallback, "guess_free": false}


func mines_list() -> Array:
	var out: Array = []
	for i in size:
		if mine[i] == 1:
			out.append(i)
	return out


func _deal(rng: RandomNumberGenerator, first: int) -> void:
	var near := nb[first]
	var pool := PackedInt32Array()
	for i in size:
		if i != first and not near.has(i):
			pool.append(i)
	mine.resize(size)
	mine.fill(0)
	for k in total:
		var r := rng.randi_range(k, pool.size() - 1)
		var t := pool[k]
		pool[k] = pool[r]
		pool[r] = t
		mine[pool[k]] = 1
	num.resize(size)
	num.fill(0)
	for i in size:
		if mine[i] == 1:
			for j in nb[i]:
				num[j] += 1


## True when the three rules alone open every safe square after a first dig at `first`.
func solve_all(first: int) -> bool:
	_start(first)
	_run()
	return n_open == size - total


func _start(first: int) -> void:
	open.resize(size)
	open.fill(0)
	marked.resize(size)
	marked.fill(0)
	queued.resize(size)
	queued.fill(0)
	queue.clear()
	n_open = 0
	n_marked = 0
	_open(first)


func _look(i: int) -> void:
	if queued[i] == 0 and num[i] > 0:
		queued[i] = 1
		queue.append(i)


func _open(start: int) -> void:
	var todo := PackedInt32Array([start])
	while not todo.is_empty():
		var i := todo[todo.size() - 1]
		todo.remove_at(todo.size() - 1)
		if open[i] == 1:
			continue
		open[i] = 1
		n_open += 1
		_look(i)
		for j in nb[i]:
			if open[j] == 1:
				_look(j)
			elif num[i] == 0:
				todo.append(j)


func _mark(i: int) -> void:
	if marked[i] == 1:
		return
	marked[i] = 1
	n_marked += 1
	for j in nb[i]:
		if open[j] == 1:
			_look(j)


## Undecided squares around an opened number.
func _rest(i: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for j in nb[i]:
		if open[j] == 0 and marked[j] == 0:
			out.append(j)
	return out


func _need(i: int) -> int:
	var n := num[i]
	for j in nb[i]:
		n -= marked[j]
	return n


func _run() -> void:
	while true:
		while not queue.is_empty():
			var i := queue[queue.size() - 1]
			queue.remove_at(queue.size() - 1)
			queued[i] = 0
			if open[i] == 1:
				_study(i)
		if n_open == size - total or n_marked < total:
			return
		# Every mine is found: the rest is safe.
		for i in size:
			if open[i] == 0 and marked[i] == 0:
				_open(i)


## The single-number rule, then the two-number rule with every number that can share a square.
func _study(i: int) -> void:
	var a := _rest(i)
	if a.is_empty():
		return
	var need := _need(i)
	if need == 0:
		for j in a:
			_open(j)
		return
	if need == a.size():
		for j in a:
			_mark(j)
		return
	var x := i % w
	var y := i / w
	for ny in range(maxi(0, y - 2), mini(h, y + 3)):
		for nx in range(maxi(0, x - 2), mini(w, x + 3)):
			var j := ny * w + nx
			if j == i or open[j] == 0 or num[j] == 0:
				continue
			var b := _rest(j)
			if b.is_empty() or b.size() == a.size():
				continue
			var need_b := _need(j)
			var found := _difference(a, need, b, need_b) if a.size() < b.size() else _difference(b, need_b, a, need)
			if found:
				_look(i)
				return


func _difference(small: PackedInt32Array, need_small: int, big: PackedInt32Array, need_big: int) -> bool:
	for j in small:
		if not big.has(j):
			return false
	var extra := need_big - need_small
	if extra != 0 and extra != big.size() - small.size():
		return false
	for j in big:
		if not small.has(j):
			if extra == 0:
				_open(j)
			else:
				_mark(j)
	return true


func _repair_until_solved(rng: RandomNumberGenerator, first: int) -> bool:
	_start(first)
	for _k in REPAIRS:
		_run()
		if n_open == size - total:
			return true
		if not _repair(rng):
			return false
		repairs += 1
	return false


## Moves the undecided mines of one number at the edge to squares that touch no opened number.
func _repair(rng: RandomNumberGenerator) -> bool:
	var edge := PackedInt32Array()     # opened numbers with undecided squares
	var far := PackedInt32Array()      # undecided, no mine, touches no opened square
	for i in size:
		if open[i] == 1:
			if num[i] > 0 and not _rest(i).is_empty():
				edge.append(i)
		elif marked[i] == 0 and mine[i] == 0:
			var touches := false
			for j in nb[i]:
				if open[j] == 1:
					touches = true
					break
			if not touches:
				far.append(i)
	if edge.is_empty():
		return false
	var at := edge[rng.randi_range(0, edge.size() - 1)]
	var out := PackedInt32Array()
	for j in _rest(at):
		if mine[j] == 1:
			out.append(j)
	if out.is_empty() or far.size() < out.size():
		return false
	for m in out:
		var k := rng.randi_range(0, far.size() - 1)
		var to := far[k]
		far.remove_at(k)
		_shift(m, -1)
		_shift(to, 1)
	# A number that lost its last mine opens what is around it, as it would in play.
	for m in out:
		for j in nb[m]:
			if open[j] == 1 and num[j] == 0:
				for k in nb[j]:
					_open(k)
	return true


func _shift(i: int, by: int) -> void:
	mine[i] = 1 if by > 0 else 0
	for j in nb[i]:
		num[j] += by
		if open[j] == 1:
			_look(j)
