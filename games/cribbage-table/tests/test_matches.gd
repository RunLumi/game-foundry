extends SceneTree
## Twenty seeded full matches to 121 through the real scene (G2: no soft-lock).
## Reduce motion is on so the show completes instantly.
const R = preload("res://scripts/rules.gd")
const SAVE := "user://playtest_v1.json"
var failures := 0


var checks := 0


func check(ok: bool, what: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + what)


func _initialize() -> void:
    call_deferred("run")


func run() -> void:
    DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
    var scene = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    await process_frame
    var finished := 0
    for m in range(20):
        scene.qa_reset(1000 + m)
        scene.reduced_motion = true
        scene.motion.reduced_motion = true
        scene.instant = true
        var guard := 0
        while scene.phase != "finished" and guard < 400:
            guard += 1
            match scene.phase:
                "discard":
                    scene.pick(scene.hands[0][0])
                    scene.pick(scene.hands[0][1])
                    scene.discard()
                "peg":
                    var cards: Array = R.legal(scene.hands[0], scene.total)
                    if scene.turn != 0 or cards.is_empty():
                        check(false, "match %d stalled in pegging" % m)
                        break
                    scene.human_play(cards[0])
                "counted":
                    scene.deal()
        # Let the win sheet's timer fire while the scene is alive, then close it.
        # (Two frames, so the shared kit's deferred text styling runs before the sheet is freed.)
        await create_timer(0.05).timeout
        await process_frame
        await process_frame
        scene.sheets.close_sheets()
        if scene.phase == "finished":
            finished += 1
            check(scene.winner() >= 0, "match %d finished without a winner" % m)
        else:
            check(false, "match %d did not finish (phase %s)" % [m, scene.phase])
            break
    check(finished == 20, "finished %d of 20 matches" % finished)
    await _hidden_cards_check(scene)
    scene.sheets.close_sheets()
    scene.queue_free()
    await create_timer(0.1).timeout
    DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
    print("test_matches checks=%d failures=%d finished=%d" % [checks, failures, finished])
    quit(0 if failures == 0 else 1)


## The computer's choice never depends on your hidden cards: 200 seeded pegging positions (deals repeat until 200 are found), each with
## your uncast cards swapped for cards from the stock (your played cards and the starter stay as they were).
func _hidden_cards_check(scene) -> void:
    var rng := RandomNumberGenerator.new()
    rng.seed = 77
    var positions := 0
    for trial in 1000:
        if positions >= 200:
            break
        scene.qa_reset(3000 + trial)
        scene.pick(scene.hands[0][0])
        scene.pick(scene.hands[0][1])
        scene.discard()
        var guard := 0
        while scene.phase == "peg" and scene.turn == 0 and guard < 4 and rng.randf() < 0.8:
            guard += 1
            var legal: Array = R.legal(scene.hands[0], scene.total)
            if legal.is_empty():
                break
            scene.human_play(legal[rng.randi_range(0, legal.size() - 1)])
        if scene.phase != "peg" or scene.hands[1].is_empty() or scene.hands[0].is_empty():
            continue
        positions += 1
        var shown: int = scene.computer_choice()
        var hidden: Array = scene.hands[0].duplicate()
        var played: Array = scene.kept[0].filter(func(c: int) -> bool: return not c in hidden)
        var pool: Array = scene.stock.duplicate()
        var picks: Array = []
        for k in hidden.size():
            var j := rng.randi_range(0, pool.size() - 1)
            picks.append(pool[j])
            pool.remove_at(j)
        scene.hands[0] = picks
        scene.kept[0] = played + picks
        scene.stock = pool + hidden
        check(scene.computer_choice() == shown, "computer's choice changes with your hidden cards (trial %d)" % trial)
    check(positions == 200, "pegging positions reached: %d of 200" % positions)
    print("hidden cards: %d pegging positions" % positions)
