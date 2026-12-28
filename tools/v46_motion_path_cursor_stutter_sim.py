#!/usr/bin/env python3
"""v46: motion-path 3D cursor stutter (Brooks, after v37/freeze).

Two root causes, neither was the freeze defer itself:
1. Ring hit-test compared mouse_x/mouse_y (window coords) with the
   ring's content coords -- off by content_x/content_y (~panel width),
   so the ring drag never started; the click fell through to
   viewclick/camera/gizmo.
2. Origin X/Y/Z (+ Range frames) panel draggers: draw_dragger calls
   script(delta, true), but the actions ignored `add` and set the
   value to the delta itself, so the origin oscillated frame to frame
   while dragging (the visible stutter), freeze or not.
"""
import pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
G = ROOT / "GmProject" / "scripts"

# --- model: dragger delta handling, old vs new ---
def drag(old_value, mouse_steps, mul=0.1, add_aware=True):
    """draw_dragger: drag_value starts at value, += step*mul each frame;
    d = drag_value - value; script(d, true)."""
    value, drag_value, seen = old_value, old_value, []
    for step in mouse_steps:
        drag_value += step * mul
        d = drag_value - value
        value = value + d if add_aware else d  # tl_value_set add vs absolute
        seen.append(round(value, 4))
    return seen

steps = [10] * 6  # steady drag right
new = drag(5.0, steps, add_aware=True)
old = drag(5.0, steps, add_aware=False)
assert new == [6.0, 7.0, 8.0, 9.0, 10.0, 11.0], new          # smooth, monotonic
assert old[0] == 1.0 and old[1] == 6.0 and old[2] == 2.0, old  # oscillates = stutter
assert all(b > a for a, b in zip(new, new[1:]))

# --- model: ring hit-test coords ---
content_x, content_y, ring = 248, 40, (300, 200)  # content coords
mouse = (content_x + ring[0], content_y + ring[1])  # window coords on ring
import math
assert math.dist(mouse, ring) > 14                       # old: never grabs
assert math.dist((mouse[0]-content_x, mouse[1]-content_y), ring) < 14  # new: grabs

# --- source checks ---
view = (G / "view_update_surface/view_update_surface.gml").read_text()
assert "point_distance(mouse_x - content_x, mouse_y - content_y" in view
assert "point_distance(mouse_x, mouse_y, _ox" not in view
assert 'window_busy = "motionpathcursordrag"' in view
assert "action_tl_frame_motion_path_origin_x(tl_edit.value" in view  # persist on release
assert "action_tl_frame_motion_path_origin_z(tl_edit.value" in view
cursor_block = view[view.index("v29 custom origin"):view.index("v12 axis guide")]
assert 'motion_path_cache_sig = ""' not in cursor_block  # no per-frame clear
assert view.count("{") == view.count("}")

for name, vid in [("origin_x", "MOTION_PATH_ORIGIN_X"), ("origin_y", "MOTION_PATH_ORIGIN_Y"),
                  ("origin_z", "MOTION_PATH_ORIGIN_Z"), ("range_frames", "MOTION_PATH_RANGE_FRAMES")]:
    src = (G / f"action_tl_frame_motion_path_{name}/action_tl_frame_motion_path_{name}.gml").read_text()
    assert f"function action_tl_frame_motion_path_{name}(val, add = false)" in src, name
    assert f"tl_value_set(e_value.{vid}, val, add)" in src, name
    assert f"tl_value_set_start(action_tl_frame_motion_path_{name}, true)" in src, name

print("v46 motion path cursor stutter sim: ALL PASS")
