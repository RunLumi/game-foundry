extends RefCounted
## What can be played in Big Two, and what beats what. A card is a number from 0 to 51 in the order of the rules in
## force: rank times four plus the place of its suit, so the higher number is the higher card. Ranks run 3 to 2.
## Two sets of house rules. Hong Kong after pagat.com/climbing/bigtwo.html, without its dragon and its rule about the
## last card; of Manila that page gives the order of the suits, and the rest is one of several customs:
##   hk      suits diamonds, clubs, hearts, spades; a flush counts by its highest card; A2345 is the top straight,
##           then 23456, then 10JQKA down to 34567.
##   manila  suits clubs, spades, hearts, diamonds; a flush counts by its suit first; JQKA2 is the top straight,
##           34567 the lowest, and no straight goes round the corner.

const RANKS := ["3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A", "2"]
## Which suit (0 clubs, 1 diamonds, 2 hearts, 3 spades) has which place, lowest first.
const ORDER := {"hk": [1, 0, 2, 3], "manila": [0, 3, 2, 1]}
enum {SINGLE = 1, PAIR, TRIPLE, STRAIGHT, FLUSH, FULL, QUADS, ROYAL}
const STEP := 1000  # one kind of five cards above the next


## The printed card: suit * 13 + rank from 2 to ace, as cards.gd draws it.
static func face(c: int, rules: String) -> int:
	return ORDER[rules][c & 3] * 13 + ((c >> 2) + 1) % 13


## [kind, number of cards, strength], or [] when the cards are no play.
static func read(cards: Array, rules: String) -> Array:
	var s := cards.duplicate()
	s.sort()
	for i in range(1, s.size()):
		if s[i] == s[i - 1]:
			return []
	match s.size():
		1:
			return [SINGLE, 1, s[0]]
		2:
			return [PAIR, 2, s[1]] if s[0] >> 2 == s[1] >> 2 else []
		3:
			return [TRIPLE, 3, s[2]] if s[0] >> 2 == s[2] >> 2 else []
		5:
			return _five(s, rules)
	return []


static func _five(s: Array, rules: String) -> Array:
	var a: int = s[0] >> 2
	var b: int = s[1] >> 2
	var m: int = s[2] >> 2
	var d: int = s[3] >> 2
	var e: int = s[4] >> 2
	if a == d or b == e:
		return [QUADS, 5, QUADS * STEP + m]
	if a == b and d == e and (m == a or m == d):
		return [FULL, 5, FULL * STEP + m]
	var flush: bool = (s[0] & 3) == (s[1] & 3) and (s[1] & 3) == (s[2] & 3) and (s[2] & 3) == (s[3] & 3) and (s[3] & 3) == (s[4] & 3)
	var run := _run(a, b, m, d, e, rules)
	if run >= 0:
		var value: int = run * 4 + (s[4] & 3)
		return [ROYAL, 5, ROYAL * STEP + value] if flush else [STRAIGHT, 5, STRAIGHT * STEP + value]
	if flush:
		return [FLUSH, 5, FLUSH * STEP + (s[4] if rules == "hk" else (s[4] & 3) * 16 + e)]
	return []


## The height of a straight, or -1.
static func _run(a: int, b: int, c: int, d: int, e: int, rules: String) -> int:
	if b == a + 1 and c == a + 2 and d == a + 3 and e == a + 4:
		return a if e < 12 or rules == "manila" else -1
	if rules == "hk" and a == 0 and b == 1 and c == 2:
		if d == 11 and e == 12:
			return 21  # A2345
		if d == 3 and e == 12:
			return 20  # 23456
	return -1


static func beats(a: Array, b: Array) -> bool:
	return not a.is_empty() and not b.is_empty() and a[1] == b[1] and a[2] > b[2]


## The five ranks of every straight, lowest first.
static func windows(rules: String) -> Array:
	var out: Array = []
	for a in (9 if rules == "manila" else 8):
		out.append([a, a + 1, a + 2, a + 3, a + 4])
	if rules == "hk":
		out.append([0, 1, 2, 3, 12])
		out.append([0, 1, 2, 11, 12])
	return out


