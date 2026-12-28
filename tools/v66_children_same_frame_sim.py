#!/usr/bin/env python3
"""v66: v39 copy transform, children register same frame (Brooks).

Semantics stay v39 (Rotate = COPY_POS_CHILD orbit, orientation
untouched). Only evaluation order changed: descendants of a dirty
constrained timeline are pre-marked, a dirty parent / target
ancestor evaluates first, a bounded settle repeat catches
mid-pass marks, and the IK pass is one full pass. Dirty marking
collects constrained timelines once instead of rescanning the
whole list per fixpoint iteration.
"""
import pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
G = ROOT / "GmProject" / "scripts"


class TL:
    def __init__(self, name, parent=None, target=None):
        self.name, self.parent, self.target = name, parent, target
        self.children = []
        if parent is not None:
            parent.children.append(self)
        self.dirty = False
        self.pos = 0.0
        self.authored = 0.0

    def ancestors(self):
        par = self.parent
        while par is not None:
            yield par
            par = par.parent


def evaluate(tl):
    if tl.target is not None:
        tl.pos = tl.target.pos + tl.authored
    elif tl.parent is not None:
        tl.pos = tl.parent.pos + tl.authored
    else:
        tl.pos = tl.authored
    tl.dirty = False
    for child in tl.children:
        child.dirty = True


def mark_dirty(order, new):
    constrained = [tl for tl in order if tl.target is not None]
    marked_desc = set()
    changed = True
    while changed:
        changed = False
        for tl in constrained:
            if not tl.dirty:
                node = tl.target
                while node is not None:
                    if node.dirty:
                        tl.dirty = True
                        changed = True
                        break
                    node = node.parent
            if new and tl.dirty and tl not in marked_desc:
                marked_desc.add(tl)
                stack = list(tl.children)
                while stack:
                    child = stack.pop()
                    if not child.dirty:
                        child.dirty = True
                        changed = True
                    stack.extend(child.children)


def dirty_ancestor(tl):
    found = None
    for par in tl.ancestors():
        if par.dirty:
            found = par
    return found


def run_pass(order, new, stack=(), start=0):
    if start == 0:
        mark_dirty(order, new)
    for settle in range(4 if new else 1):
        if settle > 0 and start == 0:
            mark_dirty(order, new)
        for tl in order[start:]:
            if not tl.dirty:
                continue
            if new and tl not in stack:
                anc = dirty_ancestor(tl)
                if anc is not None and anc not in stack:
                    run_pass(order, new, stack + (tl,), order.index(anc))
                    if not tl.dirty:
                        continue
            if tl.target is not None and tl not in stack:
                tgt = tl.target
                if new and not tgt.dirty:
                    anc = dirty_ancestor(tgt)
                    if anc is not None:
                        tgt = anc
                if tgt.dirty and tgt is not tl and tgt not in stack:
                    run_pass(order, new, stack + (tl,), order.index(tgt))
            evaluate(tl)
        if not any(tl.dirty for tl in order[start:]):
            break


def scene(names):
    T = TL("T"); T.authored = 10.0; T.dirty = True
    A = TL("A", target=T)
    C = TL("C", parent=A); C.authored = 1.0
    by = {"T": T, "A": A, "C": C}
    return [by[n] for n in names], T, A, C


# normal order: no regression
for new in (False, True):
    order, T, A, C = scene("TAC")
    run_pass(order, new)
    assert (A.pos, C.pos) == (10.0, 11.0), (new, A.pos, C.pos)

# child before parent: old trails a frame, new registers same frame
order, T, A, C = scene("CTA"); C.dirty = True
run_pass(order, False)
assert (A.pos, C.pos) == (10.0, 1.0), (A.pos, C.pos)
order, T, A, C = scene("CTA"); C.dirty = True
run_pass(order, True)
assert (A.pos, C.pos) == (10.0, 11.0), (A.pos, C.pos)

# dependent of a child, listed first
def scene_d(new):
    T = TL("T"); T.authored = 10.0; T.dirty = True
    A = TL("A", target=T)
    C = TL("C", parent=A); C.authored = 1.0
    D = TL("D", target=C)
    run_pass([D, T, A, C], new)
    return D, C
D, C = scene_d(False)
assert (C.pos, D.pos) == (11.0, 0.0), (D.pos, C.pos)
D, C = scene_d(True)
assert (D.pos, C.pos) == (11.0, 11.0), (D.pos, C.pos)

# IK moves target after main pass: full IK pass vs partial
def scene_ik(new):
    T = TL("T")
    A = TL("A", target=T)
    C = TL("C", parent=A); C.authored = 1.0
    order = [A, C, T]
    T.dirty = True
    run_pass(order, new)
    assert (A.pos, C.pos) == (0.0, 1.0), (A.pos, C.pos)
    T.authored = 10.0; T.dirty = True
    run_pass(order, new, (), 0 if new else order.index(T))
    return A, C
A, C = scene_ik(False)
assert (A.pos, C.pos) == (0.0, 1.0), (A.pos, C.pos)
A, C = scene_ik(True)
assert (A.pos, C.pos) == (10.0, 11.0), (A.pos, C.pos)

# cycle A copy->C, C child of A: bounded, no hang
T = TL("T"); T.authored = 10.0; T.dirty = True
A = TL("A"); C = TL("C", parent=A); C.authored = 1.0
A.target = C; A.dirty = True
run_pass([T, A, C], True)

# source checks
src = (G / "tl_update_matrix/tl_update_matrix.gml").read_text()
assert "function copy_constraint_dirty_ancestor(tl)" in src
assert "function copy_constraint_mark_descendants(tl)" in src
assert "var _anc = copy_constraint_dirty_ancestor(curtl)" in src
assert "var _tanc = copy_constraint_dirty_ancestor(_tgt)" in src
assert "repeat (4)" in src and "_settle_pass" in src
assert "array_add(app.copy_constrained_list, tl)" in src  # v68 cached list
assert "copy_desc_marked_call" in src  # v68 stamp, was descendants_marked array
# v39 semantics untouched, scrapped system stays scrapped
assert "Non-child: desired = POS + target world + offset" in src
for token in ["COPY_POS_ROTATE", "constraint_pass", "matrix_pass1",
              "copy_constraint_pass2", "rotate_own"]:
    assert token not in src, token
assert src.count("{") == src.count("}"), "brace balance tl_update_matrix"
ik = (G / "tl_update_ik/tl_update_ik.gml").read_text()
assert "with (app)\n\t\t\t\ttl_update_matrix(false, false)" in ik
assert "with (parts[i])" not in ik
assert ik.count("{") == ik.count("}"), "brace balance tl_update_ik"

print("v66_children_same_frame_sim: ALL PASS")
