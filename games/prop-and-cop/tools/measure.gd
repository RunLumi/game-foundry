extends SceneTree
## Lets the four play against each other and prints how often each contract is said and made.
## Usage: Godot --headless --path . --script res://tools/measure.gd -- <first seed> <seconds> <tries>

const Hand = preload("res://scripts/hand.gd")
const Brain = preload("res://scripts/brain.gd")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var seed_ := args[0].to_int()
	var until := Time.get_ticks_msec() + args[1].to_int() * 1000
	var who := ["ted", "winnie", "arthur", "arthur"]
	var said := {}
	var made := {}
	var n := 0
	while Time.get_ticks_msec() < until:
		n += 1
		var h = Hand.deal(seed_ + n, n % 4)
		while h.phase != "over":
			var b := Brain.new()
			b.begin(Brain.look(h, h.turn), args[2].to_int(), seed_ + n * 100 + h.plays.size() + h.bids.size())
			while not b.is_done():
				b.step()
			var m: int = b.best(Brain.NERVE[who[h.turn]])[0]
			if h.phase == "bid":
				h.say(m)
			elif h.phase == "suit":
				h.name_trumps(m)
			else:
				h.play(m)
		said[h.contract] = said.get(h.contract, 0) + 1
		made[h.contract] = made.get(h.contract, 0) + (1 if h.decided() == 1 else 0)
	print("RESULT ", JSON.stringify([n, said, made]))
	quit()
