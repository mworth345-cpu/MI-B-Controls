#!/usr/bin/env python3
"""Numeric proof for the v9 median/active rotation writer.

Mirrors view_control_rotate_snapshot_take / view_control_rotate_apply_total
in GmProject/scripts/view_control_modal/view_control_modal.gml:

  ROT = begin_rot + comp * total * factor   (factor 2 only if chaotic+ pivot)
  POS = begin_pos + orbit(begin_world, pivot, axis, total) offset

set absolutely on live values and keyframes from the begin-snapshot.
The writer never adds to the previous frame, so repeat calls with the
same total are idempotent. Run: python3 tools/rotate_snapshot_sim.py
"""
import math

def vadd(a, b): return tuple(x + y for x, y in zip(a, b))
def vsub(a, b): return tuple(x - y for x, y in zip(a, b))
def vmul(a, s): return tuple(x * s for x in a)
def vlen(a): return math.sqrt(sum(x * x for x in a))
def vnorm(a):
    n = vlen(a); return tuple(x / n for x in a)
def vdot(a, b): return sum(x * y for x, y in zip(a, b))
def vcross(a, b):
    return (a[1]*b[2]-a[2]*b[1], a[2]*b[0]-a[0]*b[2], a[0]*b[1]-a[1]*b[0])
def rot_axis(v, axis, deg):
    axis = vnorm(axis); t = math.radians(deg)
    return vadd(vadd(vmul(axis, vdot(v, axis) * (1 - math.cos(t))),
                     vmul(v, math.cos(t))),
                vmul(vcross(axis, v), math.sin(t)))
def mat_vec(m, v): return tuple(vdot(row, v) for row in m)
def mat_mul(a, b):
    return tuple(tuple(sum(a[i][k] * b[k][j] for k in range(3))
                       for j in range(3)) for i in range(3))
def mat_t(m): return tuple(tuple(m[j][i] for j in range(3)) for i in range(3))
def euler_mat(rot):
    # Rz * Rx * Ry, matching Matrix::Rotation(pitch, roll, yaw) order
    x, y, z = (math.radians(a) for a in rot)
    rx = ((1,0,0),(0,math.cos(x),-math.sin(x)),(0,math.sin(x),math.cos(x)))
    ry = ((math.cos(y),0,math.sin(y)),(0,1,0),(-math.sin(y),0,math.cos(y)))
    rz = ((math.cos(z),-math.sin(z),0),(math.sin(z),math.cos(z),0),(0,0,1))
    return mat_mul(rz, mat_mul(rx, ry))
IDENT = ((1,0,0),(0,1,0),(0,0,1))

class TL:
    def __init__(self, name, pos, rot, parent=None, parent_rot=IDENT,
                 inherit_sca=(1,1,1), selected=True, hidden=False):
        self.name, self.pos, self.rot = name, pos, rot
        self.kf_pos, self.kf_rot = pos, rot          # keyframe at marker
        self.parent, self.parent_rot = parent, parent_rot
        self.inherit_sca, self.selected, self.hidden = inherit_sca, selected, hidden
    @property
    def parent_is_selected(self):
        p = self.parent
        while p is not None:
            if p.selected: return True
            p = p.parent
        return False
    @property
    def world(self):
        # roots in these tests sit under a parent at the origin
        return mat_vec(self.parent_rot, self.pos)

