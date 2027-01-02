extends "res://tests/base.gd"
## The rules of 1.1.0: bands, the circle's window, one mark for one mistake, pause, undo, prompts,
## replay, and random walks against a plain model.

const Words = preload("res://scripts/words.gd")
## low, high, even: written out here, not read from the game.
const WANT: Dictionary = {"walking": [0.4, 1.3, 0.25], "normal": [1.2, 2.5, 0.4], "slow": [1.2, 3.6, 0.4]}
const E: float = 0.000001


func run() -> void:
    _bands()
    _window_of_any_state()
    _window_in_play()
    _one_mistake_one_mark()
    _why()
    _pause()
    _prompts()
    _refused()
    _model()
    finish("rules")


func _bands() -> void:
    expect(Rules.PACES == ["walking", "normal", "slow"], "three paces")
    for pace in WANT:
        var low: float = WANT[pace][0]
        var high: float = WANT[pace][1]
        var even: float = WANT[pace][2]
        expect(Rules.classify(pace, -1.0, -1.0) == "clean", pace + ": the first step is clear")
        expect(Rules.classify(pace, low - E, -1.0) == "smudge", pace + ": too soon is a blot")
        expect(Rules.classify(pace, low + E, -1.0) == "clean", pace + ": low end is clear")
        expect(Rules.classify(pace, high - E, -1.0) == "clean", pace + ": high end is clear")
        expect(Rules.classify(pace, high + E, -1.0) == "loose", pace + ": too late is pale")
        var mid: float = (low + high) * 0.5
        expect(Rules.classify(pace, mid + even - 0.001, mid) == "clean", pace + ": within even")
        expect(Rules.classify(pace, mid + even + 0.001, mid) == "loose", pace + ": slower than the beat is pale, never a blot")
        expect(Rules.classify(pace, mid - even - 0.001, mid) == "smudge", pace + ": uneven, faster")


func _window_of_any_state() -> void:
    for pace in WANT:
        var wrong: int = 0
        var previous: float = WANT[pace][0]
        var previouses: Array = [-1.0]
        while previous <= WANT[pace][1]:
            previouses.append(previous)
            previous += 0.01
        for p in previouses:
            var window: Array = Rules.window({"pace": pace, "last_step_t": 5.0, "prev_interval": p})
            for i in range(500):
                var interval: float = i * 0.01 + 0.00437
                var inside: bool = interval >= window[0] and interval <= window[1]
                if inside != (Rules.classify(pace, interval, p) == "clean"):
                    wrong += 1
        expect(wrong == 0, "%s: window() and classify() disagree %d times" % [pace, wrong])
    expect(Rules.window(Rules.new_walk(1, "normal")) == [0.0, INF], "nothing to measure: open window")


## Through real steps, for both rule sets: the circle may only be closed when a step would be clear.
## Rule set 1 is what an unfinished walk of 1.0 goes on with.
func _window_in_play() -> void:
    for rules in [Rules.RULES_NOW, Rules.RULES_OLD]:
        for pace in WANT:
            var wrong: int = 0
            var example: String = ""
            for tenth in range(1, 50):
                var second: float = tenth * 0.1 + 0.003
                var state: Dictionary = Rules.new_walk(1, pace, 40, rules)
                state = Rules.add_step(state, 1.0)["state"]
                state = Rules.add_step(state, 1.0 + second)["state"]
                var window: Array = Rules.window(state)
                for i in range(100):
                    var interval: float = i * 0.05 + 0.0117
                    var result: Dictionary = Rules.add_step(state, 1.0 + second + interval)
                    var inside: bool = interval >= window[0] and interval <= window[1]
                    if inside != (result["outcome"] == "clean"):
                        wrong += 1
                        if example == "":
                            example = "after a %.3f s step, a %.3f s step is %s, window %s" % [second, interval, result["outcome"], str(window)]
            expect(wrong == 0, "rules %d %s: circle and outcome disagree %d times, e.g. %s" % [rules, pace, wrong, example])


