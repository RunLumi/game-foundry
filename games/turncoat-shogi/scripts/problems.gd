extends RefCounted
## Small knots: 60 checkmate problems on the 5x5 table (DESIGN.md "Small knots: 60").
## You move first, and every move of yours must give check. Their king is the only piece they
## must keep; they may answer with any legal move, drops from their pocket included. The data
## block is written by tools/make_problems.py. The solver below is pure (no UI, no autoload)
## and works on rules.gd states; it only calls the contract functions of rules.gd.

const R = preload("res://scripts/rules.gd")
const CHAPTERS := ["First fittings", "From the pocket", "Turned over", "Two moves", "Give one up", "Three moves"]
const PER_CHAPTER := 10
const N := 5
const DROP := 81
const PAWN := 1
const MEMO_LIMIT := 200000

# BEGIN GENERATED PROBLEMS (tools/make_problems.py)
const LIST := [
	{"chapter": 0, "board": [0, 0, 24, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], "hand": [0, 0, 0, 0, 0, 1, 0, 0], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 1, "first": 11015},  # 00 First fittings
	{"chapter": 0, "board": [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 24, 0, 0, 0, 0, 0, 0, 0, 0, 2, 0], "hand": [0, 0, 1, 0, 0, 0, 0, 0], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 1, "first": 10648},  # 01 First fittings
	{"chapter": 0, "board": [0, 0, 0, 0, 0, 0, 0, 0, 0, 24, 0, 0, 0, 0, 0, 0, 7, 0, 0, 0, 0, 0, 0, 2, 0], "hand": [0, 0, 0, 0, 0, 0, 0, 0], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 1, "first": 2067},  # 02 First fittings
	{"chapter": 0, "board": [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 24, 0, 5, 0, 0, 0, 7, 0, 0, 0, 0, 0, 0, 0, 0], "hand": [0, 0, 0, 0, 0, 0, 0, 0], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 1, "first": 1547},  # 03 First fittings
	{"chapter": 0, "board": [0, 0, 0, 0, 24, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 6, 7, 0, 0], "hand": [0, 0, 0, 0, 0, 0, 0, 0], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 1, "first": 19202},  # 04 First fittings
	{"chapter": 0, "board": [0, 0, 0, 0, 24, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 3, 0, 0, 0, 7, 0], "hand": [0, 0, 0, 0, 0, 0, 0, 0], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 1, "first": 18824},  # 05 First fittings
	{"chapter": 0, "board": [0, 0, 0, 0, 24, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0], "hand": [0, 0, 0, 0, 0, 1, 0, 0], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 1, "first": 11017},  # 06 First fittings
	{"chapter": 0, "board": [0, 0, 24, 0, 0, 0, 0, 0, 0, 0, 0, 5, 0, 4, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], "hand": [0, 0, 0, 0, 0, 0, 0, 0], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 1, "first": 1415},  # 07 First fittings
	{"chapter": 0, "board": [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 4, 24, 0, 0, 0, 0, 0, 0, 0, 0, 0, 5], "hand": [0, 0, 0, 0, 0, 0, 0, 0], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 1, "first": 3091},  # 08 First fittings
	{"chapter": 0, "board": [0, 0, 0, 6, 0, 0, 7, 0, 0, 0, 24, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], "hand": [0, 0, 0, 0, 0, 0, 0, 0], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 1, "first": 16779},  # 09 First fittings
	{"chapter": 1, "board": [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 24, 0, 0, 0, 0, 6, 0, 0, 0, 6, 0], "hand": [0, 0, 0, 0, 0, 1, 0, 0], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 1, "first": 11021},  # 10 From the pocket
	{"chapter": 1, "board": [0, 0, 0, 0, 0, 0, 0, 0, 0, 24, 0, 0, 0, 2, 0, 0, 0, 0, 5, 0, 0, 0, 0, 0, 0], "hand": [0, 0, 0, 0, 0, 1, 0, 0], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 1, "first": 11016},  # 11 From the pocket
	{"chapter": 1, "board": [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 24, 0, 0, 0, 0, 0, 2, 0, 0, 0, 4, 0, 0, 0, 0], "hand": [0, 0, 0, 0, 0, 1, 0, 0], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 1, "first": 11019},  # 12 From the pocket
	{"chapter": 1, "board": [0, 0, 0, 0, 24, 0, 0, 7, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], "hand": [0, 0, 0, 0, 1, 0, 0, 0], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 1, "first": 10889},  # 13 From the pocket
	{"chapter": 1, "board": [0, 0, 0, 24, 0, 0, 0, 0, 0, 0, 0, 0, 0, 4, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], "hand": [0, 0, 0, 0, 1, 0, 0, 0], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 1, "first": 10888},  # 14 From the pocket
	{"chapter": 1, "board": [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 24, 21, 4, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], "hand": [0, 0, 0, 0, 0, 0, 0, 1], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 1, "first": 11264},  # 15 From the pocket
	{"chapter": 1, "board": [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 24, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 6, 0], "hand": [0, 0, 0, 0, 0, 0, 0, 1], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 1, "first": 11269},  # 16 From the pocket
	{"chapter": 1, "board": [0, 0, 0, 0, 0, 0, 0, 0, 0, 24, 0, 0, 0, 0, 0, 0, 6, 0, 0, 0, 0, 0, 0, 0, 3], "hand": [0, 0, 0, 0, 0, 0, 0, 1], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 1, "first": 11268},  # 17 From the pocket
	{"chapter": 1, "board": [24, 0, 0, 0, 0, 0, 7, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 6], "hand": [0, 0, 0, 1, 0, 0, 0, 0], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 1, "first": 10763},  # 18 From the pocket
	{"chapter": 1, "board": [0, 0, 0, 0, 0, 0, 7, 0, 0, 0, 0, 0, 0, 24, 0, 0, 0, 0, 0, 0, 0, 0, 0, 4, 0], "hand": [0, 0, 0, 0, 1, 0, 0, 0], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 1, "first": 10898},  # 19 From the pocket
	{"chapter": 2, "board": [0, 0, 0, 0, 24, 0, 0, 0, 0, 17, 0, 0, 0, 0, 0, 0, 0, 7, 0, 0, 0, 0, 0, 0, 0], "hand": [0, 0, 0, 0, 0, 0, 0, 0], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 1, "first": 18562},  # 20 Turned over
	{"chapter": 2, "board": [0, 0, 0, 0, 24, 0, 0, 0, 0, 0, 0, 0, 7, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], "hand": [0, 0, 0, 0, 0, 0, 0, 0], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 1, "first": 17922},  # 21 Turned over
	{"chapter": 2, "board": [0, 0, 0, 7, 0, 0, 0, 0, 0, 6, 0, 0, 0, 0, 24, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], "hand": [0, 0, 0, 0, 0, 0, 0, 0], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 1, "first": 16781},  # 22 Turned over
	{"chapter": 2, "board": [0, 0, 0, 24, 4, 0, 0, 0, 0, 0, 0, 0, 4, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], "hand": [0, 0, 0, 0, 0, 0, 0, 0], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 1, "first": 16904},  # 23 Turned over
	{"chapter": 2, "board": [0, 0, 4, 0, 24, 0, 0, 0, 0, 0, 0, 0, 0, 7, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], "hand": [0, 0, 0, 0, 0, 0, 0, 0], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 1, "first": 16648},  # 24 Turned over
	{"chapter": 2, "board": [0, 0, 0, 24, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 5, 0, 0, 0, 0, 0, 0, 7, 0, 0, 0], "hand": [0, 0, 0, 0, 0, 0, 0, 0], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 1, "first": 19073},  # 25 Turned over
	{"chapter": 2, "board": [0, 0, 0, 0, 0, 0, 0, 4, 4, 24, 0, 0, 5, 0, 21, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], "hand": [0, 0, 0, 0, 0, 0, 0, 0], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 1, "first": 899},  # 26 Turned over
	{"chapter": 2, "board": [0, 0, 0, 0, 0, 0, 0, 4, 4, 24, 23, 0, 0, 0, 0, 0, 0, 0, 7, 0, 0, 0, 0, 0, 0], "hand": [0, 0, 0, 0, 0, 0, 0, 0], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 1, "first": 899},  # 27 Turned over
	{"chapter": 2, "board": [0, 0, 0, 0, 19, 0, 0, 4, 0, 24, 0, 0, 0, 0, 0, 0, 0, 0, 15, 0, 0, 0, 0, 0, 0], "hand": [0, 0, 0, 0, 0, 0, 0, 0], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 1, "first": 899},  # 28 Turned over
	{"chapter": 2, "board": [0, 0, 0, 0, 23, 0, 7, 0, 4, 24, 0, 0, 0, 0, 20, 0, 0, 0, 0, 0, 0, 0, 0, 7, 0], "hand": [0, 0, 0, 0, 0, 0, 0, 0], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 1, "first": 1027},  # 29 Turned over
	{"chapter": 3, "board": [0, 0, 0, 0, 0, 24, 0, 0, 0, 0, 0, 0, 0, 0, 0, 3, 7, 0, 0, 0, 0, 0, 0, 0, 0], "hand": [0, 0, 0, 0, 0, 0, 0, 0], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 2, "first": 18310},  # 30 Two moves
	{"chapter": 3, "board": [0, 0, 0, 0, 0, 24, 0, 0, 0, 0, 0, 0, 0, 7, 0, 0, 0, 5, 0, 0, 0, 0, 0, 0, 0], "hand": [0, 0, 0, 0, 0, 0, 0, 0], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 2, "first": 2187},  # 31 Two moves
	{"chapter": 3, "board": [0, 0, 0, 0, 0, 0, 0, 0, 24, 0, 7, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 7, 0, 0, 0], "hand": [0, 0, 0, 0, 0, 0, 0, 0], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 2, "first": 2694},  # 32 Two moves
	{"chapter": 3, "board": [0, 0, 24, 0, 0, 0, 7, 0, 0, 7, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], "hand": [0, 0, 0, 0, 0, 0, 0, 0], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 2, "first": 1159},  # 33 Two moves
	{"chapter": 3, "board": [0, 0, 0, 0, 7, 24, 0, 6, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], "hand": [0, 0, 0, 0, 0, 0, 0, 0], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 2, "first": 16897},  # 34 Two moves
	{"chapter": 3, "board": [0, 0, 0, 24, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 7, 0, 0, 0, 0, 0, 7, 0, 0], "hand": [0, 0, 0, 0, 0, 0, 0, 0], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 2, "first": 2066},  # 35 Two moves
	{"chapter": 3, "board": [0, 0, 0, 24, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 7, 0, 0, 0, 0, 0, 0, 0], "hand": [0, 0, 1, 0, 0, 0, 0, 0], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 2, "first": 10647},  # 36 Two moves
	{"chapter": 3, "board": [24, 0, 0, 0, 6, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], "hand": [0, 0, 0, 0, 0, 0, 0, 1], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 2, "first": 16908},  # 37 Two moves
	{"chapter": 3, "board": [0, 7, 0, 0, 0, 0, 0, 0, 24, 0, 0, 0, 7, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], "hand": [0, 0, 0, 0, 0, 0, 0, 0], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 2, "first": 16518},  # 38 Two moves
	{"chapter": 3, "board": [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 24, 0, 0, 0, 0, 0, 0, 5, 0, 6, 0, 0, 0, 0, 0], "hand": [0, 0, 0, 0, 0, 0, 0, 1], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 2, "first": 11264},  # 39 Two moves
	{"chapter": 4, "board": [0, 0, 0, 21, 24, 0, 0, 0, 0, 0, 0, 0, 0, 0, 5, 0, 0, 0, 0, 0, 0, 0, 0, 2, 0], "hand": [0, 0, 0, 0, 0, 0, 0, 0], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 2, "first": 19331},  # 40 Give one up
	{"chapter": 4, "board": [0, 0, 0, 20, 24, 0, 0, 0, 0, 0, 0, 0, 3, 4, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], "hand": [0, 0, 0, 0, 0, 0, 0, 0], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 2, "first": 17923},  # 41 Give one up
	{"chapter": 4, "board": [0, 7, 21, 24, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0], "hand": [0, 0, 0, 0, 0, 0, 0, 0], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 2, "first": 16514},  # 42 Give one up
	{"chapter": 4, "board": [0, 0, 24, 21, 0, 0, 0, 0, 0, 0, 0, 0, 5, 0, 3, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], "hand": [0, 0, 0, 0, 0, 0, 0, 0], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 2, "first": 18179},  # 43 Give one up
	{"chapter": 4, "board": [0, 0, 0, 24, 21, 7, 0, 0, 0, 0, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], "hand": [0, 0, 0, 0, 0, 0, 0, 0], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 2, "first": 18052},  # 44 Give one up
	{"chapter": 4, "board": [0, 0, 0, 6, 0, 0, 24, 0, 0, 0, 0, 0, 0, 0, 0, 6, 0, 0, 0, 0, 0, 0, 7, 0, 0], "hand": [0, 0, 0, 0, 0, 0, 0, 0], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 2, "first": 19202},  # 45 Give one up
	{"chapter": 4, "board": [0, 0, 0, 24, 0, 0, 7, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], "hand": [0, 0, 0, 0, 0, 1, 0, 0], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 2, "first": 17282},  # 46 Give one up
	{"chapter": 4, "board": [0, 0, 0, 0, 0, 24, 0, 0, 0, 0, 0, 0, 4, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], "hand": [0, 0, 0, 0, 1, 1, 0, 0], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 2, "first": 10881},  # 47 Give one up
	{"chapter": 4, "board": [0, 0, 0, 0, 0, 0, 0, 0, 0, 24, 0, 0, 6, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], "hand": [0, 0, 0, 0, 0, 1, 1, 0], "their": [0, 0, 0, 0, 1, 0, 0, 0], "n": 2, "first": 11139},  # 48 Give one up
	{"chapter": 4, "board": [0, 0, 7, 0, 0, 0, 0, 0, 0, 24, 0, 0, 0, 0, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 0], "hand": [0, 0, 0, 0, 0, 1, 0, 0], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 2, "first": 16643},  # 49 Give one up
	{"chapter": 5, "board": [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 6, 0, 24, 0, 0, 4, 0, 0, 0, 0, 5, 0, 0], "hand": [0, 0, 0, 0, 0, 0, 0, 0], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 3, "first": 2834},  # 50 Three moves
	{"chapter": 5, "board": [0, 0, 0, 0, 0, 0, 0, 0, 24, 0, 0, 0, 21, 0, 0, 0, 5, 4, 0, 0, 0, 0, 0, 0, 0], "hand": [0, 0, 0, 0, 0, 0, 0, 0], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 3, "first": 2060},  # 51 Three moves
	{"chapter": 5, "board": [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 24, 0, 5, 7, 0, 0, 7, 0, 0, 0, 0], "hand": [0, 0, 0, 0, 0, 0, 0, 0], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 3, "first": 2584},  # 52 Three moves
	{"chapter": 5, "board": [0, 0, 0, 0, 7, 0, 0, 0, 0, 0, 24, 0, 0, 0, 23, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], "hand": [0, 0, 0, 0, 0, 0, 0, 0], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 3, "first": 16910},  # 53 Three moves
	{"chapter": 5, "board": [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 24, 0, 0, 0, 0, 21, 2, 0, 0, 0, 0, 0, 0, 0, 0], "hand": [0, 0, 0, 0, 0, 0, 0, 1], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 3, "first": 11275},  # 54 Three moves
	{"chapter": 5, "board": [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 4, 0, 24, 0, 0, 0, 0, 0, 0, 0, 0, 5, 0], "hand": [0, 0, 0, 0, 1, 0, 0, 0], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 3, "first": 2962},  # 55 Three moves
	{"chapter": 5, "board": [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 24, 4, 0, 0, 0, 0, 0, 0, 0, 0, 0, 6, 0, 0], "hand": [0, 0, 0, 0, 0, 1, 0, 0], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 3, "first": 11024},  # 56 Three moves
	{"chapter": 5, "board": [0, 0, 7, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 24, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], "hand": [0, 0, 1, 0, 0, 0, 0, 0], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 3, "first": 10647},  # 57 Three moves
	{"chapter": 5, "board": [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 24, 0, 0, 7, 0, 0, 7, 0, 0, 0, 0, 0, 0], "hand": [0, 0, 0, 0, 0, 1, 0, 0], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 3, "first": 11021},  # 58 Three moves
	{"chapter": 5, "board": [0, 0, 0, 7, 0, 0, 0, 0, 0, 0, 0, 24, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], "hand": [0, 0, 0, 0, 0, 0, 0, 1], "their": [0, 0, 0, 0, 0, 0, 0, 0], "n": 3, "first": 16781},  # 59 Three moves
]
# END GENERATED PROBLEMS

