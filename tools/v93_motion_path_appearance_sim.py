#!/usr/bin/env python3
"""v93 (Brooks): final motion-path Appearance arrangement.
Header toggle, orange-red default colour, Frame numbers dropdown
(Show unkeyed frames off by default + tag filter), Frames in range
name+slider, Custom origin dropdown last, no Look/Range labels.
Stored MOTION_PATH_KEYED_ONLY meaning unchanged; migration keeps
old projects exact (explicit values preserved, absent = old off).
"""
import pathlib
root = pathlib.Path(__file__).resolve().parent.parent
def rd(p): return (root / p).read_text()
n = 0
def ck(cond, msg):
    global n; n += 1; assert cond, msg

mp = rd('GmProject/scripts/tab_frame_editor_motion_path/tab_frame_editor_motion_path.gml')
lang = rd('GmProject/datafiles/Data/Languages/english.milanguage')

# ---- header toggle on the section line, controls hidden while off ----
ck('draw_button_collapse("motionpath", collapse_map[?"motionpath"], action_tl_frame_motion_path_on, tl_edit.value[e_value.MOTION_PATH], "v28motionpathon", "v28motionpathstip")' in mp, 'header switch')
ck(mp.count('v28motionpathon') == 1, 'no duplicate inner toggle')
ck('if (!collapse_map[?"motionpath"])' in mp, 'collapsed hides')
off = mp.index('if (!tl_edit.value[e_value.MOTION_PATH])')
ck(off < mp.index('v28motionpathcolor'), 'off hides controls')
ck('"motionpathon": "Show motion path"' in lang, 'header label')

# ---- order: colour, frame numbers (+unkeyed+tag), frames in range, custom origin ----
order = ['v28motionpathcolor', 'v28motionpathframenumbers', 'v28motionpathshowunkeyed',
         'v28motionpathframenumbertag', 'v28motionpathrange', 'v28motionpathrangeframes',
         'v28motionpathcustomorigin', 'v28motionpathoriginbenthalf',
         'v28motionpathorigin0', 'v28motionpathorigin1', 'v28motionpathorigin2']
idx = [mp.index(k) for k in order]
ck(idx == sorted(idx), 'control order')

# ---- no Look / Range group labels ----
ck('Look' not in mp and '"motionpathlook"' not in lang, 'no Look label')
ck('"motionpathrange": "Frames in range"' in lang, 'renamed')
ck('Within range of marker' not in lang and 'Within range of marker' not in mp, 'old name gone')
ck('"motionpathrangeframes": "Frames"' in lang, 'slider label plain')

# ---- frame numbers dropdown hides dependents, settings kept ----
fn = mp.index('if (tl_edit.value[e_value.MOTION_PATH_FRAME_NUMBERS])')
rng = mp.index('v28motionpathrange"')
ck(fn < mp.index('v28motionpathshowunkeyed') < rng, 'unkeyed inside numbers')
ck(fn < mp.index('v28motionpathframenumbertag') < rng, 'tag inside numbers')
ck('MOTION_PATH_FRAME_NUMBER_TAG, 0' not in mp and 'KEYED_ONLY, false' not in mp, 'hiding does not reset')

# ---- custom origin dropdown hides dependents ----
co = mp.index('if (tl_edit.value[e_value.MOTION_PATH_CUSTOM_ORIGIN])')
ck(co < mp.index('v28motionpathoriginbenthalf'), 'bent half inside origin')
ck(co < mp.index('v28motionpathorigin0'), 'origin XYZ inside')

# ---- default colour Blender orange-red #E66E28, saved colours untouched ----
ck(230 == 0xE6 and 110 == 0x6E and 40 == 0x28, 'hex E66E28')
dflt = rd('GmProject/scripts/tl_value_default/tl_value_default.gml')
ck('case e_value.MOTION_PATH_COLOR: return make_color_rgb(230,110,40)' in dflt, 'default colour')
ck('make_color_rgb(230, 110, 40)' in mp, 'picker default colour')
ck('212' not in dflt and '212' not in mp, 'teal gone')

