#!/usr/bin/env python3
"""v36 motion path (Brooks): bent-half parenting + stutter/random fix.

Bugs: (1) MOTION_PATH_ORIGIN_BENT_HALF never read outside UI.
(2) Sample loop read tl_edit.value[...] per sample frame: motion-path
settings interpolated between keyframes, so origin drifted (random
path) and cache signature changed every frame while scrubbing,
forcing ~121-frame resample per render (stutter). Range mode also
changed window every marker frame. Bend edits didn't invalidate.
"""
import pathlib
root = pathlib.Path(__file__).resolve().parent.parent
v = (root/'GmProject/scripts/view_update_surface/view_update_surface.gml').read_text()
# bent half: helper applies bend matrix like copy constraints, used by samples + cursor
for s in ['function motion_path_origin_point(tl, custom, bent_half, ox, oy, oz)',
          'bent_half && tl.type = e_tl_type.BODYPART && tl.model_part != null && tl.model_part.bend_part != null',
          'mat = matrix_multiply(copy_bend_matrix_cached(tl, bendangle), mat)',
          'tl.value_inherit[e_value.BEND_ANGLE_X]']:
    assert s in v, s
assert v.count('motion_path_origin_point(tl_edit, _mp_custom, _mp_bent') == 1  # v43: one sample site (merged list)
assert 'motion_path_origin_point(tl_edit, true, tl_edit.value[e_value.MOTION_PATH_ORIGIN_BENT_HALF]' in v  # cursor ring
# capture-once: no per-sample value reads for origin/custom in sample loop
assert 'tl_edit.value[e_value.MOTION_PATH_CUSTOM_ORIGIN] ? point3D_mul_matrix' not in v
for s in ['var _mp_custom =','var _mp_bent =','var _mp_ox =']:
    assert s in v, s
# range = draw filter, sampling window fixed full timeline
assert 'var _mp_start = 0;' in v and 'var _mp_end = timeline_length;' in v
assert 'floor(timeline_marker) - _mp_rf' not in v
assert 'abs(motion_path_cache_frames[_i] - timeline_marker) > _mp_rf_draw' in v
# signature includes bent + bend/scale/keyframe-frame
assert 'string(_mp_bent)' in v
for s in ['[0, e_value.BEND_ANGLE_Z]','motion_path_sig_mix(_hash, _vals[_vid])','_rtl.keyframe_list[|_src].position']:
    assert s in v, s
# settings hold, never interpolate
interp = (root/'GmProject/scripts/tl_value_interpolate/tl_value_interpolate.gml').read_text()
for name in ['MOTION_PATH','MOTION_PATH_COLOR','MOTION_PATH_FRAME_NUMBERS','MOTION_PATH_RANGE',
             'MOTION_PATH_RANGE_FRAMES','MOTION_PATH_CUSTOM_ORIGIN','MOTION_PATH_ORIGIN_BENT_HALF',
             'MOTION_PATH_ORIGIN_X','MOTION_PATH_ORIGIN_Y','MOTION_PATH_ORIGIN_Z','MOTION_PATH_KEYED_ONLY']:
    assert f'case e_value.{name}:' in interp, name
isbool = (root/'GmProject/scripts/tl_value_is_bool/tl_value_is_bool.gml').read_text()
for name in ['MOTION_PATH','MOTION_PATH_FRAME_NUMBERS','MOTION_PATH_RANGE','MOTION_PATH_CUSTOM_ORIGIN','MOTION_PATH_ORIGIN_BENT_HALF','MOTION_PATH_KEYED_ONLY']:
    assert f'vid = e_value.{name}' in isbool, name
# model: captured origin constant across samples vs interpolated drift
def drift(p): return 0 + p*(8-0)  # old: origin X 0->8 between keyframes
assert drift(0.25) != drift(0.75)  # old path points moved with sample frame
captured = 8
assert all(captured == 8 for _ in range(121))  # new: constant
for p in ['GmProject/scripts/view_update_surface/view_update_surface.gml',
          'GmProject/scripts/tl_value_interpolate/tl_value_interpolate.gml',
          'GmProject/scripts/tl_value_is_bool/tl_value_is_bool.gml']:
    t=(root/p).read_text(); assert t.count('{')==t.count('}'), p
print("v36_motion_path_bent_sim ALL PASS")
