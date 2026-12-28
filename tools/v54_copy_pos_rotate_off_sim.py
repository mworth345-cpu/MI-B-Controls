#!/usr/bin/env python3
"""v54: Copy Position with Rotate OFF still moves (orbits) with the
target, it just does not turn the object. Before, Rotate off was a
plain translation delta (desired = POS + target world + offset), so
a target rotating in place left the object sitting still. Position
is now always evaluated in target space; Rotate only gates the v53
orientation block. Capture is always the child formula, so toggling
Rotate either way is snap-free.
"""
import math, pathlib
R = pathlib.Path(__file__).resolve().parent.parent
def src(p): return (R / p).read_text()
ok = []
def chk(n, c): ok.append(bool(c)); print(("PASS " if c else "FAIL ") + n)

# Model: object at POS (10,0,0), offset 0, target at origin.
# Target rotates 90 deg about Z in place.
def rz(d, p):
    a = math.radians(d); c, s = math.cos(a), math.sin(a)
    return (c * p[0] - s * p[1], s * p[0] + c * p[1], p[2])
pos, off = (10.0, 0.0, 0.0), (0.0, 0.0, 0.0)
local = tuple(pos[i] + off[i] for i in range(3))
old_off = tuple(local[i] + 0.0 for i in range(3))  # delta: target world 0
chk("old Rotate off: rotating target, object sits still",
    old_off == (10.0, 0.0, 0.0))
new_off = rz(90, local)
chk("new Rotate off: object orbits to (0,10,0)",
    abs(new_off[0]) < 1e-9 and abs(new_off[1] - 10) < 1e-9)
# Orientation: Rotate off keeps authored, on turns with target.
chk("Rotate off orientation unchanged", rz(0, (1.0, 0.0, 0.0)) == (1.0, 0.0, 0.0))
chk("Rotate on orientation turns", abs(rz(90, (1.0, 0.0, 0.0))[1] - 1) < 1e-9)
# Capture no-snap both toggle directions: captured offset solves
# (POS + offset) in target space = current world position.
cur = (3.0, 7.0, 1.0)                      # current world pos
tgt_rot, tgt_pos = 30, (1.0, 2.0, 0.0)     # target turned + moved
rel = tuple(cur[i] - tgt_pos[i] for i in range(3))
loc = rz(-tgt_rot, rel)                     # inverse target matrix
cap_off = tuple(loc[i] - pos[i] for i in range(3))
back = tuple(rz(tgt_rot, tuple(pos[i] + cap_off[i] for i in range(3)))[i]
             + tgt_pos[i] for i in range(3))
chk("capture exact, toggle snap-free",
    all(abs(back[i] - cur[i]) < 1e-9 for i in range(3)))

upd = src("GmProject/scripts/tl_update_matrix/tl_update_matrix.gml")
chk("no delta formula left",
    "driver_eval_pos_x + postarget.matrix[MAT_X]" not in upd)
chk("position always target-space",
    upd.count("point3D_mul_matrix(point3D(driver_eval_pos_x") == 1)
chk("position not gated on Rotate",
    "if (value[e_value.COPY_POS_CHILD])\n\t\t{\n\t\t\t// Child" not in upd)
chk("orientation still gated on Rotate (v56 COPY_POS_ROTATE)",
    "if (value[e_value.COPY_POS_ROTATE] && rottarget = null)" in upd
    and "value[e_value.COPY_POS_CHILD]" not in upd)
chk("capture always child formula",
    "child_override no longer changes it" in upd
    and "child = child_override" not in upd)
chk("bent half applies to position always",
    "value[e_value.COPY_POS_BEND]" in upd.split("var desired")[0][-600:])
tog = src("GmProject/scripts/action_tl_frame_copy_pos_child/"
          "action_tl_frame_copy_pos_child.gml")
chk("toggle recaptures offset", "copy_constraint_capture_offset(e_value.POS_TARGET" in tog)
for f in ["GmProject/scripts/tl_update_matrix/tl_update_matrix.gml",
          "GmProject/scripts/action_tl_frame_copy_pos_child/action_tl_frame_copy_pos_child.gml"]:
    s = src(f)
    chk(f"brace balance {f.split('/')[-1]}", s.count("{") == s.count("}"))
print("ALL PASS" if all(ok) else "FAILURES")
raise SystemExit(0 if all(ok) else 1)
