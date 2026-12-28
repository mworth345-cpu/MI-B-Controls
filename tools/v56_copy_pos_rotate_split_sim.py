#!/usr/bin/env python3
"""v56: split Copy Position Rotate from COPY_POS_CHILD.

COPY_POS_CHILD keeps its MICB meaning (position in target space,
orientation untouched); position always orbits (v54, Brooks
confirmed). The v53 orientation-follow is gated by the new
COPY_POS_ROTATE (default 0, appended at the end of e_value).

Bug: imported MICB Piglin rig -- Torso Copy Position on the body
bodypart (bent half), bodypart Bend IK targeting Torso. v53 made
CHILD (MICB default on, sparse) also rotate Torso with the bent
body, so Bend IK read the rotated Torso and bent further; v55
settle amplified it within the same frame.

1D angle model: own Torso rotation 30, body bend starts 0,
rot offset 0 (MICB sparse). One settle pass, fixed order:
  Torso final = bend + offset + own   (Rotate on, v53/old)
              = own                   (Rotate off / MICB)
  body bend   = Torso final           (Bend IK -> Torso)
Old amplifies +30 per pass; new holds bend = 30.
"""
import math, pathlib, re
R = pathlib.Path(__file__).resolve().parent.parent
def src(p): return (R / p).read_text()
ok = []
def chk(n, c): ok.append(bool(c)); print(("PASS " if c else "FAIL ") + n)

OWN = 30.0
def settle(rotate, passes=4):
    bend, torso, history = 0.0, OWN, []
    for _ in range(passes):
        torso = (bend + 0.0 + OWN) if rotate else OWN
        bend = torso  # Bend IK reads Torso final orientation
        history.append((torso, bend))
    return history

old = settle(rotate=True)   # v53-v55: CHILD on meant Rotate on
chk("old: bend amplifies across settle", [b for _, b in old] == [30, 60, 90, 120])
new = settle(rotate=False)  # v56 MICB import: ROTATE default 0
chk("new: own rot 30, bend stays 30 across settle",
    all(t == 30 and b == 30 for t, b in new))
chk("explicit Rotate on still rotates (opt-in, same as old)",
    settle(rotate=True) == old)

# Position still orbits with Rotate off (v54 kept): target-space
# desired position rotates with the target, orientation does not.
def rz(d, p):
    a = math.radians(d); c, s = math.cos(a), math.sin(a)
    return (c * p[0] - s * p[1], s * p[0] + c * p[1], p[2])
chk("Rotate off still orbits position", rz(90, (10.0, 0.0, 0.0))[1] == 10.0)

# --- settle convergence guard model ---
def converged(prev, cur, eps=0.0001):
    return (prev is not None and len(prev) == len(cur) and len(prev) > 0
            and all(abs(a - b) <= eps for a, b in zip(prev, cur)))
def passes_until_stop(history):
    prev = None
    for i, state in enumerate(history, 1):
        if converged(prev, state):
            return i  # stop after this pass, no re-mark
        prev = state
    return len(history)
chk("guard: converged cycle stops at pass 2, not 4",
    passes_until_stop(new) == 2)
chk("guard: amplifying cycle never converges, bounded 4",
    passes_until_stop(old) == 4)
contract = [(30 - 30 * 0.5 ** i,) for i in range(1, 31)]
chk("guard: contracting cycle stops early once within eps",
    passes_until_stop(contract) < len(contract))
chk("guard: empty/mismatched snapshot never converges",
    not converged([], []) and not converged([1.0], [1.0, 2.0])
    and not converged(None, [1.0]))

# --- migration heuristic model (mirrors project_load_values) ---
def migrate(file_values, inherited):
    arr = dict(inherited); arr.update(file_values)
    if ("COPY_POS_ROTATE" not in file_values
            and arr["POS_TARGET"] is not None and arr["ROT_TARGET"] is None
            and any(arr[f"COPY_ROT_OFFSET_{a}"] != 0 for a in "XYZ")):
        arr["COPY_POS_ROTATE"] = 1 if arr["COPY_POS_CHILD"] else 0
    return arr["COPY_POS_ROTATE"]
