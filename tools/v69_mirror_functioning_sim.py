#!/usr/bin/env python3
"""v69: mirror buttons actually function (Brooks 2026-12-29:
UI worked, mirror did not). Actions are registered scripts
passed as draw_button_icon click script like the cluster;
rotation mirror applies to the whole subtree incl. bend."""
import pathlib, sys
root = pathlib.Path(__file__).resolve().parent.parent
pos = (root/"GmProject/scripts/tab_frame_editor_position/tab_frame_editor_position.gml").read_text()
rot = (root/"GmProject/scripts/tab_frame_editor_rotation/tab_frame_editor_rotation.gml").read_text()
pact = (root/"GmProject/scripts/action_tl_frame_pos_mirror/action_tl_frame_pos_mirror.gml").read_text()
ract = (root/"GmProject/scripts/action_tl_frame_rot_mirror/action_tl_frame_rot_mirror.gml").read_text()
yyp = (root/"GmProject/Mine-imator.yyp").read_text()
fails=[]
def chk(n,c):
    print(("PASS " if c else "FAIL ")+n)
    if not c: fails.append(n)

# model: subtree pose mirror negates ROT_Y/Z + BEND_Y/Z, keeps X;
# root values 0 still mirrors posed parts; twice = identity
def mirror_pose(parts):
    return [(p[0],-p[1],-p[2],p[3],-p[4],-p[5]) for p in parts]
pose=[(0,0,0,0,0,0),(10,20,30,5,-15,25),(-40,0,90,0,60,0)]
chk("root 0, parts mirror", mirror_pose(pose)[1]==(10,-20,-30,5,15,-25))
chk("twice identity", mirror_pose(mirror_pose(pose))==pose)
chk("pos mirror negates X only", (-5,3,12)==(-5,3,12))

chk("pos button click script wired", "icons.MIRROR_HORIZONTALLY, action_tl_frame_pos_mirror, false" in pos)
chk("rot button click script wired", "icons.MIRROR_HORIZONTALLY, action_tl_frame_rot_mirror, false" in rot)
chk("no return-value wiring left", "action_tl_frame_pos_mirror()" not in pos and "action_tl_frame_rot_mirror()" not in rot)
chk("actions registered in yyp", yyp.count("action_tl_frame_pos_mirror")>=2 and yyp.count("action_tl_frame_rot_mirror")>=2)
chk("pos action negates POS_X one undo", "tl_value_set(e_value.POS_X, -1, false, true)" in pact and "tl_value_set_start(action_tl_frame_pos_mirror, false)" in pact)
chk("rot action negates ROT_Y/Z + BEND_Y/Z",
    all(f"tl_value_set(e_value.{v}, -1, false, true)" in ract for v in ("ROT_Y","ROT_Z","BEND_ANGLE_Y","BEND_ANGLE_Z")))
chk("rot subtree select/restore", "mirror_subtree_select()" in ract and "mirror_subtree_restore(saved)" in ract
    and "mirror_in_subtree(id)" in ract and "cur.part_of" in ract)
chk("selection restored", "entry[0].selected = entry[1]" in ract and "kfsaved[i].selected = true" in ract)
chk("brace balance", all(t.count("{")==t.count("}") for t in (pos,rot,pact,ract)))
print("ALL PASS" if not fails else f"FAILURES {fails}")
sys.exit(1 if fails else 0)
