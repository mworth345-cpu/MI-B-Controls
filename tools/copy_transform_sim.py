#!/usr/bin/env python3
"""Numeric proof for v17 Copy Transform (action_copy_transform.gml).

Mirrors the GML math with the same C++ matrix semantics as
tools/rotate_snapshot_sim.py (16-array column-major, matrix_multiply
a*b applies a first, matrix_build transposes its Euler rotation,
world = local * parent as in tl_update_matrix):

- Copy snapshots keyframe values at the marker (stored kf values when
  a keyframe sits on the frame, evaluated values otherwise), never a
  live/modal preview value.
- Local paste writes raw values (mirror signs applied).
- World paste, channel by channel (Mine-imator scale is parent-axis
  scale, applied before own rotation, so one local-matrix
  decomposition shears whenever source scale is non-uniform and the
  parents rotate differently): POS through inverse(parent_target),
  ROT from world orientation (v16 own * parent_rotation composition)
  through inverse(parent_rotation_target), SCA by inherited-scale
  ratio. POS/ROT exact always; full world matrix exact when source
  scale is uniform (or parents align), otherwise the GML warns that
  scale is approximate instead of pretending.
- Mirror: POS axis negates; ROT/BEND component i negates when exactly
  one of the other two axes is mirrored (F*R*F conjugation). World
  mirror conjugates the desired world matrix before compensation.
- Paste history: one entry, marker keyframe per target (created when
  missing, registered kf_add + kf_set like tl_value_set_start), old/
  new per value slot; undo removes created keyframes and restores
  old, redo re-adds and writes new.

Run: python3 tools/copy_transform_sim.py
"""
import math

# --- 16-array matrices, C++ semantics (as rotate_snapshot_sim) ---
def ctor(rows):
    m = [0.0] * 16
    for r in range(4):
        for c in range(4):
            m[c * 4 + r] = rows[r][c]
    return m
IDENT = ctor([[1,0,0,0],[0,1,0,0],[0,0,1,0],[0,0,0,1]])
def mat_mul(a, b):
    return [sum(a[i*4+k]*b[k*4+j] for k in range(4))
            for i in range(4) for j in range(4)]
