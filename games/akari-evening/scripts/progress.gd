extends RefCounted
const SafeFile = preload("res://scripts/safe_file.gd")
## Local offline-only, versioned and content-validated state.
## "kept" holds unfinished boards' entries ("<index>" -> entries), so leaving a board and
## coming back resumes it. Older saves without "kept" load unchanged.
const Factory=preload("res://scripts/level_factory.gd")
const Rules=preload("res://scripts/rules.gd")
const Milestones=preload("res://scripts/milestones.gd")
const VERSION:int=1
const FILE_PATH:String="user://akari_evening_v1.json"
const MAX_VALUE:int=2
const OLD_COUNT:int=100

static func fresh()->Dictionary:
    return {"version":VERSION,"level":0,"unlocked":1,
        "entries":Rules.blank(Factory.make(0)),"kept":{}}

static func _whole(value:Variant,low:int,high:int)->bool:
    if typeof(value) not in [TYPE_INT,TYPE_FLOAT]:return false
    var n:float=float(value)
    return is_finite(n) and floorf(n)==n and n>=low and n<=high

static func validated(raw:Variant)->Dictionary:
    if typeof(raw)!=TYPE_DICTIONARY:return fresh()
    var data:Dictionary=raw
    if not _whole(data.get("version",null),VERSION,VERSION) or \
            not _whole(data.get("level",null),0,Factory.COUNT-1) or \
            not _whole(data.get("unlocked",null),1,Factory.COUNT):return fresh()
    var index:int=int(data["level"])
    var unlocked:int=int(data["unlocked"])
    if unlocked<index+1:return fresh()
    if not Rules.valid_entries(Factory.make(index),data.get("entries",null)):return fresh()
    var entries:Array=[]
    for v in data["entries"]:entries.append(int(v))
    return {"version":VERSION,"level":index,"unlocked":unlocked,
        "entries":entries,"kept":_kept(data.get("kept",null),unlocked)}

## Keeps every well-formed unfinished entry; drops single bad items, never the whole save.
static func _kept(raw:Variant,unlocked:int)->Dictionary:
    var out:Dictionary={}
    if typeof(raw)!=TYPE_DICTIONARY:return out
    for key in raw:
        var text:String=str(key)
        if not text.is_valid_int():continue
        var index:int=int(text)
        if index<0 or index>=Factory.COUNT or index+1>unlocked:continue
        var board:Dictionary=Factory.make(index)
        if not Rules.valid_entries(board,raw[key]):continue
        var entries:Array=[]
        for v in raw[key]:entries.append(int(v))
        out[str(index)]=entries
    return out

static func load_saved()->Dictionary:
    if not FileAccess.file_exists(FILE_PATH):return fresh()
    var file:=FileAccess.open(FILE_PATH,FileAccess.READ)
    if file==null:return fresh()
    var parser:=JSON.new()
    if parser.parse(file.get_as_text())!=OK:return fresh()
    return _migrated(validated(parser.data))

## The game grew from 100 to 150 boards. A save that finished board 100 (index 99) had
## its unlock capped at 100; it now moves on to board 101.
static func _migrated(state:Dictionary)->Dictionary:
    if int(state["unlocked"])!=OLD_COUNT:return state
    var last:int=OLD_COUNT-1
    Milestones.solved_count()
    var solved:bool=Milestones._solved.has(str(last))
    if not solved and int(state["level"])==last:
        solved=Rules.complete(Factory.make(last),state["entries"])
    if solved:state["unlocked"]=OLD_COUNT+1
    return state

static func save(state:Dictionary)->bool:
    var temp:String=FILE_PATH+".tmp"
    var file:=FileAccess.open(temp,FileAccess.WRITE)
    if file==null:return false
    file.store_string(JSON.stringify(state))
    file.flush()
    file.close()
    if not SafeFile.verified(temp, JSON.stringify(state)):
        return false
    return DirAccess.rename_absolute(ProjectSettings.globalize_path(temp),
        ProjectSettings.globalize_path(FILE_PATH))==OK

## Moves to another board. The current board's unfinished entries are kept (or erased when
## the board is blank or solved); the new board's kept entries are loaded, else blank.
static func set_level(state:Dictionary,index:int)->void:
    var current:int=int(state["level"])
    var board:Dictionary=Factory.make(current)
    var kept:Dictionary=state.get("kept",{}).duplicate()
    var entries:Array=state["entries"]
    if entries==Rules.blank(board) or Rules.complete(board,entries):
        kept.erase(str(current))
    else:
        kept[str(current)]=entries.duplicate()
    state["kept"]=kept
    state["level"]=clampi(index,0,Factory.COUNT-1)
    var target:Dictionary=Factory.make(int(state["level"]))
    var saved:Variant=kept.get(str(state["level"]),null)
    if typeof(saved)==TYPE_ARRAY and Rules.valid_entries(target,saved):
        state["entries"]=saved.duplicate()
    else:
        state["entries"]=Rules.blank(target)

## A board counts as done when the next board is open, or when the device recorded it.
static func is_done(state:Dictionary,index:int)->bool:
    if index+1<int(state["unlocked"]):return true
    Milestones.solved_count()
    return Milestones._solved.has(str(index))

static func done_count(state:Dictionary)->int:
    var n:int=0
    for index in range(Factory.COUNT):
        if is_done(state,index):n+=1
    return n

## A separate state for one board, used by the daily puzzle. It never touches the journey save.
static func daily_state(index:int)->Dictionary:
    return {"version":VERSION,"level":index,"unlocked":Factory.COUNT,
        "entries":Rules.blank(Factory.make(index)),"kept":{}}

static func update(state:Dictionary,index:int,value:int)->bool:
    var board:Dictionary=Factory.make(int(state["level"]))
    var empty:Array=Rules.blank(board)
    if index<0 or index>=empty.size() or value<0 or value>MAX_VALUE:return false
    if int(empty[index])!=0:return false
    var previous:int=int(state["entries"][index])
    state["entries"][index]=value
    if not Rules.valid_entries(board,state["entries"]):
        state["entries"][index]=previous
        return false
    if Rules.complete(board,state["entries"]):
        state["unlocked"]=maxi(int(state["unlocked"]),
            mini(Factory.COUNT,int(state["level"])+2))
    return true

static func can_advance(state:Dictionary)->bool:
    return int(state["level"])+1<Factory.COUNT and int(state["unlocked"])>int(state["level"])+1
