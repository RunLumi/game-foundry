extends RefCounted
## Slowstep rules, pure logic only. No Node, Input, OS or clock access: time enters only as the t
## argument, in seconds. A walk is its seed, pace, target, rule set and event log:
##   {"k": "s"} a step   {"k": "p"} a pause (the beat starts again)   {"k": "a"} 1.0 only: a blot
##   {"k": "n"} a walk begun in 1.0 goes on under today's rules from here
## Rule set 1 is what versions up to 1.0.2 played; their walks replay under it unchanged. Rule set 2
## differs in two things: after a pale step or a blot the beat starts again, so that one mistake
## costs one mark and not two; and a step that comes late is always pale, never a blot. Refused calls return the caller's state unchanged.

const RULES_OLD: int = 1
const RULES_NOW: int = 2
const SEED_RANGE: int = 1000000
const DEFAULT_TARGET: int = 40
const MIN_TARGET: int = 1
const MAX_TARGET: int = 200
const PROMPT_EVERY: int = 5
const PROMPT_COUNT: int = 10
const PROMPT_SECONDS: float = 6.0
const PACES: Array = ["walking", "normal", "slow"]
## low and high: seconds between two clear steps. even: how far a step may lie from the one before.
const BANDS: Dictionary = {
    "walking": {"low": 0.4, "high": 1.3, "even": 0.25},
    "normal": {"low": 1.2, "high": 2.5, "even": 0.4},
    "slow": {"low": 1.2, "high": 3.6, "even": 0.4},
}
const LENGTHS: Dictionary = {"short": 20, "medium": 40, "long": 80}
const LENGTH_ORDER: Array = ["short", "medium", "long"]
const DEFAULT_LENGTH: String = "short"
const WALK_SEED_STRIDE: int = 7919
## A multiple of 24, so that the round of pictures never stumbles. Up to walk 126 as in 1.0.
const WALK_SEEDS: int = 999984


static func new_walk(seed_value: int, pace: String, target: int = DEFAULT_TARGET, rules: int = RULES_NOW) -> Dictionary:
    return {
        "rules": RULES_OLD if rules == RULES_OLD else RULES_NOW,
        "born": RULES_OLD if rules == RULES_OLD else RULES_NOW,   # the rule set the log begins with
        "seed": posmod(seed_value, SEED_RANGE),
        "pace": pace if PACES.has(pace) else "normal",
        "target": clampi(target, MIN_TARGET, MAX_TARGET),
        "last_step_t": -1.0,
        "last_event_t": -1.0,
        "prev_interval": -1.0,
        "clean_run": 0,
        "prompts_shown": 0,
        "prompt": {},
        "outcomes": [],   # one of "clean", "loose", "smudge" for each step
        "extra_blots": [],   # step numbers at which a walk of 1.0 was left
        "events": [],
    }


static func target_for(length: String) -> int:
    return int(LENGTHS.get(length, LENGTHS[DEFAULT_LENGTH]))


static func length_for_target(target: int) -> String:
    for key in LENGTH_ORDER:
        if int(LENGTHS[key]) == target:
            return key
    return DEFAULT_LENGTH


## Each walk number gets its own seed; 24 walks in a row visit 24 different pictures.
static func seed_for_walk(walk_number: int) -> int:
    return posmod(walk_number * WALK_SEED_STRIDE + 13, WALK_SEEDS)


static func is_valid_time(state: Dictionary, t: float) -> bool:
    return is_finite(t) and t >= 0.0 and t > float(state["last_event_t"])


static func steps(state: Dictionary) -> int:
    return (state["outcomes"] as Array).size()


static func is_done(state: Dictionary) -> bool:
    return steps(state) >= int(state["target"])


static func is_started(state: Dictionary) -> bool:
    return not (state["events"] as Array).is_empty()


static func count(state: Dictionary, outcome: String) -> int:
    return (state["outcomes"] as Array).count(outcome)


## Scores one interval. interval < 0 means there is no previous step to judge.
static func classify(pace: String, interval: float, previous: float, rules: int = RULES_NOW) -> String:
    if interval < 0.0:
        return "clean"
    var band: Dictionary = BANDS.get(pace, BANDS["normal"])
    if interval < float(band["low"]):
        return "smudge"
    var apart: float = interval - previous if previous >= 0.0 else 0.0
    if apart < -float(band["even"]) or (rules == RULES_OLD and apart > float(band["even"])):
        return "smudge"
    if interval > float(band["high"]) or apart > float(band["even"]):
        return "loose"
    return "clean"


## Seconds after the last step between which the next one is clear: [from, until]. [0, INF] when
## there is no step to measure from. The circle round the Step button is drawn from this.
static func window(state: Dictionary) -> Array:
    if float(state["last_step_t"]) < 0.0:
        return [0.0, INF]
    var band: Dictionary = BANDS[str(state["pace"])]
    var previous: float = float(state["prev_interval"])
    var from: float = float(band["low"])
    var until: float = float(band["high"])
    if previous >= 0.0:
        from = maxf(from, previous - float(band["even"]))
        until = minf(until, previous + float(band["even"]))
    return [from, until]