# ---- Show unkeyed inverted over stored keyed-only, default off ----
ck('draw_switch("v28motionpathshowunkeyed", dx, dy, !tl_edit.value[e_value.MOTION_PATH_KEYED_ONLY], action_tl_frame_motion_path_keyed_only)' in mp, 'inverted switch')
ck('"motionpathshowunkeyed": "Show unkeyed frames"' in lang, 'label')
ck('motionpathkeyedonly' not in lang and 'Only show keyed frames' not in lang, 'old label gone')
ck('case e_value.MOTION_PATH_KEYED_ONLY: return true' in dflt, 'new default keyed-only')
act = rd('GmProject/scripts/action_tl_frame_motion_path_keyed_only/action_tl_frame_motion_path_keyed_only.gml')
ck('tl_value_set(e_value.MOTION_PATH_KEYED_ONLY, !val, false)' in act, 'action inverts')

# model: switch <-> stored, numbers shown
def numbers(keyed_only, tag_filter=0):
    frames = [0, 7, 10, 33]; keyed = {7, 33}; tags = {7: 1}
    return [f for f in frames if (tag_filter == 0 or tags.get(f, 0) == tag_filter)
            and (not keyed_only or f in keyed)]
ck(numbers(True) == [7, 33], 'show-unkeyed off: keyed only')
ck(numbers(False) == [0, 7, 10, 33], 'show-unkeyed on: all')
ck(numbers(True, 1) == [7] and numbers(False, 1) == [7], 'tag AND unchanged')

# ---- migration: explicit preserved, absent old = off, new saves explicit ----
load = rd('GmProject/scripts/project_load_timeline/project_load_timeline.gml')
ck('!ds_map_exists(map[?"default_values"], "MOTION_PATH_KEYED_ONLY")' in load, 'absent check')
ck('value_default[e_value.MOTION_PATH_KEYED_ONLY] = false' in load, 'absent loads old off')
save = rd('GmProject/scripts/project_save_values/project_save_values.gml')
ck('(name = "default_values" && v = e_value.MOTION_PATH_KEYED_ONLY)' in save, 'always saved in defaults')
# model round trips
def load_old(stored):   # stored None = absent in old file
    return False if stored is None else stored
def load_new(stored):   # new save always explicit
    assert stored is not None
    return stored
ck(load_old(True) is True and load_old(False) is False and load_old(None) is False, 'old migration')
ck(load_new(True) is True and load_new(False) is False, 'new round trip')
ck((not load_old(None)) is True, 'old implicit off -> show unkeyed on')
ck((not True) is False, 'new default -> show unkeyed off')

# ---- sampling/draw logic unchanged (stored meaning) ----
v = rd('GmProject/scripts/view_update_surface/view_update_surface.gml')
ck('var _mp_keyed_only = (tl_edit.value[e_value.MOTION_PATH_FRAME_NUMBERS] && tl_edit.value[e_value.MOTION_PATH_KEYED_ONLY]);' in v, 'sampling gate')
ck('if ((_mp_tag_filter = 0 || _ptag = _mp_tag_filter) && (!_mp_keyed_filter || _pkeyed))' in v, 'draw filter')
ck('font_motion_path_number' in v and '_numdrawscale = _numscale * 8 / 24' in v, 'v89 font kept')

# brace balance on edited GML
for f in ['GmProject/scripts/tab_frame_editor_motion_path/tab_frame_editor_motion_path.gml',
          'GmProject/scripts/project_load_timeline/project_load_timeline.gml',
          'GmProject/scripts/project_save_values/project_save_values.gml']:
    s = rd(f); ck(s.count('{') == s.count('}'), f'braces {f}')

print(f'v93 motion path appearance sim: ALL PASS ({n} checks)')
