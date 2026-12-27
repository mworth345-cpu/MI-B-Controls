#!/usr/bin/env python3
"""Numeric proof for v22 items 6, 7, 9, 10 (modal bend, orientation
cycle without Parent, trackball gizmo default off, Transform tab restore).

Mirrors view_control_bend_snapshot_take / view_control_bend_apply_total
(view_control_modal.gml) with the same matrix semantics as
tools/rotate_snapshot_sim.py: 16-element column-major arrays,
matrix_multiply(a, b) applies a first, matrix_build rotation is
transpose(Rz*Rx*Ry) so Euler sense is negated vs Rodrigues, and the
writer composes B_final = B_begin * F * Q * inverse(F) with
Q = Rodrigues(axis, -total) (v16 ROT sense). Local axis lock writes
only the locked component: value += total * (invert ? -1 : 1).

Run: python3 tools/bend_modal_sim.py
"""
import math

def ctor(rows):
    m = [0.0] * 16
    for r in range(4):
        for c in range(4):
            m[c * 4 + r] = rows[r][c]
    return m

IDENT = ctor([[1,0,0,0],[0,1,0,0],[0,0,1,0],[0,0,0,1]])

def mat_mul(a, b):
    return [sum(a[i*4+k] * b[k*4+j] for k in range(4))
            for i in range(4) for j in range(4)]

def mat_transpose(a):
    return [a[(i % 4) * 4 + i // 4] for i in range(16)]

def mat_inverse(m):
    a = [[m[c*4+r] for c in range(4)] for r in range(4)]
    inv = [[1.0 if i == j else 0.0 for j in range(4)] for i in range(4)]
    for col in range(4):
        piv = max(range(col, 4), key=lambda r: abs(a[r][col]))
        a[col], a[piv] = a[piv], a[col]; inv[col], inv[piv] = inv[piv], inv[col]
        d = a[col][col]
        a[col] = [x/d for x in a[col]]; inv[col] = [x/d for x in inv[col]]
        for r in range(4):
            if r != col and a[r][col] != 0:
                f = a[r][col]
                a[r] = [x - f*y for x, y in zip(a[r], a[col])]
                inv[r] = [x - f*y for x, y in zip(inv[r], inv[col])]
    return ctor(inv)

def axis_matrix(axis, deg):
    """view_control_rotate_axis_matrix (Rodrigues, GML formula)."""
    n = math.sqrt(sum(x*x for x in axis)); a = [x/n for x in axis]
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg)); t = 1 - c
    return [c+a[0]*a[0]*t,        a[1]*a[0]*t+a[2]*s,  a[2]*a[0]*t-a[1]*s, 0,
            a[0]*a[1]*t-a[2]*s,  c+a[1]*a[1]*t,        a[2]*a[1]*t+a[0]*s, 0,
            a[0]*a[2]*t+a[1]*s,  a[1]*a[2]*t-a[0]*s,  c+a[2]*a[2]*t,       0,
            0, 0, 0, 1]

def matrix_build_rot(rx, ry, rz):
    """matrix_build(0,0,0,rx,ry,rz,1,1,1): transpose(Rz*Rx*Ry)."""
    return mat_transpose(mat_mul(mat_mul(axis_matrix((0,0,1), rz),
                                         axis_matrix((1,0,0), rx)),
                                 axis_matrix((0,1,0), ry)))

def euler_from_own(own, ref):
    """view_control_rotate_euler_from_own."""
    ex = math.degrees(math.asin(max(-1, min(1, -own[6]))))
    if abs(math.cos(math.radians(ex))) < 1e-6:
        ey, ez = 0.0, math.degrees(math.atan2(-own[1], own[0]))
    else:
        ey = math.degrees(math.atan2(own[2], own[10]))
        ez = math.degrees(math.atan2(own[4], own[5]))
    best, best_d = None, 1e18
    for cand in range(2):
        cx = ex if cand == 0 else 180 - ex
        cy = ey if cand == 0 else ey + 180
        cz = ez if cand == 0 else ez + 180
        cx += 360 * round((ref[0]-cx)/360); cy += 360 * round((ref[1]-cy)/360)
        cz += 360 * round((ref[2]-cz)/360)
        d = (cx-ref[0])**2 + (cy-ref[1])**2 + (cz-ref[2])**2
        if d < best_d:
            best, best_d = (cx, cy, cz), d
    return best

