#!/usr/bin/env python3
"""v58: Position mirror button, same icon format as Rotation mirror."""
import pathlib, sys
root = pathlib.Path(__file__).resolve().parent.parent
pos = (root/"GmProject/scripts/tab_frame_editor_position/tab_frame_editor_position.gml").read_text()
rot = (root/"GmProject/scripts/tab_frame_editor_rotation/tab_frame_editor_rotation.gml").read_text()
lang = (root/"GmProject/datafiles/Data/Languages/english.milanguage").read_text()
fails=[]
def chk(n,c):
    print(("PASS " if c else "FAIL ")+n)
    if not c: fails.append(n)

# model: mirror across YZ negates X only; twice = identity; rotation counterpart
def pos_mirror(p): return (-p[0], p[1], p[2])
def rot_mirror(r): return (r[0], -r[1], -r[2])
chk("pos mirror negates X only", pos_mirror((5,-3,12))==(-5,-3,12))
chk("pos mirror twice identity", pos_mirror(pos_mirror((5,-3,12)))==(5,-3,12))
chk("pos+rot mirror = full YZ mirror", pos_mirror((5,-3,12))==(-5,-3,12) and rot_mirror((10,20,30))==(10,-20,-30))

# same icon format as rotation button: size, spot, icon, alpha handling
chk("same icon format as rotation",
    'draw_button_icon("frameeditorpositionmirror", dx + dw - 108, dy, 24, 24, false, icons.MIRROR_HORIZONTALLY, action_tl_frame_pos_mirror, false, "v58positionmirrortip")' in pos
    and 'draw_button_icon("frameeditorrotationmirror", dx + dw - 108, dy, 24, 24, false, icons.MIRROR_HORIZONTALLY, action_tl_frame_rot_mirror' in rot)
block = pos[pos.index("v58 Mirror-values"):pos.index("dy += 26")]
chk("fades with cluster, restored after", "draw_set_alpha(buttons_alpha)" in block and block.count("draw_set_alpha(1)")==1)
chk("button after cluster, before fields",
    pos.index("tab_frame_editor_buttons()") < pos.index("frameeditorpositionmirror") < pos.index("textfield_group_add"))
chk("action wired as click script", "action_tl_frame_pos_mirror, false" in pos)
act = (root/"GmProject/scripts/action_tl_frame_pos_mirror/action_tl_frame_pos_mirror.gml").read_text()
chk("one undo entry, combine off", "tl_value_set_start(action_tl_frame_pos_mirror, false)" in act and "tl_value_set_done()" in act)
chk("negates POS_X only", "tl_value_set(e_value.POS_X, -1, false, true)" in act
    and "tl_value_set(e_value.POS_Y" not in act and "tl_value_set(e_value.POS_Z" not in act)
chk("tooltip language key", '"v58/": {' in lang and '"positionmirrortip": "Mirror position values across the YZ plane: X flips sign, Y and Z stay. One undo step."' in lang)
chk("brace balance", pos.count("{")==pos.count("}"))
print("ALL PASS" if not fails else f"FAILURES {fails}")
sys.exit(1 if fails else 0)
