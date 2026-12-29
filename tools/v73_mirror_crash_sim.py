#!/usr/bin/env python3
"""v73: rotation mirror crash "Invalid id 0 in Asset::Find"
(Brooks 2026-12-29, v41, mirroring Steve's Left arm).

Root timelines have parent = app, not null. app.parent is an
unset dynamic member = 0. The v69 subtree walk only stopped
at null, so it went Left arm -> Body -> Steve -> app -> 0,
then cur.parent on id 0 was the fatal Obj(0) lookup.
Fix: stop at app/null/non-instance; part_of fallback when
parent is app too."""
import pathlib, sys
root = pathlib.Path(__file__).resolve().parent.parent
ract = (root/"GmProject/scripts/action_tl_frame_rot_mirror/action_tl_frame_rot_mirror.gml").read_text()
fails=[]
def chk(n,c):
    print(("PASS " if c else "FAIL ")+n)
    if not c: fails.append(n)

NULL=-4; APP=10001
# id -> (parent, part_of); app.parent unset dynamic member = 0
nodes={1:(APP,NULL),        # Steve root, parent=app
       2:(1,1),             # Body part
       3:(2,1),             # Left arm part
       4:(2,1),             # Right arm part
       5:(APP,NULL),        # other root
       6:(APP,5)}           # part whose parent is app, part_of=root
def parent_of(cur):
    if cur==0: raise RuntimeError("Invalid id 0 in Asset::Find")
    if cur==APP: return 0
    return nodes[cur][0]
def part_of(cur):
    return nodes[cur][1]

def walk_old(tl, edit):
    cur,guard=tl,0
    while cur!=NULL and guard<128:
        if cur==edit: return True
        nxt=parent_of(cur)
        if nxt==NULL: nxt=part_of(cur)
        cur=nxt; guard+=1
    return False

def walk_new(tl, edit):
    cur,guard=tl,0
    while cur!=NULL and cur!=APP and cur in nodes and guard<128:
        if cur==edit: return True
        nxt=parent_of(cur)
        if nxt==NULL or nxt==APP: nxt=part_of(cur)
        cur=nxt; guard+=1
    return False

try:
    walk_old(3,3); crashed=False
except RuntimeError:
    crashed=True
# old walk crashes when edit is not on the way up (select loop
# walks every timeline, e.g. Right arm / other root)
try:
    walk_old(4,3); crashed2=False
except RuntimeError:
    crashed2=True
chk("old walk crashes Invalid id 0 (non-subtree timeline)", crashed2)
chk("new: Left arm in own subtree", walk_new(3,3))
chk("new: Left arm in Steve subtree", walk_new(3,1))
chk("new: Right arm not in Left arm subtree, no crash", not walk_new(4,3))
chk("new: Steve not in Left arm subtree, no crash", not walk_new(1,3))
chk("new: other root not in Steve subtree, no crash", not walk_new(5,1))
chk("new: app-parent part found via part_of", walk_new(6,5) and not walk_new(6,1))

chk("source stops at app", "cur != app" in ract)
chk("source guards instance", "instance_exists(cur)" in ract)
chk("source part_of fallback on app parent", "nxt = null || nxt = app" in ract)
chk("brace balance", ract.count("{")==ract.count("}"))
print("ALL PASS" if not fails else f"FAILURES {fails}")
sys.exit(1 if fails else 0)
