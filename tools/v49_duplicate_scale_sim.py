#!/usr/bin/env python3
"""v49: duplicating something scales it (Brooks).

Root cause: tl_duplicate copied keyframe values raw, so a
constraint/driver/IK target inside the duplicated tree still
pointed at the ORIGINAL timeline. A part copy-scaling from its
scaled root got the root scale twice (new parent + original
target); a self-driver read the original's evaluated scale and
applied its offset again. Also, timeline-reference defaults
were passed to tl_value_find_save_id as live instances, which
returned null, so the duplicate lost default targets entirely.

Fix: after the whole tree is duplicated, remap references in
the copy tree (defaults, live values, keyframes) to the
matching copies via the .copy pointers; references outside the
tree are unchanged. Defaults keep the live instance.
"""
import pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
G = ROOT / "GmProject" / "scripts"

# --- model 1: default-only Copy Scale target lost on duplicate ---
# Object with no keyframes: value = value_default, target = scaled
# object (sca 2), own sca 1, blend 1, offset 0.
own, target_sca = 1.0, 2.0
orig_eval = target_sca                      # copy scale replaces own
old_dup_eval = own                          # target nulled: back to own sca
new_dup_eval = target_sca                   # target kept/remapped
assert (orig_eval, old_dup_eval, new_dup_eval) == (2.0, 1.0, 2.0)

# --- model 2: self-driver reads original evaluated scale ---
authored, ratio, off = 1.0, 1.0, 0.5
orig_eval = authored * ratio + off                    # 1.5
old_dup_eval = orig_eval * ratio + off                # target=original: 2.0
new_dup_eval = authored * ratio + off                 # target=self: 1.5
assert (orig_eval, old_dup_eval, new_dup_eval) == (1.5, 2.0, 1.5)

# --- model 3: duplicate rig must be independent of the original ---
# Part copy-scaling from its root, duplicated with the root. If the
# original root is scaled afterwards, the old duplicate (target =
# original root) scales with it; the remapped duplicate does not.
def part_world(parent_sca, target_sca):
    return parent_sca * target_sca
assert part_world(2.0, 3.0) == 6.0    # old: original root scaled to 3 leaks in
assert part_world(2.0, 2.0) == 4.0    # new: copied root stays 2

# Default target loss mechanism: save_id_find(instance) -> null
def save_id_find(v):
    return v if isinstance(v, str) and v else None
assert save_id_find(12345) is None        # old: default target lost
assert save_id_find("abc") == "abc"       # save ids still resolve

# --- source checks ---
src = (G / "tl_duplicate/tl_duplicate.gml").read_text()
assert "function tl_duplicate(is_child = false)" in src
assert "tl_duplicate(true)" in src                       # recursive children
assert "if (!is_child)" in src and "tl_duplicate_remap_refs(id)" in src
for vid in ["PATH_OBJ", "ATTRACTOR", "IK_TARGET", "IK_TARGET_ANGLE",
            "POS_TARGET", "ROT_TARGET", "SCALE_TARGET", "BEND_TARGET",
            "BEND_IK_TARGET", "LOOK_AT_TARGET"]:
    assert f"e_value.{vid}" in src, vid
assert "driver_value_is_target(vid)" in src
# defaults keep live timeline instances instead of nulling them
assert "tl_duplicate_ref_value(v) && is_real(_def)" in src
assert "value_default[v] = _def" in src
# remap covers defaults, live values and keyframes, recurses tree+parts
assert "value_default[v] = tl_duplicate_remap_one(value_default[v])" in src
assert "value[v] = tl_duplicate_remap_one(value[v])" in src
assert "keyframe_list[|k].value[v] = tl_duplicate_remap_one" in src
assert "tl_duplicate_remap_refs(tree_list[|t])" in src
assert "tl_duplicate_remap_refs(part_list[|p])" in src
assert "val.copy != null && val.copy != val" in src
assert "update_matrix = true" in src
assert src.count("{") == src.count("}")

# copy pointers are cleared for every timeline at duplicate start,
# so a stale .copy from an earlier duplicate can never be remapped to
act = (G / "action_tl_duplicate/action_tl_duplicate.gml").read_text()
assert "root_copy = null" in act and "copy = null" in act
assert act.index("copy = null") < act.index("\ttl_duplicate()")

print("v49_duplicate_scale_sim: ALL PASS")
