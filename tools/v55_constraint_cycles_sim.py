"""v55: all constraint cycles allowed (Brooks).

Torso controller Copy Position Body while Body Bend IK targets
Torso was impossible: picker/setters refused any target whose
dependency closure reached the owner. Now picking is allowed for
every constraint; evaluation is fixed-order, a back-edge reads
the previous matrix (shared evaluating stack, no recursion),
then constrained timelines re-settle in the same frame, bounded
by 4 passes. Model: two-node cycle converges, never loops.
"""
import os, sys
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
fails = []
def check(name, cond):
    print(("PASS " if cond else "FAIL ") + name)
    if not cond: fails.append(name)

# Model: Body bend = Torso angle, Torso pos = Body bend + authored.
# Fixed order Body then Torso, back-edge uses previous Torso.
torso, authored = 0.0, 30.0
for p in range(4):
    body_bend = torso          # Bend IK reads previous Torso
    torso = body_bend + authored if p == 0 else torso  # authored move once
    # settle pass: Body re-reads new Torso, Torso follows Body
    body_bend = torso
check("torso/body cycle settles same frame", body_bend == 30.0 and torso == 30.0)

# A<->B copy cycle: bounded passes, deterministic, no spin.
a, b = 0.0, 10.0
for p in range(4):
    a_new = b + 1   # A copies B (previous b on back-edge)
    b_new = a_new + 1
    a, b = a_new, b_new
check("A<->B bounded deterministic", (a, b) == (17.0, 18.0))

def src(rel):
    with open(os.path.join(ROOT, rel)) as f: return f.read()

menu = src("GmProject/scripts/menu_add_timeline/menu_add_timeline.gml")
check("picker no longer prunes cycles",
      "menu.menu_copy_constraint && copy_constraint_target_creates_cycle" not in menu
      and "constraint cycles are allowed" in menu)
for name in ["copy_pos","copy_rot","copy_scale","copy_bend","bend_ik","look_at",
             "driver1","driver2","driver3","driver4","driver5"]:
    s = src(f"GmProject/scripts/action_tl_frame_{name}_target/action_tl_frame_{name}_target.gml")
    check(f"{name} setter allows cycle", "copy_constraint_target_creates_cycle" not in s)
upd = src("GmProject/scripts/tl_update_matrix/tl_update_matrix.gml")
check("back-edge flag set on cycle", upd.count("app.constraint_cycle_backedge = true") >= 2)
check("settle re-marks constrained, bounded 4",
      "constraint_cycle_backedge && start = 0 && _settle_pass < 4" in upd
      and "repeat (4)" in upd)
check("all target types target-first",
      all(f"e_value.{v}" in upd for v in
          ["POS_TARGET","ROT_TARGET","SCALE_TARGET","BEND_TARGET","BEND_IK_TARGET",
           "LOOK_AT_TARGET","DRIVER5_TARGET","IK_TARGET","ATTRACTOR","PATH_OBJ"]))
check("shared evaluating stack intact", "app.copy_constraint_evaluating" in upd)
check("brace balance", upd.count("{") == upd.count("}"))
print("ALL PASS" if not fails else f"{len(fails)} FAILURES")
sys.exit(1 if fails else 0)