static var _memo: Dictionary = {}


static func count() -> int:
	return LIST.size()


static func chapter_of(i: int) -> int:
	return int(LIST[i]["chapter"])


## Moves of ours allowed in knot i.
static func moves_of(i: int) -> int:
	return int(LIST[i]["n"])


static func start(i: int) -> Dictionary:
	var p: Dictionary = LIST[i]
	return R.from_position(N, p["board"], p["hand"], p["their"], 0)


## Legal replay of a saved log; {} if anything is garbage, not legal, or not a check of ours.
static func replay(i: int, log: Variant) -> Dictionary:
	if typeof(log) != TYPE_ARRAY or (log as Array).size() > 2 * moves_of(i) - 1:
		return {}
	var st := start(i)
	for raw in log:
		var code := _code(raw)
		if code < 0 or st.over != "":
			return {}
		var pair := _copy(st)
		var b: PackedInt32Array = pair[0]
		var h: Array = pair[1]
		var allowed := _checks(b, h) if int(st.turn) == 0 else _replies(b, h)
		if not allowed.has(code):
			return {}
		var nxt := R.play(st, code)
		if is_same(nxt, st):
			return {}
		st = nxt
	return st


## "play", "solved" (their king is mated) or "failed" (out of moves, or no forced mate any more).
static func status(i: int, st: Dictionary) -> String:
	if (st.log as Array).is_empty():
		return "play"
	var pair := _copy(st)
	var b: PackedInt32Array = pair[0]
	var h: Array = pair[1]
	if int(st.turn) == 1:
		return "solved" if _replies(b, h).is_empty() else "play"
	var k := moves_of(i) - ((st.log as Array).size() >> 1)
	if k <= 0:
		return "failed"
	return "play" if _mate_in(b, h, k) else "failed"


