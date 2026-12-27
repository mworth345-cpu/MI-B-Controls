"""Copy Rotation constraint regression sim (v22 bug, Brooks 2026-12-27).

Root cause: the finaleuler blend loop in tl_update_copy_constraints
had no braces, so in GML only `finaleuler[i] = owneuler[i]` was the
loop body. The blend `if` ran once AFTER the loop with i = Z+1 = 3
(reading COPY_ROT_X+3 = COPY_POS_X, writing finaleuler[3]), so the
final rotation always equalled the object's own rotation: Copy
Rotation did nothing. Fix: braces around both statements.

Models old (broken) vs new (fixed) GML semantics and checks the
source really has the braced loop.
"""
import os, re, sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
fails = []
def check(name, cond):
    print(("PASS " if cond else "FAIL ") + name)
    if not cond:
        fails.append(name)

def clamp(v, lo, hi):
    return max(lo, min(hi, v))
def angle_difference_fix(a1, a2):
    return (((a1 - a2) % 360) + 540) % 360 - 180

def copy_rot_old(own, desired, blend, axes):
    # GML without braces: assignment loops, blend if runs once at i=3
    final = [0, 0, 0, 0]
    own4 = list(own) + [0]
    des4 = list(desired) + [0]
    for i in range(3):
        final[i] = own4[i]
    i = 3
    if True:  # COPY_ROT_X+3 == COPY_POS_X, default on
        final[i] += angle_difference_fix(des4[i], own4[i]) * clamp(blend, 0, 1)
    return final[:3]

def copy_rot_new(own, desired, blend, axes):
    final = [0, 0, 0]
    b = clamp(blend, 0, 1)
    for i in range(3):
        final[i] = own[i]
        if axes[i]:
            final[i] += angle_difference_fix(desired[i], own[i]) * b
    return final

own, des = [0, 0, 0], [30, -45, 90]
check("old broken loop = own rotation (bug repro)",
      copy_rot_old(own, des, 1, [1, 1, 1]) == own)
check("fixed full blend = target rotation",
      copy_rot_new(own, des, 1, [1, 1, 1]) == des)
check("fixed half blend = halfway",
      copy_rot_new(own, des, 0.5, [1, 1, 1]) == [15, -22.5, 45])
check("disabled axis keeps own rotation",
      copy_rot_new([10, 20, 30], des, 1, [1, 0, 1]) == [30, 20, 90])
check("blend 0 keeps own rotation",
      copy_rot_new([10, 20, 30], des, 0, [1, 1, 1]) == [10, 20, 30])
check("wrap-aware (350 -> 10 is +20)",
      copy_rot_new([350, 0, 0], [10, 0, 0], 1, [1, 1, 1]) == [370, 0, 0])

src = open(os.path.join(
    ROOT, "GmProject/scripts/tl_update_matrix/tl_update_matrix.gml")).read()
check("source finaleuler loop is braced",
      re.search(r"for \(var i = X; i <= Z; i\+\+\)\s*\{\s*"
                r"finaleuler\[i\] = owneuler\[i\]\s*"
                r"if \(value\[e_value\.COPY_ROT_X \+ i\]\)", src) is not None)

print("ALL PASS" if not fails else f"{len(fails)} FAILURES")
sys.exit(1 if fails else 0)
