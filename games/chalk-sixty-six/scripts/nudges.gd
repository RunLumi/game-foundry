extends RefCounted
## Return notes (DESIGN.md, Return notes). Five kinds, each earned by what really lies on the
## table or stands on the slate when the player leaves, and each line true of exactly that:
##   "open_hand"     a hand left in the middle, the talon open and not used up;
##   "closed_talon"  a hand left in the middle after the talon was closed;
##   "bummerl_lost"  the Bummerl has just been lost and no new one is begun;
##   "bummerl_won"   the Bummerl has just been won and no new one is begun;
##   "pack"          a hand is finished, the Bummerl goes on, and "Open the pack" was never
##                   opened for that hand.
## Anything else (no card played yet, a hand being played out after the talon ran out, a hand
## finished whose pack was looked at) earns nothing.
##
## The lines carry no number: not the score, not the card points, not a count of anything
## (AGENTS.md: no progress numbers on the lock screen). They name no person and no activity that
## the game does not have: nobody watches the table while the player is away.
## The caps (one a day, three a week), the quiet hours, the pause after two ignored notes and the
## rotation live in the vendored foundry/nudge_scheduler.gd; this file owns the triggers and the lines.
##
## NOT SENT BY THIS BUILD. Nothing is asked for or scheduled unless the build carries the native
## LocalNotifications bridge, and 1.0.0 does not. The settings show no reminder switches for that
## reason. The lines were written by the agent that built the game and have NOT been read by a
## person yet; AGENTS.md asks for that before any of them is sent.
const Scheduler = preload("res://scripts/foundry/nudge_scheduler.gd")
const I18n = preload("res://scripts/i18n.gd")
const Rules = preload("res://scripts/rules.gd")

const OPEN := "open_hand"
const CLOSED := "closed_talon"
const LOST := "bummerl_lost"
const WON := "bummerl_won"
const PACK := "pack"
const TYPES := [OPEN, CLOSED, LOST, WON, PACK]

