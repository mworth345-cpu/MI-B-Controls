#!/usr/bin/env python3
"""v39 (Brooks): motion-path "Only show keyed frames" + keyframe
coloured tags (5 tags).

Keyed-only (v43: frame-number filter under Show frame numbers, not
within-range): keyed frames merged into the sample set (cap 121 even
subset), numbers only on keyed frames. Tags: KEYFRAME_TAG value (0 none,
accent+1), picker in Keyframe settings, timeline draw in tag colour.
"""
import pathlib, re
root = pathlib.Path(__file__).resolve().parent.parent
def rd(p): return (root / p).read_text()

# ---- model: keyed-frame selection mirrors the GML ----
def keyed_frames(positions, start, end):
    out = []
    for pos in positions:
        if pos < start or pos > end:
            continue
        if out and out[-1] == pos:
            continue
        out.append(pos)
    n = len(out)
    show = min(n, 121)
    return [out[i if n <= 121 else round(i * (n - 1) / 120)] for i in range(show)]

assert keyed_frames([0, 12, 24, 36], 0, 100) == [0, 12, 24, 36]
assert keyed_frames([0, 12, 12, 24], 0, 100) == [0, 12, 24]      # dedupe
assert keyed_frames([-5, 0, 50, 200], 0, 100) == [0, 50]          # clamp to timeline
assert keyed_frames([], 0, 100) == []                              # no keyframes
assert keyed_frames([7], 0, 100) == [7]                            # single dot
many = keyed_frames(list(range(0, 1440)), 0, 1440)                 # 1-min every-frame keys
assert len(many) == 121 and many[0] == 0 and many[-1] == 1439      # cap, first/last kept
assert all(m in range(1440) for m in many)                         # every point keyed
# within-range draw filter over the keyed samples
assert [f for f in keyed_frames([0, 12, 24, 36, 48], 0, 100) if abs(f - 24) <= 12] == [12, 24, 36]

# ---- value registration: appended at end, enum/list aligned ----
enums = rd('GmProject/scripts/enums/enums.gml')
lst = rd('GmProject/scripts/app_startup_lists/app_startup_lists.gml')
for name in ['MOTION_PATH_KEYED_ONLY', 'KEYFRAME_TAG']:
    assert f'\t\t{name},\n' in enums, name
    assert f'"{name}"' in lst, name
assert enums.index('MOTION_PATH_ORIGIN_Z') < enums.index('MOTION_PATH_KEYED_ONLY') < enums.index('KEYFRAME_TAG')
assert enums.index('KEYFRAME_TAG') < enums.index('MOTION_PATH_FRAME_NUMBER_TAG')  # v40 appended after
assert lst.index('"MOTION_PATH_ORIGIN_Z"') < lst.index('"MOTION_PATH_KEYED_ONLY"') < lst.index('"KEYFRAME_TAG"')
interp = rd('GmProject/scripts/tl_value_interpolate/tl_value_interpolate.gml')
assert 'case e_value.MOTION_PATH_KEYED_ONLY:' in interp  # holds, no drift
assert 'case e_value.KEYFRAME_TAG:' in interp            # holds, no blending
isbool = rd('GmProject/scripts/tl_value_is_bool/tl_value_is_bool.gml')
assert 'vid = e_value.MOTION_PATH_KEYED_ONLY' in isbool
assert 'KEYFRAME_TAG' not in isbool                      # numeric tag, default 0

# ---- keyed-only UI: v43 nested under Show frame numbers, label + action ----
mp = rd('GmProject/scripts/tab_frame_editor_motion_path/tab_frame_editor_motion_path.gml')
assert 'draw_switch("v28motionpathshowunkeyed", dx, dy, !tl_edit.value[e_value.MOTION_PATH_KEYED_ONLY], action_tl_frame_motion_path_keyed_only)' in mp  # v93 inverted
assert mp.index('v28motionpathframenumbers') < mp.index('v28motionpathshowunkeyed') < mp.index('v28motionpathrange')
lang = rd('GmProject/datafiles/Data/Languages/english.milanguage')
assert '"motionpathshowunkeyed": "Show unkeyed frames"' in lang  # v93
yyp = rd('GmProject/Mine-imator.yyp')
for name, val in [('action_tl_frame_motion_path_keyed_only', 'MOTION_PATH_KEYED_ONLY'),
                  ('action_tl_frame_keyframe_tag', 'KEYFRAME_TAG')]:
    body = rd(f'GmProject/scripts/{name}/{name}.gml')
    assert f'tl_value_set(e_value.{val},' in body and body.count('tl_value_set(e_value.') == 1, name
    assert f'{name}/{name}.yy' in yyp, name
    assert (root / f'GmProject/scripts/{name}/{name}.yy').exists(), name

# ---- keyed-only sampling in view_update_surface ----
v = rd('GmProject/scripts/view_update_surface/view_update_surface.gml')
assert 'var _mp_keyed_only = (tl_edit.value[e_value.MOTION_PATH_FRAME_NUMBERS] && tl_edit.value[e_value.MOTION_PATH_KEYED_ONLY]);' in v  # v43
assert 'string(_mp_keyed_only)' in v                       # cache signature
assert 'tl_edit.keyframe_list[|_kk].position' in v         # actual keyed frames
assert 'var _keyed_show = min(_keyed_count, 121);' in v    # lag cap
assert 'round(_ki2 * (_keyed_count - 1) / 120)' in v       # even subset (v43 merge)
assert 'abs(motion_path_cache_frames[_i] - timeline_marker) > _mp_rf_draw' in v  # range draw filter kept
assert 'array_length(motion_path_cache_points) > 0)' in v  # single keyed dot draws

# ---- keyframe colour tags: picker + timeline draw ----
# v42: picker moved from Keyframe settings to right-click menu
kfe = rd('GmProject/scripts/tab_frame_editor_keyframe/tab_frame_editor_keyframe.gml')
assert 'KEYFRAME_TAG' not in kfe                           # gone from keyframe settings
cm = rd('GmProject/scripts/list_init_context_menu/list_init_context_menu.gml')
assert 'var tag_accents = [0, 2, 3, 6, 7];' in cm          # 5 tags: red/yellow/green/blue/purple
assert '"colortag": "Keyframe colour tag..."' in lang
tl = rd('GmProject/scripts/tab_timeline/tab_timeline.gml')
assert 'kftag = kf.value[e_value.KEYFRAME_TAG]' in tl
assert 'kfcolor = setting_theme.accent_list[kftag - 1]' in tl
assert tl.count('(kf.selected && kftag = 0) ? c_accent : kfcolor') == 3  # diamond + audio waveform x2

for p in ['GmProject/scripts/view_update_surface/view_update_surface.gml',
          'GmProject/scripts/tab_frame_editor_motion_path/tab_frame_editor_motion_path.gml',
          'GmProject/scripts/tab_frame_editor_keyframe/tab_frame_editor_keyframe.gml',
          'GmProject/scripts/tab_timeline/tab_timeline.gml',
          'GmProject/scripts/action_tl_frame_motion_path_keyed_only/action_tl_frame_motion_path_keyed_only.gml',
          'GmProject/scripts/action_tl_frame_keyframe_tag/action_tl_frame_keyframe_tag.gml']:
    t = rd(p); assert t.count('{') == t.count('}'), p
print("v39_motion_path_keyed_sim ALL PASS")
