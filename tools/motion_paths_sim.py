#!/usr/bin/env python3
"""v28 motion paths sim (Brooks): sampling cap, cache, toggle wiring."""
import pathlib, math
root = pathlib.Path(__file__).resolve().parent.parent
v = (root/'GmProject/scripts/view_update_surface/view_update_surface.gml').read_text()
def samples(length):
    step = max(1, math.ceil(length/120)); fr=list(range(0,length+1,step))
    if fr[-1]!=length: fr.append(length)
    return fr
for L in [1,10,40,120,121,500,5000]:
    s=samples(L); assert s[0]==0 and s[-1]==L and len(s)<=122, (L,len(s))
assert samples(40)==list(range(41))  # short anim: every frame
# cache: resample only on signature change, marker restored, bake evaluate reused
for s in ['_sig != motion_path_cache_sig','bake_transform_evaluate(_sample_frames[_sfi], true)',  # v43 merged sample list
          'bake_transform_evaluate(_marker_save, true)','timeline_marker_previous = _marker_save',
          'MOTION_PATH] && timeline_length','tl_edit.value[e_value.MOTION_PATH] && timeline_length > 0 && motion_path_cache_tl',
          'motion_path_cache_tl = tl_edit','MOTION_PATH_COLOR','draw_circle_ext']:
    assert s in v, s
assert 'array_push' not in v  # CppGen-safe append pattern only
# toggle: default off, saved/loaded, settings switch, language, yyp, action clears cache
checks = {
 'GmProject/scripts/settings_startup/settings_startup.gml':'setting_motion_paths = false',
 'GmProject/scripts/settings_save/settings_save.gml':'"motion_paths", setting_motion_paths',
 'GmProject/scripts/settings_load/settings_load.gml':'setting_motion_paths = value_get_real',
 'GmProject/scripts/tab_frame_editor_motion_path/tab_frame_editor_motion_path.gml':'MOTION_PATH_FRAME_NUMBERS',
 'GmProject/scripts/action_setting_motion_paths/action_setting_motion_paths.gml':'motion_path_cache_sig = ""',
 'GmProject/datafiles/Data/Languages/english.milanguage':'"motionpaths": "Motion paths"',
 'GmProject/Mine-imator.yyp':'action_setting_motion_paths/action_setting_motion_paths.yy',
}
for p,s in checks.items(): assert s in (root/p).read_text(), p
# brace balance on edited GML
for p in ['GmProject/scripts/view_update_surface/view_update_surface.gml',
          'GmProject/scripts/action_setting_motion_paths/action_setting_motion_paths.gml']:
    t=(root/p).read_text(); assert t.count('{')==t.count('}'), p
print("motion_paths_sim ALL PASS")
