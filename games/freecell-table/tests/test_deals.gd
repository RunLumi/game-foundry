extends SceneTree
## The numbered deals: 9,999 on offer, and the search that gives the hints wins them from the
## start; every winning line is played through with the table's rules. All of them were checked
## with tools/prove_deals.gd; here a sample, in both settings of "Send safe cards home".
const R = preload("res://scripts/rules.gd")
const Solver = preload("res://scripts/solver.gd")
const Deals = preload("res://scripts/deals.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _plays(start: Dictionary, line: Array, settled: bool) -> bool:
	var st := R.settle_all(start) if settled else start
	for m in line:
		if not R.can_move(st, m):
			return false
		st = R.apply(st, m)
		if settled:
			st = R.settle_all(st)
	return R.won(st)


func _initialize() -> void:
	var offered := 0
	var n := 0
	while true:
		var next := Deals.next_after(n)
		if next <= n:
			break
		expect(next == n + 1 or range(n + 1, next).all(func(k: int) -> bool: return not Deals.winnable(k)), "after %d comes the next deal on offer" % n)
		expect(Deals.before(next) == n, "and back again from %d" % next)
		n = next
		offered += 1
	expect(offered == 9999 and n == Deals.LAST, "the listing says 9,999 deals (%d)" % offered)
	expect(Deals.next_after(Deals.LAST) == 1 and Deals.next_after(500000) == 1, "after the last deal the numbers start again")
	expect(Deals.before(1) == 0 and Deals.before(500000) == Deals.LAST, "nothing before deal 1; an old high number leads back to the last")
	# Deals 1 to 200, and the neighbours of the ones left out.
	var sample: Array = range(1, 201)
	for k in Deals.LEFT_OUT:
		sample.append(Deals.next_after(k))
	for k in sample:
		if not Deals.winnable(k):
			continue
		var line := Solver.solve(R.deal(k), Solver.TRY_LIMIT, true)
		expect(not line.is_empty() and _plays(R.deal(k), line, true), "deal %d is won from the start" % k)
	# With "Send safe cards home" off the line spells those moves out, so the promise holds there too.
	for k in range(1, 61):
		expect(_plays(R.deal(k), Solver.solve(R.deal(k)), false), "deal %d is won with the switch off" % k)
	for k in [914, 966, 1366, 1903, 1980, 2175, 2294]:
		expect(_plays(R.deal(k), Solver.solve(R.deal(k)), false), "deal %d too: a search without safe moves gave up on it" % k)
	var ending := {"cols": [[11, 12], [24, 25], [37, 38], [50, 51], [10, 23, 36, 49], [], [], []], "cells": [-1, -1, -1, -1], "found": [10, 10, 10, 10]}
	expect(not Solver.solve(ending, 7000, true).is_empty(), "an easy ending is won")
	var s := Solver.new()
	s.begin(R.deal(11982))
	expect(s.search(7000) != Solver.UNSURE or s.total == 7000, "a search stops at its limit")
	print("test_deals: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
