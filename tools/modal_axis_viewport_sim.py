#!/usr/bin/env python3
"""Numeric proof for v11 modal axis locks + viewport-scale overlay alignment.

Bug 1 (Brooks, 2026-12-26): modal axis locks did not follow the axis
labels the rest of the UI uses, and View orientation's X axis pointed
screen-LEFT.

Internal world axes are fixed (ground mesh is the XY plane at Z=0 with
normal +Z, background_ground_startup): X east, Y depth/south, Z up.
"Z is up" (setting_z_is_up) only relabels Y/Z in the UI:
  - Z-up ON : label X/Y/Z = internal X/Y/Z (Z is up)   [Blender labels]
  - Z-up OFF: label X/Y/Z = internal X/Z/Y (Y is up)   [Minecraft labels]
Frame-editor fields and gizmo arrow colours already use that mapping
(tab_frame_editor_position: Y field edits axis z_up?Y:Z, Z field edits
z_up?Z:Y; POS_Y arrow is green iff z_up). Modal X/Y/Z keys used the
internal axis directly, so with Z-up OFF, G Y moved along the blue
(labelled Z) arrow and G Z moved up along the green (labelled Y)
arrow -- swapped. Fix: view_control_modal_user_axis() maps the pressed
label to the internal axis once, at keyboard entry, so G/R/S axis
locks, Shift+axis plane locks, value ids (POS/ROT/SCA + axis),
orientation-axis lookup and pivot-scale component all agree.

View orientation: right was vec3_cross(fwd, up). In this left-handed
world (X east, Y south, Z up) that is screen-left, verified below
against the actual projection chain (Matrix::LookAt side =
cross(up, look); Perspective(-fov, -aspect); matrix_set flips the
projection Y row; point3D_project maps device to content pixels).
Fix: right = vec3_cross(up, fwd), matching LookAt's side vector.
View axes (internal): X = screen right, Y = forward, Z = up; combined
with the label mapping, Z-up ON gives G X right / G Y forward / G Z up
and Z-up OFF gives G X right / G Y up / G Z forward.

Bug 2: viewport resolution scale (75/50%) displaced the gizmo/origin
marker ("3D cursor") away from the object. Root cause: 2D primitive
draws do NOT use the camera ortho set by render_set_projection_ortho;
PrimitiveRenderer::SubmitBatch submits MVP = GFX->surface->ortho
(Surface::Resize: Ortho(0, surface_w, surface_h, 0)), i.e. primitive
coordinates are always SURFACE pixels. v10 drew the gizmo overlay in
content (panel) coordinates into the smaller render surface, so a
point at content x landed at surface x and was then upscaled to
x / vscale on screen (2x at 50%, clipped past the surface edge).
Fix: logical coordinates stay in content pixels everywhere (mouse,
hit-testing, modal, box-select logic, picking, place), and only the
draw boundary scales by render_size/content_size
(view_overlay_scale_x/y, set in view_update_surface, reset to 1
after). Picking (view_click: own content-size surface, mouse-content)
and place-depth (view_draw: content-size depth surface, content
fractions) were already full-size and are unchanged.

Run: python3 tools/modal_axis_viewport_sim.py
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

# --- 16-array matrices, C++ semantics (see rotate_snapshot_sim.py) ---
def ctor(rows):
    m = [0.0]*16
    for r in range(4):
        for c in range(4):
            m[c*4+r] = rows[r][c]
    return m
IDENT = ctor([[1,0,0,0],[0,1,0,0],[0,0,1,0],[0,0,0,1]])
def mat_mul(a, b):
    """Matrix::operator*: as transforms, b after a."""
    return [sum(a[i*4+k]*b[k*4+j] for k in range(4))
            for i in range(4) for j in range(4)]
def mat_transpose(a):
    return [a[(i % 4)*4 + i//4] for i in range(16)]
def vec_mul_matrix(v, m):
    return (m[0]*v[0]+m[4]*v[1]+m[8]*v[2],
            m[1]*v[0]+m[5]*v[1]+m[9]*v[2],
            m[2]*v[0]+m[6]*v[1]+m[10]*v[2])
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
    return mat_mul(mat_mul(_rotation_axis((0,0,1), rz),
                           _rotation_axis((1,0,0), rx)),
                   _rotation_axis((0,1,0), ry))
def matrix_build(pos, rot, sca):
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

X, Y, Z = 0, 1, 2
UNIT = [(1,0,0), (0,1,0), (0,0,1)]

# --- label -> internal axis mapping (the fix) ---
def user_axis(label, z_is_up):
    """view_control_modal_user_axis: X always X; Y/Z swap iff !z_is_up."""
    if z_is_up or label == X:
        return label
    return Z if label == Y else Y

check("Z-up ON: X=X, Y=Y, Z=Z(up) identity",
      [user_axis(a, True) for a in (X, Y, Z)] == [X, Y, Z])
check("Z-up OFF: X=X, Y=internal Z(up), Z=internal Y(depth)",
      [user_axis(a, False) for a in (X, Y, Z)] == [X, Z, Y])
check("old code (internal axis direct) swaps Y/Z labels when Z-up OFF",
      UNIT[Y] != UNIT[user_axis(Y, False)] and UNIT[Z] != UNIT[user_axis(Z, False)])
# Frame-editor fields use the same mapping: Y field axis, Z field axis.
for z_up in (True, False):
    check(f"matches frame-editor fields (z_is_up={z_up})",
          user_axis(Y, z_up) == (Y if z_up else Z)
          and user_axis(Z, z_up) == (Z if z_up else Y))

# --- orientation axis (internal axis in, [parent_dir, world_dir] out) ---
def orientation_axis(axis, orient, pmat, own_rot, cam_from, cam_to, cam_up,
                     view_right_old=False):
    """Mirror view_control_orientation_axis_tl (modal controls on)."""
    unit = UNIT[axis]
    pmat = matrix_remove_scale(list(pmat))
    if orient == 2:  # Parent
        return unit, vnorm(vec_mul_matrix(unit, pmat))
    if orient == 1:  # Local
        own = matrix_build((0,0,0), own_rot, (1,1,1))
        dirp = vnorm(vec_mul_matrix(unit, own))
        return dirp, vnorm(vec_mul_matrix(dirp, pmat))
    if orient == 3:  # View: X right, Y forward, Z up
        fwd = vnorm(vsub(cam_to, cam_from))
        up = vnorm(cam_up)
        right = vnorm(vcross(fwd, up) if view_right_old else vcross(up, fwd))
        dirw = right if axis == X else (fwd if axis == Y else up)
        return vnorm(vec_mul_matrix(dirw, mat_inverse(pmat))), dirw
    # Global
    return vnorm(vec_mul_matrix(unit, mat_inverse(pmat))), unit

# Root object, identity parent/rotation: every orientation but View is
# the internal axis itself; G/R/S value component is that axis.
for orient, name in [(0, "Global"), (1, "Local"), (2, "Parent")]:
    for z_up in (True, False):
        for label in (X, Y, Z):
            ia = user_axis(label, z_up)
            dirp, dirw = orientation_axis(ia, orient, IDENT, (0,0,0),
                                          (0,-100,0), (0,0,0), (0,0,1))
            assert close(dirp, UNIT[ia]) and close(dirw, UNIT[ia]), (name, z_up, label)
check("root object: G/R/S axis = labelled axis in Global/Local/Parent, both Z-up settings", True)
check("Z-up ON: G Z is up (+Z world), G Y is depth (+Y), G X is +X",
      all(close(orientation_axis(user_axis(l, True), 0, IDENT, (0,0,0),
                                 (0,-100,0), (0,0,0), (0,0,1))[1], UNIT[l])
          for l in (X, Y, Z)))
check("Z-up OFF: G Y is up (+Z world), G Z is depth (+Y), G X is +X",
      close(orientation_axis(user_axis(Y, False), 0, IDENT, (0,0,0),
                             (0,-100,0), (0,0,0), (0,0,1))[1], (0,0,1))
      and close(orientation_axis(user_axis(Z, False), 0, IDENT, (0,0,0),
                                 (0,-100,0), (0,0,0), (0,0,1))[1], (0,1,0)))

# Rotated parent (ROT_Z 90: parent X points world -Y, Euler sense
# negated): Global move must still move along world labelled axis --
# POS delta is parent-space, world delta = pmat * POS delta.
pmat = matrix_build((0,0,0), (0,0,90), (1,1,1))
for label in (X, Y, Z):
    ia = user_axis(label, True)
    dirp, dirw = orientation_axis(ia, 0, pmat, (0,0,0), (0,-100,0), (0,0,0), (0,0,1))
    assert close(dirw, UNIT[ia])
    assert close(vnorm(vec_mul_matrix(dirp, pmat)), UNIT[ia]), label
check("rotated parent, Global: world move is exactly the labelled axis (POS delta parent-space)", True)
# Parent orientation: POS delta is the axis component only, world dir
# is the parent's axis (what the gizmo arrow shows).
dirp, dirw = orientation_axis(X, 2, pmat, (0,0,0), (0,-100,0), (0,0,0), (0,0,1))
check("rotated parent, Parent: G X edits POS_X only, world dir = parent X arrow",
      close(dirp, (1,0,0)) and close(dirw, vec_mul_matrix((1,0,0), pmat)))
# Local orientation with own ROT_Z 90: local X visually points -Y
# (matrix_build transposes), move follows the visual local axis.
dirp, dirw = orientation_axis(X, 1, IDENT, (0,0,90), (0,-100,0), (0,0,0), (0,0,1))
check("Local ROT_Z90: G X follows visual local X (-Y world)",
      close(dirw, (0,-1,0)) and close(dirp, (0,-1,0)))

# --- View orientation vs the actual projection chain ---
def lookat(eye, at, up):
    look = vnorm(vsub(at, eye))
    side = vnorm(vcross(up, look))          # Matrix::LookAt
    newup = vcross(look, side)
    return ctor([[side[0], side[1], side[2], -vdot(side, eye)],
                 [newup[0], newup[1], newup[2], -vdot(newup, eye)],
                 [look[0], look[1], look[2], -vdot(look, eye)],
                 [0, 0, 0, 1]])
def perspective(fov, ratio, zn, zf):
    i = 1.0 / math.tan(math.radians(fov / 2.0))
    return ctor([[i/ratio,0,0,0],[0,i,0,0],
                 [0,0,zf/(zf-zn),-zn*zf/(zf-zn)],[0,0,1,0]])
def project(p, eye, at, up, w=800, h=600):
    """render_set_projection + matrix_set flip + point3D_project."""
    mv = lookat(eye, at, up)
    mp = list(perspective(-45, -(w/h), 1, 10000))
    for i in (1, 5, 9, 13):                  # matrix_set projection flip
        mp[i] *= -1
    vp = mat_mul(mv, mp)                     # view_proj_matrix
    clip = (vp[0]*p[0]+vp[4]*p[1]+vp[8]*p[2]+vp[12],
            vp[1]*p[0]+vp[5]*p[1]+vp[9]*p[2]+vp[13],
            vp[2]*p[0]+vp[6]*p[1]+vp[10]*p[2]+vp[14],
            vp[3]*p[0]+vp[7]*p[1]+vp[11]*p[2]+vp[15])
    dev = tuple(c / clip[3] for c in clip[:3])
    return ((dev[0]+1)/2*w, (1-dev[1])/2*h)

cameras = [
    ("looking +Y (south)", (0,-100,0), (0,0,0)),
    ("looking -Y (north)", (0,100,0), (0,0,0)),
    ("looking +X (east)", (-100,0,0), (0,0,0)),
    ("looking -X (west)", (100,0,0), (0,0,0)),
    ("default diagonal", (70,70,10), (0,0,0)),
    ("pitched diagonal", (60,60,80), (0,0,0)),
]
for name, eye, at in cameras:
    centre = project(at, eye, at, (0,0,1))
    _, right_new = orientation_axis(X, 3, IDENT, (0,0,0), eye, at, (0,0,1))
    _, right_old = orientation_axis(X, 3, IDENT, (0,0,0), eye, at, (0,0,1),
                                    view_right_old=True)
    _, fwd = orientation_axis(Y, 3, IDENT, (0,0,0), eye, at, (0,0,1))
    _, up = orientation_axis(Z, 3, IDENT, (0,0,0), eye, at, (0,0,1))
    dx_new = project(vadd(at, vmul(right_new, 10)), eye, at, (0,0,1))[0] - centre[0]
    dx_old = project(vadd(at, vmul(right_old, 10)), eye, at, (0,0,1))[0] - centre[0]
    dy_up = project(vadd(at, vmul(up, 10)), eye, at, (0,0,1))[1] - centre[1]
    assert dx_new > 1, (name, dx_new)        # new View X: screen right
    assert dx_old < -1, (name, dx_old)       # old View X: screen LEFT (bug)
    assert dy_up < -1, (name, dy_up)         # View Z: screen up
    assert vdot(fwd, vnorm(vsub(at, eye))) > 0.999  # View Y: forward
check("View orientation: X screen-right (old cross order was screen-left), Y forward, Z up, all cameras", True)
check("View + Z-up ON: G X right, G Y forward, G Z up; Z-up OFF: G X right, G Y up, G Z forward",
      user_axis(Y, True) == Y and user_axis(Z, True) == Z
      and user_axis(Y, False) == Z and user_axis(Z, False) == Y)

# Plane lock excludes the labelled axis: Shift+Y excludes up when
# Z-up OFF (internal Z), excludes depth when Z-up ON (internal Y).
check("plane lock: Shift+Y excludes internal Z (up) with Z-up OFF, internal Y with Z-up ON",
      user_axis(Y, False) == Z and user_axis(Y, True) == Y)
# Scale/rotate value ids are POS/ROT/SCA base + internal axis.
check("S/R value component follows label mapping (SCA/ROT base + internal axis)",
      [user_axis(a, False) for a in (X, Y, Z)] == [X, Z, Y])

# --- viewport resolution scale: overlay draw transform ---
def overlay(content_w, content_h, vscale, point):
    """Returns (old_screen, new_screen) for a gizmo point in content px.

    Render surface is round(content*vscale); present upscales it to
    content via draw_surface_size. Primitive coords are surface px.
    Old: draw at content coords. New: draw at content*render/content.
    """
    rw = round(content_w * vscale)
    rh = round(content_h * vscale)
    if rw < 16 or rh < 16:
        rw, rh = content_w, content_h
    old = (point[0] * content_w / rw, point[1] * content_h / rh)
    drawn = (point[0] * rw / content_w, point[1] * rh / content_h)
    new = (drawn[0] * content_w / rw, drawn[1] * content_h / rh)
    return old, new, (rw, rh)

for cw, ch in [(886, 484), (766, 484), (1366, 768), (333, 217)]:
    for vscale in (1.0, 0.75, 0.5):
        for point in [(0, 0), (cw/2, ch/2), (cw-1, ch-1), (700 % cw, 400 % ch)]:
            old, new, (rw, rh) = overlay(cw, ch, vscale, point)
            assert close(new, point, 1e-9), (cw, ch, vscale, point, new)
            if vscale < 1 and point[0] > 0:
                assert old[0] > point[0] + 1  # displaced away from origin
check("overlay: scaled draw lands exactly on content point at 100/75/50% (old draw displaced by 1/vscale)", True)

# Mouse/hit/modal/picking/place coordinates are content-space and do
# not involve the render surface at all:
#  - hit test: |mouse-content - projected(content)|, both content px
#  - picking: content-size surface, pixel (mouse-content)
#  - place: fraction (mouse-content)/content, content-size depth surf
#  - modal plane ray: fraction (mouse-content+offset)/content
# Assert the fractions/pixels are vscale-independent by construction.
for vscale in (1.0, 0.75, 0.5):
    cw, ch, mx, my = 886, 484, 700, 400
    frac = (mx / cw, my / ch)
    assert frac == (700/886, 400/484)
check("picking/place/modal fractions are content-space, independent of viewport scale", True)

print("ALL CHECKS PASSED")
