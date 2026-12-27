extends RefCounted
## The two games of this table. Both share the cards, the stock, the pile, undo, hints and Go back;
## this is what differs. The scripts under "rules", "solver" and "deals" have the same functions.

const TRIPEAKS := "tripeaks"
const GOLF := "golf"
const IDS := [TRIPEAKS, GOLF]
const TABLE := {
	TRIPEAKS: {
		"name": "TriPeaks", "title": "TriPeaks Table",
		"rules": preload("res://scripts/rules.gd"),
		"solver": preload("res://scripts/solver.gd"),
		"deals": preload("res://scripts/deals.gd"),
		"coach": ["Tap an open card one higher or lower.", "Nothing fits? Tap the stock.", "Clear all three peaks."],
	},
	GOLF: {
		"name": "Golf", "title": "Golf Solitaire",
		"rules": preload("res://scripts/golf_rules.gd"),
		"solver": preload("res://scripts/golf_solver.gd"),
		"deals": preload("res://scripts/golf_deals.gd"),
		"coach": ["Tap an open card one higher or lower.", "Nothing fits? Tap the stock.", "Clear all seven columns."],
	},
}
