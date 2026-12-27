"""Copy-constraint target picker cycle exclusion sim (v22 bug, Brooks 2026-12-27).

Screenshot: editing Steve, Copy position Target dropdown listed Steve
itself plus Body/Head/arms/legs child parts. Picking any of those
creates a constraint cycle (child transform depends on Steve).

Fix model: candidate is unsafe iff owner is in candidate's dependency
closure (itself, parent chain, part_of, copy/IK/attractor targets).
Picker prunes unsafe timelines with their whole subtree; actions guard
again. Evaluation guard (self/deleted/cycle stack in tl_update_matrix)
is pre-existing and source-checked here.
"""
import os, sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
fails = []
def check(name, cond):
    print(("PASS " if cond else "FAIL ") + name)
    if not cond:
        fails.append(name)

class TL:
    def __init__(self, name, parent=None, part_of=None):
        self.name, self.parent, self.part_of = name, parent, part_of
        self.deps = []          # copy/IK/attractor targets
        self.children = []
        if parent:
            parent.children.append(self)

def creates_cycle(owner, candidate):
    if owner is None or candidate is None:
        return False
    queue, visited = [candidate], []
    head = 0
    while head < len(queue):
        node = queue[head]; head += 1
        if node is None:
            continue
        if node is owner:
            return True
        if node in visited:
            continue
        visited.append(node)
        if node.parent:
            queue.append(node.parent)
        if node.part_of:
            queue.append(node.part_of)
        for d in node.deps:
            if d is not None and d is not node:
                queue.append(d)
    return False

def picker(owner, roots):
    """Menu traversal with subtree pruning, as menu_add_timeline."""
    out = []
    def add(tl):
        if creates_cycle(owner, tl):
            return
        out.append(tl.name)
        for c in tl.children:
            add(c)
    for r in roots:
        add(r)
    return out

# Brooks screenshot tree: St 1 (other character), Steve + child parts
st1 = TL("St 1"); st1body = TL("Body", st1, st1)
steve = TL("Steve")
body = TL("Body", steve, steve)
head = TL("Head", body, steve)
rarm = TL("Right arm", steve, steve); larm = TL("Left arm", steve, steve)
rleg = TL("Right leg", steve, steve); lleg = TL("Left leg", steve, steve)
roots = [st1, steve]

check("self excluded", creates_cycle(steve, steve))
check("child part excluded", creates_cycle(steve, body))
check("grandchild (Head via Body) excluded", creates_cycle(steve, head))
check("other character allowed", not creates_cycle(steve, st1))
check("other character's part allowed", not creates_cycle(steve, st1body))
check("picker for Steve = only St 1 tree (screenshot fixed)",
      picker(steve, roots) == ["St 1", "Body"])

# Editing a part: parent/siblings allowed, own subtree excluded
check("editing Body: Steve (parent) allowed", not creates_cycle(body, steve))
check("editing Body: Head (child) excluded", creates_cycle(body, head))
check("editing Body: sibling arm allowed", not creates_cycle(body, rarm))
check("picker for Body keeps Steve+siblings, prunes Body/Head",
      picker(body, roots) == ["St 1", "Body", "Steve", "Right arm",
                              "Left arm", "Right leg", "Left leg"])

# Indirect cycle: A copies B -> B must not copy A or A's child
a, b = TL("A"), TL("B"); achild = TL("A child", a, a)
a.deps = [b]
check("A copies B: B picking A excluded", creates_cycle(b, a))
check("A copies B: B picking A's child excluded", creates_cycle(b, achild))
check("A copies B: A picking B still allowed", not creates_cycle(a, b))
c = TL("C"); c.deps = [a]
check("transitive C->A->B: B picking C excluded", creates_cycle(b, c))

# Pre-existing cycle in old project must not loop the check
x, y = TL("X"), TL("Y"); x.deps = [y]; y.deps = [x]
check("existing X<->Y cycle terminates, unrelated owner allowed",
      not creates_cycle(steve, x))
check("existing cycle: X picking Y excluded (Y depends on X)",
      creates_cycle(x, y))
check("null candidate (None entry) allowed", not creates_cycle(steve, None))

# --- source checks ---
def src(rel):
    with open(os.path.join(ROOT, rel)) as f:
        return f.read()

menu_add = src("GmProject/scripts/menu_add_timeline/menu_add_timeline.gml")
check("picker prunes via cycle helper",
      "menu.menu_copy_constraint && copy_constraint_target_creates_cycle(tl_edit, tl)" in menu_add)
check("helper walks parent/part_of/all target values",
      all(s in menu_add for s in ["node.parent", "node.part_of",
          "e_value.POS_TARGET", "e_value.ROT_TARGET", "e_value.SCALE_TARGET",
          "e_value.BEND_TARGET", "e_value.IK_TARGET", "e_value.ATTRACTOR"]))
draw = src("GmProject/scripts/draw_button_menu/draw_button_menu.gml")
check("all 4 copy pickers flagged (click + ctrl-scroll paths)",
      draw.count("m.menu_copy_constraint =") == 2 and
      all(n in draw for n in ["frameeditorcopypostarget", "frameeditorcopyrottarget",
                              "frameeditorcopyscaletarget", "frameeditorcopybendtarget"]))
check("menu default flag exists",
      "menu_copy_constraint = false" in src("GmProject/scripts/menu_event_create/menu_event_create.gml"))
for ch in ["pos", "rot", "scale", "bend"]:
    s = src(f"GmProject/scripts/action_tl_frame_copy_{ch}_target/action_tl_frame_copy_{ch}_target.gml")
    check(f"{ch} action guards cycle target",
          "copy_constraint_target_creates_cycle(tl_edit, target)" in s)
upd = src("GmProject/scripts/tl_update_matrix/tl_update_matrix.gml")
check("evaluation guard intact (self/deleted + evaluating stack)",
      "postarget = id || !instance_exists(postarget)" in upd and
      "copy_constraint_evaluating" in upd and
      "bendtarget = null || bendtarget = id" in upd)

print("ALL PASS" if not fails else f"{len(fails)} FAILURES")
sys.exit(1 if fails else 0)