## Accepts one step at time t. Returns {ok, outcome, why, state}; why says what to tell the player:
## "", "fast" (sooner than the pace allows), "uneven" or "late".
static func add_step(state: Dictionary, t: float) -> Dictionary:
    if is_done(state) or not is_valid_time(state, t):
        return {"ok": false, "outcome": "", "why": "", "state": state}
    var after: Dictionary = state.duplicate(true)
    var said: Array = _step(after, t)
    return {"ok": true, "outcome": said[0], "why": said[1], "state": after}


## One step, written into `after` itself. Returns [outcome, why].
static func _step(after: Dictionary, t: float) -> Array:
    _expire(after, t)
    var last: float = float(after["last_step_t"])
    var interval: float = -1.0 if last < 0.0 else t - last
    var outcome: String = classify(str(after["pace"]), interval, float(after["prev_interval"]), int(after["rules"]))
    var why: String = ""
    if outcome == "loose":
        why = "late"
    elif outcome == "smudge":
        why = "fast" if interval < float(BANDS[after["pace"]]["low"]) else "uneven"
    (after["outcomes"] as Array).append(outcome)
    (after["events"] as Array).append({"k": "s", "t": t})
    after["last_step_t"] = t
    after["last_event_t"] = t
    after["prev_interval"] = interval if outcome == "clean" or int(after["rules"]) == RULES_OLD else -1.0
    if outcome == "clean":
        after["clean_run"] = int(after["clean_run"]) + 1
    _maybe_prompt(after, t)
    return [outcome, why]


## The walk was interrupted: the beat starts again with the next step. Nothing is marked.
static func paused(state: Dictionary, t: float) -> Dictionary:
    return _interrupt(state, t, "p")


## An unfinished walk of 1.0 is finished under today's rules; its steps so far stay as they were.
static func renewed(state: Dictionary, t: float) -> Dictionary:
    return _interrupt(state, t, "n") if int(state["rules"]) == RULES_OLD else state


## Only for walks of 1.0: there, leaving the app left a blot on the next piece.
static func left_in_old_walk(state: Dictionary, t: float) -> Dictionary:
    return _interrupt(state, t, "a")


static func _interrupt(state: Dictionary, t: float, kind: String) -> Dictionary:
    if is_done(state) or not is_valid_time(state, t):
        return state
    var after: Dictionary = state.duplicate(true)
    _stop(after, t, kind)
    return after


static func _stop(after: Dictionary, t: float, kind: String) -> void:
    _expire(after, t)
    if kind == "n":
        after["rules"] = RULES_NOW
    if kind == "a":
        (after["extra_blots"] as Array).append(steps(after))
    (after["events"] as Array).append({"k": kind, "t": t})
    after["last_event_t"] = t
    after["last_step_t"] = -1.0
    after["prev_interval"] = -1.0
    after["clean_run"] = 0


static func can_undo(state: Dictionary) -> bool:
    return steps(state) > 0 and not is_done(state)


## Lifts the last step off the paper, with everything after it. The next step starts a new beat.
static func undo(state: Dictionary, t: float) -> Dictionary:
    if not can_undo(state) or not is_valid_time(state, t):
        return state
    var events: Array = (state["events"] as Array).duplicate(true)
    while events.back()["k"] != "s":
        events.pop_back()
    events.pop_back()
    var before: Dictionary = replay(int(state["seed"]), str(state["pace"]), int(state["target"]), events, int(state["born"]))
    before = renewed(before, t)
    return before if events.is_empty() or before["events"].back()["k"] != "s" else paused(before, t)


## Advances the clock only: expires a prompt whose time has passed.
static func tick(state: Dictionary, t: float) -> Dictionary:
    var prompt: Dictionary = state["prompt"]
    if prompt.is_empty() or not is_finite(t) or t < float(prompt["until"]):
        return state
    var after: Dictionary = state.duplicate(true)
    after["prompt"] = {}
    return after


## Number of the prompt being shown (see words.gd), or -1.
static func current_prompt(state: Dictionary) -> int:
    return int((state["prompt"] as Dictionary).get("index", -1))


## Rebuilds a walk from its event log. Returns {} if any event is impossible, so a damaged save can
## never produce a walk.
static func replay(seed_value: int, pace: String, target: int, events: Array, rules: int = RULES_NOW) -> Dictionary:
    var state: Dictionary = new_walk(seed_value, pace, target, rules)
    for entry in events:
        if typeof(entry) != TYPE_DICTIONARY:
            return {}
        var t: float = float(entry.get("t", -1.0))
        if is_done(state) or not is_valid_time(state, t):
            return {}
        match entry.get("k", ""):
            "s":
                _step(state, t)
            "p", "a", "n":
                _stop(state, t, entry["k"])
            _:
                return {}
    return state


## At most one prompt at a time, after every five clear steps.
static func _maybe_prompt(state: Dictionary, t: float) -> void:
    if not (state["prompt"] as Dictionary).is_empty() or int(state["clean_run"]) < PROMPT_EVERY:
        return
    var shown: int = int(state["prompts_shown"])
    state["prompt"] = {"index": posmod(int(state["seed"]) + shown * 7, PROMPT_COUNT), "until": t + PROMPT_SECONDS}
    state["prompts_shown"] = shown + 1
    state["clean_run"] = 0


static func _expire(state: Dictionary, t: float) -> void:
    var prompt: Dictionary = state["prompt"]
    if not prompt.is_empty() and t >= float(prompt["until"]):
        state["prompt"] = {}
