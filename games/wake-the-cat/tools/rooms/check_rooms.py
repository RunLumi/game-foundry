"""Solves every room of data/rooms.json again, written apart from room.gd and make_rooms.cpp: exactly one answer, the stored one.
Usage: python3 games/wake-the-cat/tools/rooms/check_rooms.py games/wake-the-cat/data/rooms.json   (a few seconds)"""
import json,sys
from concurrent.futures import ProcessPoolExecutor
D=[(1,0),(0,1),(-1,0),(0,-1)]
def refl(d,k):  # k '/' : (dx,dy)->(-dy,-dx); '\\': (dy,dx)
    x,y=D[d]; return D.index((-y,-x) if k=='/' else (y,x))
def light(R,M):
    seen=set();st=[((a,b),d) for a,b,d in R['sun']];order=[]
    while st:
        p,d=st.pop()
        x,y=p
        if not(0<=x<R['w'] and 0<=y<R['h']) or (p,d) in seen: continue
        seen.add((p,d));order.append(p);c=R['rows'][y][x]
        if c in '#CB': continue
        outs=[]
        if c=='.': outs=[refl(d,M[p])] if M.get(p) else [d]
        elif c=='F': outs=[d]
        elif c in '/\\': outs=[refl(d,c)]
        else: outs=[d,refl(d,'/' if c=='s' else '\\')]
        for o in outs: st.append(((x+D[o][0],y+D[o][1]),o))
    return order
def solve(i_R):
    i,R=i_R;sols=set()
    cells=[(x,y,c) for y,r in enumerate(R['rows']) for x,c in enumerate(r)]
    want={(x,y) for x,y,c in cells if c in 'CF'};bad={(x,y) for x,y,c in cells if c=='B'};floor={(x,y) for x,y,c in cells if c=='.'}
    def rec(M,n):
        L=light(R,M);S=set(L)
        free=next((p for p in sorted(S) if p in floor and p not in M),None) if n else None
        if free is None:
            if want<=S and not bad&S: sols.add(frozenset((p,k) for p,k in M.items() if k))
            return
        for k in ('','/','\\'): rec({**M,free:k},n-(k!=''))
    rec({},R['n'])
    ans=frozenset(((a,b),'/' if k==1 else '\\') for a,b,k in R['answer'])
    return i,sols=={ans}
if __name__=='__main__':
    R=json.load(open(sys.argv[1]))
    with ProcessPoolExecutor(7) as ex: out=list(ex.map(solve,sorted(enumerate(R),key=lambda t:-t[1]['n'])))
    print(len(out),'rooms, wrong:',[i for i,ok in out if not ok])
