#!/usr/bin/env python3
"""v35: timeline interpolation icons use stock/HCl transition icons."""
import pathlib, re, sys
root = pathlib.Path(__file__).resolve().parent.parent
src = (root/"GmProject/scripts/tab_timeline/tab_timeline.gml").read_text()
checks = []
def ck(name, cond): checks.append((name, bool(cond)))

block = src[src.index("v35: interpolation icons"):src.index("buttonsx += 4", src.index("v35: interpolation icons"))]
ck("uses small stock map", "transition_texture_small_map[?interp_trans[gi]]" in block)
ck("no custom glyph loop", "draw_line_ext" not in block and "_t1" not in block)
ck("scaled to UI size", "ui_px(24) / 24" in block)
ck("full alpha enabled, dim disabled", "(tl_edit = null ? 0.35 : 1)" in block)
ck("accent active / main inactive", "gactive ? c_accent : c_text_main" in block)
ck("left click + right click kept", "action_tl_frame_transition(interp_trans[gi])" in block and "interp_menu_filter" in block)
# every icon transition exists in stock list / small map source
lists = (root/"GmProject/scripts/app_startup_lists/app_startup_lists.gml").read_text()
for t in ["instant","linear","easeinquad","easeoutquad","easeinoutquad"]:
    ck(f"{t} in transition_list", f'"{t}"' in lists)
ck("small map is 24x24 top-left", "new_transition_texture_map(24, 24, 3, false)" in lists)
ck("brace balance", src.count("{") == src.count("}"))
for n, ok in checks: print(("PASS " if ok else "FAIL ") + n)
sys.exit(0 if all(o for _, o in checks) else 1)