class Gesture:
    """One rotate segment: snapshot + absolute writer + history slots."""
    def __init__(self, tls, pivot_mode, axis_world, orient_axis=-2,
                 orientation=0, chaotic=False, free=False, history=None):
        roots = [t for t in tls if t.selected and not t.parent_is_selected]
        visible = [t for t in roots if not t.hidden]
        self.has_pivot = pivot_mode in (1, 2) and len(visible) >= 2
        if self.has_pivot and pivot_mode == 1:
            self.pivot = vmul(tuple(sum(t.world[i] for t in visible)
                                    for i in range(3)), 1.0 / len(visible))
        elif self.has_pivot:
            self.pivot = visible[0].world  # active element = tl_edit
        else:
            self.pivot = visible[0].world if visible else (0, 0, 0)
        self.axis = vnorm(axis_world)
        self.factor = 2 if (chaotic and self.has_pivot) else 1
        self.free = free
        self.history = history if history is not None else {"old": {}, "new": {}}
        self.kf_begin = {}   # captured on first write, like the GML
        self.items = []
        for t in roots:
            axis = self.axis
            if orient_axis >= 0 and not self.has_pivot and orientation in (1, 2):
                # Individual Local/Parent: each root around its own axis
                unit = tuple(1.0 if i == orient_axis else 0.0 for i in range(3))
                if orientation == 1:
                    axis = mat_vec(mat_mul(t.parent_rot, euler_mat(t.rot)), unit)
                else:
                    axis = mat_vec(t.parent_rot, unit)
            r_begin = mat_mul(t.parent_rot, euler_mat(t.rot))
            comp = vnorm(mat_vec(mat_t(r_begin), axis))
            self.items.append(dict(tl=t, begin_pos=t.pos, begin_rot=t.rot,
                                   begin_world=t.world, comp=comp,
                                   acc=(0,0,0), orbit=self.has_pivot and not t.hidden,
                                   orbit_world=t.world))
    def free_advance(self, axis, delta):
        for it in self.items:
            t = it["tl"]
            r_begin = mat_mul(t.parent_rot, euler_mat(it["begin_rot"]))
            comp = vnorm(mat_vec(mat_t(r_begin), vnorm(axis)))
            it["acc"] = vadd(it["acc"], vmul(comp, delta))
            if it["orbit"]:
                it["orbit_world"] = vadd(self.pivot, rot_axis(
                    vsub(it["orbit_world"], self.pivot), axis, delta))
    def apply_total(self, total):
        """The one writer. Idempotent for a given total."""
        if not self.kf_begin:
            for it in self.items:
                t = it["tl"]
                self.kf_begin[t.name] = (t.kf_pos, t.kf_rot)
                if t.name not in self.history["old"]:
                    self.history["old"][t.name] = (t.kf_pos, t.kf_rot)
        for it in self.items:
            t = it["tl"]
            rot_delta = vmul(it["acc"] if self.free else vmul(it["comp"], total),
                             self.factor)
            final_rot = vadd(it["begin_rot"], rot_delta)
            final_pos = it["begin_pos"]
            if it["orbit"]:
                new_world = it["orbit_world"] if self.free else vadd(
                    self.pivot, rot_axis(vsub(it["begin_world"], self.pivot),
                                         self.axis, total))
                delta_parent = mat_vec(mat_t(t.parent_rot),
                                       vsub(new_world, it["begin_world"]))
                final_pos = vadd(it["begin_pos"], tuple(
                    delta_parent[i] / max(0.0001, it["tl"].inherit_sca[i])
                    for i in range(3)))
            t.pos, t.rot = final_pos, final_rot
            kf_pos0, kf_rot0 = self.kf_begin[t.name]
            t.kf_pos = vadd(kf_pos0, vsub(final_pos, it["begin_pos"]))
            t.kf_rot = vadd(kf_rot0, rot_delta)
            self.history["new"][t.name] = (t.kf_pos, t.kf_rot)

def close(a, b, eps=1e-9):
    return all(abs(x - y) < eps for x, y in zip(a, b))
def check(name, cond):
    print(("PASS " if cond else "FAIL ") + name)
    assert cond, name

# 1. Median, Global Z, 90 deg in steps, writer repeated: exactly once.
a = TL("a", (-10,0,0), (0,0,10)); b = TL("b", (10,0,0), (0,0,-20))
child = TL("child", (1,2,3), (5,5,5), parent=a)  # selected descendant
g = Gesture([a,b,child], 1, (0,0,1), orient_axis=2, orientation=0)
for step in range(1, 10):
    for _ in range(5):            # extra draws / second view / scrub rebuild
        g.apply_total(step * 10)
