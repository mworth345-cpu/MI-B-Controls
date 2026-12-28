#!/usr/bin/env python3
"""v53: Copy Position Rotate rotates the object with the target,
composed with own rotation (v25 overwrote own rotation and broke
rigs, v26 orbit-only looked dead). Plus v50/v52 stale-target guard.

Matrix model in standard convention; GML matrix_multiply(a, b)
applies a first, then b, i.e. standard b @ a.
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
def inv(A):  # rotation transpose
    return [[A[j][i] for j in range(3)] for i in range(3)]
def close(A, B):
    return all(abs(A[i][j] - B[i][j]) < 1e-9 for i in range(3) for j in range(3))

# Capture: Off = inv(T) @ O @ inv(R); evaluation F = T @ Off @ R
T, O, Rown = rz(30), mul(rz(10), rx(20)), rz(45)
Off = mul(mul(inv(T), O), inv(Rown))
chk("capture exact, no snap", close(mul(mul(T, Off), Rown), O))
# Target turns by +90 world: object orientation turns by +90
T2 = mul(rz(90), T)
chk("target turn rotates object", close(mul(mul(T2, Off), Rown), mul(rz(90), O)))
# Own rotation key changes: object rotates relative, not overwritten
R2 = mul(rz(15), Rown)
F_own = mul(mul(T, Off), R2)
chk("own rotation still applies", not close(F_own, O) and close(F_own, mul(O, mul(inv(Rown), R2))))
# v25 model (F = T @ inv(T) @ O) ignored own rotation: regression guard
chk("v25 model ignored own rot", close(mul(T, mul(inv(T), O)), O))

upd = src("GmProject/scripts/tl_update_matrix/tl_update_matrix.gml")
# v64: orientation block restored (Rotate also rotates the
# object), Bend IK cycle isolated via pass 1 snapshot.
chk("v64 orientation block present", "ownrot3" in upd
    and "COPY_POS_ROTATE] && rottarget = null" in upd
    and "matrix_pass1" in upd)
chk("orbit gated on Rotate", "if (value[e_value.COPY_POS_ROTATE])" in upd)
chk("driver rot still used elsewhere", "driver_eval_rot_x" in upd)
chk("capture follows rotate state", "child_override = null ? own.value[e_value.COPY_POS_ROTATE]" in upd)
chk("v64 rotate_own capture path", "rotate_own" in upd)
for f in ["action_tl_frame_copy_pos_child", "action_tl_frame_copy_pos_target"]:
    s = src(f"GmProject/scripts/{f}/{f}.gml")
    chk(f"v64 rot capture {f}", "_roff" in s and "COPY_ROT_OFFSET_X" in s)
chk("copy rotation target stays in charge", "rottarget" in upd)

# Stale-target guard model: dependent D in evaluating stack, its
# target T dirty and not in stack. Old outer guard skipped
# target-first (D read old T); inner guard alone recurses safely.
def target_first(stack, curtl, tgt, old):
    if old and curtl in stack:
        return False
    return tgt not in stack
chk("old guard stale", not target_first(["D"], "D", "T", True))
chk("new guard updates target", target_first(["D"], "D", "T", False))
chk("cycle still guarded", not target_first(["A", "B"], "B", "A", False))
chk("no outer evaluating guard", "if (!array_contains(app.copy_constraint_evaluating, curtl))" not in upd)
chk("inner guards kept", upd.count("!array_contains(app.copy_constraint_evaluating, _tgt)") == 1
    and upd.count("!array_contains(app.copy_constraint_evaluating, _anc)") == 1)

for f in ["GmProject/scripts/tl_update_matrix/tl_update_matrix.gml",
          "GmProject/scripts/action_tl_frame_copy_pos_child/action_tl_frame_copy_pos_child.gml",
          "GmProject/scripts/action_tl_frame_copy_pos_target/action_tl_frame_copy_pos_target.gml"]:
    s = src(f)
    chk(f"brace balance {f.split('/')[-1]}", s.count("{") == s.count("}"))
print("ALL PASS" if all(ok) else "FAILURES")
raise SystemExit(0 if all(ok) else 1)
