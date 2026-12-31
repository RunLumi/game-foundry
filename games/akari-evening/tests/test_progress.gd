extends SceneTree
const Factory=preload("res://scripts/level_factory.gd")
const Rules=preload("res://scripts/rules.gd")
const Progress=preload("res://scripts/progress.gd")
const Milestones=preload("res://scripts/milestones.gd")
var checks:int=0
var failures:int=0

func expect(ok:bool,message:String)->void:
    checks+=1
    if not ok:
        failures+=1
        push_error("FAIL: "+message)

func _cleanup()->void:
    for suffix in ["",".tmp"]:
        if FileAccess.file_exists(Progress.FILE_PATH+suffix):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH+suffix))
    Milestones.clear_all()

func _write_save(data:Dictionary)->void:
    var file:=FileAccess.open(Progress.FILE_PATH,FileAccess.WRITE)
    file.store_string(JSON.stringify(data))
    file.close()

func _initialize()->void:
    _cleanup()
    var board:Dictionary=Factory.make(0)
    var state:Dictionary=Progress.fresh()
    var answer:Array=Factory.reference_solution(0)
    expect(state["level"]==0 and int(state["unlocked"])==1,"fresh state unlocks first level only")
    expect(not Progress.can_advance(state),"unsolved level cannot be skipped")
    var first:int=Rules.blank(board).find(0)
    expect(first>=0,"first board has editable entries")
    expect(not Progress.update(state,-1,1),"negative cell index rejected")
    expect(not Progress.update(state,state["entries"].size(),1),"out-of-range cell index rejected")
    expect(Progress.update(state,first,int(answer[first])),"first legal entry can be entered")
    expect(Progress.save(state),"partial state saved atomically")
    var restored:Dictionary=Progress.load_saved()
    expect(restored["entries"]==state["entries"],"partial state resumes exactly")
    for id in range(answer.size()):
        if int(Rules.blank(board)[id])==0:
            expect(Progress.update(restored,id,int(answer[id])),"authored reference can be entered")
    expect(Rules.complete(board,restored["entries"]),"full reference/shortest moves actually solve")
    expect(Progress.can_advance(restored) and restored["unlocked"]==2,"solution unlocks exactly one next level")
    expect(Progress.save(restored),"completed puzzle saved")
    var replay:Dictionary=Progress.load_saved()
    expect(Rules.complete(board,replay["entries"]),"saved full solution restored")
    Progress.set_level(replay,1)
    expect(replay["level"]==1 and replay["entries"]==Rules.blank(Factory.make(1)),
        "advancing loads second independent original board")
    expect(not Progress.can_advance(replay),"second level cannot be skipped")
    var broken:Dictionary=replay.duplicate(true)
    broken["level"]=1.5
    expect(Progress.validated(broken)["unlocked"]==1,"fractional saved level resets safely")
    broken=replay.duplicate(true)
    broken["entries"][0]=999
    expect(Progress.validated(broken)["unlocked"]==1,"invalid saved entry resets safely")
    broken=replay.duplicate(true)
    broken["version"]=100
    expect(Progress.validated(broken)["unlocked"]==1,"unknown save version resets safely")
    # Old save shape (no "kept") loads unchanged.
    var old_entries:Array=Rules.blank(Factory.make(3))
    var old:Dictionary=Progress.validated({"version":1,"level":3,"unlocked":5,"entries":old_entries})
    expect(old["level"]==3 and old["unlocked"]==5 and old["entries"]==old_entries and old["kept"]=={},
        "an old save without kept loads unchanged")
    # Kept boards: a single bad item is dropped, the rest stays.
    var good:Array=Rules.blank(Factory.make(7))
    var kept_raw:Dictionary={"7":good,"8":[1,2],"200":good,"9":good,"x":good}
    var kept_state:Dictionary=Progress.validated({"version":1,"level":0,"unlocked":8,"entries":Rules.blank(Factory.make(0)),"kept":kept_raw})
    expect(kept_state["level"]==0 and kept_state["unlocked"]==8, "a save with kept still loads its own board")
    expect(kept_state["kept"]=={"7":good}, "kept keeps only well-formed boards that are unlocked: %s" % str(kept_state["kept"]))
    expect(Progress.validated({"version":1,"level":0,"unlocked":1,"entries":Rules.blank(Factory.make(0)),"kept":"bad"})["kept"]=={},
        "a kept field that is not a dictionary is ignored")
    # Leaving a board keeps its unfinished entries; coming back resumes them.
    var journey:Dictionary=Progress.fresh()
    expect(Progress.update(journey,first,int(answer[first])),"a partial entry on board 1 can be made")
    Progress.set_level(journey,1)
    expect(journey["kept"].has("0") and journey["entries"]==Rules.blank(Factory.make(1)),
        "leaving board 1 keeps its unfinished entries and board 2 starts blank")
    Progress.set_level(journey,0)
    expect(journey["entries"][first]==int(answer[first]),"coming back to board 1 resumes its entries exactly")
    var finished:Dictionary=Progress.fresh()
    for id in range(answer.size()):
        if int(Rules.blank(board)[id])==0:
            Progress.update(finished,id,int(answer[id]))
    Progress.set_level(finished,1)
    expect(not finished["kept"].has("0"),"a solved board is not kept")
    # Migration: an old save that stopped at 100 unlocked, with board 100 solved, moves on to 101.
    Milestones.record("99",150)
    _write_save({"version":1,"level":99,"unlocked":100,"entries":Rules.blank(Factory.make(99))})
    expect(Progress.load_saved()["unlocked"]==101,"board 100 solved on the device unlocks board 101")
    Milestones.clear_all()
    var solved_last:Array=Factory.reference_solution(99)
    var last_state:Array=Rules.blank(Factory.make(99))
    for id in range(solved_last.size()):
        if int(last_state[id])==0:last_state[id]=int(solved_last[id])
    _write_save({"version":1,"level":99,"unlocked":100,"entries":last_state})
    expect(Progress.load_saved()["unlocked"]==101,"a solved board 100 in the save unlocks board 101")
    _write_save({"version":1,"level":99,"unlocked":100,"entries":Rules.blank(Factory.make(99))})
    expect(Progress.load_saved()["unlocked"]==100,"an unsolved board 100 keeps the unlock at 100")
    # is_done: a board is done when the next one is open, or when the device recorded it.
    var done_state:Dictionary={"version":1,"level":4,"unlocked":5,"entries":Rules.blank(Factory.make(4)),"kept":{}}
    expect(Progress.is_done(done_state,0) and Progress.is_done(done_state,3),"boards before the open one are done")
    expect(not Progress.is_done(done_state,4),"the open board is not done yet")
    expect(not Progress.is_done(done_state,20),"a board far ahead is not done")
    Milestones.record("20",150)
    expect(Progress.is_done(done_state,20),"a board the device recorded is done")
    expect(Progress.done_count(done_state)==5,"done count adds recorded boards: %d" % Progress.done_count(done_state))
    # The daily state is its own save for one board.
    var daily:Dictionary=Progress.daily_state(42)
    expect(daily["level"]==42 and daily["unlocked"]==Factory.COUNT and daily["kept"]=={},"daily state is a separate board")
    expect(daily["entries"]==Rules.blank(Factory.make(42)),"daily state starts blank")
    _cleanup()
    print("Progress: %d checks, %d failures"%[checks,failures])
    quit(0 if failures==0 else 1)
