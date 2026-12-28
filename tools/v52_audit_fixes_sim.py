#!/usr/bin/env python3
"""v52: final-version audit fixes 1-4 (Brooks said skip 5).

1. Constraint cycle stack-overflow: copy_constraint_evaluating was
   per-instance, recursing with (target) checked that timeline's own
   empty stack, so an imported A->B->A cycle recursed forever. The
   stack now lives on app and every read/write is app-qualified.
2. Bake snapshot: created keyframes copied live value[] (the marker's
   values), so unwritten channels (alpha/colour/texture/visibility,
   unchecked transform) silently altered animation. Phase 1 now
   snapshots authored values per baked frame and phase 2 applies the
   snapshot to created keyframes (SOUND_OBJ refcount rebalanced).
3. Motion path stale: signature summed only POS/ROT/BEND/SCA_X, so
   easing, constraint/driver/IK/Look-at/Limit edits, SCA_Y/Z and
   reparenting never resampled. Signature now hashes all
   motion-relevant values (defaults + keyframes) of the timelines
   that can move the object, plus parent/inherit flags.
4. Sampling side effects: bake_transform_evaluate swept the marker,
   firing particle spawners and playing/stopping audio. It now pins
   marker_previous and raises bake_transform_evaluating, which
   tl_update_values checks before audio/particle triggers.
"""
import math
import pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
G = ROOT / "GmProject" / "scripts"


def read(p):
    return (G / p).read_text()


def braces(t):
    return t.count("{") == t.count("}")


# ---- 1: shared cycle stack -------------------------------------------
m = read("tl_update_matrix/tl_update_matrix.gml")
assert "array_contains(copy_constraint_evaluating" not in m
assert "array_add(copy_constraint_evaluating" not in m
assert m.count("app.copy_constraint_evaluating") >= 6  # v65: v39 system, shared stack kept
assert "app.copy_constraint_evaluating = out" in m  # pop writes shared stack
startup = read("app_startup_interface_views/app_startup_interface_views.gml")
assert "copy_constraint_evaluating = []" in startup
assert "bake_transform_evaluating = false" in startup


# model: per-instance stack never sees the cycle; shared stack does
class TL:
    def __init__(self, name):
        self.name = name
        self.target = None
        self.stack = []  # per-instance (old)


def eval_old(tl, depth=0):
    if depth > 50:
        return "overflow"
    if tl.target is not None and tl.target not in tl.stack:
        tl.stack.append(tl)
        r = eval_old(tl.target, depth + 1)
        tl.stack.pop()
        return r
    return "ok"


def eval_new(tl, shared, depth=0):
    if depth > 50:
        return "overflow"
    if tl.target is not None and tl.target not in shared:
        shared.append(tl)
        r = eval_new(tl.target, shared, depth + 1)
        shared.pop()
        return r
    return "ok"


a, b, c = TL("A"), TL("B"), TL("C")
a.target, b.target, c.target = b, c, a  # imported cycle A->B->C->A
assert eval_old(a) == "overflow"
assert eval_new(a, []) == "ok"

# ---- 2: bake snapshot -------------------------------------------------
bake = read("action_bake_transform/action_bake_transform.gml")
assert "snapshots[array_length(snapshots)] = array_copy_1d(tl.value)" in bake
assert "kf.value[v] = snapshots[i][v]" in bake
assert "snapshots[i][e_value.SOUND_OBJ].count++" in bake
assert "kf.value[e_value.SOUND_OBJ].count--" in bake
# snapshot taken in phase 1, applied only to created keyframes in phase 2
assert bake.index("snapshots[array_length(snapshots)]") < bake.index("Phase 2: history")
assert bake.index("was_created = true") < bake.index("kf.value[v] = snapshots[i][v]")

# model: alpha animated 0->1 over frames 0..10, marker at 10, bake 0..10
def alpha(f):
    return f / 10.0

created_old = {f: alpha(10) for f in range(0, 11, 5)}   # marker copy
created_new = {f: alpha(f) for f in range(0, 11, 5)}    # per-frame snapshot
assert created_old[0] != alpha(0) and created_old[5] != alpha(5)
assert all(created_new[f] == alpha(f) for f in created_new)

# ---- 3: motion path signature ----------------------------------------
v = read("view_update_surface/view_update_surface.gml")
for s in ["_mp_rel", "_mp_target_vids", "motion_path_sig_mix",
          "[0, e_value.BEND_ANGLE_Z]",
          "[e_value.PATH_OBJ, e_value.IK_ANGLE_OFFSET]",
          "[e_value.ROT_TARGET, e_value.LOOK_AT_OFFSET_Z]",
          "_rtl.value_default", "real(_rtl.parent)",
          "_rtl.inherit_position", "_rtl.lock_bend", "_rtl.type = e_tl_type.PATH",
          "var _kf_total = 0;", "var _pos_sum = 0;",
          "_kf_total += ds_list_size(_rtl.keyframe_list);",
          "_pos_sum += _rtl.keyframe_list[|_src].position;"]:
    assert s in v, s
assert "\n\t\t\t_sum +=" not in v  # old weighted sum gone


# model of motion_path_sig_mix
def mix(h, val):
    if isinstance(val, str):
        for ch in val:
            h = mix(h, ord(ch))
        return h
    term = -987654321 if val is None else round(val * 4096)
    term = term - math.floor(term / 2147483647) * 2147483647
    h = h * 33 + term
    return h - math.floor(h / 2147483647) * 2147483647


def sig(values):
    h = 5381
    for val in values:
        h = mix(h, val)
    return h


base = [0, 0, 0, 1, 1, 1, "easeinoutquad", 0.25, None, 0]
assert sig(base) == sig(list(base))
# easing edit, SCA_Y edit, constraint offset, target change, reparent
for i, new in [(6, "linear"), (4, 2), (7, 0.5), (8, 12345), (9, 7)]:
    changed = list(base)
    changed[i] = new
    assert sig(changed) != sig(base), i
assert sig([None]) != sig([0])  # null sentinel distinct from 0

# ---- 4: sampling side effects ----------------------------------------
assert "app.bake_transform_evaluating = true" in bake
assert "app.bake_transform_evaluating = false" in bake
assert "app.timeline_marker_previous = frame" in bake
vals = read("tl_update_values/tl_update_values.gml")
assert "!app.bake_transform_evaluating && app.timeline_marker > app.timeline_marker_previous && app.timeline_playing" in vals
assert "!app.bake_transform_evaluating && app.timeline_marker > app.timeline_marker_previous && keyframe_prev != keyframe_current" in vals


# model: trigger condition old vs new during a sweep
def triggers(marker, previous, evaluating):
    return (not evaluating) and marker > previous


assert triggers(50, 10, False)       # old: sweep past spawner fires it
assert not triggers(50, 50, True)    # new: pinned + flag, no fire

for t in (m, bake, v, vals, startup):
    assert braces(t)

print("v52 audit fixes sim: ALL PASS")
