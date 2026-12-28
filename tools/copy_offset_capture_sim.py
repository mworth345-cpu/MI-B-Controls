"""v23 sim: offset auto-capture on copy-constraint target set.

Brooks/MICB behaviour: picking a target must not move the object;
the OFFSET values are solved so the constrained result equals the
current evaluated transform, then it follows target movement.

Models the GML evaluation formulas (tl_update_matrix) and the
capture formulas (copy_constraint_capture_offset) exactly:
  pos non-child: desired = POS + target_world + offset
  pos child:     desired = (POS + offset) transformed by target mat
  rot:           desired_rot = offset_rot then target_rot
                 (row-vector: p * offset * target)
  scale:         desired = target_SCA + offset, lerp from own
  bend:          desired = target_inherit + offset, wrap-aware
"""
import math, os, sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
fails = []
def check(name, cond):
    print(("PASS " if cond else "FAIL ") + name)
    if not cond:
        fails.append(name)
def approx(a, b, eps=1e-9):
    return all(abs(x - y) < eps for x, y in zip(a, b))
def clamp(v, lo, hi): return max(lo, min(hi, v))
def lerp(a, b, t): return a + (b - a) * t
def adf(a1, a2): return (((a1 - a2) % 360) + 540) % 360 - 180

# --- tiny 4x4 row-vector matrix helpers (p' = p * M) ---
def mat_mul(A, B):
    return [[sum(A[i][k] * B[k][j] for k in range(4)) for j in range(4)]
            for i in range(4)]
def mat_inv(M):
    # Gauss-Jordan
    n = 4
    A = [row[:] + [1.0 if i == j else 0.0 for j in range(n)]
         for i, row in enumerate(M)]
    for c in range(n):
        piv = max(range(c, n), key=lambda r: abs(A[r][c]))
        A[c], A[piv] = A[piv], A[c]
        d = A[c][c]
        A[c] = [v / d for v in A[c]]
        for r in range(n):
            if r != c and A[r][c] != 0:
                f = A[r][c]
                A[r] = [v - f * w for v, w in zip(A[r], A[c])]
    return [row[n:] for row in A]
def xform(p, M):
    v = [p[0], p[1], p[2], 1.0]
    return [sum(v[k] * M[k][j] for k in range(4)) for j in range(3)]
def translation(M): return [M[3][0], M[3][1], M[3][2]]
def rot_z(deg):
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return [[c, s, 0, 0], [-s, c, 0, 0], [0, 0, 1, 0], [0, 0, 0, 1]]
def rot_x(deg):
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return [[1, 0, 0, 0], [0, c, s, 0], [0, -s, c, 0], [0, 0, 0, 1]]
def make(pos, rotmat):
    M = [row[:] for row in rotmat]
    M[3] = [pos[0], pos[1], pos[2], 1.0]
    return M

# --- Position, non-child (Brooks's cube example) ---
own_pos = [10.0, -4.0, 3.0]          # authored POS
cur_world = [25.0, 6.0, 3.0]         # current evaluated (parented)
tgt_world = [100.0, 50.0, -20.0]
off = [cur_world[i] - own_pos[i] - tgt_world[i] for i in range(3)]
desired = [own_pos[i] + tgt_world[i] + off[i] for i in range(3)]
check("pos non-child: no jump on target set", approx(desired, cur_world))
# target then moves by delta -> object moves by same delta from original
delta = [5.0, -2.0, 7.0]
desired2 = [own_pos[i] + tgt_world[i] + delta[i] + off[i] for i in range(3)]
check("pos non-child: follows target movement from original",
      approx(desired2, [cur_world[i] + delta[i] for i in range(3)]))
# fresh constraint, blend 0.5: final = lerp(authored_world, desired, .5)
check("pos fresh blend 0.5 exact (desired == authored world)",
      approx([lerp(cur_world[i], desired[i], 0.5) for i in range(3)], cur_world))