func _one_mistake_one_mark() -> void:
    for pace in WANT:
        var low: float = WANT[pace][0]
        var high: float = WANT[pace][1]
        for slip in [low * 0.5, high + 1.0]:
            var wrong: int = 0
            var state: Dictionary = Rules.add_step(Rules.new_walk(3, pace, 40), 1.0)["state"]
            var t: float = 1.0 + (low + high) * 0.5
            state = Rules.add_step(state, t)["state"]
            var slipped: Dictionary = Rules.add_step(state, t + slip)
            expect(slipped["outcome"] != "clean", "%s: a slip of %.2f is marked" % [pace, slip])
            state = slipped["state"]
            for i in range(20):
                var interval: float = low + 0.001 + (high - low - 0.002) * i / 19.0
                if Rules.add_step(state, t + slip + interval)["outcome"] != "clean":
                    wrong += 1
            expect(wrong == 0, "%s: after a slip of %.2f the next step is not judged against it" % [pace, slip])


func _why() -> void:
    var base: Dictionary = Rules.add_step(Rules.new_walk(3, "normal", 40), 1.0)["state"]
    expect(Rules.add_step(Rules.new_walk(3, "normal", 40), 1.0)["why"] == "", "no why for a clear step")
    var second: Dictionary = Rules.add_step(base, 3.0)
    expect(second["why"] == "" and second["outcome"] == "clean", "clear: no why")
    expect(Rules.add_step(base, 1.5)["why"] == "fast", "hurried: fast")
    expect(Rules.add_step(base, 5.0)["why"] == "late", "long pause: late")
    var slower: Dictionary = Rules.add_step(second["state"], 5.45)
    expect(slower["outcome"] == "loose" and slower["why"] == "late", "slower than the beat: pale and late")
    var uneven: Dictionary = Rules.add_step(second["state"], 4.55)
    expect(uneven["outcome"] == "smudge" and uneven["why"] == "uneven", "quicker than the beat: uneven")
    var long_pause: Dictionary = Rules.add_step(second["state"], 9.0)
    expect(long_pause["outcome"] == "loose" and long_pause["why"] == "late", "a long pause after an even beat: pale")
    for reason in ["fast", "uneven", "late"]:
        expect(Words.why(reason) != "", "a sentence for " + reason)
    expect(Words.why("") == "", "no sentence without a reason")


func _pause() -> void:
    var state: Dictionary = Rules.new_walk(3, "normal", 40)
    for i in range(4):
        state = Rules.add_step(state, 1.0 + i * 1.8)["state"]
    for gap in [0.05, 0.5, 1.8, 30.0, 4000.0]:
        var paused: Dictionary = Rules.paused(state, 10.0)
        var result: Dictionary = Rules.add_step(paused, 10.0 + gap)
        expect(result["outcome"] == "clean" and result["why"] == "", "after a pause a step %.2f s later is clear" % gap)
        expect(Rules.count(result["state"], "clean") == 5 and (result["state"]["extra_blots"] as Array).is_empty(),
            "a pause marks nothing")


func _prompts() -> void:
    expect(Words.prompts().size() == Rules.PROMPT_COUNT, "ten prompts")
    var state: Dictionary = Rules.new_walk(3, "normal", 80)
    for i in range(5):
        expect(Rules.current_prompt(state) == -1, "no prompt before five clear steps")
        state = Rules.add_step(state, 1.0 + i * 1.8)["state"]
    var index: int = Rules.current_prompt(state)
    expect(index >= 0 and index < Rules.PROMPT_COUNT, "a prompt after five clear steps")
    var at: float = state["last_step_t"]
    expect(Rules.current_prompt(Rules.tick(state, at + 5.9)) == index, "the prompt stays six seconds")
    expect(Rules.current_prompt(Rules.tick(state, at + 6.1)) == -1, "the prompt goes")
    for i in range(5, 10):
        state = Rules.add_step(state, 1.0 + i * 1.8)["state"]
    expect(Rules.current_prompt(state) >= 0 and Rules.current_prompt(state) != index, "the next prompt is another one")


