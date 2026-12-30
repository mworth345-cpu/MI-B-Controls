#!/usr/bin/env python3
"""v88: format-36 (2.1 pre-release) .miobject import crash sim.

Brooks imported IMPORT_HatsuneMiku.miobject (format 36, created_in
"2.1 (Pre-release 1)"): 1 model + 229 model_part timelines. This
build's tl_type_name_list has no "model_part" (format 34 calls them
"bodypart"), so every part loaded as type -1, model_part_name was
never read, and tl_update_type_name indexed tl_type_name_list[|-1].
Windows Event Viewer: APPCRASH 0xc0000374 heap corruption in ntdll.
"""
import pathlib, sys
ROOT = pathlib.Path(__file__).resolve().parent.parent
def src(p): return (ROOT / p).read_text()
checks = []
def check(name, ok): checks.append((name, bool(ok)))

tl = src("GmProject/scripts/project_load_timeline/project_load_timeline.gml")
tp = src("GmProject/scripts/project_load_template/project_load_template.gml")
rs = src("GmProject/scripts/project_load_resource/project_load_resource.gml")
lists = src("GmProject/scripts/app_startup_lists/app_startup_lists.gml")

check("alias model_part->bodypart", 'typestr = "model_part"' in tl and 'typestr = "bodypart"' in tl)
check("timeline unknown guard folder", "Unknown timeline type, loading as folder" in tl and "type = e_tl_type.FOLDER" in tl)
check("template unknown guard", "Unknown template type, loading as model" in tp and "type = e_temp_type.MODEL" in tp)
check("resource unknown guard", "Unknown resource type, loading as texture" in rs and "type = e_res_type.TEXTURE" in rs)
check("render_depth fallback", 'map[?"render_depth"]' in tl)
check("model_part_name read when present", 'is_undefined(map[?"model_part_name"])' in tl)
check("bodypart in tl list", '"bodypart"' in lists)
check("model_part not a native type (alias needed)", '"model_part"' not in lists)

# Simulate ds_list_find_index + alias/guard for the Miku file's types
tl_types = ["char","spblock","scenery","item","block","bodypart","particles","text",
            "cube","cone","cylinder","sphere","surface","model","camera","spotlight",
            "pointlight","folder","background","audio","path","pathpoint","shape","lightsource"]
def load_type(name):
    if name == "model_part": name = "bodypart"
    t = tl_types.index(name) if name in tl_types else -1
    return tl_types.index("folder") if t < 0 else t
check("model loads as model", tl_types[load_type("model")] == "model")
check("229 model_part load as bodypart", tl_types[load_type("model_part")] == "bodypart")
check("unknown future type loads as folder, never -1", load_type("future_thing") >= 0)
check("no loaded type is -1", all(load_type(n) >= 0 for n in ["model","model_part","char","???"]))

for name, s in [("timeline", tl), ("template", tp), ("resource", rs)]:
    check(f"{name} braces balanced", s.count("{") == s.count("}"))

failed = [n for n, ok in checks if not ok]
for n, ok in checks: print(("PASS " if ok else "FAIL ") + n)
print(f"{len(checks)-len(failed)}/{len(checks)} checks")
if failed: sys.exit(1)
print("ALL PASS")
