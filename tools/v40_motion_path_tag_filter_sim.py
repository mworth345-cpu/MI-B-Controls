#!/usr/bin/env python3
"""v40 (Brooks): motion-path frame numbers filter by keyframe
colour tag. Picker (All + 5 tags) under Show frame numbers;
0 = all numbers, otherwise only numbers at keyframes whose
KEYFRAME_TAG matches. Tags cached per sampled frame, refreshed
without resampling the scene (no v36 stutter on retag).
"""
import pathlib
root = pathlib.Path(__file__).resolve().parent.parent
def rd(p): return (root / p).read_text()

# ---- model: two-pointer tag mapping + filter mirrors the GML ----
def map_tags(frames, keyframes):  # keyframes: [(pos, tag)] ascending
    tags, ki = [], 0
    for fr in frames:
        while ki < len(keyframes) and keyframes[ki][0] < fr:
            ki += 1
        tags.append(keyframes[ki][1] if ki < len(keyframes) and keyframes[ki][0] == fr else 0)
    return tags

def shown_numbers(frames, tags, filt):
    return [f for f, t in zip(frames, tags) if filt == 0 or t == filt]

# keyed-only points: every point is a keyframe
frames = [0, 12, 24, 36, 48]
tags = map_tags(frames, [(0, 1), (12, 0), (24, 1), (36, 7), (48, 0)])  # red, -, red, blue, -
assert tags == [1, 0, 1, 7, 0]
assert shown_numbers(frames, tags, 0) == frames          # All: unchanged v39 behaviour
assert shown_numbers(frames, tags, 1) == [0, 24]         # red only
assert shown_numbers(frames, tags, 7) == [36]            # blue only
assert shown_numbers(frames, tags, 4) == []              # green: none tagged
# normal sampled points: non-keyed samples have tag 0 and drop out under a filter
sframes = [0, 10, 20, 30, 40]
stags = map_tags(sframes, [(0, 3), (25, 3), (40, 3)])    # yellow keys, 25 not sampled
assert stags == [3, 0, 0, 0, 3]
assert shown_numbers(sframes, stags, 3) == [0, 40]
assert shown_numbers(sframes, stags, 0) == sframes
# no keyframes / empty cache
assert map_tags([0, 24], []) == [0, 0] and map_tags([], [(0, 1)]) == []
# duplicate keyframe positions: first wins, no crash
assert map_tags([12], [(12, 1), (12, 7)]) == [1]

# ---- value registration: appended after KEYFRAME_TAG ----
enums = rd('GmProject/scripts/enums/enums.gml')
lst = rd('GmProject/scripts/app_startup_lists/app_startup_lists.gml')
assert '\t\tMOTION_PATH_FRAME_NUMBER_TAG,' in enums
assert enums.index('KEYFRAME_TAG') < enums.index('MOTION_PATH_FRAME_NUMBER_TAG') < enums.index('\t\tamount', enums.index('MOTION_PATH_FRAME_NUMBER_TAG'))
assert lst.index('"KEYFRAME_TAG"') < lst.index('"MOTION_PATH_FRAME_NUMBER_TAG"')
interp = rd('GmProject/scripts/tl_value_interpolate/tl_value_interpolate.gml')
assert 'case e_value.MOTION_PATH_FRAME_NUMBER_TAG:' in interp   # holds, no drift
isbool = rd('GmProject/scripts/tl_value_is_bool/tl_value_is_bool.gml')
assert 'MOTION_PATH_FRAME_NUMBER_TAG' not in isbool             # numeric, default 0 = all

# ---- UI: picker nested under frame numbers, same 5 tags ----
mp = rd('GmProject/scripts/tab_frame_editor_motion_path/tab_frame_editor_motion_path.gml')
assert mp.index('v28motionpathframenumbers') < mp.index('v28motionpathframenumbertag') < mp.index('v28motionpathrange"')
assert 'if (tl_edit.value[e_value.MOTION_PATH_FRAME_NUMBERS])' in mp  # hidden when numbers off
assert 'var tag_accents = [0, 2, 3, 6, 7];' in mp               # same 5 as keyframe tags
assert 'var tagval = (ti < 0 ? 0 : tag_accents[ti] + 1);' in mp  # All=0, else KEYFRAME_TAG value
assert 'action_tl_frame_motion_path_frame_number_tag(tagval)' in mp
lang = rd('GmProject/datafiles/Data/Languages/english.milanguage')
for k in ['"motionpathframenumbertag": "Frame numbers with tag"',
          '"motionpathframenumbertagall": "All frame numbers"',
          '"motionpathframenumbertagallshort": "All"']:
    assert k in lang, k
yyp = rd('GmProject/Mine-imator.yyp')
name = 'action_tl_frame_motion_path_frame_number_tag'
body = rd(f'GmProject/scripts/{name}/{name}.gml')
assert body.count('tl_value_set(e_value.') == 1 and 'tl_value_set(e_value.MOTION_PATH_FRAME_NUMBER_TAG,' in body
assert 'motion_path_cache_sig = ""' not in body                  # draw filter: no resample on pick
assert f'{name}/{name}.yy' in yyp and (root / f'GmProject/scripts/{name}/{name}.yy').exists()

# ---- draw filter + tag cache in view_update_surface ----
v = rd('GmProject/scripts/view_update_surface/view_update_surface.gml')
assert 'motion_path_cache_tags = array_create(array_length(motion_path_cache_frames), 0);' in v
assert 'motion_path_cache_tag_sig = "" // v40' in v              # remap after resample
assert 'if (_tag_sig != motion_path_cache_tag_sig && motion_path_cache_tl = tl_edit)' in v
assert 'while (_tki < _tkcount && tl_edit.keyframe_list[|_tki].position < motion_path_cache_frames[_ti])' in v
assert 'var _mp_tag_filter = tl_edit.value[e_value.MOTION_PATH_FRAME_NUMBER_TAG];' in v
assert '(_mp_tag_filter = 0 || _ptag = _mp_tag_filter)' in v  # v43: AND-combined with keyed filter
assert '_numcol = setting_theme.accent_list[_ptag - 1];' in v    # number in tag colour
assert '_ptag <= array_length(setting_theme.accent_list)' in v   # out-of-range tag guarded
# filter does not touch path line/dots or the range draw filter
assert 'abs(motion_path_cache_frames[_i] - timeline_marker) > _mp_rf_draw' in v
startup = rd('GmProject/scripts/app_startup_interface_views/app_startup_interface_views.gml')
assert 'motion_path_cache_tags = []' in startup and 'motion_path_cache_tag_sig = ""' in startup

for p in ['GmProject/scripts/view_update_surface/view_update_surface.gml',
          'GmProject/scripts/tab_frame_editor_motion_path/tab_frame_editor_motion_path.gml',
          f'GmProject/scripts/{name}/{name}.gml']:
    t = rd(p); assert t.count('{') == t.count('}'), p
print("v40_motion_path_tag_filter_sim ALL PASS")
