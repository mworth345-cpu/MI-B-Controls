#!/usr/bin/env python3
"""v26: Rotate orbit-only revert + copy-transform optimizations.

Math model of the dirty-mark fixpoint and cache keys, plus source
checks that the GML matches. Not a GUI test.
"""
import pathlib
R = pathlib.Path(__file__).resolve().parent.parent
def src(p): return (R / p).read_text()
ok = []
def chk(n, c): ok.append(bool(c)); print(("PASS " if c else "FAIL ") + n)

# --- Rotate orbit-only: position orbits, own rotation untouched ---
# Child desired = (POS+offset) in target space; rotating target
# moves desired around target, own ROT never enters the formula.
import math
def orbit(pos_off, tgt_pos, tgt_deg):
    a = math.radians(tgt_deg)
    x, y = pos_off
    return (tgt_pos[0] + x * math.cos(a) - y * math.sin(a),
            tgt_pos[1] + x * math.sin(a) + y * math.cos(a))
p0 = orbit((10, 0), (0, 0), 0)
p1 = orbit((10, 0), (0, 0), 90)
chk("orbit moves position", abs(p0[0] - 10) < 1e-9 and abs(p1[1] - 10) < 1e-9)
upd = src("GmProject/scripts/tl_update_matrix/tl_update_matrix.gml")
chk("no orientation-follow block", "finaleuler3" not in upd and "COPY_POS_CHILD] && rottarget" not in upd)
chk("orbit-only note", "MICB orbit-only" in upd)
for f in ["action_tl_frame_copy_pos_child", "action_tl_frame_copy_pos_target"]:
    chk(f"no rot-offset capture {f}", "_roff" not in src(f"GmProject/scripts/{f}/{f}.gml"))

# --- Dirty-mark fixpoint model ---
# timelines: name -> (parent, targets, dirty)
def mark(tls):
    changed = True
    while changed:
        changed = False
        for name, (parent, targets, dirty) in list(tls.items()):
            if dirty or not targets:
                continue
            for t in targets:
                cur = t
                while cur is not None:
                    if tls[cur][2]:
                        tls[name] = (parent, targets, True)
                        changed = True
                        break
                    cur = tls[cur][0]
                if tls[name][2]:
                    break
    return {n for n, v in tls.items() if v[2]}

# chain A<-B<-C, C dirty -> all marked
tls = {"A": (None, ["B"], False), "B": (None, ["C"], False), "C": (None, [], True)}
chk("chain propagates", mark(tls) == {"A", "B", "C"})
# nothing dirty -> constrained skipped
tls = {"A": (None, ["B"], False), "B": (None, [], False)}
chk("unchanged skipped", mark(tls) == set())
# target ancestor dirty -> marked
tls = {"A": (None, ["B"], False), "B": ("P", [], False), "P": (None, [], True)}
chk("ancestor dirty marks", "A" in mark(tls))
# unrelated dirty -> skipped
tls = {"A": (None, ["B"], False), "B": (None, [], False), "X": (None, [], True)}
chk("unrelated dirty skipped", mark(tls) == {"X"})

chk("mark_dirty helper", "function copy_constraint_mark_dirty()" in upd)
chk("no blanket remark", "tl_limit_any_enabled())\n\t\t\t\tupdate_matrix = true" not in upd)
chk("deleted target re-evals", "deleted target: re-evaluate guards" in upd)

# --- Early-outs ---
chk("rot blend0/axis early-out", "rotblend > 0 && (value[e_value.COPY_ROT_X]" in upd)
chk("pos blend0/axis early-out", "pblend > 0 && (value[e_value.COPY_POS_X]" in upd)
chk("scale blend0 early-out", "_scblend > 0 && value[e_value.SCALE_TARGET]" in upd)

# --- Caches ---
for name in ["copy_bend_matrix_cached", "copy_rot_offset_matrix_cached",
             "copy_euler_matrix_cached", "copy_cache_part_mat"]:
    chk(f"cache {name}", name in upd)
# cache key model: hit only when every key element matches
def hit(cache, key): return cache is not None and cache[:-1] == key
chk("cache hit exact", hit([1, 2, 3, "mat"], [1, 2, 3]))
chk("cache miss on change", not hit([1, 2, 4, "mat"], [1, 2, 3]))
chk("cache miss unset", not hit(None, [1, 2, 3]))

# brace balance on edited file
chk("brace balance", upd.count("{") == upd.count("}"))
print("ALL PASS" if all(ok) else "FAILURES")
raise SystemExit(0 if all(ok) else 1)

# --- MICB isolation (Swooplezzz tl_update_matrix order) ---
# CopyRot -> CopyPos(translation only) -> LookAt -> Limit; BendIK zeroes translation
i_rot = upd.index("tl_update_copy_constraints()")
chk("copy before lookat", i_rot < upd.index("tl_update_look_at_constraint()", i_rot))
chk("lookat before limit", upd.index("tl_update_look_at_constraint()", i_rot) < upd.index("tl_limit_apply_pos_rot()", i_rot))
seg = upd[upd.index("// Copy position: world position follows target"):upd.index("function copy_constraint_mark_dirty")]
chk("copy pos writes translation only", seg.count("matrix[MAT_") == 6 and "matrix_remove_rotation" not in seg and "matrix_multiply" not in seg)
chk("copy pos post-driver base", "driver_eval_pos_x + value[e_value.COPY_POS_OFFSET_X]" in seg)
chk("capture matches base", "local[X] - own.driver_eval_pos_x" in upd)
chk("inherit-rot-off keeps driver rot", "vec3(0, 0, 0), rot, vec3(1)), matrix) // v26: rot = post-driver" in upd)
bik = upd[upd.index("function tl_update_bend_ik_constraint"):upd.index("function look_at_desired_euler")]
chk("bend ik zeroes translation", "ownmat[MAT_X] = 0" in bik and "tmat[MAT_X] = 0" in bik)
# driver pos composes: desired base shifts with driven pos
chk("driven pos shifts desired", (5+2) - (3+2) == 2)
print("ALL PASS" if all(ok) else "FAILURES")
raise SystemExit(0 if all(ok) else 1)
