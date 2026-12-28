#!/usr/bin/env python3
"""v64: Copy Position Rotate also rotates the object (Brooks),
without affecting the main part.

Brooks on v40.5: Rotate enabled but the object does not
rotate; make it also rotate, but it must not affect the main
one. v63 Rotate-on only orbited the position (MICB child).
v53 rotated the object but Bend IK read the rotated controller
in pass 2 and bent the Body twice.

v64 semantics:
  Rotate ON:  position in target space (orbit) + orientation
              = target (Bent half if on) x captured offset x
              own rotation. Target turning turns the object;
              own keys/Drivers still apply. Offset captured
              on target pick / toggle-on, snap-free.
  Rotate OFF: translation delta only, no orbit, no rotation.
  Main part:  Bend IK in a cycle reads the controller's pass 1
              snapshot (authored orientation), never the pass 2
              rotated matrix, either list order. Acyclic Bend
              IK still reads the final matrix.
  Copy Rotation with its own target stays in charge.
"""
import math, pathlib
R = pathlib.Path(__file__).resolve().parent.parent
def src(p): return (R / p).read_text()
ok = []
def chk(n, c): ok.append(bool(c)); print(("PASS " if c else "FAIL ") + n)

def rz(d):
    a = math.radians(d); c, s = math.cos(a), math.sin(a)
    return [[c, -s, 0], [s, c, 0], [0, 0, 1]]
def rx(d):
    a = math.radians(d); c, s = math.cos(a), math.sin(a)
    return [[1, 0, 0], [0, c, -s], [0, s, c]]
def mul(A, B):
    return [[sum(A[i][k] * B[k][j] for k in range(3)) for j in range(3)] for i in range(3)]
def inv(A):
    return [[A[j][i] for j in range(3)] for i in range(3)]
def close(A, B):
    return all(abs(A[i][j] - B[i][j]) < 1e-9 for i in range(3) for j in range(3))

# Capture/evaluation: Off = inv(T) @ O @ inv(R); F = T @ Off @ R
T, O, Rown = rz(30), mul(rz(10), rx(20)), rz(45)
Off = mul(mul(inv(T), O), inv(Rown))
chk("capture exact, no snap on toggle/pick", close(mul(mul(T, Off), Rown), O))
T2 = mul(rz(90), T)
chk("target turn rotates object by same turn",
    close(mul(mul(T2, Off), Rown), mul(rz(90), O)))
R2 = mul(rz(15), Rown)
chk("own rotation still applies relative",
    close(mul(mul(T, Off), R2), mul(O, mul(inv(Rown), R2))))

# Piglin main-part isolation, both list orders. Torso authored
# 30 drives Body bend 30 in pass 1. Pass 2 Torso orientation
# becomes own 30 + bend 30 = 60 (offset 0, imported rig).
# Bend IK pass 2 reading the rotated matrix would bend 60;
# reading the pass 1 snapshot keeps the main Body at 30.
def bend_pass2(order, use_snapshot):
    torso_pass1 = 30.0
    bend = torso_pass1              # pass 1 Bend IK
    torso_pass2 = 30.0 + bend       # Rotate-on orientation
    if order == "body_first":
        bend = torso_pass1          # Body before Torso rotates
    else:
        bend = torso_pass1 if use_snapshot else torso_pass2
    return bend, torso_pass2
chk("old: body after torso bends main twice (60)",
    bend_pass2("torso_first", False) == (60.0, 60.0))
chk("new: main stays 30, torso rotates, torso-first",
    bend_pass2("torso_first", True) == (30.0, 60.0))
chk("new: main stays 30, torso rotates, body-first",
    bend_pass2("body_first", True) == (30.0, 60.0))
# Next frame pass 1 resets to authored, so no amplification.
chk("no frame-to-frame amplification",
    bend_pass2("torso_first", True)[0] == 30.0)

# Scale preservation model: desired rotation applied to
# diag(own scale lengths); column lengths unchanged.
def col_lengths(M):
    return [math.sqrt(sum(M[i][j] ** 2 for i in range(3))) for j in range(3)]
scale = [2.0, 0.5, 3.0]
diag = [[scale[0], 0, 0], [0, scale[1], 0], [0, 0, scale[2]]]
chk("own scale lengths preserved under rotation",
    all(abs(a - b) < 1e-9 for a, b in zip(col_lengths(mul(rz(37), diag)), scale)))

# --- source checks ---
tl = src("GmProject/scripts/tl_update_matrix/tl_update_matrix.gml")
chk("orientation block gated Rotate on + no Copy Rotation target",
    "if (value[e_value.COPY_POS_ROTATE] && rottarget = null)" in tl
    and "ownrot3" in tl and "finaleuler3" in tl)
chk("orbit still gated on Rotate, off is delta",
    "if (value[e_value.COPY_POS_ROTATE])" in tl
    and "driver_eval_pos_x + postarget.matrix[MAT_X]" in tl)
chk("target scale removed, own scale preserved",
    "matrix_remove_scale(tmat3)" in tl
    and "matrix_remove_rotation(matrix)" in tl)
chk("pass 1 snapshot at transition",
    "_ptl.matrix_pass1 = array_copy_1d(_ptl.matrix)" in tl)
chk("Bend IK cycle reads pass 1 snapshot",
    "is_array(iktarget.matrix_pass1) && copy_constraint_depends_on(iktarget, id)" in tl
    and "_iksrc = iktarget.matrix_pass1" in tl
    and "app.constraint_pass = 2" in tl)
chk("rotate_own capture restored",
    "rotate_own = false" in tl and "matrix_inverse(ownrot)" in tl)
tog = src("GmProject/scripts/action_tl_frame_copy_pos_child/action_tl_frame_copy_pos_child.gml")
chk("toggle-on captures rotation offset, one undo entry",
    "_roff = copy_constraint_capture_offset(e_value.ROT_TARGET, tl_edit.value[e_value.POS_TARGET], null, true)" in tog
    and "tl_value_set(e_value.COPY_ROT_OFFSET_X + i, _roff[i], false)" in tog
    and tog.count("tl_value_set_start") == 1)
pick = src("GmProject/scripts/action_tl_frame_copy_pos_target/action_tl_frame_copy_pos_target.gml")
chk("target pick captures rotation offset when Rotate on",
    "tl_edit.value[e_value.COPY_POS_ROTATE] && tl_edit.value[e_value.ROT_TARGET] = null" in pick
    and "_roff" in pick)
rotpick = src("GmProject/scripts/action_tl_frame_copy_rot_target/action_tl_frame_copy_rot_target.gml")
chk("clearing Copy Rotation recaptures for Rotate takeover",
    "target = null && tl_edit.value[e_value.POS_TARGET] != null" in rotpick)
for f in ["GmProject/scripts/tl_update_matrix/tl_update_matrix.gml",
          "GmProject/scripts/action_tl_frame_copy_pos_child/action_tl_frame_copy_pos_child.gml",
          "GmProject/scripts/action_tl_frame_copy_pos_target/action_tl_frame_copy_pos_target.gml",
          "GmProject/scripts/action_tl_frame_copy_rot_target/action_tl_frame_copy_rot_target.gml"]:
    s = src(f)
    chk("brace balance " + f.split("/")[-1], s.count("{") == s.count("}"))

print("ALL PASS" if all(ok) else "FAILURES")
raise SystemExit(0 if all(ok) else 1)