check("median Z90 ROT +90 exactly once", close(a.rot,(0,0,100)) and close(b.rot,(0,0,70)))
check("median Z90 POS orbits 90", close(a.pos,(0,-10,0),1e-9) and close(b.pos,(0,10,0),1e-9))
check("median keyframes == live", close(a.kf_rot,a.rot) and close(a.kf_pos,a.pos)
      and close(b.kf_rot,b.rot) and close(b.kf_pos,b.pos))
check("descendant own POS/ROT untouched (inherits only)",
      child.pos == (1,2,3) and child.rot == (5,5,5)
      and child.kf_pos == (1,2,3) and child.kf_rot == (5,5,5))
g.apply_total(0)
check("total back to 0 restores begin exactly",
      close(a.rot,(0,0,10)) and close(a.pos,(-10,0,0)) and close(b.rot,(0,0,-20)))
g.apply_total(90); g.apply_total(90)
check("re-apply 90 after 0 still exactly +90", close(a.rot,(0,0,100)))

# 2. Active pivot: active origin fixed, other orbits, both ROT +90.
a = TL("a", (-10,0,0), (0,0,0)); b = TL("b", (10,0,0), (0,0,0))
g = Gesture([a,b], 2, (0,0,1), orient_axis=2)
g.apply_total(90)
check("active Z90", close(a.pos,(-10,0,0)) and close(b.pos,(-10,20,0),1e-9)
      and close(a.rot,(0,0,90)) and close(b.rot,(0,0,90)))

# 3. Individual origins: Local X, Global Z, Parent under rotated parent.
a = TL("a", (-10,0,0), (10,0,0)); b = TL("b", (10,5,0), (-30,0,0))
g = Gesture([a,b], 0, (1,0,0), orient_axis=0, orientation=1); g.apply_total(90)
check("individual Local X90 ROT_X+90, POS fixed",
      close(a.rot,(100,0,0)) and close(b.rot,(60,0,0)) and a.pos==(-10,0,0))
a = TL("a", (0,0,0), (0,0,45), parent_rot=euler_mat((0,0,30)))
b = TL("b", (8,0,0), (0,0,0), parent_rot=euler_mat((0,0,30)))
g = Gesture([a,b], 0, (0,0,1), orient_axis=2, orientation=2); g.apply_total(90)
check("individual Parent Z90 under Rz30 parent",
      close(a.rot,(0,0,135)) and close(b.rot,(0,0,90)))

# 4. Median Global X and View axis.
a = TL("a", (0,-10,0), (0,0,0)); b = TL("b", (0,10,0), (0,0,0))
g = Gesture([a,b], 1, (1,0,0), orient_axis=0); g.apply_total(90)
check("median X90 orbit+ROT", close(a.pos,(0,0,-10),1e-9) and close(a.rot,(90,0,0)))
a = TL("a", (-10,0,0), (0,0,0)); b = TL("b", (10,0,0), (0,0,0))
g = Gesture([a,b], 1, (1,1,0), orient_axis=-2)  # view-ish diagonal axis
g.apply_total(90); once = (a.pos, a.rot, b.pos, b.rot); g.apply_total(90)
check("median diagonal axis: |ROT delta|=90, orbit radius kept, idempotent",
      abs(vlen(vsub(a.rot,(0,0,0))) - 90) < 1e-9
      and abs(vlen(a.pos) - 10) < 1e-9 and (a.pos,a.rot,b.pos,b.rot) == once)

# 5. Chaotic ON: median own ROT doubles, orbit once. Individual: no effect.
a = TL("a", (-10,0,0), (0,0,10)); b = TL("b", (10,0,0), (0,0,0))
g = Gesture([a,b], 1, (0,0,1), orient_axis=2, chaotic=True); g.apply_total(90)
check("chaotic median Z90: ROT +180, POS orbits 90",
      close(a.rot,(0,0,190)) and close(b.rot,(0,0,180)) and close(a.pos,(0,-10,0),1e-9))
