#!/usr/bin/env python3
"""Numeric proof for median/active rotation (v10 orbit-sign fix).

Mirrors the ACTUAL GML/C++ semantics, not idealized math:

- Matrices are 16-element column-major arrays (m[c*4+r]).
  matrix_multiply(a, b) is C++ Matrix::operator*, which as transforms
  is b after a (apply a first). vec3_mul_matrix(v, m) = M*v (direction,
  translation ignored). point3D_mul_matrix(p, m) = M*[p,1].
- matrix_build (CppProject/Gml/RenderFunc.cpp) TRANSPOSES its rotation:
  rotation-only is Matrix::Rotation(rx,ry,rz).GetTransposed(), where
  Rotation(pitch,roll,yaw) = Rz(yaw)*Rx(pitch)*Ry(roll) (operator*).
  Consequence: ROT_Z +90 spins an object -90 deg about +Z (x -> -y),
  ROT_X +90 is -90 about +X, ROT_Y +90 is -90 about +Y. The Euler
  sense is NEGATED vs Rodrigues vec3_rotate_axis_angle(+angle).
  v9 orbited origins with +total, i.e. opposite to the own spin:
  median/active looked like orbit+spin both wrong (2x relative error).
  v10 orbits with -total. This sim asserts the old sign fails and the
  new sign makes final orientation == orbit rotation after begin
  orientation, and final world_pos == orbited begin world_pos.
- Snapshot/writer mirror view_control_rotate_snapshot_take /
  view_control_rotate_apply_total (view_control_modal.gml):
    comp  = normalize(axis_world * inverse(multiply(own, pmat)))
    ROT   = begin_rot + comp * total * factor   (axis-locked only)
    v16 view/free (orient_axis<0): rigid matrix writer. Euler comp
    addition is NOT a rotation about a diagonal axis (90deg view
    rotation -> 99.3deg orientation, wrong axis = orbit + extra
    individual spin, Brooks all versions). Final world orientation
    = begin orientation then Q=Rodrigues(axis,-total*factor); own
    Euler decomposed from own_begin*pmat*Q*inverse(pmat). Free
    accumulates Q as a matrix per advance.
    POS   = begin_pos + (inverse(pmat) * orbit_delta_world)/inherit_sca
  POS is parent-space; world_pos is the translation of
  multiply(matrix_local, matrix_parent) as in tl_update_matrix.
  Keyframes/history: kf = kf_begin + same delta, old captured first write.

Run: python3 tools/rotate_snapshot_sim.py
"""
import math

# --- vectors ---
def vadd(a, b): return tuple(x + y for x, y in zip(a, b))
def vsub(a, b): return tuple(x - y for x, y in zip(a, b))
def vmul(a, s): return tuple(x * s for x in a)
def vlen(a): return math.sqrt(sum(x * x for x in a))
def vnorm(a):
    n = vlen(a); return tuple(x / n for x in a)
def vdot(a, b): return sum(x * y for x, y in zip(a, b))
def vcross(a, b):
    return (a[1]*b[2]-a[2]*b[1], a[2]*b[0]-a[0]*b[2], a[0]*b[1]-a[1]*b[0])
def rodrigues(v, axis, deg):
    """vec3_rotate_axis_angle: d + r*cos + cross(axis,r)*sin."""
    axis = vnorm(axis); t = math.radians(deg)
    d = vmul(axis, vdot(v, axis)); r = vsub(v, d)
    return vadd(d, vadd(vmul(r, math.cos(t)), vmul(vcross(axis, r), math.sin(t))))

# --- 16-array matrices, C++ semantics ---
def ctor(rows):
    m = [0.0]*16
    for r in range(4):
        for c in range(4):
            m[c*4+r] = rows[r][c]
    return m
IDENT = ctor([[1,0,0,0],[0,1,0,0],[0,0,1,0],[0,0,0,1]])
def mat_mul(a, b):
    """Matrix::operator*: p.m[i*4+j] = sum_k a.m[i*4+k]*b.m[k*4+j].
    As transforms this is b after a."""
    return [sum(a[i*4+k]*b[k*4+j] for k in range(4))
            for i in range(4) for j in range(4)]