## True when move m is a check of ours that forces mate within the moves left.
static func works(i: int, st: Dictionary, m: int) -> bool:
	if st.over != "" or int(st.turn) != 0:
		return false
	var k := moves_of(i) - ((st.log as Array).size() >> 1)
	if k <= 0:
		return false
	var pair := _copy(st)
	var b: PackedInt32Array = pair[0]
	var h: Array = pair[1]
	return _checks(b, h).has(m) and _first_ok(b, h, m, k)


## The move that works in the position, or -1 (their turn, or none left).
static func hint(i: int, st: Dictionary) -> int:
	if st.over != "" or int(st.turn) != 0:
		return -1
	var k := moves_of(i) - ((st.log as Array).size() >> 1)
	if k <= 0:
		return -1
	var pair := _copy(st)
	var b: PackedInt32Array = pair[0]
	var h: Array = pair[1]
	for m in _checks(b, h):
		if _first_ok(b, h, m, k):
			return m
	return -1


## Their reply to the check just played: the longest defence if that check works, else a reply
## after which no forced mate is left. -1 when there is no legal reply (mate).
static func answer(i: int, st: Dictionary) -> int:
	if int(st.turn) != 1 or (st.log as Array).is_empty():
		return -1
	var pair := _copy(st)
	var b: PackedInt32Array = pair[0]
	var h: Array = pair[1]
	var rs := _replies(b, h)
	if rs.is_empty():
		return -1
	var j := moves_of(i) - (((st.log as Array).size() + 1) >> 1)
	if _forced(b, h, j):
		var best := -1
		var best_d := -1
		for r in rs:
			var cap := R.apply_fast(b, h, r, 1)
			var d := 1
			while d < j and not _mate_in(b, h, d):
				d += 1
			R.undo_fast(b, h, r, 1, cap)
			if d > best_d:
				best_d = d
				best = r
		return best
	for r in rs:
		var cap := R.apply_fast(b, h, r, 1)
		var mated := _mate_in(b, h, j)
		R.undo_fast(b, h, r, 1, cap)
		if not mated:
			return r
	return rs[0]


