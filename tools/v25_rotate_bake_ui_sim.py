#!/usr/bin/env python3
"""v25 bake UI (Rotate orientation-follow reverted in v26, see v26_copy_opt_sim)."""
import math, pathlib
R=pathlib.Path(__file__).resolve().parent.parent
def src(p): return (R/p).read_text()
ok=[]
def chk(n,c): ok.append(bool(c)); print(("PASS " if c else "FAIL ")+n)
upd=src("GmProject/scripts/tl_update_matrix/tl_update_matrix.gml")
chk("rotate orbit-only (v26 revert)", "finaleuler3" not in upd and "MICB orbit-only" in upd)
bake=src("GmProject/scripts/action_bake_transform/action_bake_transform.gml")
chk("bake hidden inactive", "function bake_constraint_dropdown(kind, active = true, show_button = true)" in bake and "if (!active)" in bake)
chk("bake dropdown range shared", "draw_button_collapse(key" in bake and "tbx_bake_range[bi]" in bake and "bake_values = [bake_start, bake_end, bake_step]" in bake)
panels={p.name:p.read_text() for p in (R/"GmProject/scripts").glob("tab_frame_editor_*/*.gml")}
allp="".join(panels.values())
for k in ["copypos","copyrot","copyscale","copybend"]:
    chk(f"copy bake dropdown no button {k}", f'bake_constraint_dropdown("{k}", tl_edit' in allp and ", false)" in allp)
chk("copy bake dropdowns x4", allp.count("!= null, false)")==4)
for k in ["bendik","drivers","limit","lookat","ik","path"]:
    chk(f"active gate {k}", f'bake_constraint_dropdown("{k}",' in allp)
print("ALL PASS" if all(ok) else "FAILURES")
raise SystemExit(0 if all(ok) else 1)
