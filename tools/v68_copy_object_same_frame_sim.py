#!/usr/bin/env python3
"""v68: copy object itself settles same frame when its target moves.

Brooks: moving the selected object's Copy Position target was
slow to update, not only its children. In the Piglin-style cycle
(Torso Copy Position Body, Body Bend IK targets Torso) Body
evaluates before Torso in list order, so it read Torso's
previous-frame rotation, and Torso then copied the stale bent
Body. Nothing re-marked either side, so the copy object trailed
the target by a frame (visible lag while dragging).

Fix: evaluations stamp copy_eval_seq, and copy_change_seq only
when matrix/final bend/driver finals actually changed.
copy_constraint_mark_dirty also marks a clean constrained
timeline whose target changed after it evaluated, and the
settle loop re-marks (reusing the cached constrained list, no
whole-list rescan) before checking for dirty timelines.
Converged cycles stop because unchanged evaluations do not
move copy_change_seq.
"""
import pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
G = ROOT / "GmProject" / "scripts"
fails = []


def check(name, cond):
    print(("PASS " if cond else "FAIL ") + name)
    if not cond:
        fails.append(name)


class TL:
    def __init__(self, name, target=None):
        self.name, self.target = name, target
        self.dirty = False
        self.eval_seq = 0
        self.change_seq = 0
        self.value = 0.0      # matrix/bend result dependents read
        self.rot = 0.0        # evaluated orientation (in matrix)
        self.authored = 0.0   # own rotation/position input
        self.evals = 0


counter = [0]


def evaluate(tl):
    old = (tl.value, tl.rot)
    if tl.name == "Body":        # Bend IK: bend follows Torso orientation
        tl.value = tl.target.rot
    elif tl.target is not None:  # Copy Position: translation only,
        tl.value = tl.target.value  # orientation stays authored
        tl.rot = tl.authored
    else:
        tl.value = tl.authored
        tl.rot = tl.authored
    tl.dirty = False
    tl.evals += 1
    counter[0] += 1
    tl.eval_seq = counter[0]
    if abs(tl.value - old[0]) > 0.0001 or abs(tl.rot - old[1]) > 0.0001:
        tl.change_seq = counter[0]


def mark_dirty(order, new):
    changed = True
    while changed:
        changed = False
        for tl in order:
            if tl.dirty or tl.target is None:
                continue
            if tl.target.dirty or (new and tl.target.change_seq > tl.eval_seq):
                tl.dirty = True
                changed = True


def update(order, new):
    mark_dirty(order, new)
    for _pass in range(4):
        for tl in order:
            if tl.dirty:
                evaluate(tl)
        if new:
            mark_dirty(order, new)
        if not any(tl.dirty for tl in order):
            break


# --- Piglin cycle: Body (Bend IK -> Torso) before Torso (Copy Pos -> Body)
for new in (False, True):
    counter[0] = 0
    body = TL("Body")
    torso = TL("Torso", target=body)
    body.target = torso
    order = [body, torso]
    # settled at rotation 0, then Brooks moves/rotates the target setup:
    # Torso authored rotation becomes 30, char/root move dirties Body.
    body.dirty = True
    torso.authored = 30.0
    update(order, new)
    if new:
        check("new: Body bend settles at 30 same call", body.value == 30.0)
        check("new: Torso copy pos uses fresh bend same call", torso.value == 30.0)
        check("new: bounded evals (converges, no ping-pong)",
              body.evals <= 3 and torso.evals <= 3)
        # next drag frame with no change: nothing re-evaluates
        evals = (body.evals, torso.evals)
        update(order, new)
        check("new: idle call re-evaluates nothing",
              (body.evals, torso.evals) == evals)
    else:
        check("old: Torso trails stale bend (0 not 30)", torso.value == 0.0)

# --- acyclic: target before dependent, exactly one eval each
counter[0] = 0
tgt = TL("Target"); tgt.authored = 10.0; tgt.dirty = True
dep = TL("Dependent", target=tgt)
update([tgt, dep], True)
check("acyclic: dependent fresh same call", dep.value == 10.0)
check("acyclic: one eval each", tgt.evals == 1 and dep.evals == 1)

# --- target re-evaluates unchanged: dependent not re-marked
tgt.dirty = True
update([tgt, dep], True)
check("unchanged target: one marked eval, no settle ping-pong", dep.evals == 2)
update([tgt, dep], True)
check("unchanged target: idle call re-evaluates nothing", dep.evals == 2)

# --- source checks
src = (G / "tl_update_matrix" / "tl_update_matrix.gml").read_text()
check("change seq stamped on actual change", "copy_change_seq = app.copy_eval_counter" in src)
check("eval seq stamped every evaluation", "copy_eval_seq = app.copy_eval_counter" in src)
check("mark_dirty seq check", "tgt.copy_change_seq > tl.copy_eval_seq" in src)
check("settle re-marks reusing cache", "copy_constraint_mark_dirty(false)" in src)
check("constrained list cached", "app.copy_constrained_list" in src)
check("target set cached", "app.copy_target_map" in src)
check("snapshot only for targets", "ds_map_exists(app.copy_target_map, curtl)" in src)
check("no settle mark_dirty at pass start", "_settle_pass > 1 && start = 0" not in src)
startup = (G / "app_startup_interface_views" / "app_startup_interface_views.gml").read_text()
check("startup inits seq/cache vars",
      "copy_eval_counter = 0" in startup and "copy_target_map = null" in startup)
check("brace balance", src.count("{") == src.count("}"))

print("ALL PASS" if not fails else f"{len(fails)} FAILURES")
raise SystemExit(1 if fails else 0)