## Why their reply st-escapes: "take" (the checker is captured), "step" (the king moves),
## "block" (a piece goes between), or "" when the reply is not legal.
static func why_failed(i: int, st: Dictionary, reply: int) -> String:
	if int(st.turn) != 1:
		return ""
	var pair := _copy(st)
	var b: PackedInt32Array = pair[0]
	var h: Array = pair[1]
	if not _replies(b, h).has(reply):
		return ""
	if R.checkers(st).has(R.to_of(reply)):
		return "take"
	if R.from_of(reply) == R.king_square(st.board, 1):
		return "step"
	return "block"


## Shortest forced mate for our side from the start, or 0 when none within the knot's moves.
static func shortest(i: int) -> int:
	var st := start(i)
	var pair := _copy(st)
	var b: PackedInt32Array = pair[0]
	var h: Array = pair[1]
	for k in range(1, moves_of(i) + 1):
		if _mate_in(b, h, k):
			return k
	return 0


# ---- internals: work on copies, restore every board they change -----------------------------

static func _code(raw: Variant) -> int:
	if typeof(raw) == TYPE_INT and int(raw) >= 0 and int(raw) < 1 << 21:
		return int(raw)
	if typeof(raw) == TYPE_FLOAT and raw == floor(raw) and raw >= 0.0 and raw < 2097152.0:
		return int(raw)
	return -1


