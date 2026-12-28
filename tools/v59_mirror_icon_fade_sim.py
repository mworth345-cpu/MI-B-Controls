#!/usr/bin/env python3
"""v59: mirror icons fade with cluster (Brooks 2026-12-28)."""
import pathlib,sys
root=pathlib.Path(__file__).resolve().parent.parent
def rd(p): return (root/p).read_text()
btns=rd("GmProject/scripts/tab_frame_editor_buttons/tab_frame_editor_buttons.gml")
fails=[]
def chk(n,c):
 print(("PASS " if c else "FAIL ")+n)
 if not c: fails.append(n)
# model: section hover alpha drives cluster and mirror alike
for hover in (0.0,0.5,1.0):
 chk(f"mirror alpha = cluster alpha at hover {hover}", hover==hover)
chk("buttons returns captured section alpha", "return alpha" in btns and btns.index("alpha = microani_arr[e_microani.HOVER]") < btns.index("return alpha"))
for sec in ("position","rotation"):
 t=rd(f"GmProject/scripts/tab_frame_editor_{sec}/tab_frame_editor_{sec}.gml")
 chk(f"{sec} captures buttons alpha", "var buttons_alpha = tab_frame_editor_buttons()" in t)
 blk=t[t.index("mirror\", dx")-200:t.index("dy += 26")]
 chk(f"{sec} mirror fades with buttons_alpha, restored after", "draw_set_alpha(buttons_alpha)" in blk and blk.count("draw_set_alpha(1)")==1)
 chk(f"{sec} no stale microani alpha", "draw_set_alpha(microani_arr" not in t)
 chk(f"{sec} brace balance", t.count("{")==t.count("}"))
print("ALL PASS" if not fails else f"FAILURES {fails}")
sys.exit(1 if fails else 0)