a = TL("a", (-10,0,0), (0,0,0)); b = TL("b", (10,0,0), (0,0,0))
g = Gesture([a,b], 0, (0,0,1), orient_axis=2, chaotic=True); g.apply_total(90)
check("chaotic individual: still +90 (no pivot)", close(a.rot,(0,0,90)))

# 6. Scrub / undo / redo from history old/new.
a = TL("a", (-10,0,0), (0,0,10)); b = TL("b", (10,0,0), (0,0,0))
g = Gesture([a,b], 1, (0,0,1), orient_axis=2)
for total in (15, 40, 90): g.apply_total(total)
check("history old=begin, new=final",
      g.history["old"]["a"] == ((-10,0,0),(0,0,10))
      and close(g.history["new"]["a"][1], (0,0,100)))
for t in (a,b): t.kf_pos, t.kf_rot = g.history["old"][t.name]; t.pos, t.rot = t.kf_pos, t.kf_rot
check("undo restores begin", a.rot == (0,0,10) and a.pos == (-10,0,0))
for t in (a,b): t.kf_pos, t.kf_rot = g.history["new"][t.name]; t.pos, t.rot = t.kf_pos, t.kf_rot
check("redo/scrub restores final from keyframes", close(a.rot,(0,0,100)) and close(a.pos,(0,-10,0),1e-9))

# 7. Axis switch folds: Z45 segment, then X45 segment, one history old.
a = TL("a", (-10,0,0), (0,0,0)); b = TL("b", (10,0,0), (0,0,0))
hist = {"old": {}, "new": {}}
g = Gesture([a,b], 1, (0,0,1), orient_axis=2, history=hist); g.apply_total(45)
g2 = Gesture([a,b], 1, (1,0,0), orient_axis=0, history=hist); g2.apply_total(45)
# global X expressed in the folded Rz45 Euler frame is (cos45,-sin45,0)
check("axis switch Z45+X45 exact, kf==live, undo old is original begin",
      close(a.rot,(45*math.cos(math.radians(45)),-45*math.sin(math.radians(45)),45))
      and close(a.kf_rot,a.rot) and close(a.kf_pos,a.pos)
      and hist["old"]["a"] == ((-10,0,0),(0,0,0)))

# 8. Non-monotonic gizmo total + wrap-guarded deltas + free trackball.
a = TL("a", (-10,0,0), (0,0,0)); b = TL("b", (10,0,0), (0,0,0))
g = Gesture([a,b], 1, (0,0,1), orient_axis=2)
for total in (30, 10, 55, 20, 90): g.apply_total(total)
check("non-monotonic total ends at begin+90, path does not accumulate",
      close(a.rot,(0,0,90)) and close(a.pos,(0,-10,0),1e-9))
total, wrap = 0, (0,0)
for delta, w in [(10,(0,0)), (170,(1,0)), (10,(1,0)), (60,(1,0))]:
    if w != wrap: delta = 0     # mouse-wrap frame re-baselined (GML guard)
    wrap = w; total += delta
check("wrap frame delta dropped", total == 80)
a = TL("a", (-10,0,0), (0,0,0)); b = TL("b", (10,0,0), (0,0,0))
g = Gesture([a,b], 1, (0,0,1), orient_axis=-1, free=True)
g.free_advance((0,0,1), 90); g.apply_total(0); once = (a.pos, a.rot); g.apply_total(0)
check("free trackball Z90 + writer idempotent",
      close(a.rot,(0,0,90)) and close(a.pos,(0,-10,0),1e-9) and (a.pos,a.rot) == once)

# 9. Large total: 720 = begin+720 ROT, orbit back to start (no runaway).
a = TL("a", (-10,0,0), (0,0,5)); b = TL("b", (10,0,0), (0,0,0))
g = Gesture([a,b], 1, (0,0,1), orient_axis=2)
for total in range(0, 721, 15): g.apply_total(total)
check("720 total exact", close(a.rot,(0,0,725)) and close(a.pos,(-10,0,0),1e-9))

print("ALL PASS")