func _refused() -> void:
    var state: Dictionary = Rules.add_step(Rules.new_walk(3, "normal", 2), 5.0)["state"]
    for t in [5.0, 4.0, -1.0, NAN, INF, -INF]:
        var result: Dictionary = Rules.add_step(state, t)
        expect(not result["ok"] and result["state"] == state, "time %s is refused" % str(t))
        expect(Rules.paused(state, t) == state, "pause at %s is refused" % str(t))
    var done: Dictionary = Rules.add_step(state, 7.0)["state"]
    expect(Rules.is_done(done) and not Rules.add_step(done, 9.0)["ok"], "no step after the last")
    expect(Rules.paused(done, 9.0) == done, "no pause after the last")
    expect(not Rules.can_undo(done) and Rules.undo(done, 9.0) == done, "no undo after the last")
    var fresh: Dictionary = Rules.new_walk(3, "normal", 40)
    expect(Rules.undo(fresh, 1.0) == fresh, "nothing to undo on a blank sheet")
    for events in [[{"k": "x", "t": 1.0}], [{"k": "s", "t": 2.0}, {"k": "s", "t": 2.0}], ["s"], [{"k": "s"}]]:
        expect(Rules.replay(1, "normal", 20, events).is_empty(), "impossible events %s give no walk" % str(events))


## The plain model: outcomes of an event log under rule set 2.
func _model_outcomes(pace: String, events: Array) -> Array:
    var out: Array = []
    var last: float = -1.0
    var previous: float = -1.0
    for event in events:
        if event["k"] == "p":
            last = -1.0
            previous = -1.0
            continue
        var outcome: String = "clean"
        var interval: float = -1.0
        if last >= 0.0:
            interval = float(event["t"]) - last
            if interval < WANT[pace][0] or (previous >= 0.0 and previous - interval > WANT[pace][2]):
                outcome = "smudge"
            elif interval > WANT[pace][1] or (previous >= 0.0 and interval - previous > WANT[pace][2]):
                outcome = "loose"
        out.append(outcome)
        previous = interval if outcome == "clean" else -1.0
        last = event["t"]
    return out


func _model() -> void:
    var rng := RandomNumberGenerator.new()
    rng.seed = 20270102
    var pace: String = "normal"
    var state: Dictionary = Rules.new_walk(11, pace, 60)
    var events: Array = []
    var ms: int = 1000
    var wrong: Dictionary = {"outcomes": 0, "events": 0, "replay": 0}
    var undos: int = 0
    var walks: int = 0
    for i in range(1000):
        if Rules.is_done(state) or (i % 170 == 0 and i > 0):
            walks += 1
            pace = Rules.PACES[walks % 3]
            state = Rules.new_walk(11 + walks, pace, 60)
            events = []
        ms += rng.randi_range(100, 5000) if rng.randf() < 0.3 else int(WANT[pace][0] * 1000.0) + rng.randi_range(50, 350)
        var t: float = ms / 1000.0
        var roll: float = rng.randf()
        if roll < 0.72:
            state = Rules.add_step(state, t)["state"]
            events.append({"k": "s", "t": t})
        elif roll < 0.86:
            state = Rules.paused(state, t)
            events.append({"k": "p", "t": t})
        else:
            undos += 1
            state = Rules.undo(state, t)
            if events.any(func(e: Dictionary) -> bool: return e["k"] == "s"):
                while events.back()["k"] != "s":
                    events.pop_back()
                events.pop_back()
                if not events.is_empty() and events.back()["k"] == "s":
                    events.append({"k": "p", "t": t})
        if state["outcomes"] != _model_outcomes(pace, events):
            wrong["outcomes"] += 1
        if state["events"] != events:
            wrong["events"] += 1
        if Rules.replay(int(state["seed"]), pace, 60, state["events"]) != state:
            wrong["replay"] += 1
    expect(undos > 50, "the random run undid steps")
    for key in wrong:
        expect(wrong[key] == 0, "random walks: %s differ %d times of 1000" % [key, wrong[key]])