#i18n>
## A hand left in the middle; the talon is open and cards are still to be drawn; it is the player's card.
const OPEN_HAND := [
	"Your cards are face down where you left them. The hand is not finished.",
	"A hand is half played. The pack still lies across the trump card.",
	"The trick piles are where you left them. So are the cards in your hand.",
	"The hand on the table is yours to go on with. Nothing has moved.",
	"The trump card is still face up under the pack. The hand waits.",
	"Cards in your hand, cards in the pack, and a hand that is not over.",
	"Nothing was shuffled while you were away. It is the same hand.",
	"The table is as you left it: your cards, the pack, the trump card.",
	"The hand stopped in the middle. It starts again at the same card.",
	"Your hand kept its place. The next card is still yours to choose.",
	"The pack has not been touched. The hand goes on where it stopped.",
	"A card game does not mind waiting. This hand has waited.",
	"The slate has not changed, because the hand is not over.",
	"There is a hand on the table with cards still to draw.",
	"Your cards are fanned as you held them. The talon is still open.",
	"The hand is open on the table. The chalk lies beside the slate.",
	"No card has been played since you got up. The next one is yours.",
	"The same pack, the same trumps, the same cards in your hand.",
	"Part of a hand is on the table. The rest is in the pack and in your hand.",
	"The talon is open and so is the hand. Both are as you left them.",
]
## A hand left in the middle after the talon was closed (by either side); it is the player's card.
const CLOSED_TALON := [
	"The talon is closed. The hand is waiting to be played out.",
	"The trump card lies face down across the pack. No more cards are drawn.",
	"A closed talon and a few cards each. The hand is not over.",
	"The pack is shut and the hand is open. That is how you left it.",
	"No more cards are drawn in this hand. The ones in your hand wait.",
	"The talon was closed before you got up. The rest is still to play.",
	"Suit must be followed now. Your cards are where you left them.",
	"The red chalk line is still on the slate. The talon is closed.",
	"The closed pack lies untouched. The hand goes on without it.",
	"What is held in hand is all there is. The talon is closed.",
	"The hand was closed, not finished. The cards are still down.",
	"A hand with the talon closed is a short one. This one is not done.",
	"The trump card is turned over. The trick piles are as they were.",
	"The talon has been closed and the hand has not been played out.",
	"The talon is closed and the hand is not settled yet.",
	"A closed talon, cards in hand, and it is your card.",
	"The pack is closed for this hand. The hand itself is open.",
	"The cards left in the pack stay there. The ones in your hand do not.",
	"A closed talon waits on the table. So does the rest of the hand.",
	"The hand stopped after the talon was closed. It is your card.",
]
## The Bummerl has just been lost (chalk on the player's side: a dot, or two for a Schneider); no new one is begun.
const BUMMERL_LOST := [
	"New chalk went on your side of the slate. The next Bummerl is not begun.",
	"That Bummerl went across the table. The slate has room for another.",
	"The slate shows new chalk on your side. The cards are squared.",
	"The last Bummerl is chalked against you. The pack is ready for the next.",
	"The last Bummerl was not yours. No new one has been started.",
	"Chalk on the slate, and on your side. The next deal has not been made.",
	"The Bummerl is lost and written down. Nothing else has been dealt.",
	"The chalk marked your side this time. A new Bummerl starts clean.",
	"The other side counted down first. The slate waits for a new Bummerl.",
	"A lost Bummerl is a mark of chalk and nothing more. The pack waits.",
	"The chalk is dry. The next Bummerl has not started.",
	"The last hand settled the Bummerl, and not your way. The table is clear.",
	"The slate remembers the Bummerl you lost. It has room for another.",
	"There is fresh chalk by your name. The cards are back in one pack.",
	"The Bummerl went to the other side of the table. No hand has been dealt since.",
	"Chalk on your side, cards in the pack, and no hand on the table.",
	"The Bummerl is over and the chalk is yours. The table is empty.",
	"A lost Bummerl leaves its mark. It also leaves the table free.",
	"The slate has new chalk, on your side. The pack has not been dealt since.",
	"You lost the Bummerl. The slate holds that against nobody.",
]
## The Bummerl has just been won (chalk on the other side); no new one is begun. The winner deals next.
const BUMMERL_WON := [
	"The last Bummerl was yours. The chalk went on the other side.",
	"You counted down first. No new Bummerl has been started.",
	"The other side of the slate got the chalk. The cards are squared.",
	"A Bummerl won and written down. Nothing else has been dealt.",
	"The chalk marked the other side this time. The pack is ready.",
	"Your side of the slate ran out first, which is the point. The table is clear.",
	"The Bummerl is over, your way. No new hand is on the table.",
	"The slate remembers the Bummerl you won. It has room for another.",
	"The chalk is on the other side of the line. The next Bummerl has not started.",
	"The winner of a Bummerl deals the next one. That is you.",
	"You won the Bummerl. The deal for the next one is yours.",
	"The last hand settled it in your favour. The cards are back in one pack.",
	"The other side has the new chalk. Your side has none from that Bummerl.",
	"A won Bummerl leaves the table free and the slate a little fuller.",
	"The slate was kind to you last time. It makes no promise for the next.",
	"The Bummerl went your way. The pack has not been dealt since.",
	"Chalk on the far side, cards in the pack, and no hand on the table.",
	"You finished the Bummerl ahead. The next one starts level.",
	"The count came down to nothing on your side first. The table waits.",
	"The Bummerl is yours and it is written in chalk. The pack is squared.",
]
## A hand is finished, the Bummerl goes on, and the pack of that hand was never opened.
const UNOPENED_PACK := [
	"The pack of the last hand has not been opened. It is still in order.",
	"The cards of the last hand lie in the order they were dealt from. Unopened.",
	"The last hand is over. Its pack can still be opened.",
	"The pack was sealed before the last hand. It has not been opened since.",
	"You have not looked at how the last pack lay. It keeps.",
	"The order of the last pack is on the slate, for when you ask.",
	"The last hand's cards are still in their places. The slate can show them.",
	"A finished hand, an unopened pack, and the next deal not made.",
	"The pack of the hand before has not been laid out yet.",
	"Where each card of the last hand went is written down. Unread, so far.",
	"The fingerprint of the last pack was shown. The pack itself was not opened.",
	"The last pack is shut and in order. The next one is not shuffled yet.",
	"The hand is over and its pack is unopened. The Bummerl goes on.",
	"The slate has the last pack in order, first card to last. It has not been read.",
	"The pack was not opened after the last hand. It still can be.",
	"The last deal can be checked card by card. It has not been, yet.",
	"The cards of the last hand are squared and in order. The Bummerl is not over.",
	"The pack kept its order through the last hand. You have not seen it laid out.",
	"Before the next deal, the last pack can still be opened.",
	"The last hand left a pack in order and a Bummerl unfinished.",
]
#<i18n

