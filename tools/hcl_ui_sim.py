#!/usr/bin/env python3
"""v24 HCl-style UI sim: Map a range math + source wiring checks."""
import pathlib
R = pathlib.Path(__file__).resolve().parent.parent
def read(s): return (R/s).read_text()
fails=[]
def check(name, cond):
    print(("PASS " if cond else "FAIL ")+name)
    if not cond: fails.append(name)

def map_value(on, src, inmin, inmax, outmin, outmax):
    if not on: return src
    if inmax == inmin: return outmin
    t = max(0.0, min(1.0, (src-inmin)/(inmax-inmin)))
    return outmin + t*(outmax-outmin)

check("map off passthrough", map_value(False, 7, 0, 10, 0, 1) == 7)
check("map mid", map_value(True, 5, 0, 10, 0, 1) == 0.5)
check("map clamp high", map_value(True, 99, 0, 10, 0, 1) == 1)
check("map clamp low", map_value(True, -3, 0, 10, 0, 1) == 0)
check("map reversed out", map_value(True, 5, 0, 10, 10, 0) == 5)
check("map degenerate", map_value(True, 5, 2, 2, 3, 9) == 3)
# driven = map*ratio+offset; capture offset keeps current
cur, src, ratio = 42.0, 5.0, 2.0
off = cur - map_value(True, src, 0, 10, 0, 1)*ratio
check("capture no jump", map_value(True, src, 0, 10, 0, 1)*ratio + off == cur)

copy = read("GmProject/scripts/tab_frame_editor_copy_constraint/tab_frame_editor_copy_constraint.gml")
check("segmented axis", "togglebutton_add(label + _suffix" in copy and 'draw_togglebutton(label + "axis"' in copy)
lang = read("GmProject/datafiles/Data/Languages/english.milanguage")
check("Rotate label (child)", '"child": "Rotate"' in lang)
check("Driven by + labels", '"drivers": "Driven by"' in lang and '"source": "Source value"' in lang and '"dest": "Sets"' in lang)
check("map labels", '"map": "Map a range"' in lang and '"remove": "Remove driver"' in lang)
drv = read("GmProject/scripts/tab_frame_editor_drivers/tab_frame_editor_drivers.gml")
check("driver tabs 1-4", "driver_tab" in drv and "tab_frame_editor_driver_tab" in drv and '"active"' in drv)
check("map checkbox+tip", "action_tl_frame_driver_map" in drv and "maptip" in drv)
check("remove button", "action_tl_frame_driver_remove(slot)" in drv)
enums = read("GmProject/scripts/enums/enums.gml")
lists = read("GmProject/scripts/app_startup_lists/app_startup_lists.gml")
for i in range(1,5):
    for f in ["MAP","MAP_IN_MIN","MAP_IN_MAX","MAP_OUT_MIN","MAP_OUT_MAX"]:
        check(f"enum+list DRIVER{i}_{f}", f"DRIVER{i}_{f}," in enums and f'"DRIVER{i}_{f}"' in lists)
mat = read("GmProject/scripts/tl_update_matrix/tl_update_matrix.gml")
check("eval uses map", "driver_map_value(id, slot," in mat)
check("capture uses map", "driver_map_value(tl_edit, slot," in mat)
yyp = read("GmProject/Mine-imator.yyp")
for n in ["action_tl_frame_driver_map","action_tl_frame_driver_map_value","action_tl_frame_driver_remove"]:
    check(f"registered {n}", n in yyp and (R/f"GmProject/scripts/{n}/{n}.gml").exists() and (R/f"GmProject/scripts/{n}/{n}.yy").exists())
print("ALL PASS" if not fails else f"{len(fails)} FAILURES")
raise SystemExit(1 if fails else 0)
