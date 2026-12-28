#!/usr/bin/env python3
"""v33: mirror-values button always visible.

Root cause: tab_frame_editor_rotation drew the mirror button with
draw_set_alpha(microani_arr[e_microani.HOVER]) AFTER calling
tab_frame_editor_buttons(). microani_arr is a single global holding the
most recently drawn control's animation state, and the last control
tab_frame_editor_buttons() draws is the copy button -- so the mirror's
alpha was the copy button's hover value. It only appeared while hovering
copy (Brooks's screenshot: "Copy all values" tooltip, mirror fading in),
and was invisibly clickable the rest of the time. The neighbouring
cluster works because tab_frame_editor_buttons() captures the section
hover alpha on entry, before drawing any button.

Fix: draw the mirror at full alpha (always visible).
"""
import pathlib, re, sys
root = pathlib.Path(__file__).resolve().parent.parent
rot = (root/"GmProject/scripts/tab_frame_editor_rotation/tab_frame_editor_rotation.gml").read_text()
btns = (root/"GmProject/scripts/tab_frame_editor_buttons/tab_frame_editor_buttons.gml").read_text()
trans = (root/"GmProject/scripts/tab_frame_editor_transform/tab_frame_editor_transform.gml").read_text()
fails=[]
def chk(name,cond):
    print(("PASS " if cond else "FAIL ")+name)
    if not cond: fails.append(name)

# --- model of the old behaviour ---
# Section hover set before the section draws; each draw_button_icon
# overwrites microani_arr with its own hover state.
def old_mirror_alpha(section_hover, copy_hover):
    microani_hover = section_hover          # microani_set("tabrotation",...)
    cluster_alpha = microani_hover          # captured on buttons() entry
    microani_hover = copy_hover             # last button drawn = copy
    return cluster_alpha, microani_hover    # mirror read microani_arr here

chk("old: hovering section, not copy -> cluster visible, mirror invisible",
    old_mirror_alpha(1.0, 0.0) == (1.0, 0.0))
chk("old: mirror only appears while hovering copy",
    old_mirror_alpha(1.0, 1.0)[1] == 1.0 and old_mirror_alpha(0.0, 0.0)[1] == 0.0)

# --- source structure that caused it (still true, hence the fix) ---
chk("section hover set before rotation section",
    trans.index('microani_set("tabrotation"') < trans.index("tab_frame_editor_rotation()"))
chk("cluster captures alpha before drawing buttons",
    btns.index("alpha = microani_arr[e_microani.HOVER]") < btns.index("draw_button_icon"))
chk("copy is the last cluster button drawn",
    'name + "copy"' in btns[btns.rindex("draw_button_icon"):])
chk("mirror drawn after the cluster in rotation section",
    rot.index("tab_frame_editor_buttons()") < rot.index("frameeditorrotationmirror"))

# --- the fix ---
mirror_block = rot[rot.index("v59: fade with cluster"):rot.index("dy += 26")]
chk("mirror no longer fades with microani hover",
    "draw_set_alpha(microani_arr" not in mirror_block)
chk("mirror fades with cluster alpha (v59)", "draw_set_alpha(buttons_alpha)" in mirror_block)
chk("alpha restored after mirror", mirror_block.count("draw_set_alpha(1)") == 1)
chk("mirror button itself unchanged (pos/icon/tip/action)",
    'draw_button_icon("frameeditorrotationmirror", dx + dw - 108, dy, 24, 24, false, icons.MIRROR_HORIZONTALLY, null, false, "v22rotationmirrortip")' in rot
    and "action_tl_frame_rot_mirror()" in rot)
chk("brace balance", rot.count("{") == rot.count("}"))
print("ALL PASS" if not fails else f"FAILURES {fails}")
sys.exit(1 if fails else 0)