## Plays that beat `top` ([] to lead), weakest first. Singles, pairs, triples and straight flushes are complete;
## of straights, flushes, full houses and fours it gives the sensible ones (lowest side cards, every height).
static func options(hand: Array, top: Array, rules: String) -> Array:
	var size: int = 0 if top.is_empty() else top[1]
	var by: Array = []
	for _r in 13:
		by.append([])
	var h := hand.duplicate()
	h.sort()
	for c in h:
		by[c >> 2].append(c)
	var found: Array = []
	if size in [0, 1]:
		for c in h:
			found.append([c])
	if size in [0, 2]:
		for g in by:
			for j in range(1, g.size()):
				for i in j:
					found.append([g[i], g[j]])
	if size in [0, 3]:
		for g in by:
			if g.size() == 3:
				found.append(g.duplicate())
			elif g.size() == 4:
				for skip in range(3, -1, -1):
					var three: Array = g.duplicate()
					three.remove_at(skip)
					found.append(three)
	if size in [0, 5] and h.size() >= 5:
		_fives(h, by, rules, found)
	var rated: Array = []
	for o in found:
		var r := read(o, rules)
		if size == 0 or beats(r, top):
			rated.append([r[1] * 100000 + r[2], o])
	rated.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0] if x[0] != y[0] else x[1] < y[1])
	return rated.map(func(x: Array) -> Array: return x[1])


static func _fives(h: Array, by: Array, rules: String, found: Array) -> void:
	for w in windows(rules):
		if w.any(func(r: int) -> bool: return by[r].is_empty()):
			continue
		for high in by[w[4]]:
			var run: Array = [by[w[0]][0], by[w[1]][0], by[w[2]][0], by[w[3]][0], high]
			if read(run, rules)[0] == ROYAL:
				# The lowest cards happen to be of one suit: a plain straight needs another one.
				for i in 4:
					if by[w[i]].size() > 1:
						var plain := run.duplicate()
						plain[i] = by[w[i]][1]
						found.append(plain)
						break
			if not run in found:
				found.append(run)
		for p in 4:
			var same: Array = w.map(func(r: int) -> int: return r * 4 + p)
			if same.all(func(c: int) -> bool: return c in h) and not found.any(func(o: Array) -> bool: return o.size() == 5 and same.all(func(c: int) -> bool: return c in o)):
				found.append(same)
	for p in 4:
		var suit: Array = h.filter(func(c: int) -> bool: return c & 3 == p)
		for k in range(4, suit.size()):
			var five: Array = suit.slice(0, 4) + [suit[k]]
			if not found.any(func(o: Array) -> bool: return o.size() == 5 and five.all(func(c: int) -> bool: return c in o)):
				found.append(five)
	for r in 13:
		if by[r].size() >= 3:
			for q in 13:
				if q != r and by[q].size() >= 2:
					found.append(by[r].slice(0, 3) + by[q].slice(0, 2))
		if by[r].size() == 4:
			for c in h:
				if c >> 2 != r:
					found.append(by[r] + [c])


## Could somebody who holds five or more, or `most` cards, of `unseen` beat this play?
static func can_be_beaten(play: Array, unseen: Array, most: int, rules: String) -> bool:
	return play[1] <= most and not options(unseen, play, rules).is_empty()


## The cards of a play in the order they are laid down: alike ones first, then upwards.
static func laid(cards: Array, rules: String) -> Array:
	var s := cards.duplicate()
	s.sort()
	var r := read(s, rules)
	if not r.is_empty() and r[0] in [FULL, QUADS]:
		var main: int = r[2] % STEP
		return s.filter(func(c: int) -> bool: return c >> 2 == main) + s.filter(func(c: int) -> bool: return c >> 2 != main)
	if not r.is_empty() and r[0] in [STRAIGHT, ROYAL] and (r[2] % STEP) / 4 >= 20:
		var wrap := s.filter(func(c: int) -> bool: return c >> 2 >= 11)
		return wrap + s.filter(func(c: int) -> bool: return c >> 2 < 11)
	return s
