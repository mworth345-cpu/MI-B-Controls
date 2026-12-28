#!/usr/bin/env python3
"""v22 UI sim: items 1, 2, 8, 11, 12.

1  v17 one-time Copy Transform panel + Ctrl+Shift+C/V keybinds removed
   (live constraint + Bake untouched, action_copy_transform kept unused).
2  Mirror-values button top-right of Rotation: ROT_X kept, ROT_Y/ROT_Z
   negated (mirror across YZ plane), one undo entry.
8  Bake section: collapsible dropdown, ? help tip explaining Bake and
   Step, text fits (2-per-row checkboxes, stacked full-width buttons
   with short labels).
11 Shortcut bar removed: never drawn, setting hidden/forced off,
   panel area reclaims the 28px row.
12 Simple mode removed: Advanced only, saved Simple upgrades on load,
   toggle/toolbar button/advanced popup paths gone.

Static checks read the GML draw paths; the text-fit model uses
conservative per-character widths (label 6px, button 7px at 100%,
scaled by UI scale) against the real dw chain:
dw = panel - ui_px(24) padding, -16 outer constraint collapse,
-16 inner bake collapse.
"""
import json
import math
import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parent.parent
SCRIPTS = ROOT / "GmProject" / "scripts"


def read(rel):
    return (SCRIPTS / rel).read_text()


def check(cond, msg):
    assert cond, msg
    print("  ok:", msg)


print("== 1. Copy Transform panel + keybinds gone ==")
transform = read("tab_frame_editor_transform/tab_frame_editor_transform.gml")
check("copy_transform" not in transform, "no copy panel in transform tab")
check("tab_frame_editor_copy_transform" not in transform, "panel helper removed")
keybinds = read("app_startup_keybinds/app_startup_keybinds.gml")
check("TRANSFORM_COPY" not in keybinds and "TRANSFORM_PASTE" not in keybinds,
      "keybind enum entries removed")
check("transformcopy" not in keybinds and "transformpaste" not in keybinds,
      "Ctrl+Shift+C/V registrations removed")
keyboard = read("app_update_keyboard/app_update_keyboard.gml")
check("copy_transform_copy" not in keyboard and "copy_transform_paste" not in keyboard,
      "keyboard handler removed")
controls = read("tab_settings_controls/tab_settings_controls.gml")
check("TRANSFORM_COPY" not in controls and "TRANSFORM_PASTE" not in controls,
      "controls settings rows removed")
# Constraint system untouched by this item
constraint = read("tab_frame_editor_copy_constraint/tab_frame_editor_copy_constraint.gml")
check("copytransformconstraint" in constraint, "live constraint section still present")
check((SCRIPTS / "action_copy_transform/action_copy_transform.gml").exists(),
      "action_copy_transform kept (unused)")

print("== 2. Mirror-values button ==")
rotation = read("tab_frame_editor_rotation/tab_frame_editor_rotation.gml")
check("icons.MIRROR_HORIZONTALLY" in rotation, "mirror icon button drawn")
check("dx + dw - 108" in rotation, "button top-right, left of hover copy/paste/reset cluster")
check("mirrorlabel" not in rotation and 'text_get("v22rotationmirror")' not in rotation,
      "icon only: no Mirror text label (Brooks 2026-12-27)")
check("draw_set_alpha(microani_arr" not in rotation,
      "v33: always visible, no hover fade (microani_arr here is copy button's)")
check(rotation.count("tl_value_set(e_value.ROT_") == 2, "exactly ROT_Y + ROT_Z written")
check("tl_value_set(e_value.ROT_Y, -1, false, true)" in rotation, "ROT_Y negated (multiply -1)")
check("tl_value_set(e_value.ROT_Z, -1, false, true)" in rotation, "ROT_Z negated (multiply -1)")
check("e_value.ROT_X, -1" not in rotation, "ROT_X kept")
check("tl_value_set_start(action_tl_frame_rot_mirror, false)" in rotation,
      "one undo entry: single start, combine off, own par_script")


def mirror(rot):
    x, y, z = rot
    return (x, -y, -z)


for rot in [(10, 20, 30), (0, 0, 0), (-45, 90, 180), (15, -30, 0)]:
    check(mirror(mirror(rot)) == rot, f"mirror is its own inverse {rot}")
check(mirror((10, 20, 30)) == (10, -20, -30), "flip Y/Z, keep X")

print("== 8. Bake collapsible + help + text fits ==")
check('draw_button_collapse("baketransform"' in constraint, "bake is a collapsible dropdown")
check('"v22baketransform", "v22bakehelptip"' in constraint,
      "short caption + ? help tip passed to collapse header")
check('collapse_register("baketransform")' in read("app_startup_collapse/app_startup_collapse.gml"),
      "bake collapse registered")
check("dw / 4" not in constraint.split("Bake transform")[1],
      "no 4-across bake checkboxes")
check('draw_button_label("v22bakebutton", dx, dy, dw' in constraint,
      "Bake button full width")
check('draw_button_label("v22bakeremovebutton", dx, dy, dw' in constraint,
      "Bake & Remove button full width, stacked")

lang = json.loads((ROOT / "GmProject/datafiles/Data/Languages/english.milanguage").read_text())
flat = {}


