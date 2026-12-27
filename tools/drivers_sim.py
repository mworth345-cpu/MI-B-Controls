#!/usr/bin/env python3
"""v23 Drivers sim: driven = source*ratio+offset, capture, chain, bake."""
import pathlib
R = pathlib.Path(__file__).resolve().parent.parent
S = R / "GmProject/scripts"
def src(p): return (S/p).read_text()
fails=[]
def check(name, cond):
    print(("PASS " if cond else "FAIL ")+name)
    if not cond: fails.append(name)

# Model: channels 0-11 pos/rot/sca/bend xyz
def apply(authored, slots, sources):
    out=list(authored)
    for target,source,dest,ratio,offset in slots:
        if target is None: continue
        srcv = authored[source] if target=="self" else sources[target][source]
        out[dest]=srcv*ratio+offset
    return out
auth=[0,10,0, 0,0,0, 1,1,1, 0,0,0]
# Scale X (6) -> Position Y (1), ratio 16 offset captured: cur10 - 1*16=-6
off=auth[1]-auth[6]*16
check("capture offset scale->pos", off==-6)
o=apply(auth,[("self",6,1,16,off)],{})
check("no jump at capture", o[1]==10)
auth2=list(auth); auth2[6]=2
check("follows source", apply(auth2,[("self",6,1,16,off)],{})[1]==26)
check("negative ratio mirrors", apply(auth,[("other",3,4,-1,0)],{"other":[0,0,0,30,0,0,1,1,1,0,0,0]})[4]==-30)
check("bend dest", apply(auth,[("other",0,9,2,5)],{"other":[10]+[0]*11})[9]==25)
check("later slot overrides", apply(auth,[("self",6,1,1,0),("self",6,1,2,0)],{})[1]==2)
check("no target untouched", apply(auth,[(None,6,1,99,99)],{})==auth)
# chain: B driven pos from A scale; C reads B evaluated pos
b=apply(auth,[("other",6,0,10,0)],{"other":[0,0,0,0,0,0,3,1,1,0,0,0]})
c=apply(auth,[("B",0,1,0.5,0)],{"B":b})
check("chaining evaluated source", b[0]==30 and c[1]==15)
# bake: driven values written, targets cleared -> same finals
baked=apply(auth2,[("self",6,1,16,off)],{})
check("bake finals exact", baked[1]==26)

m=src("tl_update_matrix/tl_update_matrix.gml")
check("eval formula", "driver_map_value(id, slot, driver_channel_value(target, value[base + 1], false)) * value[base + 3] + value[base + 4]" in m)
check("5 slots driver_base", "function driver_base(slot)" in m and "slot < 5" in m)
check("self authored no feedback", "if (authored || tl = id)" in m)
check("targets first + remark", m.count("DRIVER5_TARGET")>=2)
check("bend dest scalars", "driver_bend_x = driven" in m and "driver_bend_x * (1 - ikblend)" in m)
check("capture fn", "function driver_capture_offset" in m)
e=src("enums/enums.gml"); check("20 values appended", e.count("DRIVER")>=31 and "DRIVER5_OFFSET," in e and "DRIVER_MASK," in e)
check("startup names", src("app_startup_lists/app_startup_lists.gml").count('"DRIVER')==51)
check("defaults ratio1 source scaleX", "DRIVER1_RATIO" in src("tl_value_default/tl_value_default.gml") and "DRIVER1_SOURCE: return 6" in src("tl_value_default/tl_value_default.gml"))
check("undo/scrub refresh", src("tl_update_values/tl_update_values.gml").count("DRIVER")==28)
check("cycle deps", src("menu_add_timeline/menu_add_timeline.gml").count("DRIVER")==5)
check("picker self allowed", "menu.menu_driver && tl != tl_edit" in src("menu_add_timeline/menu_add_timeline.gml"))
b=src("action_bake_transform/action_bake_transform.gml")
check("bake sca/bend evaluated", "driver_eval_sca_x" in b and "tl.driver_bend_x" in b)
check("bake remove clears drivers", "driver_base(dslot)" in b and "dslot < 5" in b and "driver_value_is_target(vid)" in b)
check("tab dropdown", "tab_frame_editor_drivers" in src("tab_frame_editor_constraints/tab_frame_editor_constraints.gml"))
check("channel list", "frameeditordriversdest" in src("list_init/list_init.gml"))
check("save ids", src("project_load_find_save_ids/project_load_find_save_ids.gml").count("DRIVER")==20)
check("delete cleanup", src("tl_remove_clean/tl_remove_clean.gml").count("DRIVER")==20)
print("ALL PASS" if not fails else f"{len(fails)} FAILURES")
raise SystemExit(1 if fails else 0)
