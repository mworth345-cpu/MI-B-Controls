#!/usr/bin/env python3
"""v43 (Brooks): "Only show keyed frames" is a filter in the Show
frame numbers section (like the v40 tag filter), removed from
within-range. Path line/dots unchanged (even sweep always); keyed
frames are merged into the sample set so their numbers have a point;
numbers draw only on keyed frames, AND-combined with the tag filter.
"""
import pathlib
root = pathlib.Path(__file__).resolve().parent.parent
def rd(p): return (root / p).read_text()

# ---- model: sample-frame merge mirrors the GML ----
def sample_frames(start, end, keyed_positions, keyed_only):
    step = max(1, -(-max(1, end - start) // 120))
    frames = list(range(start, end + 1, step))
    if not frames or frames[-1] != end:
        frames.append(end)
    if not keyed_only:
        return frames
    keyed = []
    for pos in keyed_positions:
        if pos < start or pos > end:
            continue
        if keyed and keyed[-1] == pos:
            continue
        keyed.append(pos)
    n = len(keyed); show = min(n, 121)
    subset = [keyed[i if n <= 121 else round(i * (n - 1) / 120)] for i in range(show)]
    merged, si, ki = [], 0, 0
    while si < len(frames) or ki < show:
        kfr = subset[ki] if ki < show else -1
        if kfr >= 0 and (si >= len(frames) or kfr < frames[si]):
            merged.append(kfr); ki += 1
        else:
            if kfr == frames[si]:
                ki += 1
            merged.append(frames[si]); si += 1
    return merged

# filter off: plain even sweep, keyed frames not added
assert sample_frames(0, 100, [7, 33], False) == list(range(0, 101))
# filter on: keyed frames merged in, sorted, no duplicates
f = sample_frames(0, 240, [7, 33, 240], True)
assert f == sorted(set(f)) and 7 in f and 33 in f and f[-1] == 240
assert len(f) == 123  # 121 sweep (step 2) + 7 + 33; 240 already in sweep
# keyed frame already on the sweep: no duplicate
assert sample_frames(0, 240, [10, 20], True) == sample_frames(0, 240, [], False)
# out-of-range / duplicate keyframes ignored
assert sample_frames(0, 100, [-5, 7, 7, 200], True) == sample_frames(0, 100, [7], True)
# no keyframes: sweep unchanged
assert sample_frames(0, 100, [], True) == sample_frames(0, 100, [], False)
# 1-min every-frame keys: keyed subset capped 121, total bounded
f = sample_frames(0, 1440, list(range(1440)), True)
assert len(f) <= 121 + 121 and f == sorted(set(f))

# ---- model: number filter (keyed AND tag) ----
def numbers(frames, keyed_set, tags, keyed_only, tag_filter):
    return [fr for fr in frames
            if (tag_filter == 0 or tags.get(fr, 0) == tag_filter)
            and (not keyed_only or fr in keyed_set)]
frames = [0, 7, 10, 33, 40]; keyed = {7, 33}; tags = {7: 1, 33: 4}
assert numbers(frames, keyed, tags, False, 0) == frames          # both off: all
assert numbers(frames, keyed, tags, True, 0) == [7, 33]          # keyed only
assert numbers(frames, keyed, tags, False, 4) == [33]            # tag only (v40)
assert numbers(frames, keyed, tags, True, 4) == [33]             # both: AND
assert numbers(frames, keyed, tags, True, 8) == []               # tag none keyed
# untagged keyed frame still shows under keyed-only (keyed != tagged)
assert numbers([7], {7}, {}, True, 0) == [7]

# ---- UI: under Show frame numbers, gone from within-range ----
mp = rd('GmProject/scripts/tab_frame_editor_motion_path/tab_frame_editor_motion_path.gml')
assert mp.count('v28motionpathshowunkeyed') == 1  # v93 inverted switch
assert mp.index('v28motionpathframenumbers') < mp.index('v28motionpathshowunkeyed') \
     < mp.index('v28motionpathframenumbertag') < mp.index('v28motionpathrange') \
     < mp.index('v28motionpathcustomorigin')
range_block = mp[mp.index('v28motionpathrange'):mp.index('v28motionpathcustomorigin')]
assert 'showunkeyed' not in range_block and 'KEYED_ONLY' not in range_block

# ---- sampling/draw in view_update_surface ----
v = rd('GmProject/scripts/view_update_surface/view_update_surface.gml')
assert 'var _mp_keyed_only = (tl_edit.value[e_value.MOTION_PATH_FRAME_NUMBERS] && tl_edit.value[e_value.MOTION_PATH_KEYED_ONLY]);' in v
assert 'MOTION_PATH_RANGE] && tl_edit.value[e_value.MOTION_PATH_KEYED_ONLY]' not in v  # within-range gate gone
assert 'string(_mp_keyed_only)' in v                       # cache signature
assert '_sample_frames = _merged;' in v                    # keyed merged into sweep
assert 'var _keyed_show = min(_keyed_count, 121);' in v    # lag cap kept
assert 'motion_path_cache_keyed = array_create(array_length(motion_path_cache_frames), 0);' in v
assert 'motion_path_cache_keyed[_ti] = 1;' in v            # keyed flag in tag remap
assert 'motion_path_cache_keyed = [];' in v                # cleared with cache (v41)
assert 'var _mp_keyed_filter = tl_edit.value[e_value.MOTION_PATH_KEYED_ONLY];' in v
assert 'if ((_mp_tag_filter = 0 || _ptag = _mp_tag_filter) && (!_mp_keyed_filter || _pkeyed))' in v
assert 'abs(motion_path_cache_frames[_i] - timeline_marker) > _mp_rf_draw' in v  # range draw filter kept
startup = rd('GmProject/scripts/app_startup_interface_views/app_startup_interface_views.gml')
assert 'motion_path_cache_keyed = []' in startup
act = rd('GmProject/scripts/action_tl_frame_motion_path_keyed_only/action_tl_frame_motion_path_keyed_only.gml')
assert 'motion_path_cache_sig = ""' in act                  # toggle resamples (merge changes)

for p in ['GmProject/scripts/view_update_surface/view_update_surface.gml',
          'GmProject/scripts/tab_frame_editor_motion_path/tab_frame_editor_motion_path.gml',
          'GmProject/scripts/app_startup_interface_views/app_startup_interface_views.gml']:
    t = rd(p); assert t.count('{') == t.count('}'), p
print("v43_motion_path_keyed_filter_sim ALL PASS")