# --- Position, child mode (rotated + translated target) ---
tmat = make([40.0, -10.0, 8.0], mat_mul(rot_z(30), rot_x(-20)))
cur = [12.0, 34.0, -6.0]
local = xform(cur, mat_inv(tmat))
off_c = [local[i] - own_pos[i] for i in range(3)]
desired_c = xform([own_pos[i] + off_c[i] for i in range(3)], tmat)
check("pos child: no jump on target set (rotated target)",
      approx(desired_c, cur, 1e-9))
# target rotates further: object keeps captured local offset
tmat2 = make([40.0, -10.0, 8.0], mat_mul(rot_z(80), rot_x(-20)))
moved = xform([own_pos[i] + off_c[i] for i in range(3)], tmat2)
check("pos child: rigidly follows target rotation",
      approx(xform(moved, mat_inv(tmat2)), local, 1e-9))

# --- Rotation: offset = own * inverse(target) (row-vector order) ---
own_rot = mat_mul(rot_z(45), rot_x(10))
tgt_rot = mat_mul(rot_x(-70), rot_z(15))
off_rot = mat_mul(own_rot, mat_inv(tgt_rot))
desired_rot = mat_mul(off_rot, tgt_rot)
check("rot: desired orientation == current (no snap)",
      all(approx(desired_rot[i], own_rot[i], 1e-9) for i in range(4)))
# target rotates by extra R: desired = offset * (target * R) keeps offset
extra = rot_z(90)
desired_rot2 = mat_mul(off_rot, mat_mul(tgt_rot, extra))
check("rot: follows target rotation keeping captured offset",
      all(approx(desired_rot2[i], mat_mul(own_rot, extra)[i], 1e-9)
          for i in range(4)))

# --- Scale ---
own_sca, tgt_sca = [2.0, 1.0, 0.5], [4.0, 4.0, 4.0]
off_s = [own_sca[i] - tgt_sca[i] for i in range(3)]
check("scale fresh: desired == own scale",
      approx([tgt_sca[i] + off_s[i] for i in range(3)], own_sca))
check("scale fresh blend 0.5 exact",
      approx([lerp(own_sca[i], tgt_sca[i] + off_s[i], 0.5)
              for i in range(3)], own_sca))
# retarget: current evaluated from old target, capture against new
old_tgt, old_off, blend = [3.0, 3.0, 3.0], [0.5, 0.0, -0.5], 1.0
cur_sca = [lerp(own_sca[i], old_tgt[i] + old_off[i], blend) for i in range(3)]
new_tgt = [1.0, 2.0, 1.0]
off_s2 = [cur_sca[i] - new_tgt[i] for i in range(3)]
check("scale retarget full blend: no jump",
      approx([lerp(own_sca[i], new_tgt[i] + off_s2[i], 1.0)
              for i in range(3)], cur_sca))

# --- Bend (wrap-aware, clamp range -180..180) ---
cur_bend, tgt_bend = [170.0, -30.0, 10.0], [-170.0, 40.0, 10.0]
off_b = [adf(cur_bend[i], tgt_bend[i]) for i in range(3)]
final_b = [cur_bend[i] + adf(tgt_bend[i] + off_b[i], cur_bend[i])
           for i in range(3)]
check("bend: no jump, offset wraps to [-180,180]",
      approx(final_b, cur_bend) and all(-180 <= o <= 180 for o in off_b))
check("bend fresh blend 0.5 exact",
      approx([cur_bend[i] + adf(tgt_bend[i] + off_b[i], cur_bend[i]) * 0.5
              for i in range(3)], cur_bend))

# --- Source wiring checks ---
def read(p):
    with open(os.path.join(ROOT, p)) as f:
        return f.read()
upd = read("GmProject/scripts/tl_update_matrix/tl_update_matrix.gml")
check("helper exists in tl_update_matrix",
      "function copy_constraint_capture_offset(target_value, target, child_override = null, rotate_own = false)" in upd)
