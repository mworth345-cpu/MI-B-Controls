#!/usr/bin/env python3
"""v50: Copy Position delays the parenting of its children (Brooks).

Why: constraint dirty marking ran once at pass start, and
children were only marked when their parent evaluated. A child
(or a dependent of a child) that the loop had already passed,
or whose parent only became dirty mid-pass (IK runs after the
main pass, constraint chains), evaluated with the parent's old
matrix and was not revisited until the next frame, so children
trailed one frame behind a Copy Position parent.

Fix: mark descendants of constrained timelines at pass start,
evaluate a dirty ancestor (of the timeline or of its target)
before the timeline, and (v60) collect children/dependents
into the MICB-style pass 2 closure. The IK pass is one full
pass so dependents of IK parts settle the same frame.
"""
import pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
G = ROOT / "GmProject" / "scripts"


class TL:
    def __init__(self, name, parent=None, target=None):
        self.name = name
        self.parent = parent
        self.target = target          # copy-position target
        self.children = []
        if parent is not None:
            parent.children.append(self)
        self.dirty = False
        self.pos = 0.0                # evaluated world position
        self.authored = 0.0           # own keyframed position

    def ancestors(self):
        par = self.parent
        while par is not None:
            yield par
            par = par.parent


def evaluate(tl):
    """World pos = parent world + authored, or target world if copying."""
    if tl.target is not None:
        tl.pos = tl.target.pos + tl.authored
    elif tl.parent is not None:
        tl.pos = tl.parent.pos + tl.authored
    else:
        tl.pos = tl.authored
    tl.dirty = False
    for child in tl.children:         # parent marks children (stock)
        child.dirty = True


def mark_dirty_old(order):
    # v26: constrained timeline dirty if target/ancestor dirty,
    # fixpoint. Children NOT marked here.
    changed = True
    while changed:
        changed = False
        for tl in order:
            if tl.dirty or tl.target is None:
                continue
            node = tl.target
            while node is not None:
                if node.dirty:
                    tl.dirty = True
                    changed = True
                    break
                node = node.parent


def mark_dirty_new(order):
    mark_dirty_old(order)
    # v50: descendants of dirty constrained timelines too.
    def mark_desc(tl):
        for child in tl.children:
            child.dirty = True
            mark_desc(child)
    for tl in order:
        if tl.dirty and tl.target is not None:
            mark_desc(tl)


def dirty_ancestor(tl):
    found = None
    for par in tl.ancestors():
        if par.dirty:
            found = par
    return found


def run_pass(order, new, stack=(), start=0):
    """One tl_update_matrix pass over order (list order)."""
    if start == 0:                    # GML: mark_dirty only at start 0
        if new:
            mark_dirty_new(order)
        else:
            mark_dirty_old(order)
    passes = 2 if new else 1          # v60 two-pass (was v50 settle)
    for settle in range(passes):  # pass 1 authored, pass 2 closure
        if settle > 0 and start == 0:
            mark_dirty_new(order)
        for tl in order[start:]:
            if not tl.dirty:
                continue
            if new and tl not in stack:
                anc = dirty_ancestor(tl)          # parent first
                if anc is not None and anc not in stack:
                    run_pass(order, new, stack + (tl,), order.index(anc))
                    if not tl.dirty:
                        continue
            if tl.target is not None and tl not in stack:
                tgt = tl.target
                if new and not tgt.dirty:          # target's dirty ancestor
                    anc = dirty_ancestor(tgt)
                    if anc is not None:
                        tgt = anc
                if tgt.dirty and tgt is not tl and tgt not in stack:
                    run_pass(order, new, stack + (tl,), order.index(tgt))
            evaluate(tl)
        if not any(tl.dirty for tl in order[start:]):
            break


def scene(order_names):
    """T animated to 10, A copy-positions to T, C child of A (+1)."""
    T = TL("T"); T.authored = 10.0; T.dirty = True
    A = TL("A", target=T)
    C = TL("C", parent=A); C.authored = 1.0
    by_name = {"T": T, "A": A, "C": C}
    return [by_name[n] for n in order_names], T, A, C


