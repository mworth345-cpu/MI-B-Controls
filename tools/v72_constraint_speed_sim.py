#!/usr/bin/env python3
"""v72: constraint speed stages 1-2, no behaviour change.

Stage 1 measure: perf counters (rebuilds, scanned, mark
iterations, settle passes). Stage 2 stop rescanning: constrained
list, target set and each timeline's 13 targets are cached and
rebuilt only when a target value changes, the timeline list is
rebuilt, or the project resets. Marking results must equal the
old rebuild-every-call results exactly.
"""
import pathlib, random

ROOT = pathlib.Path(__file__).resolve().parent.parent
G = ROOT / "GmProject" / "scripts"
fails = []
def check(name, cond):
    print(("PASS " if cond else "FAIL ") + name)
    if not cond: fails.append(name)

class TL:
    def __init__(self, name, parent=None):
        self.name, self.parent = name, parent
        self.targets = [None]*13
        self.dirty = False
        self.eval_seq = 0; self.change_seq = 0
        self.cached = None

def mark(tls, constrained):
    # same fixpoint as GML (descendants simplified: children dirty with parent)
    changed = True; guard = 0
    while changed and guard <= len(tls):
        changed = False; guard += 1
        for tl in constrained:
            if not tl.dirty:
                for tgt in tl.cached:
                    t = tgt
                    if t is not None and t.change_seq > tl.eval_seq:
                        tl.dirty = True; changed = True; break
                    while t is not None:
                        if t.dirty:
                            tl.dirty = True; changed = True; break
                        t = t.parent
                    if tl.dirty: break
            if tl.dirty:
                for c in tls:
                    if c.parent is tl and not c.dirty:
                        c.dirty = True; changed = True
    return guard

def rebuild(tls):
    constrained = []
    for tl in tls:
        tl.cached = list(tl.targets)
        if any(t is not None for t in tl.targets): constrained.append(tl)
    return constrained

random.seed(72)
equiv = True; old_scans = new_scans = 0
for trial in range(300):
    n = random.randint(2, 14)
    tls = [TL(f"t{i}") for i in range(n)]
    for tl in tls[1:]:
        if random.random() < 0.6: tl.parent = random.choice(tls[:tls.index(tl)])
    for tl in tls:
        for k in range(13):
            if random.random() < 0.08: tl.targets[k] = random.choice(tls)
    cache_dirty = True; constrained = []
    for frame in range(6):
        # random dirt / change seqs, occasional target change
        for tl in tls:
            tl.dirty = random.random() < 0.25
            tl.eval_seq = random.randint(0, 5); tl.change_seq = random.randint(0, 5)
        if random.random() < 0.3:
            tl = random.choice(tls); tl.targets[random.randrange(13)] = random.choice(tls+[None])
            cache_dirty = True  # ease/value_set invalidation
        state = [(tl.dirty, tl.eval_seq, tl.change_seq) for tl in tls]
        # old: rebuild every call
        old_scans += n
        c_old = rebuild(tls); mark(tls, c_old)
        old_dirty = [tl.dirty for tl in tls]
        # new: rebuild only when invalidated
        for tl, s in zip(tls, state): tl.dirty, tl.eval_seq, tl.change_seq = s
        if cache_dirty:
            new_scans += n; constrained = rebuild(tls); cache_dirty = False
        mark(tls, constrained)
        if [tl.dirty for tl in tls] != old_dirty: equiv = False
check("marking identical to rebuild-every-call (300 scenes x 6 frames)", equiv)
check("scans cut (new << old)", new_scans < old_scans // 2)
print(f"scanned old={old_scans} new={new_scans}")

src = (G/"tl_update_matrix"/"tl_update_matrix.gml").read_text()
check("cache gate", "copy_constraint_cache_dirty" in src and "rebuild = false" in src)
check("dirty cache rebuilds even on settle re-mark", "if (app.copy_constraint_cache_dirty)\n\t\trebuild = true" in src)
check("cached targets stored", "tl.copy_cached_targets = targets" in src)
check("fixpoint uses cached targets", "var targets = tl.copy_cached_targets" in src)
check("target-first uses cached targets", "_targets = curtl.copy_cached_targets" in src)
check("perf counters", all(s in src for s in ["copy_perf_rebuilds++","copy_perf_scanned","copy_perf_mark_iterations++","copy_perf_settle_passes++"]))
check("13 target values in helper", src.count("e_value.DRIVER5_TARGET") >= 3 and "copy_constraint_is_target_value" in src)
ease = (G/"tl_update_values_ease"/"tl_update_values_ease.gml").read_text()
check("scrub/undo target change invalidates", "copy_constraint_is_target_value(vid)" in ease)
vs = (G/"tl_value_set"/"tl_value_set.gml").read_text()
check("UI target pick invalidates", "copy_constraint_is_target_value(vid)" in vs)
ul = (G/"tl_update_list"/"tl_update_list.gml").read_text()
check("list rebuild invalidates", "copy_constraint_cache_dirty = true" in ul)
pr = (G/"project_reset"/"project_reset.gml").read_text()
check("project reset invalidates", "copy_constraint_cache_dirty = true" in pr)
su = (G/"app_startup_interface_views"/"app_startup_interface_views.gml").read_text()
check("startup inits cache+counters", "copy_constraint_cache_dirty = true" in su and "copy_perf_rebuilds = 0" in su)
tc = (G/"tl_event_create"/"tl_event_create.gml").read_text()
check("timeline inits cached targets", "copy_cached_targets = null" in tc)
check("brace balance", src.count("{") == src.count("}"))
print("ALL PASS" if not fails else f"{len(fails)} FAILURES")
raise SystemExit(1 if fails else 0)