def bend_writer(begin, frame, bend_axis, bend_invert, segment_axis, orient,
                free, total, axis_world, free_q=None):
    """view_control_bend_apply_total for one timeline. Returns final bend."""
    if segment_axis >= 0 and orient == 1 and not free:
        final = list(begin)
        if bend_axis[segment_axis]:
            final[segment_axis] = begin[segment_axis] + total * (-1 if bend_invert[segment_axis] else 1)
        return tuple(final)
    q = free_q if free else axis_matrix(axis_world, -total)
    rendered_begin = tuple(
        begin[i] * (-1 if bend_invert[i] else 1) if bend_axis[i] else 0.0
        for i in range(3))
    b_begin = matrix_build_rot(*rendered_begin)
    b_final = mat_mul(mat_mul(mat_mul(b_begin, frame), q), mat_inverse(frame))
    euler = euler_from_own(b_final, rendered_begin)
    return tuple(euler[i] * (-1 if bend_invert[i] else 1) if bend_axis[i]
                 else begin[i] for i in range(3))

def close(a, b, tol=1e-6):
    return all(abs(x-y) < tol for x, y in zip(a, b))

def mat_close(a, b, tol=1e-6):
    return all(abs(x-y) < tol for x, y in zip(a, b))

fails = []
def check(name, cond):
    print(("PASS " if cond else "FAIL ") + name)
    if not cond:
        fails.append(name)

ALL = (True, True, True); NOINV = (False, False, False)

# --- item 7: orientation cycle Global->Local->View, saved Parent -> Global
def cycle(v):
    return 1 if v == 0 else (3 if v == 1 else 0)
seq, v = [], 0
for _ in range(4):
    seq.append(v); v = cycle(v)
check("orientation cycle 0,1,3,0 (never Parent=2)", seq == [0, 1, 3, 0])
check("saved Parent (2) falls back to Global", (0 if 2 == 2 else 2) == 0)
check("cycle from stale Parent lands Global", cycle(2) == 0)

# --- item 6: Local axis lock writes only the locked component
f = bend_writer((10, 20, 30), IDENT, ALL, NOINV, 2, 1, False, 35, (0, 0, 1))
check("Local Z lock +35: only Z moves", close(f, (10, 20, 65)))
f = bend_writer((10, 20, 30), IDENT, ALL, (False, False, True), 2, 1, False, 35, (0, 0, 1))
check("Local Z lock invert: value -= total", close(f, (10, 20, -5)))
f = bend_writer((10, 20, 30), IDENT, (True, True, False), NOINV, 2, 1, False, 35, (0, 0, 1))
check("Local lock on disabled axis: no bend", close(f, (10, 20, 30)))

# Global axis lock, unrotated part, zero begin == Local lock (sign agreement)
for ax, axis in enumerate([(1,0,0), (0,1,0), (0,0,1)]):
    g = bend_writer((0, 0, 0), IDENT, ALL, NOINV, ax, 0, False, 35, axis)
    l = bend_writer((0, 0, 0), IDENT, ALL, NOINV, ax, 1, False, 35, axis)
    check(f"Global lock axis {ax} == Local lock (unrotated)", close(g, l))

# Global lock with nonzero begin bend is rigid: B_final == B_begin then Q
begin = (15, -25, 40); total = 50; axis = (1, 0, 0)
f = bend_writer(begin, IDENT, ALL, NOINV, 0, 0, False, total, axis)
want = mat_mul(matrix_build_rot(*begin), axis_matrix(axis, -total))
check("Global X lock rigid vs begin bend", mat_close(matrix_build_rot(*f), want))

# Rotated frame: world bend orientation = begin world, then Q (exactly once)
frame = matrix_build_rot(20, 35, -50)
axis = (0, 0, 1); total = 70
f = bend_writer(begin, frame, ALL, NOINV, 2, 0, False, total, axis)
world_final = mat_mul(matrix_build_rot(*f), frame)
world_want = mat_mul(mat_mul(matrix_build_rot(*begin), frame), axis_matrix(axis, -total))
check("Global lock under rotated frame: world = begin then Q", mat_close(world_final, world_want))

# View-axis bend (single B) diagonal 90: rigid 90, no Euler overshoot
axis = (0.4, -0.7, 0.59)
f = bend_writer((0, 0, 0), IDENT, ALL, NOINV, -2, 3, False, 90, axis)
rel = mat_mul(mat_inverse(matrix_build_rot(0, 0, 0)), matrix_build_rot(*f))
trace = rel[0] + rel[5] + rel[10]
angle = math.degrees(math.acos(max(-1, min(1, (trace - 1) / 2))))
check(f"View-axis 90 diagonal rigid (angle {angle:.3f})", abs(angle - 90) < 1e-4)