const BANKS := {OPEN: OPEN_HAND, CLOSED: CLOSED_TALON, LOST: BUMMERL_LOST, WON: BUMMERL_WON, PACK: UNOPENED_PACK}

var scheduler := Scheduler.new()
## Tests set this: the native bridge is not in a headless run.
var force_available := false


## Can this build send a note at all?
func available() -> bool:
	return force_available or Engine.has_singleton("LocalNotifications")


## Which note the saved game has earned: {"type", "bank"}, or {}. `pack_seen` says whether the
## player has opened the pack of the last finished hand.
static func earned(hand: Dictionary, game: Dictionary, pack_seen: bool = true) -> Dictionary:
	if game.is_empty():
		return {}
	var kind := ""
	if bool(game.get("over", false)):
		kind = WON if int(game.get("winner", -1)) == 0 else LOST
	elif not hand.is_empty() and str(hand.get("phase", "over")) != "over":
		if not _begun(hand) or int(hand.get("turn", -1)) != 0:
			return {}
		if bool(hand.get("closed", false)):
			kind = CLOSED
		elif Rules.talon_count(hand) > 0:
			kind = OPEN
	elif not hand.is_empty() and int(game.get("hands", 0)) > 0 and not pack_seen:
		kind = PACK
	if kind == "":
		return {}
	return {"type": kind, "bank": _said(BANKS[kind])}


## A hand counts as left open once a card has been played in it.
static func _begun(hand: Dictionary) -> bool:
	return int(hand.get("trick_no", 0)) > 0 or int(hand.get("lead_card", -1)) >= 0


static func _said(bank: Array) -> Array:
	var out: Array = []
	for line: String in bank:
		out.append(I18n.t(line))
	return out


## Called when the player leaves: at most one note, and only if there is something true to say.
func offer(hand: Dictionary, game: Dictionary, settings: Dictionary, day: int) -> Dictionary:
	if not available():
		return {"scheduled": false, "reason": "no_bridge", "hour": -1, "text": ""}
	var e := earned(hand, game, bool(settings.get("pack_seen", true)))
	if e.is_empty():
		return {"scheduled": false, "reason": "not_earned", "hour": -1, "text": ""}
	return scheduler.try_schedule(e["type"], "slate", e["bank"], day)


## Reads what `snapshot` wrote. A file that holds something else in one of these places (text for
## a switch, a list for a number) leaves that one thing at its default.
func restore(saved: Dictionary) -> void:
	scheduler.consent_asked = _is(saved.get("asked"), true)
	scheduler.consented = _is(saved.get("allowed"), true)
	var types: Variant = saved.get("types")
	for kind: String in TYPES:
		var on: Variant = (types as Dictionary).get(kind) if typeof(types) == TYPE_DICTIONARY else null
		scheduler.set_type_enabled(kind, not _is(on, false))
	var ignored: Variant = saved.get("ignored")
	scheduler.ignored_streak = clampi(int(ignored), 0, 1000) if typeof(ignored) == TYPE_INT else 0
	scheduler.sent_days.clear()
	var sent: Variant = saved.get("sent")
	if typeof(sent) == TYPE_ARRAY:
		for d: Variant in sent:
			if typeof(d) == TYPE_INT:
				scheduler.sent_days.append(d)
	scheduler.line_last_day = {}
	var lines: Variant = saved.get("lines")
	if typeof(lines) == TYPE_DICTIONARY:
		for key: Variant in lines:
			if typeof(key) == TYPE_STRING and typeof(lines[key]) == TYPE_INT:
				scheduler.line_last_day[key] = lines[key]


## Is `v` exactly this true or false? (Comparing text with a bool is an error in GDScript.)
static func _is(v: Variant, flag: bool) -> bool:
	return typeof(v) == TYPE_BOOL and v == flag


func snapshot(into: Dictionary) -> void:
	into["asked"] = scheduler.consent_asked
	into["allowed"] = scheduler.consented
	var types := {}
	for kind: String in TYPES:
		types[kind] = scheduler.is_type_enabled(kind)
	into["types"] = types
	into["ignored"] = scheduler.ignored_streak
	into["sent"] = scheduler.sent_days.slice(-40)
	into["lines"] = scheduler.line_last_day.duplicate()
