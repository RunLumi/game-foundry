## Shared tokens and copy for Checkers Porch (DESIGN.md §Visual system). Data only.
extends RefCounted

const I18n = preload("res://scripts/i18n.gd")

const HAINT := Color("#2E4A5C")
const HAINT_DEEP := Color("#24394A")
const EDGE := Color("#4E6B7D")
const IVORY := Color("#FBF6EC")
const MIST := Color("#D9E4E8")
const BOARD_LIGHT := Color("#F2E6CF")
const BOARD_DARK := Color("#7A2E26")
const BOARD_DARK_LIT := Color("#9A3C32")
const INK := Color("#1E1B18")
const BRASS := Color("#E8B84A")
const BRASS_EDGE := Color("#8F6B22")
const LANTERN := Color("#F2C36B")
const RING_LIGHT := Color("#C4B291")
const RING_DARK := Color("#5A4E42")
const SHADOW := Color(0, 0, 0, 0.35)

const FONT_DISPLAY := "res://fonts/Alegreya-Variable.ttf"
const FONT_UI := "res://fonts/Nunito-Variable.ttf"

## By level number (ai.gd). Names stay the same in every language; the rest is translated.
const NEIGHBOURS := ["June", "Walt", "Rosa", "Pearl", "Otis", "Hank"]
const TEMPERAMENTS := ["Easy", "Hard", "Very hard", "Beginner", "Expert", "Medium"]
const COACH := [
	"Tap one of your dark pieces. The ones that can move are ringed.",
	"Tap a dotted square to move there.",
	"If you can jump, you must. The board shows which pieces can.",
]
const JUMP_REQUIRED := "A jump is available. You must take it."
const NO_MOVE := "That piece has no move."
const THINKING := "%s is thinking…"
const YOUR_MOVE := "Your move."
const JUMP_STATUS := "Jump required."
const NEW_GAME_CONFIRM := "Start a new game? This game will not be counted."
const HOW_TO := "Dark moves first, from the bottom. Men step one diagonal square forward; kings step one diagonal square in any direction. Tap a piece, then a dotted square. If you can jump, you must: take an enemy piece by landing on the empty square beyond it. A multi-jump must be finished, and a man that reaches the far row is crowned and its move ends there. You win when the other side has no piece or no legal move. A draw comes after 80 moves with no capture and no man moved, or when the same position comes up three times."
const NO_ADS := "No ads, no account. Plays offline. Sends anonymous usage statistics (you can switch this off)."


static func name_of(level: int) -> String:
	return NEIGHBOURS[clampi(level, 0, NEIGHBOURS.size() - 1)]


static func temperament(level: int) -> String:
	return I18n.t(TEMPERAMENTS[clampi(level, 0, TEMPERAMENTS.size() - 1)])


## A small count: a word in English, digits in every other language.
static func count(n: int) -> String:
	const WORDS := ["none", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve"]
	return WORDS[n] if n >= 0 and n < WORDS.size() and TranslationServer.get_locale().begins_with("en") else str(n)
