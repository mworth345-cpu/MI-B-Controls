#!/usr/bin/env python3
"""v23: overlays off hides gizmos/guides, Blender controls still work.

Brooks 2026-12-27: "on overlay mode disabled it should not show any
guidlines or gizmo's. But it should still make the blender controls
work". v18 made the modal block run with overlays off but let the
modal gizmo, axis guides and pivot marker draw.

Model: per-frame draw decisions for overlay on/off x idle/modal/GG/
box-select. Source checks pin the flag wiring and that modal
begin/update paths stay ungated by the overlay toggle.

Run: python3 tools/overlay_hidden_modal_sim.py
"""
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
fails = []


def check(name, cond):
    print(("PASS " if cond else "FAIL ") + name)
    if not cond:
        fails.append(name)


def read(rel):
    return (ROOT / rel).read_text()


# --- model of view_update_surface + gizmo_show decisions ---
def frame(overlays, modal=False, pending=False, gg=False, box=False,
          blender=True, gizmo_setting=0, always=False):
    blender_active = blender and (pending or modal or box or gg)
    block_runs = overlays or blender_active
    overlay_hidden = not overlays
    gizmo_show = (not overlay_hidden) and gizmo_setting != 2
    return {
        "block": block_runs,
        "modal_begin": block_runs and pending,
        "modal_update": block_runs and modal,
        "gg_update": gg,  # app_place step, not draw-gated
        "box_logic": block_runs and box,
        "gizmo_draw": block_runs and (overlays or modal or always) and gizmo_show,
        "guides": block_runs and overlays and (modal or gg),
        "marker": block_runs and overlays and modal,
        "box_rect": block_runs and box and not overlay_hidden,
        "shapes": block_runs and overlays,
    }


off_modal = frame(False, modal=True)
check("overlay off + modal: update runs", off_modal["modal_update"])
check("overlay off + modal: no gizmo", not off_modal["gizmo_draw"])
check("overlay off + modal: no guides/marker",
      not off_modal["guides"] and not off_modal["marker"])
check("overlay off + pending: modal begins",
      frame(False, pending=True)["modal_begin"])
check("overlay off + GG: placing runs, no guides",
      frame(False, gg=True)["gg_update"] and not frame(False, gg=True)["guides"])
check("overlay off + box: logic runs, no rectangle",
      frame(False, box=True)["box_logic"] and not frame(False, box=True)["box_rect"])
check("overlay off + Always gizmo: hidden",
      not frame(False, modal=True, gizmo_setting=1, always=True)["gizmo_draw"])
check("overlay off idle: block idle, nothing drawn",
      not frame(False)["block"] and not frame(False)["gizmo_draw"])
on_modal = frame(True, modal=True)
check("overlay on + modal: gizmo+guides+marker draw",
      on_modal["gizmo_draw"] and on_modal["guides"] and on_modal["marker"])
check("overlay on idle: gizmo+shapes draw",
      frame(True)["gizmo_draw"] and frame(True)["shapes"])
check("overlay on + box: rectangle draws", frame(True, box=True)["box_rect"])

# --- source wiring ---
surface = read("GmProject/scripts/view_update_surface/view_update_surface.gml")
check("surface sets overlay flag from view.gizmos",
      "view_control_overlay_hidden = !view.gizmos" in surface)
check("surface resets overlay flag after block",
      "view_control_overlay_hidden = false // v23" in surface)
check("modal block still runs overlay-off (blender_active)",
      "if (view.gizmos || blender_active)" in surface)
check("modal begin ungated by overlay",
      "view_control_modal_begin(view_control_modal_pending, view)" in surface)
check("controls run during modal overlay-off",
      "(view.gizmos || view_control_modal)" in surface)
check("guides gated on view.gizmos",
      "if (view.gizmos && setting_axis_guides" in surface)
check("pivot marker gated on view.gizmos",
      "if (view.gizmos && tl_edit.value_type[e_value_type.TRANSFORM_POS])" in surface)
check("shapes/selection still overlay-only",
      "if (view.gizmos && tl_edit_amount > 0)" in surface)

vis = read("GmProject/scripts/view_control_gizmo_visibility/view_control_gizmo_visibility.gml")
show = vis[vis.index("function view_control_gizmo_show"):]
check("gizmo_show: overlay hidden returns false first",
      show.index("view_control_overlay_hidden") < show.index("setting_hide_gizmos_modal"))

modal = read("GmProject/scripts/view_control_modal/view_control_modal.gml")
bend = modal[modal.index("function view_control_bend_guides_draw"):]
check("bend guides hidden overlay-off",
      "if (view_control_overlay_hidden)" in bend[:400])
box = modal[modal.index("function view_control_box_select_update"):]
check("box rectangle hidden overlay-off, logic after it",
      "if (!view_control_overlay_hidden)" in box
      and box.index("if (!view_control_overlay_hidden)")
      < box.index("keyboard_check_pressed(vk_escape) || mouse_right_pressed"))

startup = read("GmProject/scripts/app_startup_interface_views/app_startup_interface_views.gml")
check("overlay flag initialised false",
      "view_control_overlay_hidden = false" in startup)

# trackball + scale notches already key off gizmo_show/hidden flag
rotate = read("GmProject/scripts/view_control_rotate/view_control_rotate.gml")
check("trackball ring gated on gizmo_show",
      "if (setting_trackball_gizmo && gizmo_show)" in rotate)
scale_all = read("GmProject/scripts/view_control_scale_all/view_control_scale_all.gml")
check("scale notches gated on hidden flag",
      "else if (!view_control_gizmo_draw_hidden)" in scale_all)

print()
if fails:
    print(f"{len(fails)} FAILURES")
    sys.exit(1)
print("ALL PASS")
