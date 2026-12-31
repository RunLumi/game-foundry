extends SceneTree
## A placed lamp shows a drawn sun. It was the text "☀", which an iPhone leaves blank
## (iOS 18.5 simulator, 2026-12-30), so the board's main piece could not be seen there.
const Factory=preload("res://scripts/level_factory.gd")
const Progress=preload("res://scripts/progress.gd")
## Characters an iPhone draws only when the bundled font has them.
const BLANK_ON_IPHONE:String="☀⚠▶♠♥♦♣◌"
var checks:int=0
var failures:int=0

func expect(ok:bool,message:String)->void:
    checks+=1
    if not ok:
        failures+=1
        push_error("FAIL: "+message)

func _initialize()->void:
    create_timer(30.0).timeout.connect(func()->void:
        push_error("FAIL: symbols watchdog")
        quit(1))
    call_deferred("_run")

func _look(app:Node,where:String)->void:
    for item in app.find_children("*","Control",true,false):
        if item is Label or item is Button:
            for sign in BLANK_ON_IPHONE:
                expect(not str(item.get("text")).contains(sign),"%s: no text uses %s"%[where,sign])

func _run()->void:
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    var app:Node=load("res://scenes/main.tscn").instantiate()
    root.add_child(app)
    await process_frame
    _look(app,"launch")
    var lamp:int=Factory.reference_solution(0).find(1)
    var cell:Button=app.cells[lamp]
    expect(not cell.get_meta("lamp"),"an open square has no sun")
    app._tap(lamp)
    await process_frame
    await process_frame
    expect(cell.get_meta("lamp") and cell.text=="","a lamp is a drawn sun, not a character")
    var started:int=Time.get_ticks_msec()
    while Time.get_ticks_msec()-started<600:
        await process_frame
    expect(app.lane._lamp[lamp]>=1.0,"the board draws the sun itself (lamp light full)")
    expect(cell.accessibility_name.contains("lamp"),"a screen reader hears the lamp")
    _look(app,"lamp")
    # Every open square a lamp: lamps that see each other bring up the warning line.
    for i in range(app.cells.size()):
        if int(app.state["entries"][i])==0:
            app._tap(i)
    var warning:String=app.status_label.text
    expect(warning.begins_with("Two lamps shine on each other.") and not warning.contains("!") ,"the warning line is a plain sentence with no glyph that an iPhone leaves blank (%s)"%warning)
    for sign in BLANK_ON_IPHONE:
        expect(not warning.contains(sign),"the warning line uses no blank-on-iPhone glyph %s"%sign)
    expect(app.lane._clashes().size()>0,"the board shows the clashing lamps")
    _look(app,"conflict")
    app._restart()
    expect(not cell.get_meta("lamp"),"Restart takes the sun away")
    app.queue_free()
    await process_frame
    print("symbols checks=%d failures=%d"%[checks,failures])
    quit(1 if failures>0 else 0)