def mat_transpose(a):
    return [a[(i % 4)*4 + i//4] for i in range(16)]
def point_mul(p, m):
    return (m[0]*p[0]+m[4]*p[1]+m[8]*p[2]+m[12],
            m[1]*p[0]+m[5]*p[1]+m[9]*p[2]+m[13],
            m[2]*p[0]+m[6]*p[1]+m[10]*p[2]+m[14])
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
def _rot_axis(axis, deg):
    s, c = math.sin(math.radians(deg)), math.cos(math.radians(deg))
    x, y, z = axis
    return ctor([[x*x+(1-x*x)*c, x*y*(1-c)-z*s, x*z*(1-c)+y*s, 0],
                 [x*y*(1-c)+z*s, y*y+(1-y*y)*c, y*z*(1-c)-x*s, 0],
                 [x*z*(1-c)-y*s, y*z*(1-c)+x*s, z*z+(1-z*z)*c, 0],
                 [0, 0, 0, 1]])
def _rot_euler(rx, ry, rz):
    return mat_mul(mat_mul(_rot_axis((0,0,1), rz), _rot_axis((1,0,0), rx)),
                   _rot_axis((0,1,0), ry))
def matrix_build(pos, rot, sca):
    if pos == (0,0,0) and rot == (0,0,0) and sca == (1,1,1):
        return list(IDENT)
    if rot == (0,0,0) and sca == (1,1,1):
        return ctor([[1,0,0,pos[0]],[0,1,0,pos[1]],[0,0,1,pos[2]],[0,0,0,1]])
    if pos == (0,0,0) and rot == (0,0,0):
        return ctor([[sca[0],0,0,0],[0,sca[1],0,0],[0,0,sca[2],0],[0,0,0,1]])
    if pos == (0,0,0) and sca == (1,1,1):
        return mat_transpose(_rot_euler(*rot))
    scale = ctor([[sca[0],0,0,0],[0,sca[1],0,0],[0,0,sca[2],0],[0,0,0,1]])
    trans = ctor([[1,0,0,pos[0]],[0,1,0,pos[1]],[0,0,1,pos[2]],[0,0,0,1]])
    return mat_mul(mat_transpose(mat_mul(scale, _rot_euler(*rot))), trans)

def close(a, b, eps=1e-9):
    return all(abs(x - y) < eps for x, y in zip(a, b))
def check(name, cond):
    print(("PASS " if cond else "FAIL ") + name)
    assert cond, name

# --- ports of the GML helpers ---
def euler_from_own(own, ref):
    """view_control_rotate_euler_from_own (v16)."""
    ex = math.degrees(math.asin(max(-1, min(1, -own[6]))))
    if abs(math.cos(math.radians(ex))) < 0.000001:
        ey, ez = 0.0, math.degrees(math.atan2(-own[1], own[0]))
    else:
        ey = math.degrees(math.atan2(own[2], own[10]))
        ez = math.degrees(math.atan2(own[4], own[5]))
    best, best_dist = None, 1e18
    for cand in range(2):
        cx = ex if cand == 0 else 180 - ex
        cy = ey if cand == 0 else ey + 180
        cz = ez if cand == 0 else ez + 180
        cx += 360 * round((ref[0] - cx) / 360)
        cy += 360 * round((ref[1] - cy) / 360)
        cz += 360 * round((ref[2] - cz) / 360)
        dist = (cx-ref[0])**2 + (cy-ref[1])**2 + (cz-ref[2])**2
        if dist < best_dist:
            best, best_dist = (cx, cy, cz), dist
    return best

def parent_rotation(parent_mat):
    m = list(parent_mat)
    for c in range(3):
        length = math.sqrt(sum(m[c*4+r]**2 for r in range(3)))
        if length > 0:
            for r in range(3):
                m[c*4+r] /= length
    m[12] = m[13] = m[14] = 0.0
    return m

def mirror_signs(mirror):
    s = tuple(-1 if m else 1 for m in mirror)
    rs = (s[1]*s[2], s[0]*s[2], s[0]*s[1])
    return s, rs

class TL:
    def __init__(self, name, pos=(0,0,0), rot=(0,0,0), sca=(1,1,1),
                 bend=(0,0,0), parent_mat=None, kfs=None, inherit_sca=(1,1,1)):
        self.name = name
        self.value = dict(pos=pos, rot=rot, sca=sca, bend=bend)
        self.parent_mat = parent_mat if parent_mat is not None else list(IDENT)
        self.kfs = dict(kfs or {})  # frame -> value dict
        self.inherit_sca = inherit_sca
    @property
    def world_mat(self):
        v = self.value
        return mat_mul(matrix_build(v['pos'], v['rot'], v['sca']), self.parent_mat)
    @property
    def world_pos(self):
        m = self.world_mat
        return (m[12], m[13], m[14])

def copy_transform(src, frame):
    """copy_transform_copy: kf-on-marker values win over live values."""
    v = src.kfs.get(frame, src.value)
    world = mat_mul(matrix_build(v['pos'], v['rot'], v['sca']), src.parent_mat)
    return dict(pos=v['pos'], rot=v['rot'], sca=v['sca'], bend=v['bend'],
                parent_mat=list(src.parent_mat), world=world,
                parent_rot=parent_rotation(src.parent_mat),
                inherit_sca=src.inherit_sca,
                label=f"copied from {src.name} @ frame {frame}")

def paste_finals(buf, targets, use=(1,1,1,1), world=False, mirror=(0,0,0)):
    """copy_transform_paste finals computation (pre-write snapshot)."""
    s, rs = mirror_signs(mirror)
    local_pos = tuple(buf['pos'][i]*s[i] for i in range(3))
    local_rot = tuple(buf['rot'][i]*rs[i] for i in range(3))
    local_bend = tuple(buf['bend'][i]*rs[i] for i in range(3))
    desired = list(buf['world'])
    own_src = matrix_build((0,0,0), buf['rot'], (1,1,1))
    world_orient = mat_mul(own_src, buf['parent_rot'])
    if any(v < 0 for v in s):
        for r in range(3):
            for c in range(3):
                desired[c*4+r] = buf['world'][c*4+r] * s[r] * s[c]
                world_orient[c*4+r] = world_orient[c*4+r] * s[r] * s[c]
        desired[12], desired[13], desired[14] = (buf['world'][12]*s[0],
                                                 buf['world'][13]*s[1],
                                                 buf['world'][14]*s[2])
    desired_pos = (desired[12], desired[13], desired[14])
    finals, shear_warn = [], False
    for tl in targets:
        f_pos, f_rot, f_sca = local_pos, local_rot, buf['sca']
        if world:
            f_pos = point_mul(desired_pos, mat_inverse(list(tl.parent_mat)))
            own_final = mat_mul(world_orient,
                                mat_inverse(parent_rotation(tl.parent_mat)))
            f_rot = euler_from_own(own_final, local_rot)
            f_sca = tuple(buf['sca'][i] * buf['inherit_sca'][i]
                          / max(0.0001, tl.inherit_sca[i]) for i in range(3))
            if use[0] and use[1] and use[2]:
                rebuilt = mat_mul(matrix_build(f_pos, f_rot, f_sca),
                                  list(tl.parent_mat))
                if any(abs(rebuilt[i] - desired[i]) > 0.001 for i in range(15)):
                    shear_warn = True
        finals.append((tl, dict(pos=f_pos, rot=f_rot, sca=f_sca, bend=local_bend)))
    return finals, shear_warn

CHAN = ('pos', 'rot', 'sca', 'bend')
def paste_apply(buf, targets, frame, use=(1,1,1,1), world=False, mirror=(0,0,0)):
    """Paste + one history entry; returns (history, created, shear_warn)."""
    finals, shear_warn = paste_finals(buf, targets, use, world, mirror)
    hist = {'kf_add': [], 'slots': []}  # slots: (tl, chan, axis, old, new)
    created = 0
    for tl, fin in finals:
        if frame not in tl.kfs:
            tl.kfs[frame] = dict(tl.value)
            hist['kf_add'].append((tl, frame))
            created += 1
        for ci, chan in enumerate(CHAN):
            if not use[ci]:
                continue
            for a in range(3):
                old = tl.kfs[frame][chan][a]
                new = fin[chan][a]
                hist['slots'].append((tl, chan, a, old, new))
                vals = list(tl.kfs[frame][chan]); vals[a] = new
                tl.kfs[frame][chan] = tuple(vals)
                vals = list(tl.value[chan]); vals[a] = new
                tl.value[chan] = tuple(vals)
    return hist, created, shear_warn

def undo(hist, frame):
    for tl, fr in hist['kf_add']:
        del tl.kfs[fr]
    for tl, chan, a, old, new in hist['slots']:
        if frame in tl.kfs:
            vals = list(tl.kfs[frame][chan]); vals[a] = old
            tl.kfs[frame][chan] = tuple(vals)
        vals = list(tl.value[chan]); vals[a] = old
        tl.value[chan] = tuple(vals)

def redo(hist, frame):
    for tl, fr in hist['kf_add']:
        tl.kfs.setdefault(fr, dict(tl.value))
    for tl, chan, a, old, new in hist['slots']:
        vals = list(tl.kfs[frame][chan]); vals[a] = new
        tl.kfs[frame][chan] = tuple(vals)
        vals = list(tl.value[chan]); vals[a] = new
        tl.value[chan] = tuple(vals)

# --- copy: keyframe values, not live preview ---
src = TL("Arm", pos=(99, 99, 99), rot=(1, 2, 3),
         kfs={10: dict(pos=(5, -2, 7), rot=(10, 20, 30),
                       sca=(2, 1, 1), bend=(15, -5, 0))})
buf = copy_transform(src, 10)
check("copy uses stored keyframe at frame, not live value",
      buf['pos'] == (5, -2, 7) and buf['rot'] == (10, 20, 30)
      and buf['label'] == "copied from Arm @ frame 10")
buf_live = copy_transform(src, 11)
check("copy with no keyframe on frame uses evaluated values",
      buf_live['pos'] == (99, 99, 99))

# --- same parent: local and world both identical ---
parent = matrix_build((10, 0, -4), (0, 0, 35), (1, 1, 1))
src = TL("Src", pos=(3, -6, 2), rot=(15, -40, 70), sca=(1.5, 0.5, 2),
         bend=(20, 0, -10), parent_mat=parent)
buf = copy_transform(src, 0)
for world in (False, True):
    tgt = TL("Tgt", parent_mat=list(parent))
    paste_apply(buf, [tgt], 0, world=world)
    check(f"same parent {'world' if world else 'local'} paste identical",
          close(tgt.value['pos'], src.value['pos'])
          and close(tgt.value['rot'], src.value['rot'])
          and close(tgt.value['sca'], src.value['sca'])
          and close(tgt.value['bend'], src.value['bend']))

# --- different parent: world lands exact, local does not ---
src_parent = matrix_build((10, 5, 0), (20, 0, 35), (2, 2, 2))
tgt_parent = matrix_build((-8, 3, 12), (-50, 25, 0), (0.5, 0.5, 0.5))
src = TL("Src", pos=(3, -6, 2), rot=(15, -40, 70), sca=(1.5, 1, 2),
         bend=(20, 5, -10), parent_mat=src_parent, inherit_sca=(2, 2, 2))
buf = copy_transform(src, 0)
tgt = TL("Tgt", parent_mat=tgt_parent, inherit_sca=(0.5, 0.5, 0.5))
_, _, shear = paste_apply(buf, [tgt], 0, world=True)
def world_orient(tl):
    return mat_mul(matrix_build((0,0,0), tl.value['rot'], (1,1,1)),
                   parent_rotation(tl.parent_mat))
check("different parent world paste: world pos + orientation exact",
      close(tgt.world_pos, src.world_pos, 1e-7)
      and close(world_orient(tgt), world_orient(src), 1e-7))
check("non-uniform source scale under rotated parents warns (inherent shear)",
      shear and close(tgt.value['sca'], (6, 4, 8), 1e-7))
src_u = TL("SrcU", pos=(3, -6, 2), rot=(15, -40, 70), sca=(1.5, 1.5, 1.5),
           parent_mat=src_parent, inherit_sca=(2, 2, 2))
buf_u = copy_transform(src_u, 0)
tgt_u = TL("TgtU", parent_mat=tgt_parent, inherit_sca=(0.5, 0.5, 0.5))
_, _, shear_u = paste_apply(buf_u, [tgt_u], 0, world=True)
check("uniform source scale: world matrix exact, no shear warning",
      close(tgt_u.world_mat, src_u.world_mat, 1e-7) and not shear_u)
check("different parent world paste: bend stays local values",
      tgt.value['bend'] == src.value['bend'])
tgt2 = TL("Tgt2", parent_mat=tgt_parent)
paste_apply(buf, [tgt2], 0, world=False)
check("local paste under different parent keeps raw values (world differs)",
      tgt2.value['pos'] == src.value['pos']
      and not close(tgt2.world_pos, src.world_pos, 1e-6))

# --- channel filters ---
tgt = TL("Tgt", pos=(1, 1, 1), rot=(9, 9, 9), sca=(3, 3, 3), bend=(4, 4, 4),
         parent_mat=tgt_parent, inherit_sca=(0.5, 0.5, 0.5))
paste_apply(buf, [tgt], 0, use=(1, 0, 0, 0), world=True)
check("POS-only world paste: world pos exact, rot/sca/bend untouched",
      close(tgt.world_pos, src.world_pos, 1e-7)
      and tgt.value['rot'] == (9, 9, 9) and tgt.value['sca'] == (3, 3, 3)
      and tgt.value['bend'] == (4, 4, 4))
tgt = TL("Tgt", pos=(1, 1, 1), parent_mat=tgt_parent,
         inherit_sca=(0.5, 0.5, 0.5))
paste_apply(buf, [tgt], 0, use=(0, 1, 0, 0), world=True)
check("ROT-only world paste: world orientation exact, pos untouched",
      close(world_orient(tgt), world_orient(src), 1e-7)
      and tgt.value['pos'] == (1, 1, 1))

# --- scale compensation ---
src = TL("Src", sca=(2, 2, 2), parent_mat=matrix_build((0,0,0), (0,0,0), (3,3,3)),
         inherit_sca=(3, 3, 3))
buf = copy_transform(src, 0)
tgt = TL("Tgt", parent_mat=matrix_build((0,0,0), (0,0,90), (0.5,0.5,0.5)),
         inherit_sca=(0.5, 0.5, 0.5))
paste_apply(buf, [tgt], 0, use=(0, 0, 1, 0), world=True)
check("SCA-only world paste compensates parent scale (2*3/0.5=12)",
      close(tgt.value['sca'], (12, 12, 12), 1e-7))

# --- mirror ---
src = TL("Src", pos=(4, -3, 6), rot=(10, 20, 30), bend=(5, -15, 25))
buf = copy_transform(src, 0)
tgt = TL("Tgt")
paste_apply(buf, [tgt], 0, mirror=(1, 0, 0))
check("mirror X local: pos X negates, ROT/BEND Y+Z flip, X kept",
      tgt.value['pos'] == (-4, -3, 6) and tgt.value['rot'] == (10, -20, -30)
      and tgt.value['bend'] == (5, 15, -25))
# orientation really is the reflected orientation F*O*F
o = matrix_build((0,0,0), src.value['rot'], (1,1,1))
om = matrix_build((0,0,0), tgt.value['rot'], (1,1,1))
s = (-1, 1, 1)
check("mirror X orientation == F*O*F",
      all(abs(om[c*4+r] - o[c*4+r]*s[r]*s[c]) < 1e-9
          for r in range(3) for c in range(3)))
tgt = TL("Tgt")
paste_apply(buf, [tgt], 0, mirror=(1, 1, 0))
check("mirror X+Y local: pos X/Y negate, ROT X/Y flip, Z kept",
      tgt.value['pos'] == (-4, 3, 6) and tgt.value['rot'] == (-10, -20, 30))
# world mirror under a rotated parent: world pos/orientation reflected
src = TL("Src", pos=(4, -3, 6), rot=(10, 20, 30),
         parent_mat=matrix_build((2, 0, 0), (0, 0, 40), (1, 1, 1)))
buf = copy_transform(src, 0)
tgt = TL("Tgt", parent_mat=matrix_build((-5, 5, 5), (30, 0, 0), (1, 1, 1)))
paste_apply(buf, [tgt], 0, world=True, mirror=(1, 0, 0))
sw, tw = src.world_mat, tgt.world_mat
check("mirror X world: world matrix == F*W*F under different parent",
      all(abs(tw[c*4+r] - sw[c*4+r]*s[r]*s[c]) < 1e-7
          for r in range(3) for c in range(3))
      and close(tw[12:15], (-sw[12], sw[13], sw[14]), 1e-7))

# --- multi-target, one undo, created keyframes ---
src = TL("Src", pos=(2, 2, 2), rot=(0, 0, 45), sca=(1.5, 1.5, 1.5), bend=(10, 0, 0))
buf = copy_transform(src, 5)
targets = [TL("A", pos=(0,0,0)),
           TL("B", pos=(1,0,0), parent_mat=matrix_build((5,5,5), (0,0,90), (1,1,1)),
              kfs={5: dict(pos=(1,0,0), rot=(0,0,0), sca=(1,1,1), bend=(0,0,0))}),
           TL("C", pos=(0,3,0), parent_mat=matrix_build((0,0,0), (90,0,0), (2,2,2)),
              inherit_sca=(2, 2, 2))]
before = [(dict(t.value), set(t.kfs)) for t in targets]
hist, created, shear = paste_apply(buf, targets, 5, world=True)
check("multi-target world paste: all land on source world, 2 kfs created",
      all(close(t.world_mat, src.world_mat, 1e-7) for t in targets)
      and created == 2 and not shear)
undo(hist, 5)
check("one undo restores all targets and removes created keyframes",
      all(t.value == before[i][0] and set(t.kfs) == before[i][1]
          for i, t in enumerate(targets)))
redo(hist, 5)
check("redo re-adds keyframes and pasted values",
      all(5 in t.kfs and close(t.world_mat, src.world_mat, 1e-7)
          for t in targets))

# --- shear is detected, not hidden ---
src = TL("Src", pos=(1, 2, 3), rot=(0, 0, 30), sca=(2, 1, 1),
         parent_mat=matrix_build((0,0,0), (0,0,0), (2, 1, 1)),
         inherit_sca=(2, 1, 1))
buf = copy_transform(src, 0)
tgt = TL("Tgt", parent_mat=matrix_build((0,0,0), (0,0,45), (1, 3, 1)),
         inherit_sca=(1, 3, 1))
_, _, shear = paste_apply(buf, [tgt], 0, world=True)
check("non-uniform parent scales in differing orientations flag shear", shear)

print("ALL PASS")
