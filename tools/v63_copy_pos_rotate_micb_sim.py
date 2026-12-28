#!/usr/bin/env python3
"""v63: Copy Position Rotate is MICB COPY_POS_CHILD (Brooks).

Brooks on v40.4 Piglin rig: Rotate disabled yet Torso rotates,
only supposed to copy position; Rotate enabled breaks the rig
and scales it.

Root causes: v54 made Rotate-off orbit in target space anyway
(position swings around the turning target, looks like
rotating), and v53 made Rotate-on overwrite orientation with
target x offset x own, which Bend IK then read in pass 2 and
bent the Body twice (non-uniform controller scale made the
distortion read as scaling).

MICB semantics restored:
  Rotate ON  (CHILD on):  desired = (POS + offset) in target
             space. Object moves/orbits with target,
             orientation untouched.
  Rotate OFF (CHILD off): desired = POS + target translation
             + offset. Object moves with target, no orbit,
             no rotation. Only the position is copied.
Orientation follow stays Copy Rotation's job.
"""
import math, pathlib
R = pathlib.Path(__file__).resolve().parent.parent
def src(p): return (R / p).read_text()
ok = []
def chk(n, c): ok.append(bool(c)); print(("PASS " if c else "FAIL ") + n)

def rz(d, p):
    a = math.radians(d); c, s = math.cos(a), math.sin(a)
    return (round(c * p[0] - s * p[1], 9), round(s * p[0] + c * p[1], 9), p[2])
def add(a, b): return tuple(x + y for x, y in zip(a, b))

# Target at (100,0,0) turning 0 -> 90 about Z. Object POS (0,0,20),
# offset captured so it starts at (110,0,20) either way.
T_POS = (100.0, 0.0, 0.0)
POS = (0.0, 0.0, 20.0)
def desired_on(angle, offset):   # target space
    return add(T_POS, rz(angle, add(POS, offset)))
def desired_off(offset):         # translation delta, angle-free
    return add(add(POS, T_POS), offset)

off_on = (10.0, 0.0, 0.0)
chk("on: starts at captured spot", desired_on(0, off_on) == (110.0, 0.0, 20.0))
chk("on: orbits with turning target", desired_on(90, off_on) == (100.0, 10.0, 20.0))
off_off = (10.0, 0.0, 0.0)
chk("off: starts at same spot", desired_off(off_off) == (110.0, 0.0, 20.0))
chk("off: target turning does not move it around",
    desired_off(off_off) == (110.0, 0.0, 20.0))
chk("off: target translating still moves it",
    add(desired_off(off_off), (5.0, -3.0, 0.0)) == (115.0, -3.0, 20.0))

# Capture is snap-free toggling either way at a turned target.
cur = desired_on(90, off_on)                      # (100,10,20)
cap_off = tuple(cur[i] - POS[i] - T_POS[i] for i in range(3))
chk("toggle off capture: no jump", desired_off(cap_off) == cur)
cap_on_local = rz(-90, tuple(cur[i] - T_POS[i] for i in range(3)))
cap_on = tuple(cap_on_local[i] - POS[i] for i in range(3))
chk("toggle on capture: no jump", desired_on(90, cap_on) == cur)

# Bend IK feedback: Torso own rotation 30 drives Body bend.
# Rotate on no longer overwrites Torso orientation, so pass 2
# Bend IK reads 30 and bend stays 30 (old v53: bend 60).
def bend_after(orientation_overwrite):
    torso = 30.0
    bend = torso                       # pass 1 Bend IK
    if orientation_overwrite:
        torso = bend + torso           # v53 Rotate-on pass 2
    return torso                       # pass 2 Bend IK reads this
chk("old Rotate on: bend doubles to 60", bend_after(True) == 60.0)
chk("new Rotate on: bend stays 30", bend_after(False) == 30.0)

# Load migration model (project_load_values v63).
def migrate(map_has_child, map_has_rotate, child, rotate):
    if map_has_child and not map_has_rotate:
        rotate = child
    elif not rotate and child:
        rotate = 1
    child = rotate
    return rotate, child
chk("MICB sparse (neither): on/on", migrate(False, False, 1, 1) == (1, 1))
chk("MICB child off: off/off", migrate(True, False, 0, 1) == (0, 0))
chk("v56-v62 off+child forced on: back on, rig preserved",
    migrate(True, True, 1, 0) == (1, 1))
chk("new explicit off: stays off", migrate(True, True, 0, 0) == (0, 0))
chk("new explicit on: stays on", migrate(True, True, 1, 1) == (1, 1))

# --- source checks ---
tl = src("GmProject/scripts/tl_update_matrix/tl_update_matrix.gml")
chk("evaluation gates orbit on COPY_POS_ROTATE",
    "if (value[e_value.COPY_POS_ROTATE])" in tl)
chk("off branch is translation delta",
    "driver_eval_pos_x + postarget.matrix[MAT_X]" in tl)
# v64: Rotate-on orientation block restored, Bend IK isolated
chk("v64 orientation block gated Rotate + no rot target",
    "ownrot3" in tl and "COPY_POS_ROTATE] && rottarget = null" in tl
    and "matrix_pass1" in tl)
chk("capture formula follows rotate state",
    "child_override = null ? own.value[e_value.COPY_POS_ROTATE]" in tl
    and "cur[X] - own.driver_eval_pos_x - target.matrix[MAT_X]" in tl)
chk("v64 rotate_own capture restored", "rotate_own" in tl)
act = src("GmProject/scripts/action_tl_frame_copy_pos_child/action_tl_frame_copy_pos_child.gml")
chk("toggle captures for new state, syncs CHILD",
    "copy_constraint_capture_offset(e_value.POS_TARGET, tl_edit.value[e_value.POS_TARGET], _rotate)" in act
    and "tl_value_set(e_value.COPY_POS_CHILD, _rotate, false)" in act)
pick = src("GmProject/scripts/action_tl_frame_copy_pos_target/action_tl_frame_copy_pos_target.gml")
chk("target pick syncs CHILD + v64 rot offset capture",
    "COPY_POS_CHILD, tl_edit.value[e_value.COPY_POS_ROTATE]" in pick
    and "_roff" in pick)
load = src("GmProject/scripts/project_load_values/project_load_values.gml")
chk("load migration syncs CHILD=ROTATE",
    "arr[@ e_value.COPY_POS_CHILD] = arr[@ e_value.COPY_POS_ROTATE] ? 1 : 0" in load)
chk("Rotate defaults on like MICB CHILD",
    "case e_value.COPY_POS_ROTATE: return 1" in
    src("GmProject/scripts/tl_value_default/tl_value_default.gml"))
bake = src("GmProject/scripts/action_bake_transform/action_bake_transform.gml")
chk("bake remove clears ROTATE and CHILD",
    bake.count("e_value.COPY_POS_CHILD") >= 1 and "e_value.COPY_POS_ROTATE" in bake)
for f in ["GmProject/scripts/tl_update_matrix/tl_update_matrix.gml",
          "GmProject/scripts/action_tl_frame_copy_pos_child/action_tl_frame_copy_pos_child.gml",
          "GmProject/scripts/action_tl_frame_copy_pos_target/action_tl_frame_copy_pos_target.gml",
          "GmProject/scripts/project_load_values/project_load_values.gml"]:
    s = src(f)
    chk("brace balance " + f.split("/")[-1], s.count("{") == s.count("}"))

print("ALL PASS" if all(ok) else "FAILURES")
raise SystemExit(0 if all(ok) else 1)