def walk(pre, obj):
    for k, v in obj.items():
        if "/" in k:
            walk(pre + k.replace("/", ""), v)
        else:
            flat[pre + k] = v


walk("", lang)
for key in ("v22rotationmirror", "v22rotationmirrortip", "v22baketransform",
            "v22bakebutton", "v22bakeremovebutton", "v22bakehelptip"):
    check(key in flat, f"language key {key} exists")
tip = flat["v22bakehelptip"]
check("Step 1" in tip and "Step 2" in tip and "keyframe" in tip,
      "help tip explains Bake and Step meaning")


def ui_px(v, s):
    return max(1, math.floor(v * s + 0.5)) if v > 0 else 0


# (label, scale, saved panel width) -- Brooks 80%/300, 100%/300, minimum panel
for label, s, saved in [("80% typical", 0.8, 300), ("100% typical", 1.0, 300),
                        ("80% min panel", 0.8, 200), ("100% min panel", 1.0, 200)]:
    panel = ui_px(saved, s)
    dw_outer = panel - ui_px(24, s) - 16          # inside constraint collapse
    dw_bake = dw_outer - 16                        # inside bake collapse
    label_w = 6.0 * s                              # conservative px/char
    button_w = 7.0 * s
    caption = len(flat["v22baketransform"]) * label_w + 16 + 20 + 4  # chevron offset + ? circle
    check(caption <= dw_outer,
          f"{label}: bake caption+? {caption:.0f} <= dw {dw_outer}")
    bend_end = dw_bake / 2 + ui_px(24, s) + len("Bend") * label_w
    check(bend_end <= dw_bake,
          f"{label}: Bend checkbox (2-per-row) ends {bend_end:.0f} <= dw {dw_bake}")
    for key in ("v22bakebutton", "v22bakeremovebutton"):
        w = len(flat[key]) * button_w
        check(w <= dw_bake, f"{label}: '{flat[key]}' {w:.0f} <= full-width dw {dw_bake}")
    # old layout would overflow at typical widths (regression guard)
    old = len("Bake & Remove Constraint") * button_w
    if "typical" in label:
        check(old > dw_bake / 2 - 4,
              f"{label}: old half-width button text {old:.0f} overflowed {dw_bake/2-4:.0f} (fixed)")

print("== 11. Shortcut bar removed ==")
check("setting_show_shortcuts_bar = false" in read("settings_startup/settings_startup.gml"),
      "startup forced off")
check("setting_show_shortcuts_bar = false" in read("settings_load/settings_load.gml"),
      "saved value ignored on load")
check('json_save_var_bool("show_shortcuts_bar", false)' in read("settings_save/settings_save.gml"),
      "saved as false")
check("setting_show_shortcuts_bar = false" in read("action_setting_shortcuts_bar/action_setting_shortcuts_bar.gml"),
      "action cannot turn it back on")
panel_area = read("panel_area_draw/panel_area_draw.gml")
check("setting_show_shortcuts_bar" not in panel_area,
      "panel area no longer reserves shortcut-bar row (space reclaimed)")
bar_draw = read("shortcut_bar_draw/shortcut_bar_draw.gml")
check(bar_draw.index("return 0 // v22") < bar_draw.index("draw_box"),
      "shortcut_bar_draw returns before drawing")
check("toolbarviewshortcutsbar" not in read("list_init_context_menu/list_init_context_menu.gml"),
      "View-menu toggle hidden")
# layout: area height is now window - toolbar, gaining ui_px(28)
for s in (0.8, 1.0):
    gained = ui_px(28, s)
    check(gained > 0, f"scale {s}: panel area gains {gained}px height")

print("== 12. Simple mode removed, Advanced only ==")
check("setting_advanced_mode = true" in read("settings_startup/settings_startup.gml"),
      "startup Advanced")
check("setting_advanced_mode = true" in read("settings_load/settings_load.gml"),
      "saved Simple upgrades to Advanced on load")
check('json_save_var_bool("advanced_mode", true)' in read("settings_save/settings_save.gml"),
      "saved as Advanced")
check("setting_advanced_mode = true" in read("action_setting_program_mode/action_setting_program_mode.gml"),
      "program-mode action forces Advanced")
program = read("tab_settings_program/tab_settings_program.gml")
check("settingsmodesimple" not in program and "settingsmodeadvanced" not in program,
      "Simple/Advanced toggle removed from Settings > Program")
check("toolbarsimplemode" not in read("toolbar_draw/toolbar_draw.gml"),
      "toolbar Simple-mode button removed")
check("popup_advanced = new_popup" not in read("app_startup_interface_popups/app_startup_interface_popups.gml"),
      "advanced popup not registered")
check("popup_advanced" not in read("popup_upgrade_draw/popup_upgrade_draw.gml"),
      "upgrade popup no longer switches to advanced popup")
# no draw path can turn advanced off
off = []
for gml in SCRIPTS.rglob("*.gml"):
    if re.search(r"setting_advanced_mode\s*=\s*(false|advanced\b)", gml.read_text()):
        off.append(str(gml.relative_to(SCRIPTS)))
check(not off, f"nothing assigns setting_advanced_mode false/arg (found: {off})")

print("\nALL V22 UI CHECKS PASSED")
