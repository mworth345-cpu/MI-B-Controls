#!/usr/bin/env python3
"""v65: copy transform back to v39 system, picker filters self/children."""
import pathlib, subprocess, sys
ROOT = pathlib.Path(__file__).resolve().parent.parent
fails = []
def check(name, cond):
    print(("PASS " if cond else "FAIL ") + name)
    if not cond: fails.append(name)
def src(p): return (ROOT / p).read_text(errors="ignore")
def git_show(rev, p):
    return subprocess.run(["git","show",f"{rev}:{p}"],cwd=ROOT,capture_output=True,text=True).stdout

# Restored files match v39 (be80789), except shared cycle stack in matrix
for p in ["GmProject/scripts/tl_update_ik/tl_update_ik.gml",
          "GmProject/scripts/action_tl_frame_copy_pos_child/action_tl_frame_copy_pos_child.gml",
          "GmProject/scripts/tab_frame_editor_copy_constraint/tab_frame_editor_copy_constraint.gml"]:
    check(f"{p.split('/')[-1]} == v39", src(p) == git_show("be80789", p))
m = src("GmProject/scripts/tl_update_matrix/tl_update_matrix.gml")
v39 = git_show("be80789","GmProject/scripts/tl_update_matrix/tl_update_matrix.gml")
check("tl_update_matrix == v39 + app stack",
      m.replace("app.copy_constraint_evaluating","copy_constraint_evaluating") == v39)
check("shared cycle stack kept", "app.copy_constraint_evaluating" in m)

# Scrapped new system gone everywhere in scripts
allgml = "\n".join(p.read_text(errors="ignore") for p in (ROOT/"GmProject/scripts").rglob("*.gml"))
for token in ["COPY_POS_ROTATE","constraint_pass","constraint_cycle_backedge",
              "matrix_pass1","copy_constraint_pass2","rotate_own"]:
    check(f"no {token}", token not in allgml)
check("v39 Rotate = COPY_POS_CHILD checkbox",
      "tl_edit.value[e_value.COPY_POS_CHILD]" in src("GmProject/scripts/tab_frame_editor_copy_constraint/tab_frame_editor_copy_constraint.gml"))
check("v39 non-child delta kept", "Non-child: desired = POS + target world + offset" in m)

# Picker: self/children filtered, cycles allowed
menu = src("GmProject/scripts/menu_add_timeline/menu_add_timeline.gml")
check("picker prunes self/child", "menu.menu_copy_constraint && constraint_target_is_self_or_child(tl_edit, tl)" in menu)
check("picker does not block cycles", "copy_constraint_target_creates_cycle(tl_edit, tl)" not in menu)
for f in ["copy_pos","copy_rot","copy_scale","copy_bend","bend_ik","look_at"]:
    p = f"GmProject/scripts/action_tl_frame_{f}_target/action_tl_frame_{f}_target.gml"
    check(f"{f} setter guard", "constraint_target_is_self_or_child(tl_edit, target)" in src(p))

# Picker model: self/child/grandchild/part blocked, separate cycle allowed
class TL:
    def __init__(s,parent=None,part_of=None): s.parent,s.part_of=parent,part_of
def is_self_or_child(owner,cand):
    q,seen=[cand],[]
    while q:
        n=q.pop(0)
        if n is None: continue
        if n is owner: return True
        if n in seen: continue
        seen.append(n)
        if n.parent: q.append(n.parent)
        if n.part_of: q.append(n.part_of)
    return False
torso=TL(); body=TL(); child=TL(parent=torso); grand=TL(parent=child); part=TL(part_of=torso)
check("model self blocked", is_self_or_child(torso,torso))
check("model child blocked", is_self_or_child(torso,child))
check("model grandchild blocked", is_self_or_child(torso,grand))
check("model child part blocked", is_self_or_child(torso,part))
check("model cycle target allowed", not is_self_or_child(torso,body))

# Enum/name alignment after removing appended value
enums = src("GmProject/scripts/enums/enums.gml")
names = src("GmProject/scripts/app_startup_lists/app_startup_lists.gml")
check("COPY_POS_ROTATE enum+name removed", "COPY_POS_ROTATE" not in enums and "COPY_POS_ROTATE" not in names)

# Brace balance on changed gml
changed = subprocess.run(["git","diff","HEAD","--name-only"],cwd=ROOT,capture_output=True,text=True).stdout.split()
for p in changed:
    if p.endswith(".gml"):
        t=src(p); check(f"braces {p.split('/')[-1]}", t.count("{")==t.count("}"))

print("ALL PASS" if not fails else f"FAILURES: {fails}")
sys.exit(1 if fails else 0)