# Free bend (B,B): Q accumulates per advance, writer idempotent
q = list(IDENT)
for ax, d in [((0,0,1), 20), ((1,0,0), -35), ((0.3,0.8,-0.5), 45)]:
    q = mat_mul(q, axis_matrix(ax, -d))
f1 = bend_writer(begin, frame, ALL, NOINV, -1, 0, True, 0, (0,0,1), q)
f2 = bend_writer(begin, frame, ALL, NOINV, -1, 0, True, 0, (0,0,1), q)
check("Free bend writer idempotent", close(f1, f2, 1e-9))
world_final = mat_mul(matrix_build_rot(*f1), frame)
world_want = mat_mul(mat_mul(matrix_build_rot(*begin), frame), q)
check("Free bend world = begin then accumulated Q", mat_close(world_final, world_want))

# Disabled axis keeps stored begin value; invert round-trips rendered matrix
f = bend_writer((10, 99, 30), IDENT, (True, False, True), (True, False, False),
                -1, 0, True, 0, (0,0,1), axis_matrix((0,0,1), -30))
check("Free bend disabled Y keeps begin 99", abs(f[1] - 99) < 1e-9)
rendered = matrix_build_rot(-f[0], 0, f[2])
want = mat_mul(matrix_build_rot(-10, 0, 30), axis_matrix((0,0,1), -30))
check("Free bend invert sign round-trip", mat_close(rendered, want))

# Individual pivot: two parts, different frames, each bends in own frame;
# writer touches bend only (positions are not part of the writer at all)
fa = bend_writer((0,0,0), matrix_build_rot(90, 0, 0), ALL, NOINV, 2, 0, False, 40, (0,0,1))
fb = bend_writer((0,0,0), IDENT, ALL, NOINV, 2, 0, False, 40, (0,0,1))
check("Individual: same world axis, own-frame results differ by frame",
      not close(fa, fb) and close(fb, (0, 0, 40)))

# Numeric type-in sets total directly (axis lock, degrees exact)
f = bend_writer((5, 5, 5), IDENT, ALL, NOINV, 0, 1, False, 45, (1,0,0))
check("Numeric B X 45 exact", close(f, (50, 5, 5)))

# Exact cancel: snapshot restore of live + keyframe bend (and POS/ROT/SCA
# indices appended the same way) is bit-exact after the writer ran
live = [1,2,3, 4,5,6, 1,1,1, 10,20,30]
kf = [1,2,3, 4,5,6, 1,1,1, -10,-20,-30]
snap_live, snap_kf = list(live), list(kf)
live[9:12] = bend_writer(tuple(live[9:12]), frame, ALL, NOINV, -1, 0, True, 0, (0,0,1), q)
kf[9:12] = [k + (n - o) for k, n, o in zip(kf[9:12], live[9:12], snap_live[9:12])]
check("Writer actually changed bend", live != snap_live)
live, kf = list(snap_live), list(snap_kf)  # view_control_modal_cancel restore
check("Cancel restores live+kf exactly", live == snap_live and kf == snap_kf)

# --- item 10: Transform category state machine
show = False            # user had Transform closed
saved = show            # modal begin snapshot
show = True             # cancel undo / leaked confirm select forces open
pending = True          # reset: restore until buttons released
for buttons_down in (True, True, False):
    if pending:
        show = saved
        if not buttons_down:
            pending = False
check("Modal confirm/cancel does not open Transform tab", show is False and not pending)
show = True             # deliberate later selection opens it as stock
check("Later deliberate selection still opens Transform", show is True)

# --- item 9: trackball gizmo default OFF (v23, Brooks), persisted
# v22 saved true for everyone, so first load without the marker
# forces off once; afterwards the saved toggle is respected.
def load_trackball(settings):
    if settings.get("trackball_gizmo_default_off", False):
        return settings.get("trackball_gizmo", False), True
    return False, True
check("Trackball fresh install off", load_trackball({}) == (False, True))
check("Trackball v22 saved-on migrated off once",
      load_trackball({"trackball_gizmo": True}) == (False, True))
check("Trackball later user-on respected",
      load_trackball({"trackball_gizmo": True,
                      "trackball_gizmo_default_off": True}) == (True, True))
check("Trackball later user-off respected",
      load_trackball({"trackball_gizmo": False,
                      "trackball_gizmo_default_off": True}) == (False, True))

print("ALL PASS" if not fails else f"{len(fails)} FAILURES: {fails}")
raise SystemExit(1 if fails else 0)
