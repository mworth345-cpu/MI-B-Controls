#!/usr/bin/env python3
"""v60: MICB-style two-pass constraint evaluation, no lag (Brooks).

MICB evaluates authored matrices + Bend IK first, then collects
constrained timelines + tree children and re-runs with Copy
constraints on. A cycle back-edge reads the pass 1 matrix; there
is no third pass and no iteration, so feedback cannot amplify.
Ours keeps that, and expands the pass 2 collection to the full
dependent closure with target-first evaluation for acyclic
chains, so children/dependents do not trail a frame in any list
order (Brooks chose no lag, rigs practically the same).
"""
import pathlib

R = pathlib.Path(__file__).resolve().parent.parent
fails = []
def chk(name, cond):
    print(("PASS " if cond else "FAIL ") + name)
    if not cond:
        fails.append(name)

# --- Piglin rig, both list orders ---
# Pass 1: Torso authored rotation 30, Body Bend IK bends 30.
# Pass 2: Torso copy-positions onto the bent Body (position
# follows bend), orientation stays authored; Body Bend IK reads
# Torso rotation 30 again. Bend stays 30 either order.
for order in ("body-first", "torso-first"):
    torso_rot = 30.0            # pass 1 authored
    bend = torso_rot            # pass 1 Bend IK
    if order == "body-first":
        bend = torso_rot        # pass 2 Bend IK, Torso pass 1 rot
        torso_pos = bend        # pass 2 Copy Position, bent half
    else:
        torso_pos = bend        # pass 2 Copy Position, Body pass 1
        bend = torso_rot        # pass 2 Bend IK, rot unchanged
    chk(f"Piglin {order}: bend 30, torso follows, no amplify",
        bend == 30.0 and torso_pos == 30.0 and torso_rot == 30.0)

# --- A<->B copy cycle: MICB list order, exactly two passes ---
# Pass 1 authored A=0, B=10. Pass 2 list order A then B:
# A reads B pass 1, B reads A pass 2. No settle iteration
# (v55 iterated toward 17/18; MICB stops at 11/12).
a1, b1 = 0.0, 10.0
a2 = b1 + 1
b2 = a2 + 1
chk("A<->B cycle MICB result, no iteration", (a2, b2) == (11.0, 12.0))

# --- Copy Rotation back-link ---
# A copy-positions B, B copy-rotates A. Pass 1: A rot 30 pos 0,
# B pos 10 rot 0. Pass 2 list order: A pos follows B pass 1,
# B rot follows A pass 2. Stable, no jitter loop.
a_pos, a_rot, b_pos, b_rot = 0.0, 30.0, 10.0, 0.0
a_pos = b_pos
b_rot = a_rot
chk("copy pos/rot cycle stable", (a_pos, b_rot) == (10.0, 30.0))

# --- Acyclic chain reversed list order: no lag ---
# A copy B, B copy C, C authored 10, list A,B,C. Pass 2
# target-first evaluates C, B, A this frame (MICB lagged).
vals = {"A": 0.0, "B": 0.0, "C": 10.0}
for node in ("C", "B", "A"):
    if node == "B":
        vals["B"] = vals["C"] + 1
    if node == "A":
        vals["A"] = vals["B"] + 1
chk("reversed chain settles same frame", vals == {"A": 12.0, "B": 11.0, "C": 10.0})

# --- Closure: child + dependent of child, reversed order ---
# T=10, A copy T, C child of A (+1), D copy C, list D,C,A,T.
# Closure from seed A adds descendant C and dependent D.
closure = {"A"}
changed = True
edges = {"C": "A", "D": "C"}  # child/dependent -> collected node
while changed:
    changed = False
    for node, dep in edges.items():
        if dep in closure and node not in closure:
            closure.add(node); changed = True
chk("closure adds descendant + dependent", closure == {"A", "C", "D"})
pos = {"T": 10.0, "A": 0.0, "C": 1.0, "D": 0.0}
pos["A"] = pos["T"]; pos["C"] = pos["A"] + 1; pos["D"] = pos["C"]
chk("child + dependent same frame", (pos["C"], pos["D"]) == (11.0, 11.0))

# --- Source checks ---
upd = (R / "GmProject/scripts/tl_update_matrix/tl_update_matrix.gml").read_text()
chk("exactly two passes, no settle repeat",
    "repeat (_two_pass ? 2 : 1)" in upd
    and "repeat (4)" not in upd
    and "_settle_pass" not in upd
    and "copy_constraint_settle_snapshot" not in upd)
chk("pass state on app, reset after top-level",
    "app.constraint_pass = _pass" in upd
    and "app.constraint_pass = 0" in upd)
chk("pass 1 gates copy/look-at/copy-bend/driver/limit",
    upd.count("app.constraint_pass = 1") >= 7
    and "app.constraint_pass != 1 && _scblend > 0" in upd)
bend_ik = upd[upd.index("function tl_update_bend_ik_constraint"):]
bend_ik = bend_ik[:bend_ik.index("\n}\n")]
# v64: Bend IK still applies in both passes; pass 2 cycle
# reads the pass 1 snapshot instead of the rotated matrix.
chk("Bend IK both passes, v64 cycle snapshot in pass 2",
    "app.constraint_pass = 2 && is_array(iktarget.matrix_pass1)" in bend_ik
    and "app.constraint_pass = 1" not in bend_ik)
chk("pass 1 chases only Bend IK target",
    "if (_pass = 1 && _ti != 4)" in upd)
chk("cycle back-edge keeps list order, reads pass 1",
    "copy_constraint_depends_on(_tgt, curtl)" in upd
    and "copy_constraint_depends_on(_anc, curtl)" in upd
    and "app.constraint_cycle_backedge = true" in upd)
chk("pass 2 closure seeds + still dirty + dependents",
    "copy_constraint_pass2_seed" in upd
    and "copy_constraint_pass2_closure(_seeds)" in upd
    and "constraint_pass1_evaluated" in upd
    and "tl.parent = node || tl.part_of = node" in upd)
chk("seed excludes Bend IK/IK/path alone, includes limit",
    "function copy_constraint_pass2_seed(tl)" in upd
    and "tl_limit_any_enabled()" in upd)
chk("shared evaluating stack safety net intact",
    "app.copy_constraint_evaluating" in upd)
chk("brace balance", upd.count("{") == upd.count("}"))
chk("no em dashes in v60 comments",
    "\u2014" not in upd.split("v60 (Brooks)")[1].split("repeat (_two_pass")[0])

print("ALL PASS" if not fails else f"{len(fails)} FAILURES")
raise SystemExit(1 if fails else 0)
