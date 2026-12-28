#!/usr/bin/env python3
"""v41 motion path (Brooks): path still there after deleting keyframes.

Root cause: deleting every keyframe makes timeline_length 0, so the
sampling block (gated on timeline_length > 0) never ran and the cache
was never cleared; the draw block had no length check, so it kept
drawing the old trajectory forever. Also the keyframe count existed
only inside the weighted signature sum, where a deleted keyframe's
value terms could cancel the count term.
Fix: clear cache when length <= 0, draw gate checks length, explicit
count + position-sum signature fields, tl_keyframes_remove forces
resample.
"""
import pathlib
root = pathlib.Path(__file__).resolve().parent.parent
v = (root/'GmProject/scripts/view_update_surface/view_update_surface.gml').read_text()
# cache cleared when no keyframes left anywhere
assert 'tl_edit.value[e_value.MOTION_PATH] && timeline_length <= 0' in v
for s in ['motion_path_cache_points = [];',
          'motion_path_cache_frames = [];',
          'motion_path_cache_tags = [];',
          'motion_path_cache_tl = null;',
          'motion_path_cache_sig = "";',
          'motion_path_cache_tag_sig = "";']:
    assert s in v, s
# clear block runs before the sampling block
assert v.index('timeline_length <= 0') < v.index('timeline_length > 0)\n\t{\n\t\t// v36')
# draw gate checks length too (belt)
assert 'e_value.MOTION_PATH] && timeline_length > 0 && motion_path_cache_tl = tl_edit' in v
# explicit count + position sum in signature
for s in ['var _kf_total = 0;', 'var _pos_sum = 0;',
          '_kf_total += ds_list_size(_rtl.keyframe_list);',
          '_pos_sum += _rtl.keyframe_list[|_src].position;',
          '"|" + string(array_length(_mp_rel)) + "|" + string(_kf_total) + "|" + string(_pos_sum) + "|"']:
    assert s in v, s
# delete path forces resample
r = (root/'GmProject/scripts/tl_keyframes_remove/tl_keyframes_remove.gml').read_text()
assert 'app.motion_path_cache_sig = ""' in r
assert 'app.motion_path_cache_tag_sig = ""' in r

# model old behaviour: length 0 -> sampling skipped, stale points drawn
def old_draw(cache_points, length):
    if length > 0:
        cache_points = [(0, 0)]  # resample static
    return len(cache_points) > 0  # draw gate had no length check
assert old_draw([(0, 0), (10, 0), (20, 0)], 0) is True  # bug: stale path
# model new behaviour: length 0 clears, draw gate blocks
def new_draw(cache_points, length):
    if length <= 0:
        cache_points = []
    return length > 0 and len(cache_points) > 0
assert new_draw([(0, 0), (10, 0), (20, 0)], 0) is False
assert new_draw([(0, 0), (10, 0)], 24) is True
# model signature: count inside weighted sum can cancel; explicit field cannot
# one keyframe POS_X chosen so its terms equal the count term 1000003
# (POS_X*(k+1) with k=0 -> POS_X = 1000003): deleting it leaves _sum same
# one timeline, 1 keyframe: count term 1000003, POS_X=-1000003 cancels it
assert (1000003 + -1000003) == 0  # same _sum as no keyframes at all
def new_sig(kfs):
    return (len(kfs), sum(p for p, _ in kfs))
assert new_sig([(0, -1000003)]) != new_sig([])
assert new_sig([(0, 5), (24, 9)]) != new_sig([(0, 5)])       # delete
assert new_sig([(0, 5), (24, 9)]) != new_sig([(0, 5), (30, 9)])  # move
for p in ['GmProject/scripts/view_update_surface/view_update_surface.gml',
          'GmProject/scripts/tl_keyframes_remove/tl_keyframes_remove.gml']:
    t = (root/p).read_text(); assert t.count('{') == t.count('}'), p
print("v41_motion_path_delete_sim ALL PASS")
