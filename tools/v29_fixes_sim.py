import pathlib,re
R=pathlib.Path(__file__).parent.parent
def rd(s): return (R/s).read_text()
checks=[]
def ck(n,c): checks.append((n,bool(c))); print(("PASS" if c else "FAIL"),n)
copy=rd("GmProject/scripts/tab_frame_editor_copy_constraint/tab_frame_editor_copy_constraint.gml")
ck("1 copy bake dropdowns removed","bake_constraint_dropdown(\"copy" not in copy)
tl=rd("GmProject/scripts/tab_timeline/tab_timeline.gml")
ck("2 icons custom drawn","curve glyph" in tl and "draw_line_ext(_ix" in tl)
ck("3 graph right corner",tl.index('"v28graph"')>tl.index("timelineloop"))
ck("10 right-click ease + constant","mouse_right_pressed" in tl and "menu_settings_transitions" in tl and "constant" in tl)
mp=rd("GmProject/scripts/tab_frame_editor_motion_path/tab_frame_editor_motion_path.gml")
ck("4 per-object properties","MOTION_PATH" in mp)
ck("5 dropdown hidden off","if (!tl_edit.value[e_value.MOTION_PATH])" in mp)
ck("6 colour+numbers","MOTION_PATH_COLOR" in mp and "FRAME_NUMBERS" in mp)
ck("7 range","MOTION_PATH_RANGE" in mp)
ck("8 custom origin bent-half","CUSTOM_ORIGIN" in mp and "BENT_HALF" in mp)
g=rd("GmProject/scripts/tab_timeline_graph/tab_timeline_graph.gml")
ck("9 crash guards groups before chan + bezier guard",g.index("var groups")<g.index("var tl =") and "is_real(pkf.value[e_value.EASE_IN_X])" in g)
ck("zup hidden forced","settingszisup" not in rd("GmProject/scripts/tab_settings_interface/tab_settings_interface.gml") and "setting_z_is_up = true" in rd("GmProject/scripts/settings_load/settings_load.gml"))
# value names count parity enum vs names
enum=rd("GmProject/scripts/enums/enums.gml"); names=rd("GmProject/scripts/app_startup_lists/app_startup_lists.gml")
for v in ["MOTION_PATH","MOTION_PATH_COLOR","MOTION_PATH_ORIGIN_Z"]:
 ck("value "+v, v in enum and '"'+v+'"' in names)
for f in ["GmProject/scripts/tab_timeline/tab_timeline.gml","GmProject/scripts/tab_timeline_graph/tab_timeline_graph.gml","GmProject/scripts/view_update_surface/view_update_surface.gml","GmProject/scripts/tab_frame_editor_motion_path/tab_frame_editor_motion_path.gml"]:
 t=rd(f); ck("braces "+f.split('/')[-1],t.count("{")==t.count("}"))
print("ALL PASS" if all(c for _,c in checks) else "FAILURES")
