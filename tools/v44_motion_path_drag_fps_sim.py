#!/usr/bin/env python3
"""v44 (Brooks): FPS dropped moving a leg with the bent-half motion
path on. Dragging changes the keyframe POS/ROT/BEND value every
frame -> signature changed every frame -> ~121 bake_transform_evaluate
scene evaluations per displayed frame. Fix: defer resampling (and the
signature loop) while a transform interaction is active and a cache
for the object exists; resample once on release/confirm.
"""
import pathlib
root = pathlib.Path(__file__).resolve().parent.parent
def rd(p): return (root / p).read_text()

# ---- model: defer decision mirrors the GML ----
def defer(modal=False, gg=False, cursor=False, busy="", cache_tl=True, points=121):
    interacting = (modal or gg or cursor or busy == "rendercontrol"
                   or busy == "timelinemovekeyframes"
                   or busy[-4:] == "drag")
    return interacting and cache_tl and points > 0

# every way Brooks can move/bend the leg defers
assert defer(busy="rendercontrol")          # gizmo drag (move/rotate/bend)
assert defer(modal=True)                    # G/R/S/B modal
assert defer(gg=True)                       # GG place
assert defer(cursor=True)                   # motion-path cursor drag
assert defer(busy="benddrag")               # panel dragger (name+"drag")
assert defer(busy="timelinemovekeyframes")  # dragging keyframes
assert defer(busy="timelinedrag")           # timeline pan (harmless)
# idle / unrelated states do not defer
assert not defer()
assert not defer(busy="")
assert not defer(busy="menu")
assert not defer(busy="viewrotatecamera")
# no cache yet / other object selected: sample immediately even mid-drag
assert not defer(modal=True, points=0)
assert not defer(busy="rendercontrol", cache_tl=False)

# ---- model: cost over a 60-frame drag (121 samples per resample) ----
def resamples(frames, interacting_frames):
    # signature changes every interacting frame (value being dragged);
    # resample only on non-interacting frames with a stale signature
    stale, count = False, 0
    for f in range(frames):
        stale = True  # dragged value differs from cached signature
        if f not in interacting_frames and stale:
            count += 1; stale = False
    return count

drag = set(range(60))            # whole minute of dragging, then release frame
assert resamples(61, drag) == 1  # v44: once, on release
# old behaviour: resample every drag frame
assert len(drag) == 60           # 60 x 121 scene evals vs 1 x 121
# modal cancel: values restored, signature matches -> no resample
# (modelled by stale=False at release; covered by source check below
# that the cached signature is never overwritten while deferring)

# ---- source checks ----
src = rd("GmProject/scripts/view_update_surface/view_update_surface.gml")
assert "_mp_defer" in src
for token in ('view_control_modal', 'place_gg', 'motion_path_cursor_drag',
              '"rendercontrol"', '"timelinemovekeyframes"',
              'string_copy(window_busy, max(1, string_length(window_busy) - 3), 4) = "drag"',
              'motion_path_cache_tl = tl_edit',
              'array_length(motion_path_cache_points) > 0'):
    assert token in src, token
# defer gates the whole sampling block (signature loop included),
# before the signature is computed
gate = src.index("if (!_mp_defer && tl_edit != null")
sig = src.index("var _sig =")
assert gate < sig
# cached signature only written inside the resample, never while deferring:
# the single assignment sits after the gate, inside the sig-changed block
assert src.count("motion_path_cache_sig = _sig") == 1
assert src.index("motion_path_cache_sig = _sig") > gate
# v41 delete-clear still runs even while deferring (it precedes the gate)
assert src.index("timeline_length <= 0") < gate
# draw block unchanged: cached path still draws during the drag
assert "motion_path_cache_tl = tl_edit && array_length(motion_path_cache_points) > 0" in src
# brace balance
assert src.count("{") == src.count("}")

print("v44 motion path drag FPS sim: ALL PASS")
