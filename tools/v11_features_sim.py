#!/usr/bin/env python3
"""v11 numeric/logic proof: gizmo visibility, GG place conversion,
fresh-install defaults vs saved settings, scale option lists.
Mirrors the GML logic; run: python3 tools/v11_features_sim.py"""
import math

# --- Gizmo visibility: setting 0 Tool / 1 Always / 2 Hidden, hide-modal
def gizmo_show(setting, hide_modal, modal):
    if hide_modal and modal:
        return False
    return setting != 2

for setting in (0, 1, 2):
    assert gizmo_show(setting, False, False) == (setting != 2)
    assert gizmo_show(setting, False, True) == (setting != 2)   # default: modal shows
    assert gizmo_show(setting, True, True) is False             # hide-modal overrides Always
    assert gizmo_show(setting, True, False) == (setting != 2)

# --- Always-on hook: call only when surface would not (tool+transform off)
def always_calls(setting, tool, transform):
    return setting == 1 and not tool and not transform

assert always_calls(1, False, False)        # Select mode: rotation rings show
assert not always_calls(1, True, False)     # surface calls it; no double update
assert not always_calls(1, False, True)     # transform tool: surface calls it
assert not always_calls(0, False, False)    # Tool mode: follows tool (hidden)
assert not always_calls(2, False, False)    # Hidden: never

# --- GG preview conversion: world delta -> parent-space POS delta
# Parent rotated 90 deg about Z (internal), inherit scale 2 on X.
# GML matrix_remove_scale parent mat, vec3_mul_matrix(delta, inverse(mat)),
# then divide by inherit scale (pivot_apply_offset conversion).
def gg_preview(snapshot_pos, snapshot_world, target_world, parent_rot_z_deg, inherit):
    d = [t - s for t, s in zip(target_world, snapshot_world)]
    a = math.radians(-parent_rot_z_deg)  # inverse rotation
    dp = [d[0] * math.cos(a) - d[1] * math.sin(a),
          d[0] * math.sin(a) + d[1] * math.cos(a), d[2]]
    return [snapshot_pos[i] + dp[i] / max(0.0001, inherit[i]) for i in range(3)]

# Root object: POS = surface point exactly (spawn behaviour)
assert gg_preview([0, 0, 0], [0, 0, 0], [48, -16, 32], 0, [1, 1, 1]) == [48, -16, 32]
# Parented/rotated: world +X delta becomes parent -Y (rotZ90), scale halves X
p = gg_preview([10, 20, 5], [100, 0, 5], [116, 0, 21], 90, [2, 1, 1])
assert abs(p[0] - 10) < 1e-9 and abs(p[1] - 4) < 1e-9 and p[2] == 21, p
# Cancel restores snapshot exactly; confirm delta = preview - snapshot
snap = [10, 20, 5]
assert [snap[i] + (p[i] - snap[i]) for i in range(3)] == p
assert gg_preview(snap, [100, 0, 5], [100, 0, 5], 90, [2, 1, 1]) == snap  # no move, no history

# --- Defaults: fresh install vs saved settings respected
fresh = dict(advanced=True, trial=False, z_up=True, separate=True,
             invert_free=True, hide_modal=False, gizmo=(0, 0, 0),
             tool_select=True, tool_move=False)
def load(saved):
    s = dict(fresh)
    s.update(saved)  # value_get_real(saved, default) per key
    # separate off in saved settings -> combined tools restored in load
    if not s["separate"]:
        s.update(tool_select=False, tool_move=True)
    return s

assert load({}) == fresh                                   # fresh: all new defaults
old = load(dict(z_up=False, separate=False, invert_free=False, advanced=False))
assert old["z_up"] is False and old["invert_free"] is False and old["advanced"] is False
assert old["tool_move"] is True and old["tool_select"] is False  # combined tools back
assert load(dict(separate=True))["tool_select"] is True
# Advanced absent from old saved file (old code only saved when true) -> ON;
# explicit Simple saved by v11 (always written) -> respected above.

# --- Scale options
ui_scales = [0.7, 0.75, 0.8, 0.85, 0.9, 1, 1.1, 1.25]
assert 0.85 in ui_scales and all(0.7 <= s <= 1.25 for s in ui_scales)
viewport = [1, 0.9, 0.85, 0.8, 0.75, 0.5]
def viewport_valid(v):
    return v if v in viewport[1:] else 1
for v in viewport:
    assert viewport_valid(v) == v
assert viewport_valid(0.6) == 1 and viewport_valid(0) == 1

print("v11_features_sim: ALL PASS")