base = {"COPY_POS_CHILD": 1, "POS_TARGET": None, "ROT_TARGET": None,
        "COPY_ROT_OFFSET_X": 0, "COPY_ROT_OFFSET_Y": 0,
        "COPY_ROT_OFFSET_Z": 0, "COPY_POS_ROTATE": 0}
chk("MICB sparse rig untouched (offset absent = 0)",
    migrate({"POS_TARGET": "body"}, base) == 0)
chk("v53/v54 Rotate on keeps rotating (captured offset)",
    migrate({"POS_TARGET": "body", "COPY_ROT_OFFSET_Y": -30}, base) == 1)
chk("v54 Rotate off (CHILD 0) does not resurrect",
    migrate({"POS_TARGET": "body", "COPY_POS_CHILD": 0,
             "COPY_ROT_OFFSET_Y": -30}, base) == 0)
chk("v56 explicit Rotate off wins over leftover offset",
    migrate({"POS_TARGET": "body", "COPY_POS_ROTATE": False,
             "COPY_ROT_OFFSET_Y": -30}, base) == 0)
chk("v56 explicit Rotate on kept",
    migrate({"POS_TARGET": "body", "COPY_POS_ROTATE": True}, base) == 1)
chk("Copy Rotation target in charge: no migration",
    migrate({"POS_TARGET": "body", "ROT_TARGET": "body",
             "COPY_ROT_OFFSET_Y": -30}, base) == 0)
chk("no Copy Position target: no migration",
    migrate({"COPY_ROT_OFFSET_Y": -30}, base) == 0)
chk("keyframe CHILD off overrides migrated Rotate-on default",
    migrate({"COPY_POS_CHILD": 0},
            {**base, "POS_TARGET": "body", "COPY_ROT_OFFSET_X": 5,
             "COPY_POS_ROTATE": 1}) == 0)
chk("keyframe inherits migrated default (POS/offset in default)",
    migrate({}, {**base, "POS_TARGET": "body",
                 "COPY_ROT_OFFSET_X": 5}) == 1)

# --- registry: enum/name alignment, appended last ---
en = src("GmProject/scripts/enums/enums.gml")
seg = en[en.index("enum e_value\n"):]; seg = seg[:seg.index("\n\t\tamount")]
enames = [l.split("//")[0].strip().rstrip(",") for l in seg.splitlines()]
enames = [n for n in enames if re.fullmatch(r"[A-Z][A-Z0-9_]*", n)]
li = src("GmProject/scripts/app_startup_lists/app_startup_lists.gml")
seg2 = li[li.index("ds_list_add(value_name_list,"):]
seg2 = seg2[:seg2.index("\n\t)")]
lnames = re.findall(r'"([A-Z][A-Z0-9_]*)"', seg2)
diffs = [(i, a, b) for i, (a, b) in enumerate(zip(enames, lnames)) if a != b]
chk("enum/name lists aligned (only legacy BEND_ANGLE name)",
    len(enames) == len(lnames) and diffs == [(9, "BEND_ANGLE_LEGACY", "BEND_ANGLE")])
chk("COPY_POS_ROTATE appended last, indices stable",
    enames[-1] == lnames[-1] == "COPY_POS_ROTATE"
    and enames[-2] == "MOTION_PATH_FRAME_NUMBER_TAG")

deflt = src("GmProject/scripts/tl_value_default/tl_value_default.gml")
chk("default COPY_POS_ROTATE = 0, CHILD still 1",
    "case e_value.COPY_POS_ROTATE: return 0" in deflt
    and "case e_value.COPY_POS_CHILD:" in deflt)
chk("bool + interpolate-hold + ease refresh registered",
    "vid = e_value.COPY_POS_ROTATE" in src("GmProject/scripts/tl_value_is_bool/tl_value_is_bool.gml")
    and "case e_value.COPY_POS_ROTATE:" in src("GmProject/scripts/tl_value_interpolate/tl_value_interpolate.gml")
    and "tl_update_values_ease(e_value.COPY_POS_ROTATE)" in src("GmProject/scripts/tl_update_values/tl_update_values.gml"))
# MCP is generic over value_name_list + tl_value_is_bool: no allowlist
mcp = src("GmProject/scripts/app_update_mcp_bridge/app_update_mcp_bridge.gml")
chk("MCP set/get generic via name list (no allowlist to extend)",
    "ds_list_find_index(value_name_list, key)" in mcp
    and "COPY_POS_CHILD" not in mcp)