def mat_transpose(a):
    return [a[(i % 4)*4 + i//4] for i in range(16)]
def vec_mul_matrix(v, m):
    return (m[0]*v[0]+m[4]*v[1]+m[8]*v[2],
            m[1]*v[0]+m[5]*v[1]+m[9]*v[2],
            m[2]*v[0]+m[6]*v[1]+m[10]*v[2])
def point_mul_matrix(p, m):
    return (m[0]*p[0]+m[4]*p[1]+m[8]*p[2]+m[12],
            m[1]*p[0]+m[5]*p[1]+m[9]*p[2]+m[13],
            m[2]*p[0]+m[6]*p[1]+m[10]*p[2]+m[14])
def mat_inverse(m):
    # Standard inverse (GML matrix_inverse adjugate formula, equivalent)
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
def matrix_remove_scale(m):
    m = list(m)
    for c in range(3):
        s = math.sqrt(m[c*4]**2 + m[c*4+1]**2 + m[c*4+2]**2)
        if s > 0:
            for r in range(3):
                m[c*4+r] /= s
    return m
def _rotation_axis(axis, deg):
    s, c = math.sin(math.radians(deg)), math.cos(math.radians(deg))
    x, y, z = axis
    return ctor([[x*x+(1-x*x)*c, x*y*(1-c)-z*s, x*z*(1-c)+y*s, 0],
                 [x*y*(1-c)+z*s, y*y+(1-y*y)*c, y*z*(1-c)-x*s, 0],
                 [x*z*(1-c)-y*s, y*z*(1-c)+x*s, z*z+(1-z*z)*c, 0],
                 [0, 0, 0, 1]])
def _rotation_euler(rx, ry, rz):
    # Matrix::Rotation(pitch, roll, yaw) = Rz(yaw)*Rx(pitch)*Ry(roll)
    return mat_mul(mat_mul(_rotation_axis((0,0,1), rz),
                           _rotation_axis((1,0,0), rx)),
                   _rotation_axis((0,1,0), ry))
def matrix_build(pos, rot, sca):
    """RenderFunc.cpp matrix_build, all branches."""
    if pos == (0,0,0) and rot == (0,0,0) and sca == (1,1,1):
        return list(IDENT)
    if rot == (0,0,0) and sca == (1,1,1):
        return ctor([[1,0,0,pos[0]],[0,1,0,pos[1]],[0,0,1,pos[2]],[0,0,0,1]])
    if pos == (0,0,0) and rot == (0,0,0):
        return ctor([[sca[0],0,0,0],[0,sca[1],0,0],[0,0,sca[2],0],[0,0,0,1]])
    if pos == (0,0,0) and sca == (1,1,1):
        return mat_transpose(_rotation_euler(*rot))
    scale = ctor([[sca[0],0,0,0],[0,sca[1],0,0],[0,0,sca[2],0],[0,0,0,1]])
    trans = ctor([[1,0,0,pos[0]],[0,1,0,pos[1]],[0,0,1,pos[2]],[0,0,0,1]])
    return mat_mul(mat_transpose(mat_mul(scale, _rotation_euler(*rot))), trans)

def close(a, b, eps=1e-9):
    return all(abs(x - y) < eps for x, y in zip(a, b))
def check(name, cond):
    print(("PASS " if cond else "FAIL ") + name)
    assert cond, name

# --- root cause: Euler sense is negated vs Rodrigues ---
mz = matrix_build((0,0,0), (0,0,90), (1,1,1))
mx = matrix_build((0,0,0), (90,0,0), (1,1,1))
my = matrix_build((0,0,0), (0,90,0), (1,1,1))
check("ROT_Z+90: x->-y (=-90 about Z), ROT_X+90: y->-z, ROT_Y+90: z->-x",
      close(vec_mul_matrix((1,0,0), mz), (0,-1,0))
      and close(vec_mul_matrix((0,1,0), mx), (0,0,-1))
      and close(vec_mul_matrix((0,0,1), my), (-1,0,0)))
check("Rodrigues +90 about Z is opposite: x->+y (v9 orbit counter-rotated)",
      close(rodrigues((1,0,0), (0,0,1), 90), (0,1,0))
      and close(rodrigues((1,0,0), (0,0,1), -90), (0,-1,0)))

class TL:
    def __init__(self, name, pos, rot, parent_mat=None, inherit_sca=(1,1,1),
                 selected=True, parent_is_selected=False, hidden=False):
        self.name, self.pos, self.rot = name, pos, rot
        self.kf_pos, self.kf_rot = pos, rot
        self.parent_mat = parent_mat if parent_mat is not None else list(IDENT)
        self.inherit_sca = inherit_sca
        self.selected, self.parent_is_selected, self.hidden = \
            selected, parent_is_selected, hidden
    @property
    def matrix(self):
        # tl_update_matrix: matrix = multiply(matrix_local, matrix_parent)
        return mat_mul(matrix_build(self.pos, self.rot, (1,1,1)), self.parent_mat)
    @property
    def world(self):
        m = self.matrix
        return (m[12], m[13], m[14])
    @property
    def orientation(self):
        m = matrix_remove_scale(self.matrix)
        m[12] = m[13] = m[14] = 0.0  # rotation part only
        return m

class Gesture:
    """view_control_pivot_snapshot_take + rotate_snapshot_take + apply_total."""
    def __init__(self, tls, pivot_mode, axis_world, orient_axis=-2,
                 orientation=0, chaotic=False, free=False, history=None,
                 orbit_sign=-1):
        roots = [t for t in tls if t.selected and not t.parent_is_selected]
        visible = [t for t in roots if not t.hidden]
        self.has_pivot = pivot_mode in (1, 2) and len(visible) >= 2
        if self.has_pivot and pivot_mode == 1:
            self.pivot = vmul(tuple(sum(t.world[i] for t in visible)
                                    for i in range(3)), 1.0/len(visible))
        elif visible:
            self.pivot = visible[0].world  # active element / single
        else:
            self.pivot = (0, 0, 0)
        self.axis = vnorm(axis_world)
        self.factor = 2 if (chaotic and self.has_pivot) else 1
        self.free, self.orbit_sign = free, orbit_sign
        self.matrix_mode = orient_axis < 0  # v16 view/free
        self.history = history if history is not None else {"old": {}, "new": {}}
        self.kf_begin = {}
        self.items = []
        for t in roots:
            axis = self.axis
            pmat = matrix_remove_scale(t.parent_mat)
            if orient_axis >= 0 and not self.has_pivot and orientation in (1, 2):
                unit = tuple(1.0 if i == orient_axis else 0.0 for i in range(3))
                if orientation == 1:   # Local: own then parent
                    own0 = matrix_build((0,0,0), t.rot, (1,1,1))
                    axis = vnorm(vec_mul_matrix(vec_mul_matrix(unit, own0), pmat))
                else:                  # Parent
                    axis = vnorm(vec_mul_matrix(unit, pmat))
            own = matrix_build((0,0,0), t.rot, (1,1,1))
            comp = vnorm(vec_mul_matrix(
                axis, mat_inverse(mat_mul(own, pmat))))
            self.items.append(dict(tl=t, begin_pos=t.pos, begin_rot=t.rot,
                                   begin_world=t.world, pmat=pmat, comp=comp,
                                   acc=list(IDENT), ref=(0,0,0),
                                   orbit=self.has_pivot and not t.hidden,
                                   orbit_world=t.world))
    def free_advance(self, axis, delta):
        for it in self.items:
            t = it["tl"]
            own = matrix_build((0,0,0), it["begin_rot"], (1,1,1))
            comp = vnorm(vec_mul_matrix(
                vnorm(axis), mat_inverse(mat_mul(own, it["pmat"]))))
            it["acc"] = mat_mul(it["acc"], orbit_rotation(axis, delta * self.factor))
            it["ref"] = vadd(it["ref"], vmul(comp, delta))
            if it["orbit"]:
                it["orbit_world"] = vadd(self.pivot, rodrigues(
                    vsub(it["orbit_world"], self.pivot), axis,
                    self.orbit_sign * delta))
    def apply_total(self, total):
        if not self.kf_begin:
            for it in self.items:
                t = it["tl"]
                self.kf_begin[t.name] = (t.kf_pos, t.kf_rot)
                if t.name not in self.history["old"]:
                    self.history["old"][t.name] = (t.kf_pos, t.kf_rot)
        for it in self.items:
            t = it["tl"]
            if self.matrix_mode:
                q = it["acc"] if self.free else orbit_rotation(
                    self.axis, total * self.factor)
                own_begin = matrix_build((0,0,0), it["begin_rot"], (1,1,1))
                own_final = mat_mul(mat_mul(mat_mul(own_begin, it["pmat"]), q),
                                    mat_inverse(it["pmat"]))
                ref = vadd(it["begin_rot"], vmul(
                    it["ref"] if self.free else vmul(it["comp"], total),
                    self.factor))
                final_rot = euler_from_own(own_final, ref)
                rot_delta = vsub(final_rot, it["begin_rot"])
            else:
                rot_delta = vmul(it["comp"], total * self.factor)
                final_rot = vadd(it["begin_rot"], rot_delta)
            final_pos = it["begin_pos"]
            if it["orbit"]:
                new_world = it["orbit_world"] if self.free else vadd(
                    self.pivot, rodrigues(vsub(it["begin_world"], self.pivot),
                                          self.axis, self.orbit_sign * total))
                delta_parent = vec_mul_matrix(
                    vsub(new_world, it["begin_world"]), mat_inverse(it["pmat"]))
                final_pos = vadd(it["begin_pos"], tuple(
                    delta_parent[i] / max(0.0001, t.inherit_sca[i])
                    for i in range(3)))
            t.pos, t.rot = final_pos, final_rot
            kf_pos0, kf_rot0 = self.kf_begin[t.name]
            t.kf_pos = vadd(kf_pos0, vsub(final_pos, it["begin_pos"]))
            t.kf_rot = vadd(kf_rot0, rot_delta)
            self.history["new"][t.name] = (t.kf_pos, t.kf_rot)

def orbit_rotation(axis, total):
    """Orientation change matching ROT sense: Rodrigues -total."""
    # Build array matrix of rodrigues(-total) via basis images
    cols = [rodrigues(e, axis, -total) for e in ((1,0,0),(0,1,0),(0,0,1))]
    return ctor([[cols[0][0], cols[1][0], cols[2][0], 0],
                 [cols[0][1], cols[1][1], cols[2][1], 0],
                 [cols[0][2], cols[1][2], cols[2][2], 0],
                 [0, 0, 0, 1]])

def euler_from_own(own, reference):
    """Mirror view_control_rotate_euler_from_own (GML)."""
    ex = math.degrees(math.asin(max(-1, min(1, -own[6]))))
    if abs(math.cos(math.radians(ex))) < 1e-6:
        ey, ez = 0.0, math.degrees(math.atan2(-own[1], own[0]))
    else:
        ey = math.degrees(math.atan2(own[2], own[10]))
        ez = math.degrees(math.atan2(own[4], own[5]))
    best, best_dist = None, 1e18
    for cx, cy, cz in ((ex, ey, ez), (180-ex, ey+180, ez+180)):
        cand = tuple(v + 360*round((r-v)/360)
                     for v, r in zip((cx, cy, cz), reference))
        dist = sum((v-r)**2 for v, r in zip(cand, reference))
        if dist < best_dist:
            best, best_dist = cand, dist
    return best

# 1. Parents-only median Global Z90 (2 Steves, roots, identity parent).
a = TL("a", (-10,0,0), (0,0,10)); b = TL("b", (10,0,0), (0,0,-20))
child = TL("child", (1,2,3), (5,5,5), parent_is_selected=True)
begin_orient = {t.name: t.orientation for t in (a, b)}
g = Gesture([a, b, child], 1, (0,0,1), orient_axis=2, orientation=0)
for step in range(1, 10):
    for _ in range(5):  # repeat writer: idempotent, never accumulates
        g.apply_total(step * 10)
check("median Z90 ROT +90 exactly once", close(a.rot, (0,0,100)) and close(b.rot, (0,0,70)))
check("median Z90 POS orbits -90 sense: a->(0,10,0) b->(0,-10,0), world==POS",
      close(a.pos, (0,10,0)) and close(b.pos, (0,-10,0))
      and close(a.world, a.pos) and close(b.world, b.pos))
check("median Z90 orientation == orbit rotation after begin (same sense)",
      all(close(t.orientation,
                mat_mul(begin_orient[t.name], orbit_rotation((0,0,1), 90)), 1e-9)
          for t in (a, b)))
check("median keyframes == live, descendant untouched",
      close(a.kf_rot, a.rot) and close(a.kf_pos, a.pos)
      and child.pos == (1,2,3) and child.rot == (5,5,5))
g.apply_total(0)
check("total 0 restores begin exactly",
      close(a.rot, (0,0,10)) and close(a.pos, (-10,0,0)) and close(b.pos, (10,0,0)))
# Old v9 sign demonstrably wrong on the same setup:
a2 = TL("a", (-10,0,0), (0,0,10)); b2 = TL("b", (10,0,0), (0,0,-20))
Gesture([a2, b2], 1, (0,0,1), orient_axis=2, orbit_sign=+1).apply_total(90)
check("v9 +total orbit counter-rotates (origin opposite the spin sense)",
      close(a2.pos, (0,-10,0)) and not close(a2.pos, (0,10,0), 1e-6)
      and close(a2.rot, (0,0,100)))  # spin was right, orbit was backwards

# 2. Active pivot Z90: active fixed, other orbits same sense, both ROT+90.
a = TL("a", (-10,0,0), (0,0,0)); b = TL("b", (10,0,0), (0,0,0))
bo = {t.name: t.orientation for t in (a, b)}
Gesture([a, b], 2, (0,0,1), orient_axis=2).apply_total(90)
check("active Z90: a fixed, b->(-10,-20,0), ROT+90, orientation matches orbit",
      close(a.pos, (-10,0,0)) and close(b.pos, (-10,-20,0))
      and close(a.rot, (0,0,90)) and close(b.rot, (0,0,90))
      and all(close(t.orientation,
                    mat_mul(bo[t.name], orbit_rotation((0,0,1), 90)), 1e-9)
              for t in (a, b)))

# 3. Median X90 / Y90 exact.
a = TL("a", (0,-10,0), (0,0,0)); b = TL("b", (0,10,0), (0,0,0))
Gesture([a, b], 1, (1,0,0), orient_axis=0).apply_total(90)
check("median X90: a->(0,0,10), ROT_X+90", close(a.pos, (0,0,10)) and close(a.rot, (90,0,0)))
a = TL("a", (0,0,-10), (0,0,0)); b = TL("b", (0,0,10), (0,0,0))
Gesture([a, b], 1, (0,1,0), orient_axis=1).apply_total(90)
check("median Y90: a->(10,0,0), ROT_Y+90", close(a.pos, (10,0,0)) and close(a.rot, (0,90,0)))

# 4. Parented roots: parent-space POS conversion (rotated+translated+
#    scaled parent), median Z90 lands world_pos/orientation exact.
pmat = matrix_build((100,50,0), (0,0,30), (2,2,2))
a = TL("a", (-5,0,0), (0,0,10), parent_mat=pmat, inherit_sca=(2,2,2))
b = TL("b", (5,0,0), (0,0,-20), parent_mat=pmat, inherit_sca=(2,2,2))
bw = {t.name: t.world for t in (a, b)}; bo = {t.name: t.orientation for t in (a, b)}
pivot = vmul(vadd(bw["a"], bw["b"]), 0.5)
Gesture([a, b], 1, (0,0,1), orient_axis=2).apply_total(90)
check("parented median Z90: world_pos orbited -90, orientation matches, ROT+90",
      all(close(t.world, vadd(pivot, rodrigues(vsub(bw[t.name], pivot),
                                               (0,0,1), -90)), 1e-9)
          and close(t.orientation,
                    mat_mul(bo[t.name], orbit_rotation((0,0,1), 90)), 1e-9)
          for t in (a, b))
      and close(a.rot, (0,0,100)) and close(b.rot, (0,0,70)))

# 5. Individual origins Local/Parent, chaotic preserved.
a = TL("a", (-10,0,0), (10,0,0)); b = TL("b", (10,5,0), (-30,0,0))
Gesture([a, b], 0, (1,0,0), orient_axis=0, orientation=1).apply_total(90)
check("individual Local X90 ROT_X+90, POS fixed",
      close(a.rot, (100,0,0)) and close(b.rot, (60,0,0)) and a.pos == (-10,0,0))
a = TL("a", (-10,0,0), (0,0,10)); b = TL("b", (10,0,0), (0,0,0))
Gesture([a, b], 1, (0,0,1), orient_axis=2, chaotic=True).apply_total(90)
check("chaotic median Z90: ROT +180, orbit once (-90 sense)",
      close(a.rot, (0,0,190)) and close(a.pos, (0,10,0)))
a = TL("a", (-10,0,0), (0,0,0)); b = TL("b", (10,0,0), (0,0,0))
Gesture([a, b], 0, (0,0,1), orient_axis=2, chaotic=True).apply_total(90)
check("chaotic individual: still +90 (no pivot)", close(a.rot, (0,0,90)))

# 6. Gizmo non-monotonic totals, free trackball, history, axis switch, 720.
a = TL("a", (-10,0,0), (0,0,0)); b = TL("b", (10,0,0), (0,0,0))
g = Gesture([a, b], 1, (0,0,1), orient_axis=2)
for total in (30, 10, 55, 20, 90):
    g.apply_total(total)
check("gizmo non-monotonic total ends begin+90, no accumulation",
      close(a.rot, (0,0,90)) and close(a.pos, (0,10,0)))
check("history old=begin new=final",
      g.history["old"]["a"] == ((-10,0,0), (0,0,0))
      and close(g.history["new"]["a"][0], (0,10,0)))
a = TL("a", (-10,0,0), (0,0,0)); b = TL("b", (10,0,0), (0,0,0))
g = Gesture([a, b], 1, (0,0,1), orient_axis=-1, free=True)
g.free_advance((0,0,1), 90); g.apply_total(0); once = (a.pos, a.rot); g.apply_total(0)
check("free trackball Z90 orbit matches spin, writer idempotent",
      close(a.rot, (0,0,90)) and close(a.pos, (0,10,0)) and (a.pos, a.rot) == once)
a = TL("a", (-10,0,0), (0,0,5)); b = TL("b", (10,0,0), (0,0,0))
g = Gesture([a, b], 1, (0,0,1), orient_axis=2)
for total in range(0, 721, 15):
    g.apply_total(total)
check("720 total exact, orbit back at start",
      close(a.rot, (0,0,725)) and close(a.pos, (-10,0,0)))

# 10. v12 Active with tl_edit = body part under selected parent.
# Old pivot = part world_pos (root + (0,6,12)); writer transforms the
# root, so root orbited the part origin and moved. New pivot resolves
# to containing root-most item: active root fixed, other orbits it.
root_a, part_a, root_b = (-10,0,0), (-10,6,12), (10,0,0)
old_a = vadd(part_a, rodrigues(vsub(root_a, part_a), (0,0,1), -90))
check("v11 active-part pivot moved active root (bug)", not close(old_a, root_a, 1e-6))
a = TL("a", root_a, (0,0,0)); b = TL("b", root_b, (0,0,0))
Gesture([a, b], 2, (0,0,1), orient_axis=2).apply_total(90)
check("v12 active root fixed, b orbits active origin, ROT+90 once",
      close(a.pos, root_a) and close(b.pos, (-10,-20,0))
      and close(a.rot, (0,0,90)) and close(b.rot, (0,0,90)))

# 11. v16 diagonal view-axis R, Median/Active, tilted begins.
axis = vnorm((0.5, -0.7, 0.51))
# old Euler-comp writer demonstrably overshoots:
old_rot = vmul(axis, 90)
old_m = matrix_build((0,0,0), old_rot, (1,1,1))
old_ang = math.degrees(math.acos(max(-1, min(1, (old_m[0]+old_m[5]+old_m[10]-1)/2))))
check("v15 Euler-comp 90deg diagonal -> 99.3deg orientation (extra spin)",
      abs(old_ang - 99.3) < 0.1)
for mode, name in ((1, "median"), (2, "active")):
    a = TL("a", (-10,0,0), (10,20,30)); b = TL("b", (10,5,-3), (-15,5,40))
    bw = {t.name: t.world for t in (a, b)}
    bo = {t.name: t.orientation for t in (a, b)}
    g = Gesture([a, b], mode, axis, orient_axis=-2)
    pivot = g.pivot
    for total in (15, 45, 90, 90):  # repeat writer idempotent
        g.apply_total(total)
    check(f"v16 {name} view90 orientation == begin then Q(-90) exactly once",
          all(close(t.orientation,
                    mat_mul(bo[t.name], orbit_rotation(axis, 90)), 1e-9)
              for t in (a, b)))
    check(f"v16 {name} view90 origins orbit -90 about pivot, kf==live",
          all(close(t.world, vadd(pivot, rodrigues(
                  vsub(bw[t.name], pivot), axis, -90)), 1e-9)
              and close(t.kf_rot, t.rot) and close(t.kf_pos, t.pos)
              for t in (a, b)))
    if mode == 2:
        check("v16 active view90 active origin fixed", close(a.world, bw["a"], 1e-9))
# parented + chaotic view
pmat = matrix_build((100,50,0), (0,0,30), (2,2,2))
a = TL("a", (-5,0,0), (10,0,20), parent_mat=pmat, inherit_sca=(2,2,2))
b = TL("b", (5,0,0), (0,10,-20), parent_mat=pmat, inherit_sca=(2,2,2))
bo = {t.name: t.orientation for t in (a, b)}
bw = {t.name: t.world for t in (a, b)}
g = Gesture([a, b], 1, axis, orient_axis=-2, chaotic=True)
g.apply_total(90)
check("v16 chaotic view90: own Q(-180), orbit once Q(-90)",
      all(close(t.orientation,
                mat_mul(bo[t.name], orbit_rotation(axis, 180)), 1e-9)
          and close(t.world, vadd(g.pivot, rodrigues(
              vsub(bw[t.name], g.pivot), axis, -90)), 1e-9)
          for t in (a, b)))
# free diagonal multi-segment median
a = TL("a", (-10,0,0), (10,20,30)); b = TL("b", (10,5,-3), (-15,5,40))
bo = {t.name: t.orientation for t in (a, b)}
bw = {t.name: t.world for t in (a, b)}
g = Gesture([a, b], 1, axis, orient_axis=-1, free=True)
q = list(IDENT)
for ax, d in ((axis, 40), (vnorm((1,0.2,-0.3)), 35), (axis, 50)):
    g.free_advance(ax, d)
    q = mat_mul(q, orbit_rotation(ax, d))
g.apply_total(0); once = (a.pos, a.rot, b.pos, b.rot); g.apply_total(0)
check("v16 free diagonal median orientation == begin then Q, idempotent",
      all(close(t.orientation, mat_mul(bo[t.name], q), 1e-9) for t in (a, b))
      and (a.pos, a.rot, b.pos, b.rot) == once)
check("v16 free origins orbited by same Q",
      all(close(t.world, vadd(g.pivot, vec_mul_matrix(
              vsub(bw[t.name], g.pivot), q)), 1e-9) for t in (a, b)))

print("ALL PASS")
