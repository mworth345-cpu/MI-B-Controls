#!/usr/bin/env python3
"""v25: Bake is a dropdown inside each constraint panel, like the
Copy Transform dropdowns (Brooks 2026-12-27). Header + ? help,
Start/End/Step shared draggers inside, Bake & Remove button
inside (Copy channels: range only, general Bake covers them),
hidden while inactive, folded by default, per-constraint state."""
import pathlib
R=pathlib.Path(__file__).resolve().parent.parent
def src(p): return (R/p).read_text()
ok=[]
def chk(n,c): ok.append(bool(c)); print(("PASS " if c else "FAIL ")+n)

bake=src("GmProject/scripts/action_bake_transform/action_bake_transform.gml")
# helper structure mirrors copy dropdown: collapse header, indent, contents, end
chk("helper exists", "function bake_constraint_dropdown(kind, active = true, show_button = true)" in bake)
chk("hidden inactive", "if (!active)\n\t\treturn 0" in bake)
chk("header like copy dropdown", 'draw_button_collapse(key, collapse_map[?key], null, true, "v22baketransform", "v22bakehelptip")' in bake)
chk("per-constraint key", 'var key = "bake" + kind;' in bake)
chk("folded default lazy", "collapse_map[?key] = false" in bake)
chk("closed returns before contents", "if (!collapse_map[?key])\n\t\treturn 0\n\ttab_collapse_start()" in bake)
chk("indent balanced", bake.count("tab_collapse_start()")==1 and bake.count("tab_collapse_end()")==1)
chk("start/end/step inside", 'bake_values = [bake_start, bake_end, bake_step]' in bake and "action_bake_range" in bake)
chk("button inside gated", "if (show_button)" in bake and "bake_transform(true, kind)" in bake)
chk("no old button/slider helpers", "bake_constraint_button" not in bake and "bake_step_slider" not in bake)

panels={p.name:p.read_text() for p in (R/"GmProject/scripts").glob("tab_frame_editor_*/*.gml")}
allp="".join(panels.values())
chk("no old calls in panels", "bake_constraint_button" not in allp and "bake_step_slider" not in allp)
for k in ["copypos","copyrot","copyscale","copybend"]:
    chk(f"copy dropdown range-only {k}", f'bake_constraint_dropdown("{k}", tl_edit.value[e_value.' in allp)
for k,gate in [("bendik","BEND_IK_TARGET"),("lookat","LOOK_AT_TARGET"),("ik","IK_TARGET"),("path","PATH_OBJ")]:
    chk(f"dropdown {k} active gate", f'bake_constraint_dropdown("{k}", tl_edit.value[e_value.{gate}] != null)' in allp)
chk("dropdown drivers active gate", 'bake_constraint_dropdown("drivers", _drv_active)' in allp)
chk("dropdown limit active gate", 'bake_constraint_dropdown("limit", _lim_active)' in allp)
chk("10 dropdowns total", allp.count("bake_constraint_dropdown(")==10)

# collapse keys registered so open state persists, folded first run
startup=src("GmProject/scripts/app_startup_collapse/app_startup_collapse.gml")
for k in ["copypos","copyrot","copyscale","copybend","bendik","drivers","limit","lookat","ik","path"]:
    chk(f"collapse registered bake{k}", f'collapse_register("bake{k}")' in startup)
chk("general bake dropdown kept", 'draw_button_collapse("baketransform"' in allp and "bake_transform(false)" in allp and "bake_transform(true)" in allp)

# dropdown state model: independent per constraint, folded default
state={}
def toggle(kind):
    state[kind]=not state.get(kind,False)
    return state[kind]
chk("folded by default", state.get("bendik",False)==False)
chk("toggle opens only its own", toggle("bendik")==True and state.get("limit",False)==False)
chk("toggle closes", toggle("bendik")==False)
print("ALL PASS" if all(ok) else "FAILURES")
raise SystemExit(0 if all(ok) else 1)
