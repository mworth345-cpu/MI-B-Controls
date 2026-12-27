"""v19 sim: Shift+axis plane lock + Copy Transform constraint math.
Models the fixed GML: signed plane intersect, draw-phase plane start
(offset from pivot projection), world-delta -> parent-space move,
orientation-axis scale amounts; constraint pos/rot/scale blending."""
import math
def sub(a,b): return [a[i]-b[i] for i in range(3)]
def add(a,b): return [a[i]+b[i] for i in range(3)]
def mul(a,s): return [x*s for x in a]
def dot(a,b): return sum(a[i]*b[i] for i in range(3))
def norm(a):
    l=math.sqrt(dot(a,a)); return [x/l for x in a]
def intersect(planepos,normal,raypos,raydir):
    denom=dot(normal,raydir)
    if abs(denom)<0.0001: return list(planepos)
    dist=dot(sub(planepos,raypos),normal)/denom
    return add(raypos,mul(raydir,dist))
def intersect_old(planepos,normal,raypos,raydir):
    dist=dot(sub(planepos,raypos),normal)/max(dot(normal,raydir),0.0001)
    return add(raypos,mul(raydir,dist))

fails=[]
def check(name,cond):
    print(("PASS " if cond else "FAIL ")+name)
    if not cond: fails.append(name)

# Old bug: camera on -X side, Shift+X plane (normal +X), ray +X-ish
cam=[134,0,10]; pivot=[34,24,0]; ray=norm(sub(pivot,cam))  # ray dot normal < 0
old=intersect_old(pivot,[1,0,0],cam,ray); new=intersect(pivot,[1,0,0],cam,ray)
check("old intersect flings (repro)", abs(old[0])>10000)
check("new intersect hits pivot plane", abs(new[0]-34)<1e-6 and abs(new[1]-24)<1e-6)
# all planes, cameras both sides, mouse offset in plane: delta stays in plane, bounded
for axis in range(3):
    n=[0,0,0]; n[axis]=1
    for side in (-1,1):
        cam=[10,20,30]; cam[axis]+=side*100
        target=[10,20,30]; target[(axis+1)%3]+=5; target[(axis+2)%3]-=3
        ray=norm(sub(target,cam)); hit=intersect(pivot,n,cam,ray)
        check(f"plane axis{axis} side{side} in-plane+bounded", abs(hit[axis]-pivot[axis])<1e-6 and all(abs(hit[i])<500 for i in range(3)))
# near-parallel: no move
check("parallel ray no fling", intersect(pivot,[1,0,0],[0,0,0],[0,1,0])==pivot)
# pivot modes: delta applied rigidly, offsets preserved (median/active/individual same delta)
for mode in ("individual","median","active"):
    objs=[[0,0,0],[10,0,0],[0,10,5]]; delta=[3,-2,0]  # Shift+Z plane
    moved=[add(o,delta) for o in objs]
    check(f"{mode} rigid offsets", sub(moved[1],moved[0])==sub(objs[1],objs[0]) and all(m[2]==o[2] for m,o in zip(moved,objs)))
# constraint pos: blend/axis
own=[0,0,0]; desired=[10,20,30]
res=[own[i]+(desired[i]-own[i])*(0.5 if i<2 else 0) for i in range(3)]
check("copy pos blend+axis", res==[5,10,0])
# rot wrap-aware blend, disabled axis keeps own (not zero)
def angdiff(a,b): return ((a-b+540)%360)-180
own_e=[10,350,45]; des_e=[20,10,90]; toggles=[1,1,0]
fin=[own_e[i]+(angdiff(des_e[i],own_e[i])*0.5 if toggles[i] else 0) for i in range(3)]
check("copy rot wrap+disabled keeps own", fin==[15,360,45])
# scale replace not multiply-again
own_s=[2,1,1]; tgt_s=[3,4,5]
news=[own_s[i]+(tgt_s[i]-own_s[i])*1 for i in range(3)]
check("copy scale replaces", news==[3,4,5])
print("ALL PASS" if not fails else f"FAILURES {fails}")
raise SystemExit(1 if fails else 0)
