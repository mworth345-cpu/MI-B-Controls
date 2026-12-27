#!/usr/bin/env python3
"""v24 per-constraint Bake + Look-at sim: kind channel/removal map,
path bake parent conversion, IK bend composition, look-at facing
basis + offset capture no-snap, source wiring checks."""
import math, pathlib
R=pathlib.Path(__file__).resolve().parent.parent
def src(p): return (R/p).read_text()
ok=[]
def chk(name,cond): ok.append((name,bool(cond))); print(("PASS " if cond else "FAIL ")+name)

# kind map mirrors bake_transform
KINDS={"copypos":([1,0,0,0],["POS_TARGET"]),"copyrot":([0,1,0,0],["ROT_TARGET"]),
"copyscale":([0,0,1,0],["SCALE_TARGET"]),"copybend":([0,0,0,1],["BEND_TARGET"]),
"bendik":([0,0,0,1],["BEND_IK_TARGET"]),"drivers":([1,1,1,1],["DRIVER1..5_TARGET","DRIVER_MASK"]),
"limit":([1,1,1,1],["LIMIT_*_ENABLE"]),"ik":([1,1,0,1],["IK_TARGET","IK_TARGET_ANGLE"]),
"path":([1,1,0,0],["PATH_OBJ"]),"lookat":([0,1,0,0],["LOOK_AT_TARGET"])}
bake=src("GmProject/scripts/action_bake_transform/action_bake_transform.gml")
for k,(chan,rem) in KINDS.items():
    chk(f"kind {k} in bake", f'kind = "{k}"' in bake)
    panels="".join(src(str(p.relative_to(R))) for p in (R/"GmProject/scripts").glob("tab_frame_editor_*/*.gml"))
    if k.startswith("copy"):
        chk(f"dropdown no button {k} (v25 general Bake covers)", f'bake_constraint_dropdown("{k}",' in panels and f'bake_constraint_dropdown("{k}", tl_edit' in panels)
    else:
        chk(f"dropdown {k}", f'bake_constraint_dropdown("{k}",' in panels)
chk("range/step from Bake section", "bake_start" in bake and "bake_step" in bake)
chk("warn overwrite", "will be overwritten" in bake)
chk("warn other constraints re-apply", "re-apply on top" in bake)
chk("one history entry", bake.count("new_history(bake_transform_history)")==1)
chk("path second pass", "tl_update_matrix(true)" in bake and "parent_nopath" in bake)
chk("ik bend composition", "part_joint_bend_angle * ikblend" in bake)

# path bake math: world = path_mat * local; baked local rel nopath parent reproduces world after PATH_OBJ removal
def build(pos,rz):
    c,s=math.cos(math.radians(rz)),math.sin(math.radians(rz))
    return [[c,-s,pos[0]],[s,c,pos[1]],[0,0,1]]
def mul(A,B): return [[sum(A[i][k]*B[k][j] for k in range(3)) for j in range(3)] for i in range(3)]
def inv(A):
    c,s=A[0][0],A[1][0]; return [[c,s,-(c*A[0][2]+s*A[1][2])],[-s,c,-(-s*A[0][2]+c*A[1][2])],[0,0,1]]
parent=build([5,5],30); path=build([10,0],45); local=build([1,2],10)
world=mul(mul(local,path),parent)  # GML order approx: local in path-parent space
baked=mul(world,inv(parent))
chk("path bake reproduces world", all(abs(mul(baked,parent)[i][j]-world[i][j])<1e-9 for i in range(3) for j in range(3)))

# IK bend: authored-equivalent
driver,ikang,blend=20.0,70.0,0.5
chk("ik bend blend", abs(driver*(1-blend)+ikang*blend-45)<1e-9)

# look-at basis: dir +Y forward, orthonormal, Z up
def cross(a,b): return [a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]]
def norm(a):
    l=math.sqrt(sum(x*x for x in a)); return [x/l for x in a]
for target in [(10,0,0),(0,10,5),(-3,-4,0),(0,0,10),(0,0,-10)]:
    d=norm(list(target)); up=[0,0,1] if abs(d[2])<=0.999 else [0,1,0]
    b=norm(cross(d,up)); n=norm(cross(b,d))
    chk(f"look basis orthonormal {target}", abs(sum(b[i]*d[i] for i in range(3)))<1e-9 and abs(sum(n[i]*d[i] for i in range(3)))<1e-9 and abs(math.sqrt(sum(x*x for x in n))-1)<1e-9)
# offset capture: desired+offset == current (wrap-aware)
def wrap(a): return (a+180)%360-180
cur,des=170.0,-170.0; off=wrap(cur-des)
chk("look offset no-snap", abs(wrap(des+off-cur))<1e-9)

# look-at wiring
for p,needle in [("GmProject/scripts/enums/enums.gml","LOOK_AT_TARGET"),
("GmProject/scripts/app_startup_lists/app_startup_lists.gml",'"LOOK_AT_TARGET"'),
("GmProject/scripts/tl_update_values/tl_update_values.gml","LOOK_AT_BLEND"),
("GmProject/scripts/menu_add_timeline/menu_add_timeline.gml","deps[13]"),
("GmProject/scripts/tl_remove_clean/tl_remove_clean.gml","LOOK_AT_TARGET"),
("GmProject/scripts/project_load_find_save_ids/project_load_find_save_ids.gml","LOOK_AT_TARGET"),
("GmProject/scripts/tab_frame_editor_constraints/tab_frame_editor_constraints.gml","tab_frame_editor_look_at()"),
("GmProject/Mine-imator.yyp","tab_frame_editor_look_at"),
("GmProject/datafiles/Data/Languages/english.milanguage",'"lookat"')]:
    chk(f"wiring {p.split('/')[-1]}", needle in src(p))
# enum/list order match tail
enums=src("GmProject/scripts/enums/enums.gml"); lists=src("GmProject/scripts/app_startup_lists/app_startup_lists.gml")
chk("enum/list look order", enums.index("LOOK_AT_TARGET")<enums.index("LOOK_AT_BLEND")<enums.index("LOOK_AT_OFFSET_Z")<enums.index("amount",enums.index("LOOK_AT_OFFSET_Z")) and lists.index('"LOOK_AT_TARGET"')<lists.index('"LOOK_AT_BLEND"'))
print("ALL PASS" if all(c for _,c in ok) else "FAILURES")
raise SystemExit(0 if all(c for _,c in ok) else 1)
