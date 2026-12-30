import pathlib,re,json
R=pathlib.Path(__file__).parent.parent
def rd(s): return (R/s).read_text()
checks=[]
def ck(n,c): checks.append(bool(c)); print(("PASS" if c else "FAIL"),n)
mp=rd("GmProject/scripts/tab_frame_editor_motion_path/tab_frame_editor_motion_path.gml")
app=rd("GmProject/scripts/tab_timeline_editor_appearance/tab_timeline_editor_appearance.gml")
con=rd("GmProject/scripts/tab_frame_editor_constraints/tab_frame_editor_constraints.gml")
ck("in Appearance object properties","tab_frame_editor_motion_path()" in app)
ck("removed from Constraints","motion_path" not in con)
# flatten language like language_load_map: "v28/" + key -> v28key
lang=rd("GmProject/datafiles/Data/Languages/english.milanguage")
# extract v28 block keys
block=lang.split('"v28/": {')[1].split("\n\t}")[0]
keys={"v28"+k for k in re.findall(r'"(\w+)":',block)}
used=set(re.findall(r'"(v28motionpath\w*)"',mp))
ck(f"all UI label keys exist {sorted(used)}",used<=keys)
ck("no unprefixed motionpath label keys",not re.search(r'draw_(switch|button_color|dragger)\("motionpath',mp))
# dedicated actions
acts={"on":"MOTION_PATH","color":"MOTION_PATH_COLOR","frame_numbers":"MOTION_PATH_FRAME_NUMBERS","range":"MOTION_PATH_RANGE","range_frames":"MOTION_PATH_RANGE_FRAMES","keyed_only":"MOTION_PATH_KEYED_ONLY","custom_origin":"MOTION_PATH_CUSTOM_ORIGIN","origin_bent_half":"MOTION_PATH_ORIGIN_BENT_HALF","origin_x":"MOTION_PATH_ORIGIN_X","origin_y":"MOTION_PATH_ORIGIN_Y","origin_z":"MOTION_PATH_ORIGIN_Z"}
yyp=rd("GmProject/Mine-imator.yyp")
for s,v in acts.items():
    name=f"action_tl_frame_motion_path_{s}"
    body=rd(f"GmProject/scripts/{name}/{name}.gml")
    ck(f"{name} sets only {v}",(f"tl_value_set(e_value.{v}, val" in body or f"tl_value_set(e_value.{v}, !val" in body) and body.count("tl_value_set(e_value.")==1 and name in yyp and name in mp)
ck("colour cannot toggle custom origin / write origin Z",
   "MOTION_PATH_CUSTOM_ORIGIN" not in rd("GmProject/scripts/action_tl_frame_motion_path_color/action_tl_frame_motion_path_color.gml")
   and "ORIGIN_Z" not in rd("GmProject/scripts/action_tl_frame_motion_path_color/action_tl_frame_motion_path_color.gml"))
ck("no shared global vid in UI","motion_path_edit_vid" not in mp)
ck("appearance textboxes","tab.appearance.tbx_motion_path_range" in mp and "tbx_motion_path_origin[2]" in rd("GmProject/scripts/app_startup_interface_tabs/app_startup_interface_tabs.gml"))
for f in ["tab_frame_editor_motion_path","tab_timeline_editor_appearance","tab_frame_editor_constraints"]:
    t=rd(f"GmProject/scripts/{f}/{f}.gml"); ck("braces "+f,t.count("{")==t.count("}"))
print("ALL PASS" if all(checks) else "FAILURES")
