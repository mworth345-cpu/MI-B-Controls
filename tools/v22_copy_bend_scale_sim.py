"""v22 sim (items 3-5): per-channel copy dropdowns, Copy Scale
Offset, Copy Bend constraint. Models the GML formulas in
tl_update_matrix exactly:

  scale: sca = lerp(own, target_sca + COPY_SCALE_OFFSET, blend*axis)
         (0 result -> 0.0001, never singular)
  bend:  final_inherit += angle_difference_fix(
             target_final_inherit + COPY_BEND_OFFSET, own_final_inherit)
             * blend        (enabled axes only; wrap-aware per axis)

plus guards (null/deleted/self), cycle (evaluating stack), chain
(target updated first), and source checks that the new values,
actions, dropdowns and labels are registered.
"""
import os, re, sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
fails = []
def check(name, cond):
    print(("PASS " if cond else "FAIL ") + name)
    if not cond:
        fails.append(name)
def approx(a, b, eps=1e-9):
    return all(abs(x - y) < eps for x, y in zip(a, b))

def clamp(v, lo, hi):
    return max(lo, min(hi, v))
def lerp(a, b, t):
    return a + (b - a) * t
def angle_difference_fix(a1, a2):  # GML: ((((a1-a2) mod 360)+540) mod 360)-180
    return (((a1 - a2) % 360) + 540) % 360 - 180

def copy_scale(own, target_sca, offset, blend, axes):
    out = list(own)
    if target_sca is None:
        return out
    for i in range(3):
        out[i] = lerp(out[i], target_sca[i] + offset[i],
                      clamp(blend, 0, 1) * (1 if axes[i] else 0))
        if out[i] == 0:
            out[i] = 0.0001
    return out

def copy_bend(own_final, target_final, offset, blend, axes, self_target=False):
    out = list(own_final)
    if target_final is None or self_target:
        return out
    b = clamp(blend, 0, 1)
    if b == 0:
        return out
    for i in range(3):
        if axes[i]:
            out[i] += angle_difference_fix(target_final[i] + offset[i], out[i]) * b
    return out

# --- Copy Scale offset ---
check("scale offset 0 = old v19 result",
      copy_scale([2, 1, 1], [3, 4, 5], [0, 0, 0], 1, [1, 1, 1]) == [3, 4, 5])
check("scale offset adds to desired (full blend)",
      copy_scale([1, 1, 1], [2, 2, 2], [0.5, -0.5, 1], 1, [1, 1, 1]) == [2.5, 1.5, 3])
check("scale offset blends from own (50%)",
      approx(copy_scale([1, 1, 1], [3, 3, 3], [1, 1, 1], 0.5, [1, 1, 1]), [2.5, 2.5, 2.5]))
check("scale disabled axis keeps own, offset ignored",
      copy_scale([2, 2, 2], [5, 5, 5], [10, 10, 10], 1, [1, 0, 1]) == [15, 2, 15])
check("scale blend 0 keeps own exactly",
      copy_scale([2, 3, 4], [9, 9, 9], [1, 1, 1], 0, [1, 1, 1]) == [2, 3, 4])
check("scale offset to exactly 0 guarded (no singular matrix)",
      copy_scale([1, 1, 1], [1, 2, 3], [-1, 0, 0], 1, [1, 1, 1]) == [0.0001, 2, 3])
check("scale no/deleted target keeps own",
      copy_scale([2, 2, 2], None, [5, 5, 5], 1, [1, 1, 1]) == [2, 2, 2])

# --- Copy Bend ---
# own final = own authored + parent inherit + IK etc (already final)
check("bend full copy replaces final bend",
      copy_bend([10, 20, 30], [40, -50, 60], [0, 0, 0], 1, [1, 1, 1]) == [40, -50, 60])
check("bend offset adds to desired",
      copy_bend([0, 0, 0], [30, 30, 30], [10, -10, 0], 1, [1, 1, 1]) == [40, 20, 30])
check("bend blend 50% halfway",
      copy_bend([0, 0, 0], [80, -40, 20], [0, 0, 0], 0.5, [1, 1, 1]) == [40, -20, 10])
check("bend disabled axis keeps own final (not zeroed)",
      copy_bend([10, 20, 30], [90, 90, 90], [5, 5, 5], 1, [1, 0, 1]) == [95, 20, 95])
check("bend blend 0 / no target / self keeps own",
      copy_bend([10, 20, 30], [90, 90, 90], [5, 5, 5], 0, [1, 1, 1]) == [10, 20, 30]
      and copy_bend([10, 20, 30], None, [5, 5, 5], 1, [1, 1, 1]) == [10, 20, 30]
      and copy_bend([10, 20, 30], [90, 90, 90], [5, 5, 5], 1, [1, 1, 1], self_target=True) == [10, 20, 30])
# wrap: own 170, target -170 -> shortest path is +20 through 180, half = 180
r = copy_bend([170, -170, 0], [-170, 170, 0], [0, 0, 0], 0.5, [1, 1, 1])
check("bend wrap-aware blend (170 -> -170 via 180)",
      abs(abs(r[0]) - 180) < 1e-9 and abs(abs(r[1]) - 180) < 1e-9 and r[2] == 0)
r = copy_bend([170, 0, 0], [-170, 0, 0], [0, 0, 0], 1, [1, 0, 0])
check("bend full copy wrap lands on target angle",
      abs(angle_difference_fix(r[0], -170)) < 1e-9)

