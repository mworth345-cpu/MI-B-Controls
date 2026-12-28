"""v55: all constraint cycles allowed (Brooks).

Torso controller Copy Position Body while Body Bend IK targets
Torso was impossible: picker/setters refused any target whose
dependency closure reached the owner. Now picking is allowed for
every constraint; evaluation is fixed-order, a back-edge reads
the previous matrix (shared evaluating stack, no recursion),
then (v60) MICB-style two-pass evaluation: authored + Bend IK,
then constraints, cycle back-edge reads pass 1, no iteration.
Model: two-node cycle gives the MICB result, never loops.
"""
import os, sys
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
fails = []
def check(name, cond):
    print(("PASS " if cond else "FAIL ") + name)
    if not cond: fails.append(name)

# Model v60 two-pass: pass 1 Torso authored 30, Body bend 30;
# pass 2 Torso follows bent Body, bend reads authored rot 30.
torso_rot = 30.0
body_bend = torso_rot          # pass 1 Bend IK
torso_pos = body_bend          # pass 2 Copy Position
body_bend = torso_rot          # pass 2 Bend IK, rot unchanged
check("torso/body cycle same frame, no amplify", body_bend == 30.0 and torso_pos == 30.0)

# A<->B copy cycle: MICB list order, exactly two passes.
a1, b1 = 0.0, 10.0             # pass 1 authored
a = b1 + 1                     # pass 2: A reads B pass 1
b = a + 1                      # pass 2: B reads A pass 2
check("A<->B MICB result, no iteration", (a, b) == (11.0, 12.0))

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
check("MICB two-pass, closure, no settle iteration",
      "repeat (_two_pass ? 2 : 1)" in upd
      and "copy_constraint_pass2_closure(_seeds)" in upd
      and "copy_constraint_depends_on(_tgt, curtl)" in upd
      and "repeat (4)" not in upd)
check("all target types target-first",
      all(f"e_value.{v}" in upd for v in
          ["POS_TARGET","ROT_TARGET","SCALE_TARGET","BEND_TARGET","BEND_IK_TARGET",
           "LOOK_AT_TARGET","DRIVER5_TARGET","IK_TARGET","ATTRACTOR","PATH_OBJ"]))
check("shared evaluating stack intact", "app.copy_constraint_evaluating" in upd)
check("brace balance", upd.count("{") == upd.count("}"))
print("ALL PASS" if not fails else f"{len(fails)} FAILURES")
sys.exit(1 if fails else 0)
