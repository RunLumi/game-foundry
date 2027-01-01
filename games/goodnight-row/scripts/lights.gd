extends RefCounted
## The rules of Goodnight Row, without a screen. A front is a set of windows; pressing one switches it and the
## windows directly above, below, left and right of it. Lights and presses are whole numbers read as bits, one
## bit per window, numbered row by row.
##
## Two facts carry everything: pressing a window twice changes nothing, and the order of presses never matters.
## So a house asks only WHICH windows to press, and the fewest presses can be worked out exactly.

const MOST := 8  # no front is wider or taller than this
const MOST_FREE := 12  # at most 2^12 answers are compared


## A front from "##./###" (rows from the top, "#" a window).
static func front(mask: String) -> Dictionary:
	var rows := mask.split("/")
	var f := {"w": rows[0].length(), "h": rows.size(), "cells": [], "at": {}, "toggle": []}
	for y in rows.size():
		for x in rows[y].length():
			if rows[y][x] == "#":
				f["at"][Vector2i(x, y)] = f["cells"].size()
				f["cells"].append(Vector2i(x, y))
	for c in f["cells"]:
		var bits := 0
		for n in around(f, c):
			bits |= 1 << int(f["at"][n])
		f["toggle"].append(bits)
	f["n"] = f["cells"].size()
	return f


## The window itself and its neighbours that exist: what one press switches.
static func around(f: Dictionary, c: Vector2i) -> Array:
	var out: Array = []
	for n in [c, c + Vector2i.UP, c + Vector2i.LEFT, c + Vector2i.RIGHT, c + Vector2i.DOWN]:
		if f["at"].has(n):
			out.append(n)
	return out


## Lights from "01./110" laid over the same front.
static func bits_of(f: Dictionary, rows_text: String) -> int:
	var rows := rows_text.split("/")
	var bits := 0
	for c in f["cells"]:
		if c.y < rows.size() and c.x < rows[c.y].length() and rows[c.y][c.x] == "1":
			bits |= 1 << int(f["at"][c])
	return bits


## The lights after these presses, starting from `start`.
static func lights(f: Dictionary, start: int, presses: int) -> int:
	var s := start
	for i in int(f["n"]):
		if presses >> i & 1:
			s ^= int(f["toggle"][i])
	return s


static func count(bits: int) -> int:
	var n := 0
	while bits != 0:
		bits &= bits - 1
		n += 1
	return n


## The windows to press, as bits, that make `state` dark with the fewest presses. -1 when it cannot be done.
static func shortest(f: Dictionary, state: int) -> int:
	var n := int(f["n"])
	var rows: Array = []
	for i in n:
		rows.append(int(f["toggle"][i]) | ((state >> i & 1) << n))  # the matrix is symmetric
	var pivots: Array = []
	var r := 0
	for col in n:
		var p := -1
		for i in range(r, n):
			if rows[i] >> col & 1:
				p = i
				break
		if p < 0:
			continue
		var held: int = rows[r]
		rows[r] = rows[p]
		rows[p] = held
		for i in n:
			if i != r and rows[i] >> col & 1:
				rows[i] ^= rows[r]
		pivots.append(col)
		r += 1
	var x := 0
	for i in n:
		if rows[i] >> n & 1:
			if i >= r:
				return -1
			x |= 1 << int(pivots[i])
	var free: Array = []
	for col in n:
		if not pivots.has(col):
			var v := 1 << col
			for i in r:
				if rows[i] >> col & 1:
					v |= 1 << int(pivots[i])
			free.append(v)
	if free.size() > MOST_FREE:
		return x
	var best := x
	var least := count(x)
	for pick in range(1, 1 << free.size()):
		var y := x
		for k in free.size():
			if pick >> k & 1:
				y ^= int(free[k])
		var c := count(y)
		if c < least:
			least = c
			best = y
	return best
