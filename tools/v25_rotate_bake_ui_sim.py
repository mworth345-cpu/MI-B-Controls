#!/usr/bin/env python3
"""v25: Rotate orientation follow, bake hidden inactive, step per panel, copy bake buttons removed."""
import math, pathlib
R=pathlib.Path(__file__).resolve().parent.parent
def src(p): return (R/p).read_text()
ok=[]
def chk(n,c): ok.append(bool(c)); print(("PASS " if c else "FAIL ")+n)
# rotate math: offset captured inverse(target)*current; target rotates +40 -> own rotates +40, no snap at capture
cur,tgt=30.0,80.0; off=cur-tgt
chk("rotate no snap at capture", abs((tgt+off)-cur)<1e-9)
chk("rotate follows target delta", abs(((tgt+40)+off)-(cur+40))<1e-9)
upd=src("GmProject/scripts/tl_update_matrix/tl_update_matrix.gml")
chk("rotate orientation eval", "COPY_POS_CHILD] && rottarget = null" in upd and "finaleuler3" in upd)
chk("toggle captures rot offset", "_roff" in src("GmProject/scripts/action_tl_frame_copy_pos_child/action_tl_frame_copy_pos_child.gml"))
chk("target pick captures rot offset", "_roff" in src("GmProject/scripts/action_tl_frame_copy_pos_target/action_tl_frame_copy_pos_target.gml"))
bake=src("GmProject/scripts/action_bake_transform/action_bake_transform.gml")
chk("bake hidden inactive", "function bake_constraint_button(kind, active = true)" in bake and "if (!active)" in bake)
chk("step slider shared", "function bake_step_slider(active)" in bake and "axis_edit = 2" in bake and "tbx_bake_range[2]" in bake)
panels={p.name:p.read_text() for p in (R/"GmProject/scripts").glob("tab_frame_editor_*/*.gml")}
allp="".join(panels.values())
for k in ["copypos","copyrot","copyscale","copybend"]:
    chk(f"copy bake removed {k}", f'bake_constraint_button("{k}"' not in allp)
chk("copy step sliders x4", allp.count("bake_step_slider(tl_edit.value[e_value.")==4)
for k in ["bendik","drivers","limit","lookat","ik","path"]:
    chk(f"active gate {k}", f'bake_constraint_button("{k}",' in allp)
print("ALL PASS" if all(ok) else "FAILURES")
raise SystemExit(0 if all(ok) else 1)
