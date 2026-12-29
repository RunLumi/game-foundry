extends RefCounted
## The rules of two-player, six-card cribbage: pegging and counting. Pure. A card is 0 to 51:
## rank ace to king within clubs, diamonds, hearts, spades. How the computer plays: thinking.gd.
const I18n = preload("res://scripts/i18n.gd")
const RANK_WORDS=["ace","two","three","four","five","six","seven","eight","nine","ten","jack","queen","king"]
const SUIT_WORDS=["clubs","diamonds","hearts","spades"]
const SUITS=["C","D","H","S"]
const RANKS=["A","2","3","4","5","6","7","8","9","10","J","Q","K"]
static func rank(c: int) -> int:
    return c%13+1
static func suit(c: int) -> int:
    return c/13
static func value(c: int) -> int:
    return mini(10,rank(c))
## "five of hearts" in the player's language. A suit is never printed as a letter or a symbol.
static func name_card(c: int) -> String:
    return I18n.t("{rank} of {suit}").format({"rank":I18n.t(RANK_WORDS[rank(c)-1]),"suit":I18n.t(SUIT_WORDS[suit(c)])})
static func deck() -> Array:
    var d: Array=[]
    for c in range(52):
        d.append(c)
    return d
## A full shuffled pack (Fisher-Yates). Tests and captures fix the seed; -1 is a real shuffle.
static func shuffled(rng: RandomNumberGenerator,seed_value: int) -> Array:
    if seed_value>=0:
        rng.seed=seed_value
    else:
        rng.randomize()
    var d=deck()
    for i in range(d.size()-1,0,-1):
        var j=rng.randi_range(0,i)
        var t: int=d[i]
        d[i]=d[j]
        d[j]=t
    return d
static func legal(cards: Array,total: int) -> Array:
    var a: Array=[]
    for c in cards:
        if total+value(c)<=31:
            a.append(c)
    return a
static func peg_points(seq: Array,c: int,total: int) -> int:
    var t=total+value(c)
    if t>31:
        return -1
    var pts=2 if t==15 or t==31 else 0
    var same=1
    for i in range(seq.size()-1,-1,-1):
        if rank(seq[i])!=rank(c):
            break
        same+=1
    pts+=same*(same-1)
    var all=seq+[c]
    for length in range(all.size(),2,-1):
        var rs: Array=[]
        for i in range(all.size()-length,all.size()):
            rs.append(rank(all[i]))
        rs.sort()
        var consecutive=true
        for j in range(1,rs.size()):
            if rs[j]!=rs[j-1]+1:
                consecutive=false
                break
        if consecutive:
            pts+=length
            break
    return pts
static func hand_points(hand: Array,starter: int,crib: bool=false) -> Dictionary:
    if hand.size()!=4 or starter<0 or starter>51:
        return {"total":0}
    var a=hand+[starter]
    var fifteen=0
    var pairs=0
    var runs=0
    var longest=0
    for mask in range(1,32):
        var sum=0
        var ranks: Array=[]
        for i in range(5):
            if mask & (1<<i):
                sum+=value(a[i])
                ranks.append(rank(a[i]))
        if sum==15:
            fifteen+=2
        if ranks.size()==2 and ranks[0]==ranks[1]:
            pairs+=2
        if ranks.size()>=3:
            ranks.sort()
            var consecutive=true
            for j in range(1,ranks.size()):
                if ranks[j]!=ranks[j-1]+1:
                    consecutive=false
                    break
            if consecutive:
                if ranks.size()>longest:
                    longest=ranks.size()
                    runs=0
                if ranks.size()==longest:
                    runs+=longest
    var flush=0
    var same=true
    for c in hand:
        same=same and suit(c)==suit(hand[0])
    if same:
        if suit(starter)==suit(hand[0]):
            flush=5
        elif not crib:
            flush=4
    var nobs=0
    for c in hand:
        if rank(c)==11 and suit(c)==suit(starter):
            nobs=1
    return {"fifteen":fifteen,"pairs":pairs,"runs":runs,"flush":flush,"nobs":nobs,"total":fifteen+pairs+runs+flush+nobs}