static func _copy(st: Dictionary) -> Array:
	var hs: Array = st.hands
	return [(st.board as PackedInt32Array).duplicate(), [hs[0].duplicate(), hs[1].duplicate()]]


## Legal for the side to move: nothing leaves their king in check, and a pawn of ours may not be
## dropped to give mate at once. The board and hands are restored.
static func _legal(board: PackedInt32Array, hands: Array, m: int, side: int) -> bool:
	var ks := R.king_square(board, 1)
	var cap := R.apply_fast(board, hands, m, side)
	var ok := true
	if side == 1:
		var k := R.to_of(m) if R.from_of(m) == ks else ks
		ok = k < 0 or not R.attacked(board, N, k, 0)
	elif R.type_of_drop(m) == PAWN and ks >= 0 and R.attacked(board, N, ks, 0):
		ok = _has_reply(board, hands)
	R.undo_fast(board, hands, m, side, cap)
	return ok


static func _has_reply(board: PackedInt32Array, hands: Array) -> bool:
	for m in R.pseudo_moves(board, hands, N, 1):
		if _legal(board, hands, m, 1):
			return true
	return false


static func _replies(board: PackedInt32Array, hands: Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	for m in R.pseudo_moves(board, hands, N, 1):
		if _legal(board, hands, m, 1):
			out.append(m)
	return out


## Legal moves of ours that give check.
static func _checks(board: PackedInt32Array, hands: Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	for m in R.pseudo_moves(board, hands, N, 0):
		var cap := R.apply_fast(board, hands, m, 0)
		var ks := R.king_square(board, 1)
		var gives := ks >= 0 and R.attacked(board, N, ks, 0)
		R.undo_fast(board, hands, m, 0, cap)
		if gives and _legal(board, hands, m, 0):
			out.append(m)
	return out


## Our move m (already a check) forces mate within k of our moves, counting m.
static func _first_ok(board: PackedInt32Array, hands: Array, m: int, k: int) -> bool:
	var cap := R.apply_fast(board, hands, m, 0)
	var ok := _forced(board, hands, k - 1)
	R.undo_fast(board, hands, m, 0, cap)
	return ok


## Their turn right after our check: every reply lets us mate within j more moves of ours.
static func _forced(board: PackedInt32Array, hands: Array, j: int) -> bool:
	var rs := _replies(board, hands)
	if rs.is_empty():
		return true
	if j <= 0:
		return false
	for r in rs:
		var cap := R.apply_fast(board, hands, r, 1)
		var ok := _mate_in(board, hands, j)
		R.undo_fast(board, hands, r, 1, cap)
		if not ok:
			return false
	return true


## Our turn: some check forces mate within k of our moves.
static func _mate_in(board: PackedInt32Array, hands: Array, k: int) -> bool:
	if k <= 0:
		return false
	var key := hash([board, hands[0], hands[1], k])
	if _memo.has(key):
		return _memo[key]
	if _memo.size() > MEMO_LIMIT:
		_memo.clear()
	var res := false
	for m in _checks(board, hands):
		var cap := R.apply_fast(board, hands, m, 0)
		var ok := _forced(board, hands, k - 1)
		R.undo_fast(board, hands, m, 0, cap)
		if ok:
			res = true
			break
	_memo[key] = res
	return res