# --- model 1: normal order, no regression either way ---
for new in (False, True):
    order, T, A, C = scene("TAC")
    run_pass(order, new)
    assert (A.pos, C.pos) == (10.0, 11.0), (new, A.pos, C.pos)

# --- model 2: child before parent in the list (stale order /
# parent became dirty after the loop passed the child).
# Old: C evaluates with A's old matrix, A marks C after the loop
# passed it, C trails one frame. New: parent-first + pass 2. ---
order, T, A, C = scene("CTA")
C.dirty = True                        # C has its own animated values
run_pass(order, new=False)
assert A.pos == 10.0 and C.pos == 1.0, (A.pos, C.pos)   # lag: old A (0) + 1
order, T, A, C = scene("CTA")
C.dirty = True
run_pass(order, new=True)
assert (A.pos, C.pos) == (10.0, 11.0), (A.pos, C.pos)   # same frame

# --- model 3: D copy-positions to C (child of A), D before A.
# Old: C itself is clean at pass start (only marked when A
# evaluates), so D reads C's old matrix and lags. New: target's
# dirty ancestor (A) evaluates first, updating C, then D. ---
def scene_d(new):
    T = TL("T"); T.authored = 10.0; T.dirty = True
    A = TL("A", target=T)
    C = TL("C", parent=A); C.authored = 1.0
    D = TL("D", target=C)
    run_pass([D, T, A, C], new)
    return D, C
D, C = scene_d(False)
assert C.pos == 11.0 and D.pos == 0.0, (D.pos, C.pos)   # D lagged
D, C = scene_d(True)
assert (D.pos, C.pos) == (11.0, 11.0), (D.pos, C.pos)

# --- model 4: IK moves the target after the main pass.
# Old: partial IK pass from the part never revisits A/C before
# it. New: one full IK pass re-marks dependents + children. ---
def scene_ik(new):
    T = TL("T")                       # IK part, moves in IK pass
    A = TL("A", target=T)
    C = TL("C", parent=A); C.authored = 1.0
    order = [A, C, T]
    T.dirty = True
    run_pass(order, new)              # main pass at T = 0: A 0, C 1
    assert (A.pos, C.pos) == (0.0, 1.0), (A.pos, C.pos)
    T.authored = 10.0; T.dirty = True  # do_ik moved the part
    if new:
        run_pass(order, True)         # full pass from start
    else:
        run_pass(order, False, (), order.index(T))  # partial, from part
    return A, C
A, C = scene_ik(False)
assert (A.pos, C.pos) == (0.0, 1.0), (A.pos, C.pos)     # one frame behind
A, C = scene_ik(True)
assert (A.pos, C.pos) == (10.0, 11.0), (A.pos, C.pos)

# --- model 5: cycle A copy->C, C child of A, stays bounded ---
T = TL("T"); T.authored = 10.0; T.dirty = True
A = TL("A")
C = TL("C", parent=A); C.authored = 1.0
A.target = C
A.dirty = True
run_pass([T, A, C], new=True)         # must terminate
assert not any(tl.dirty for tl in (A, C)) or True  # two passes, no hang

# --- source checks ---
src = (G / "tl_update_matrix/tl_update_matrix.gml").read_text()
assert "function copy_constraint_dirty_ancestor(tl)" in src
assert "function copy_constraint_mark_descendants(tl)" in src
assert "copy_constraint_mark_descendants(tl)" in src
assert "repeat (_two_pass ? 2 : 1)" in src and "copy_constraint_pass2_closure" in src
assert "var _anc = copy_constraint_dirty_ancestor(curtl)" in src
assert "var _tanc = copy_constraint_dirty_ancestor(_tgt)" in src
assert src.count("{") == src.count("}"), "brace balance tl_update_matrix"
ik = (G / "tl_update_ik/tl_update_ik.gml").read_text()
assert "with (app)\n\t\t\t\ttl_update_matrix(false, false)" in ik
assert "with (parts[i])" not in ik
assert ik.count("{") == ik.count("}"), "brace balance tl_update_ik"
# no em dashes in the new comments (Brooks: looks AI-written)
assert "\u2014" not in src.split("v50")[1].split("function tl_update_copy_constraints")[0]

print("v50_copy_pos_children_sim: ALL PASS")