for name, tv, offv in [("pos", "POS_TARGET", "COPY_POS_OFFSET_X"),
                       ("rot", "ROT_TARGET", "COPY_ROT_OFFSET_X"),
                       ("scale", "SCALE_TARGET", "COPY_SCALE_OFFSET_X"),
                       ("bend", "BEND_TARGET", "COPY_BEND_OFFSET_X")]:
    src = read(f"GmProject/scripts/action_tl_frame_copy_{name}_target/"
               f"action_tl_frame_copy_{name}_target.gml")
    cap = src.find(f"copy_constraint_capture_offset(e_value.{tv}, target)")
    start = src.find("tl_value_set_start")
    check(f"{name}: capture before history start (one undo)",
          0 <= cap < start)
    check(f"{name}: offsets written in same action",
          f"tl_value_set(e_value.{offv} + i, _off[i], false)" in src)
    check(f"{name}: cycle guard kept",
          "copy_constraint_target_creates_cycle" not in src)
check("null target leaves offsets untouched (helper returns null)",
      "if (target = null || !instance_exists(target))\n\t\treturn null" in upd)

# --- Child default ON + toggle recapture (v23, Brooks) ---
# Object currently child-mode at cur (captured off_c above); toggling
# to non-child recaptures offset for non-child formula -> no jump,
# then follows target translation delta only.
off_nc = [cur[i] - own_pos[i] - translation(tmat)[i] for i in range(3)]
desired_nc = [own_pos[i] + translation(tmat)[i] + off_nc[i] for i in range(3)]
check("toggle child->non-child: recapture, no jump", approx(desired_nc, cur, 1e-9))
check("toggle child->non-child: delta follow only",
      approx([own_pos[i] + translation(tmat)[i] + delta[i] + off_nc[i]
              for i in range(3)],
             [cur[i] + delta[i] for i in range(3)], 1e-9))
# And back: non-child at desired_nc, recapture child offset -> no jump
local2 = xform(desired_nc, mat_inv(tmat))
off_c2 = [local2[i] - own_pos[i] for i in range(3)]
check("toggle non-child->child: recapture, no jump",
      approx(xform([own_pos[i] + off_c2[i] for i in range(3)], tmat),
             desired_nc, 1e-9))

deflt = read("GmProject/scripts/tl_value_default/tl_value_default.gml")
seg = deflt[deflt.find("case e_value.COPY_POS_BLEND:"):]
check("COPY_POS_CHILD defaults ON (return 1 group)",
      "case e_value.COPY_POS_CHILD:" in seg[:seg.find("return 1")])
check("v63: Rotate on target-space, off delta formula",
      "driver_eval_pos_x + postarget.matrix[MAT_X]" in upd
      and "point3D_mul_matrix(point3D(driver_eval_pos_x" in upd
      and "if (value[e_value.COPY_POS_ROTATE])" in upd)
tog = read("GmProject/scripts/action_tl_frame_copy_pos_child/"
           "action_tl_frame_copy_pos_child.gml")
cap = tog.find("copy_constraint_capture_offset(e_value.POS_TARGET, "
               "tl_edit.value[e_value.POS_TARGET], _rotate)")
check("child toggle recaptures before history start (one undo)",
      0 <= cap < tog.find("tl_value_set_start"))
check("v63 rotate toggle writes ROTATE + CHILD in sync + offsets",
      "tl_value_set(e_value.COPY_POS_ROTATE, _rotate, false)" in tog and
      "tl_value_set(e_value.COPY_POS_CHILD, _rotate, false)" in tog and
      "tl_value_set(e_value.COPY_POS_OFFSET_X + i, _off[i], false)" in tog)
check("v63: capture formula follows rotate state",
      "child_override = null ? own.value[e_value.COPY_POS_ROTATE]" in upd
      and "cur[X] - own.driver_eval_pos_x - target.matrix[MAT_X]" in upd)

print("ALL PASS" if not fails else f"{len(fails)} FAILURES")
sys.exit(1 if fails else 0)
