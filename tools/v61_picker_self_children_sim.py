"""v61: constraint picker blocks self/children, allows cycles (Brooks, MICB).

MICB target picker cannot select the object itself or its
children, but allows selecting a constraint target that forms
a cycle (Torso Copy Position Body while Body Bend IK targets
Torso). Model the ancestor walk, then source-check the prune
and setter guards. Drivers keep self allowed.
"""
import os, sys
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
fails = []
def check(name, cond):
    print(("PASS " if cond else "FAIL ") + name)
    if not cond: fails.append(name)

# Model: nodes with parent/part_of; constraint links ignored.
class N:
    def __init__(s, name, parent=None, part_of=None):
        s.name, s.parent, s.part_of = name, parent, part_of
def blocked(owner, cand):
    queue, seen = [cand], []
    while queue:
        node = queue.pop(0)
        if node is None: continue
        if node is owner: return True
        if node in seen: continue
        seen.append(node)
        if node.parent: queue.append(node.parent)
        if node.part_of: queue.append(node.part_of)
    return False

steve2 = N("Steve2"); arm = N("arm", parent=steve2, part_of=steve2)
hand = N("hand", parent=arm); steve = N("Steve")
torso = N("Torso"); body = N("Body")  # cycle pair, separate objects
check("self blocked", blocked(steve2, steve2))
check("child part blocked", blocked(steve2, arm))
check("grandchild blocked", blocked(steve2, hand))
check("other object allowed", not blocked(steve2, steve))
check("parent allowed", not blocked(arm, steve2))
check("cycle target allowed", not blocked(torso, body) and not blocked(body, torso))
check("none allowed", not blocked(steve2, None))

def src(rel):
    with open(os.path.join(ROOT, rel)) as f: return f.read()

menu = src("GmProject/scripts/menu_add_timeline/menu_add_timeline.gml")
check("picker prunes self/children for constraint menus",
      "menu.menu_copy_constraint && constraint_target_is_self_or_child(tl_edit, tl)" in menu)
check("helper walks parent and part_of only",
      "node.parent" in menu and "node.part_of" in menu
      and "POS_TARGET" not in menu.split("constraint_target_is_self_or_child")[1].split("copy_constraint_target_creates_cycle")[0])
check("cycles still allowed in picker",
      "menu.menu_copy_constraint && copy_constraint_target_creates_cycle" not in menu)
for name in ["copy_pos","copy_rot","copy_scale","copy_bend","bend_ik","look_at"]:
    s = src(f"GmProject/scripts/action_tl_frame_{name}_target/action_tl_frame_{name}_target.gml")
    check(f"{name} setter guards self/children, allows cycle",
          "constraint_target_is_self_or_child(tl_edit, target)" in s
          and "copy_constraint_target_creates_cycle" not in s)
for name in ["driver1","driver5"]:
    s = src(f"GmProject/scripts/action_tl_frame_{name}_target/action_tl_frame_{name}_target.gml")
    check(f"{name} self still allowed", "constraint_target_is_self_or_child" not in s)
check("brace balance menu", menu.count("{") == menu.count("}"))
print("ALL PASS" if not fails else f"{len(fails)} FAILURES")
sys.exit(1 if fails else 0)
