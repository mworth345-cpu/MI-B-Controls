#!/usr/bin/env python3
"""v23: Global/Individual header always visible + trackball default off.

Brooks 2026-12-27: orientation (Global/Local/View) and pivot
(Individual/Median/Active) header options must remain even when
Blender modal controls are disabled, the trackball gizmo must be
disabled by default, and the duplicate Settings buttons +
Alt+Space/Alt+. shortcuts are removed (accidental mixes) so the
header is the only place.

Model checks mirror settings_load's one-time migration (v22 saved
trackball_gizmo=true for everyone, so changing only the startup
default would never reach existing installs). Source checks pin
the header block ungated in view_draw and the settings wiring.

Run: python3 tools/header_orientation_pivot_sim.py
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


# --- trackball default-off migration model (settings_load) ---
def load_trackball(settings):
    if settings.get("trackball_gizmo_default_off", False):
        return settings.get("trackball_gizmo", False), True
    return False, True


check("fresh install: trackball off", load_trackball({}) == (False, True))
check("v22 saved-on: migrated off once",
      load_trackball({"trackball_gizmo": True}) == (False, True))
check("v22 saved-off: stays off",
      load_trackball({"trackball_gizmo": False}) == (False, True))
check("after migration user-on respected",
      load_trackball({"trackball_gizmo": True,
                      "trackball_gizmo_default_off": True}) == (True, True))
check("after migration user-off respected",
      load_trackball({"trackball_gizmo": False,
                      "trackball_gizmo_default_off": True}) == (False, True))
# migration is one-time: saving the migrated state then reloading a
# user re-enable must not force it off again
state = {"trackball_gizmo": True, "trackball_gizmo_default_off": True}
check("migration does not repeat", load_trackball(state)[0] is True)

# --- source: header ungated ---
view_draw = read("GmProject/scripts/view_draw/view_draw.gml")
header = view_draw[view_draw.index("Orientation + pivot in viewport header"):]
header = header[:header.index("// Camera name")]
check("header pivot button present", "action_setting_transform_pivot" in header)
check("header orientation button present",
      "action_setting_transform_orientation" in header)
check("header not gated on blender controls",
      "setting_blender_modal_controls" not in header)
check("header labels Global/Individual family",
      "settingsviewpivotindividual" in header
      and "settingsviewtransform" in header)

# pivot already drives gizmo drags regardless of modal setting:
# snapshot on ring press is unconditional
rotate_axis = read("GmProject/scripts/view_control_rotate_axis/view_control_rotate_axis.gml")
check("gizmo rotate pivot snapshot unconditional",
      "view_control_pivot_snapshot_take()" in rotate_axis
      and "setting_blender_modal_controls" not in rotate_axis)
# v23: Alt+Space / Alt+. cycles removed, Settings buttons removed
keyboard = read("GmProject/scripts/app_update_keyboard/app_update_keyboard.gml")
check("Alt+Space orientation cycle removed", "vk_space" not in keyboard)
check("Alt+. pivot cycle removed",
      'keyboard_check_pressed(ord("."))' not in keyboard)
controls_tab = read("GmProject/scripts/tab_settings_controls/tab_settings_controls.gml")
check("Settings orientation button removed",
      "settingstransformorientation" not in controls_tab)
check("Settings pivot button removed",
      "settingstransformpivot" not in controls_tab)
check("Settings blender-controls switch kept",
      "settingsblendermodalcontrols" in controls_tab)
lang = read("GmProject/datafiles/Data/Languages/english.milanguage")
check("tooltip no longer advertises Alt shortcuts",
      "Alt+Space" not in lang and "Alt+." not in lang)
# header actions still exist (sole entry point)
check("header orientation action kept",
      "view_control_orientation_cycle()" in
      read("GmProject/scripts/action_setting_transform_orientation/action_setting_transform_orientation.gml"))

# --- source: trackball default + migration wiring ---
startup = read("GmProject/scripts/settings_startup/settings_startup.gml")
check("startup trackball default false",
      "setting_trackball_gizmo = false" in startup)
check("startup migration marker defined",
      "setting_trackball_gizmo_default_off = true" in startup)
load = read("GmProject/scripts/settings_load/settings_load.gml")
check("load reads migration marker",
      'interfacemap[?"trackball_gizmo_default_off"]' in load)
check("load forces off once without marker",
      "setting_trackball_gizmo = false" in load)
save = read("GmProject/scripts/settings_save/settings_save.gml")
check("save persists trackball + marker",
      'json_save_var_bool("trackball_gizmo", setting_trackball_gizmo)' in save
      and 'json_save_var_bool("trackball_gizmo_default_off"' in save)
controls = read("GmProject/scripts/tab_settings_controls/tab_settings_controls.gml")
check("settings toggle still available",
      "action_setting_trackball_gizmo" in controls)



# --- v27: orientation/pivot FUNCTION ungated, not just header ---
# Brooks: modal tools disabled also disabled orientation/pivot and
# fell back to original Mine-imator behaviour.
modal = read("GmProject/scripts/view_control_modal/view_control_modal.gml")
check("v27 axis: no modal-off parent fallback",
      "setting_blender_modal_controls ? setting_transform_orientation : 2" not in modal
      and "var orient = setting_transform_orientation;" in modal)
check("v27 axis: stale Parent reads Global", "if (orient = 2)\n\t\torient = 0" in modal)
check("v27 rotate snapshot: Local per-object ungated",
      "!setting_blender_modal_controls" not in modal)
rot = read("GmProject/scripts/view_control_rotate/view_control_rotate.gml")
check("v27 rotate rings ungated",
      "if (setting_blender_modal_controls)" not in rot
      and rot.count("view_control_orientation_ring_matrix") == 3)
bend = read("GmProject/scripts/view_control_bend/view_control_bend.gml")
check("v27 bend rings ungated",
      "if (setting_blender_modal_controls)" not in bend
      and "view_control_orientation_ring_matrix(i)" in bend)
# pivot snapshot callers were already ungated; pin that
for rel in ("view_control_rotate_axis/view_control_rotate_axis.gml",
            "view_control_scale_axis/view_control_scale_axis.gml",
            "view_control_scale_all/view_control_scale_all.gml"):
    src = read("GmProject/scripts/" + rel)
    check("v27 pivot snapshot ungated: " + rel.split("/")[0],
          "view_control_pivot_snapshot_take()" in src
          and "setting_blender_modal_controls" not in src)
print("v27 orientation/pivot ungated checks done")
print("ALL PASS" if not fails else f"{len(fails)} FAILURES: {fails}")
sys.exit(1 if fails else 0)
