extends SceneTree
const Factory=preload("res://scripts/level_factory.gd")
const Rules=preload("res://scripts/rules.gd")
var checks:int=0
var failures:int=0

func expect(ok:bool,what:String)->void:
    checks+=1
    if not ok:
        failures+=1
        push_error("FAIL: "+what)

func _initialize()->void:
    var seen:Dictionary={}
    for index in range(Factory.COUNT):
        var puzzle:Dictionary=Factory.make(index)
        expect(Rules.valid_level(puzzle),"board %d source structure valid"%index)
        var n:int=Rules.count_solutions(puzzle,2)
        expect(n==1,"board %d has exactly one mathematical solution, accepted sequence or verified solvability"%index)
        var answer:Array=Factory.reference_solution(index)
        expect(Rules.valid_entries(puzzle,answer),"board %d authored answer is a valid state"%index)
        expect(Rules.complete(puzzle,answer),"board %d authored answer passes visible rules"%index)
        expect(not Rules.complete(puzzle,Rules.blank(puzzle)),"board %d starts unsolved"%index)
        var signature:String=str(puzzle)
        expect(not seen.has(signature),"board %d has different original clues"%index)
        seen[signature]=true
    var first_puzzle:Dictionary=Factory.make(0)
    expect(not Rules.valid_entries(first_puzzle,[0,1]),"truncated saved board rejected")
    var malformed:Array=Rules.blank(first_puzzle)
    malformed[malformed.size()-1]=999
    expect(not Rules.valid_entries(first_puzzle,malformed),"out of range saved entry rejected")

    var board:Dictionary=Factory.make(0)
    var ref:Array=Factory.reference_solution(0)
    expect(Rules.no_collision(board,ref),"reference lamps do not shine at each other")
    var light:int=0
    for p in range(16):
        if int(ref[p])==1:light+=1
    expect(light>=2,"original board requires multiple lamps")
    var walls:Dictionary=Rules.wall_map(board)
    for p in walls:
        expect(int(ref[p])==3,"numbered walls remain blocked in saved state")

    var lit_blank:Array=Rules.lit_count(board,Rules.blank(board))
    expect(lit_blank[0]==0 and lit_blank[1]==int(board["size"])**2-board["walls"].size(),"blank board lights no squares")
    var lit_solved:Array=Rules.lit_count(board,ref)
    expect(lit_solved[0]==lit_solved[1] and lit_solved[1]>0,"authored solution lights every open square")

    # A house with -1 has no number: any number of lamps may stand beside it.
    var house_board:Dictionary={"size":4,"walls":[[5,-1],[10,2],[0,1],[15,0]]}
    expect(Rules.valid_level(house_board),"-1 is a valid wall value")
    expect(not Rules.valid_level({"size":4,"walls":[[5,-2],[10,2],[0,1]]}),"-2 is not a valid wall value")
    expect(not Rules.valid_level({"size":4,"walls":[[5,5],[10,2],[0,1]]}),"5 is not a valid wall value")
    var side_lamps:Array=Rules.blank(house_board)
    side_lamps[4]=1
    side_lamps[6]=1
    expect(Rules.wall_state(house_board,side_lamps,5)=="none","a house without a number is never short or over")
    expect(Rules.wall_state(house_board,side_lamps,10)=="short","a numbered wall with too few lamps is short")
    expect(Rules.wall_state(house_board,side_lamps,0)=="met","a 1 wall with one lamp beside it is met")
    expect(Rules.wall_state(house_board,side_lamps,4)=="none","a square that is not a wall has no state")
    var over_board:Dictionary={"size":4,"walls":[[5,-1],[10,1],[0,1]]}
    var over_lamps:Array=Rules.blank(over_board)
    over_lamps[6]=1
    over_lamps[9]=1
    expect(Rules.wall_state(over_board,over_lamps,10)=="over","two lamps beside a 1 wall is over")
    expect(Rules.wall_state(over_board,over_lamps,10)!="met","over is not met")
    var met_lamps:Array=Rules.blank(over_board)
    met_lamps[6]=1
    expect(Rules.wall_state(over_board,met_lamps,10)=="met","one lamp beside a 1 wall is met")
    var ok_lamps:Array=Rules.blank(house_board)
    ok_lamps[4]=1
    ok_lamps[6]=1
    ok_lamps[9]=1
    expect(Rules.problem(house_board,ok_lamps)=={"kind":"","cells":[]},"a legal partial board has no problem")
    var flood:Dictionary={"size":4,"walls":[[5,-1],[10,0],[0,1],[15,0]]}
    var flood_lamps:Array=Rules.blank(flood)
    for p in [1,4,6,9]:flood_lamps[p]=1
    expect(Rules.problem(flood,flood_lamps)=={"kind":"house","cells":[0,10]},"lamps beside the 0 and the 1 wall are named, the -1 house is not")
    var lamp_pair:Dictionary={"size":4,"walls":[[0,-1],[10,-1],[15,-1]]}
    var pair_lamps:Array=Rules.blank(lamp_pair)
    pair_lamps[4]=1
    pair_lamps[7]=1
    var clash:Dictionary=Rules.problem(lamp_pair,pair_lamps)
    expect(clash["kind"]=="clash" and clash["cells"]==[4,7],"two lamps in one row see each other and are both named")
    var too_many:Dictionary={"size":4,"walls":[[5,1],[10,-1],[0,-1]]}
    var many_lamps:Array=Rules.blank(too_many)
    many_lamps[4]=1
    many_lamps[6]=1
    var house_problem:Dictionary=Rules.problem(too_many,many_lamps)
    expect(house_problem=={"kind":"house","cells":[5]},"a numbered wall with too many lamps is named; a blank one never is")
    expect(Rules.problem(too_many,Rules.blank(too_many))=={"kind":"","cells":[]},"an empty board has no problem")
    expect(Rules.count_solutions({"size":4,"walls":[[5,-1],[10,-1],[0,-1]]},2)>=1,"a board with only blank houses can be solved")
    var blank_count:int=Rules.count_solutions({"size":4,"walls":[[5,-1],[10,-1],[0,-1]]},1000)
    var numbered_count:int=Rules.count_solutions({"size":4,"walls":[[5,0],[10,-1],[0,-1]]},1000)
    expect(blank_count>=numbered_count,"a blank house adds no constraint, so it never removes a solution")
    var lit:Array=Rules.lit_count({"size":4,"walls":[[5,-1]]},Rules.blank({"size":4,"walls":[[5,-1]]}))
    expect(lit==[0,15],"a house without a number is a wall for light and not counted as open")
    var sees_through:Dictionary={"size":4,"walls":[[1,-1]]}
    expect(not Rules.visible(0,2,Rules.wall_map(sees_through),4),"a house without a number stops light")
    var wall_only:Array=Rules.blank({"size":4,"walls":[[1,-1]]})
    wall_only[0]=1
    expect(not Rules.complete({"size":4,"walls":[[1,-1]]},wall_only),"one lamp does not light a 4x4 board that has a blank house")

    print("Rules: checks=%d failures=%d"%[checks,failures])
    quit(0 if failures==0 else 1)