# --- evaluation / UI / actions ---
upd = src("GmProject/scripts/tl_update_matrix/tl_update_matrix.gml")
chk("orientation gated on COPY_POS_ROTATE only",
    "if (value[e_value.COPY_POS_ROTATE] && rottarget = null)" in upd
    and "value[e_value.COPY_POS_CHILD]" not in upd)
chk("position always target-space (always-orbit kept)",
    upd.count("point3D_mul_matrix(point3D(driver_eval_pos_x") == 1)
chk("settle guard wired, dirty settle not suppressed",
    "copy_constraint_settle_snapshot()" in upd
    and "copy_constraint_settle_converged(_settle_prev, _settle_cur)" in upd
    and "if (!_any_dirty)\n\t\tbreak" in upd
    and "_settle_pass < 4" in upd)
chk("snapshot stride 20 (tl + matrix16 + bend3), eps guard",
    "i mod 20 = 0" in upd and "abs(prev[i] - cur[i]) > 0.0001" in upd
    and "array_length(tl.matrix) < 16" in upd)
tab = src("GmProject/scripts/tab_frame_editor_copy_constraint/tab_frame_editor_copy_constraint.gml")
chk("Rotate checkbox binds COPY_POS_ROTATE",
    "tl_edit.value[e_value.COPY_POS_ROTATE], action_tl_frame_copy_pos_child" in tab)
tog = src("GmProject/scripts/action_tl_frame_copy_pos_child/action_tl_frame_copy_pos_child.gml")
chk("toggle writes ROTATE + CHILD true, captures rot offset on",
    "tl_value_set(e_value.COPY_POS_ROTATE, _rotate, false)" in tog
    and "tl_value_set(e_value.COPY_POS_CHILD, true, false)" in tog
    and "if (_rotate && tl_edit.value[e_value.ROT_TARGET] = null)" in tog)
tgt = src("GmProject/scripts/action_tl_frame_copy_pos_target/action_tl_frame_copy_pos_target.gml")
chk("target pick captures rot offset only when Rotate on",
    "tl_edit.value[e_value.COPY_POS_ROTATE] && tl_edit.value[e_value.ROT_TARGET] = null" in tgt
    and "tl_value_set(e_value.COPY_POS_CHILD, true, false)" in tgt)

# --- save/load/bake/motion-path ---
load = src("GmProject/scripts/project_load_values/project_load_values.gml")
chk("load migration in sparse loader, explicit key wins",
    'ds_map_exists(map, "COPY_POS_ROTATE")' in load
    and "arr[@ e_value.COPY_POS_ROTATE] = arr[@ e_value.COPY_POS_CHILD] ? 1 : 0" in load
    and "arr[@ e_value.COPY_POS_CHILD] ? 1 : 0" in load)
save = src("GmProject/scripts/project_save_values/project_save_values.gml")
chk("save always writes COPY_POS_ROTATE (presence marker)",
    "v = e_value.COPY_POS_ROTATE" in save and "tl_value_is_bool(v)" in save)
bake = src("GmProject/scripts/action_bake_transform/action_bake_transform.gml")
chk("Bake & Remove copypos clears Rotate",
    'kind = "all" || kind = "copypos"' in bake
    and "vids[array_length(vids)] = e_value.COPY_POS_ROTATE" in bake)
view = src("GmProject/scripts/view_update_surface/view_update_surface.gml")
chk("motion-path signature includes appended Rotate value",
    "[e_value.COPY_POS_ROTATE, e_value.COPY_POS_ROTATE]" in view)

for f in ["tl_update_matrix/tl_update_matrix",
          "project_load_values/project_load_values",
          "project_save_values/project_save_values",
          "action_tl_frame_copy_pos_child/action_tl_frame_copy_pos_child",
          "action_bake_transform/action_bake_transform",
          "view_update_surface/view_update_surface"]:
    s = src(f"GmProject/scripts/{f}.gml")
    chk(f"brace balance {f.split('/')[-1]}", s.count("{") == s.count("}"))
print("ALL PASS" if all(ok) else "FAILURES")
raise SystemExit(0 if all(ok) else 1)
