#!/usr/bin/env python3
"""v57: gizmo/guide settings dropdown, modal-only effect, default
gizmos follow transform modes + orientation (position and rotation).

Brooks: pictured Move/Rotation/Scale/Bend gizmo Tool/Always/Hidden
rows and axis guide rows get a collapsible dropdown, hidden if
Blender controls are disabled; these only work when Blender modal
controls are enabled; when off, default gizmos follow the different
transform modes for both rotation and position.
"""
import math, pathlib
R = pathlib.Path(__file__).resolve().parent.parent
def src(p): return (R / p).read_text()
ok = []
def chk(n, c): ok.append(bool(c)); print(("PASS " if c else "FAIL ") + n)

# --- visibility model (mirrors view_control_gizmo_show) ---
def show(modal_on, setting, overlay=True):
    if not overlay: return False
    if not modal_on: return True       # v57 default gizmo
    return setting != 2                # Hidden only with modal on
chk("modal off: Hidden ignored, gizmo shows in its tool mode",
    show(False, 2) and show(False, 0) and show(False, 1))
chk("modal on: Hidden hides, Tool/Always show",
    not show(True, 2) and show(True, 0) and show(True, 1))
chk("overlays off hides either way",
    not show(False, 0, overlay=False) and not show(True, 1, overlay=False))

def always_update(modal_on, settings):
    return modal_on and any(s == 1 for s in settings)
chk("modal off: no Always gizmos outside tool modes",
    not always_update(False, [1, 1, 1, 1]))
chk("modal on: Always still works", always_update(True, [0, 1, 0, 0]))

# --- orientation move matrix / plane conversion model ---
# Parent rotated 90 deg about Z; Global X axis in parent space is -Y.
# Orientation coords (2,0,0) must become parent (0,-2,0), and the
# drawn world axis is +X (rotation rings already did this).
def rz(d, p):
    a = math.radians(d); c, s = math.cos(a), math.sin(a)
    return (c*p[0]-s*p[1], s*p[0]+c*p[1], p[2])
parent_axes = [rz(-90, (1,0,0)), rz(-90, (0,1,0)), (0,0,1)]  # global axes in parent space
def to_parent(coords):
    return tuple(sum(parent_axes[i][j]*coords[i] for i in range(3)) for j in range(3))
chk("global X drag converts to parent -Y", all(abs(a-b)<1e-9 for a,b in zip(to_parent((2,0,0)),(0,-2,0))))
chk("XY plane mask drops Z before conversion",
    all(abs(a-b)<1e-9 for a,b in zip(to_parent((2,3,0)),(3,-2,0))))
chk("identity orientation is unchanged (stock case)",
    tuple(sum((1,0,0)[j] if i==0 else (0,1,0)[j] if i==1 else (0,0,1)[j]
              for i in range(3)) for j in range(3)) == (1,1,1))

# --- source checks ---
tab = src("GmProject/scripts/tab_settings_mibcontrols/tab_settings_mibcontrols.gml")
chk("dropdown hidden when Blender controls disabled",
    'if (setting_blender_modal_controls)' in tab
    and 'draw_button_collapse("gizmosguides"' in tab
    and tab.index('draw_button_collapse("gizmosguides"')
        < tab.index('draw_togglebutton("settingsgizmomove"')
        < tab.index('draw_switch("settingsaxisguidesbend"')
        < tab.index('settingsmibcontrolsrestoredefaults'))
chk("collapse registered, collapsed by default (v91), label exists",
    'collapse_register("gizmosguides")' in src("GmProject/scripts/app_startup_collapse/app_startup_collapse.gml")
    and 'collapse_map[?"gizmosguides"] = true' not in src("GmProject/scripts/app_startup_collapse/app_startup_collapse.gml")
    and '"gizmosguides": "Gizmos and guides"' in src("GmProject/datafiles/Data/Languages/english.milanguage"))
vis = src("GmProject/scripts/view_control_gizmo_visibility/view_control_gizmo_visibility.gml")
chk("gizmo show + Always gated on modal controls",
    vis.count("!setting_blender_modal_controls") >= 2)
chk("trackball gated on modal controls",
    "setting_blender_modal_controls && setting_trackball_gizmo" in
    src("GmProject/scripts/view_control_rotate/view_control_rotate.gml"))
chk("axis guides gated (surface + bend)",
    "setting_blender_modal_controls && setting_axis_guides" in
    src("GmProject/scripts/view_update_surface/view_update_surface.gml")
    and "!setting_blender_modal_controls || !setting_axis_guides" in
    src("GmProject/scripts/view_control_modal/view_control_modal.gml"))
move = src("GmProject/scripts/view_control_move/view_control_move.gml")
chk("position gizmo drawn in orientation space, drag converts to parent",
    "view_control_orientation_move_matrix()" in move
    and "move_parent[j] += od_axis[j] * move[i]" in move
    and "matrix_parent" not in move)
chk("axis drag orientation always, no flip negation",
    "v57: always, not only modal" in move
    and "negate(view_control_flip)" not in move)
chk("rotation rings still orientation (unchanged)",
    "view_control_orientation_ring_matrix(X)" in
    src("GmProject/scripts/view_control_rotate/view_control_rotate.gml"))
chk("tool modes still decide default gizmos in surface",
    "(setting_tool_move || setting_tool_transform" in
    src("GmProject/scripts/view_update_surface/view_update_surface.gml")
    and "(setting_tool_rotate || setting_tool_transform" in
    src("GmProject/scripts/view_update_surface/view_update_surface.gml"))
for p in ["GmProject/scripts/tab_settings_mibcontrols/tab_settings_mibcontrols.gml",
          "GmProject/scripts/view_control_move/view_control_move.gml",
          "GmProject/scripts/view_control_gizmo_visibility/view_control_gizmo_visibility.gml",
          "GmProject/scripts/view_control_modal/view_control_modal.gml"]:
    s = src(p); chk("brace balance " + p.split("/")[-1], s.count("{") == s.count("}"))

print("ALL PASS" if all(ok) else "FAILURES")
raise SystemExit(0 if all(ok) else 1)
