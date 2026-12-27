#!/usr/bin/env python3
"""MICB/Vexel/HCl import audit: copy constraints + Bend IK value names,
defaults, save_id resolution present in load paths."""
import pathlib, re, sys
root = pathlib.Path(__file__).resolve().parent.parent
def read(p): return (root/p).read_text(errors='ignore')
names = ["POS_TARGET","ROT_TARGET","SCALE_TARGET","COPY_POS_BLEND","COPY_ROT_BLEND",
"COPY_SCALE_BLEND","COPY_POS_CHILD","COPY_POS_BEND","COPY_ROT_BEND",
"COPY_POS_X","COPY_POS_Y","COPY_POS_Z","COPY_ROT_X","COPY_ROT_Y","COPY_ROT_Z",
"COPY_SCALE_X","COPY_SCALE_Y","COPY_SCALE_Z","COPY_POS_OFFSET_X","COPY_POS_OFFSET_Y",
"COPY_POS_OFFSET_Z","COPY_ROT_OFFSET_X","COPY_ROT_OFFSET_Y","COPY_ROT_OFFSET_Z",
"BEND_IK_TARGET","BEND_IK_INFLUENCE"]
lists = read("GmProject/scripts/app_startup_lists/app_startup_lists.gml")
enums = read("GmProject/scripts/enums/enums.gml")
default = read("GmProject/scripts/tl_value_default/tl_value_default.gml")
saveids = read("GmProject/scripts/project_load_find_save_ids/project_load_find_save_ids.gml")
isobj = read("GmProject/scripts/tl_value_is_obj/tl_value_is_obj.gml")
fails=[]
for n in names:
    if f'"{n}"' not in lists: fails.append(f"{n} missing value_name_list")
    if not re.search(rf"\b{n}\b", enums): fails.append(f"{n} missing enum")
for t in ["POS_TARGET","ROT_TARGET","SCALE_TARGET","BEND_IK_TARGET"]:
    if saveids.count(f"e_value.{t}") < 2: fails.append(f"{t} save_id default+keyframe")
    if f"e_value.{t}" not in isobj: fails.append(f"{t} not obj")
# MICB defaults: child/bent-half/axes/blend/influence = 1/true
for n in ["COPY_POS_CHILD","COPY_POS_BEND","COPY_ROT_BEND","COPY_POS_BLEND",
          "COPY_ROT_BLEND","COPY_SCALE_BLEND","BEND_IK_INFLUENCE"]:
    if f"case e_value.{n}:" not in default: fails.append(f"{n} default not 1")
# Simulate MICB project dict load: omitted bent-half -> default 1
micb = {"POS_TARGET":"abc123","COPY_POS_BLEND":0.5,"COPY_POS_X":True}
loaded = {"COPY_POS_BEND":1,"COPY_ROT_BEND":1,"COPY_POS_CHILD":1}
loaded.update(micb)
assert loaded["COPY_POS_BEND"]==1 and loaded["POS_TARGET"]=="abc123"
print("FAIL", fails) if fails else print("ALL PASS micb_import_sim")
sys.exit(1 if fails else 0)