# --- ordering: target first, chain, cycle ---
# Timelines in list order A,B,C. A bend->B, B bend->C. Evaluating
# stack: updating A first updates B, which updates C first.
class TL:
    def __init__(self, name, own_final, target=None, offset=(0, 0, 0)):
        self.name, self.own, self.target, self.offset = name, list(own_final), target, offset
        self.final = list(own_final)   # previous-frame value
        self.dirty = True
def update(tl, stack):
    if tl in stack:
        return  # cycle guard: never recurse into evaluating target
    if tl.target is not None and tl.target is not tl and tl.target.dirty:
        stack.append(tl)
        update(tl.target, stack)
        stack.pop()
    base = list(tl.own)
    if tl.target is not None and tl.target is not tl:
        base = copy_bend(base, tl.target.final, tl.offset, 1, [1, 1, 1])
    tl.final = base
    tl.dirty = False

C = TL("C", [30, 0, 0]); B = TL("B", [0, 0, 0], C, (10, 0, 0)); A = TL("A", [0, 0, 0], B, (5, 0, 0))
for tl in (A, B, C):  # list order, all re-marked dirty
    if tl.dirty:
        update(tl, [])
check("bend chain A->B->C same frame (no lag)", A.final == [45, 0, 0] and B.final == [40, 0, 0])

A2 = TL("A2", [0, 0, 0]); B2 = TL("B2", [90, 0, 0])
A2.target, B2.target = B2, A2
A2.final, B2.final = [0, 0, 0], [90, 0, 0]  # previous frame
for tl in (A2, B2):
    if tl.dirty:
        update(tl, [])
# B2 evaluates first (A2 on the stack, read as prev-frame 0), then A2
# reads B2's fresh 0: terminates, no recursion, deterministic.
check("bend cycle A<->B terminates, uses prev-frame other side",
      A2.final == [0, 0, 0] and B2.final == [0, 0, 0])

# --- source registration checks ---
def read(rel):
    with open(os.path.join(ROOT, rel), encoding="utf-8", errors="replace") as f:
        return f.read()
enums = read("GmProject/scripts/enums/enums.gml")
order = ["EASE_OUT_Y", "COPY_SCALE_OFFSET_X", "COPY_SCALE_OFFSET_Y", "COPY_SCALE_OFFSET_Z",
         "BEND_TARGET", "COPY_BEND_BLEND", "COPY_BEND_X", "COPY_BEND_Y", "COPY_BEND_Z",
         "COPY_BEND_OFFSET_X", "COPY_BEND_OFFSET_Y", "COPY_BEND_OFFSET_Z", "amount"]
base = enums.index("\t\tEASE_OUT_Y,")
idx = [enums.index("\t\t" + n + ",", base) if n != "amount"
       else enums.index("\t\tamount", base) for n in order]
check("enums appended in order after EASE_OUT_Y (no index shift)", idx == sorted(idx))
tab = read("GmProject/scripts/tab_frame_editor_copy_constraint/tab_frame_editor_copy_constraint.gml")
check("tab has 4 channel dropdowns",
      all(f'tab_frame_editor_copy_dropdown("{n}"' in tab
          for n in ("copypos", "copyrot", "copyscale", "copybend")))
check("tab scale offset + bend controls wired",
      "action_tl_frame_copy_scale_offset" in tab and "action_tl_frame_copy_bend_target" in tab
      and "COPY_BEND_BLEND" in tab)
yyp = read("GmProject/Mine-imator.yyp")
for a in ("action_tl_frame_copy_scale_offset", "action_tl_frame_copy_bend",
          "action_tl_frame_copy_bend_target", "action_tl_frame_copy_bend_blend",
          "action_tl_frame_copy_bend_offset"):
    check(f"{a} script + yyp registration",
          os.path.exists(os.path.join(ROOT, "GmProject/scripts", a, a + ".gml"))
          and os.path.exists(os.path.join(ROOT, "GmProject/scripts", a, a + ".yy"))
          and a in yyp)
lang = read("GmProject/datafiles/Data/Languages/english.milanguage")
check("language labels copybend + scale offset",
      '"copybend": "Copy bend"' in lang and lang.count('"offsetx": "Offset X"') >= 4)
upd = read("GmProject/scripts/tl_update_matrix/tl_update_matrix.gml")
check("tl_update_matrix bend target-first + dirty-mark + apply",
      "_targets[3] = curtl.value[e_value.BEND_TARGET]" in upd
      and "copy_constraint_mark_dirty()" in upd and "tl.value[e_value.BEND_TARGET]" in upd
      and "tl_update_copy_bend_constraint()" in upd
      and "COPY_SCALE_OFFSET_X + _sci" in upd)
check("defaults: bend blend/axes 1, offsets 0, target null (source)",
      "case e_value.BEND_TARGET:" in read("GmProject/scripts/tl_value_default/tl_value_default.gml")
      and "case e_value.COPY_BEND_BLEND:" in read("GmProject/scripts/tl_value_default/tl_value_default.gml")
      and "case e_value.COPY_SCALE_OFFSET_X:" in read("GmProject/scripts/tl_value_default/tl_value_default.gml"))

print("ALL PASS" if not fails else f"FAILURES {fails}")
sys.exit(1 if fails else 0)
