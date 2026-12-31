extends RefCounted
## Sentences that depend on a direction or a number, each a whole sentence for translators.

const I18n = preload("res://scripts/i18n.gd")
const LARGER := {
	"lower": "The lower piece is larger.", "upper": "The upper piece is larger.",
	"left": "The left piece is larger.", "right": "The right piece is larger.",
}
const MOVES := {
	"lower": "Move the line down", "upper": "Move the line up",
	"left": "Move the line left", "right": "Move the line right",
}
const LEANS := {
	"lower": "Flat cuts: your lower piece comes out larger, by %s points on average.",
	"upper": "Flat cuts: your upper piece comes out larger, by %s points on average.",
	"left": "Steep cuts: your left piece comes out larger, by %s points on average.",
	"right": "Steep cuts: your right piece comes out larger, by %s points on average.",
}


static func larger(side: String) -> String:
	return I18n.t(LARGER[side])


static func move(side: String) -> String:
	return I18n.t(MOVES[side])


## One decimal; hundredths only when they matter (the target 1.75).
static func number(value: float) -> String:
	var hundredths := roundi(value * 100.0)
	return "%.2f" % value if hundredths % 10 != 0 else ("%.1f" % value if hundredths % 100 != 0 else str(roundi(value)))


static func range_line(target: float) -> String:
	return I18n.t("Each piece: %s to %s") % [number(50.0 - target) + "%", number(50.0 + target) + "%"]


static func off_half(error: float) -> String:
	return I18n.t("%s points off half") % ("%.1f" % error)
