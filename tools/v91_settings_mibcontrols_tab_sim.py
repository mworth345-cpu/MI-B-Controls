#!/usr/bin/env python3
"""v91: MI B-Controls settings tab + Viewport box-selects parent slider.
Model tests (slider/migration/threshold) + source wiring checks."""
import pathlib
root = pathlib.Path(__file__).resolve().parent.parent
def read(p): return (root/p).read_text()
mib = read('GmProject/scripts/tab_settings_mibcontrols/tab_settings_mibcontrols.gml')
controls = read('GmProject/scripts/tab_settings_controls/tab_settings_controls.gml')
program = read('GmProject/scripts/tab_settings_program/tab_settings_program.gml')
interface = read('GmProject/scripts/tab_settings_interface/tab_settings_interface.gml')
tabs = read('GmProject/scripts/app_startup_interface_tabs/app_startup_interface_tabs.gml')
collapse = read('GmProject/scripts/app_startup_collapse/app_startup_collapse.gml')
startup = read('GmProject/scripts/settings_startup/settings_startup.gml')
save = read('GmProject/scripts/settings_save/settings_save.gml')
load = read('GmProject/scripts/settings_load/settings_load.gml')
modal = read('GmProject/scripts/view_control_modal/view_control_modal.gml')
action = read('GmProject/scripts/action_setting_box_select_parent/action_setting_box_select_parent.gml')
restore = read('GmProject/scripts/action_restore_mibcontrols/action_restore_mibcontrols.gml')
lang = read('GmProject/datafiles/Data/Languages/english.milanguage')
yyp = read('GmProject/Mine-imator.yyp')
fails = []
def check(name, cond):
    print(('PASS ' if cond else 'FAIL ') + name)
    if not cond: fails.append(name)

# ---- Slider model: fraction 0.01-1, 1% steps, clamp ----
def slider(cur, val, add):
    return min(1, max(0.01, round((cur*add + val/100)*100)/100))
check('slider absolute 70 -> 0.7', slider(0.7, 70, 0) == 0.7)
check('slider absolute 1 -> 0.01', slider(0.7, 1, 0) == 0.01)
check('slider absolute 100 -> 1', slider(0.7, 100, 0) == 1)
check('slider clamps below 1', slider(0.7, -50, 0) == 0.01)
check('slider clamps above 100', slider(0.7, 250, 0) == 1)
check('slider typed delta adds', slider(0.7, 5, 1) == 0.75)
check('slider rounds to 1% steps', slider(0, 33.4, 0) == 0.33)

# ---- Migration model ----
def migrate(saved, marker):
    if marker: return min(1, max(0.01, saved))
    if saved is None: return 0.7
    return 0.7 if saved else 1
check('old on -> 70%', migrate(1, False) == 0.7)
check('old off -> 100%', migrate(0, False) == 1)
check('absent -> default 70%', migrate(None, False) == 0.7)
check('new 100% stays 100% (marker)', migrate(1, True) == 1)
check('new 1% stays 1%', migrate(0.01, True) == 0.01)
check('new value clamped', migrate(2, True) == 1 and migrate(0, True) == 0.01)

# ---- Threshold model ----
def parent_selected(inside, total, thresh):
    return total > 1 and inside/total >= thresh
check('70%: 7/10 selects parent', parent_selected(7, 10, 0.7))
check('70%: 6/10 does not', not parent_selected(6, 10, 0.7))
check('100%: 10/10 only', parent_selected(10, 10, 1) and not parent_selected(9, 10, 1))
check('1%: 1/10 selects parent', parent_selected(1, 10, 0.01))
check('single-part object never parent-swapped', not parent_selected(1, 1, 0.01))

# ---- Tab wiring / grouping order ----
check('tab registered', 'tab_add_category("settingsmibcontrols"' in tabs and 'tab_settings_mibcontrols' in tabs)
check('tab script in yyp', '"tab_settings_mibcontrols"' in yyp and '"action_restore_mibcontrols"' in yyp)
order = [mib.index(x) for x in ['"settingsblendercontrols"','"settingsgizmosguides"','"settingsgraphpreferences"','"settingsmotionpath"','"settingsperformance"','"settingsbridge"','action_restore_mibcontrols']]
check('group order blender/gizmos/graph/motion/performance/bridge/restore', order == sorted(order))
check('modal gate above invert/slider/trackball/chaotic',
      mib.index('settingsblendermodalcontrols') < mib.index('settingsinvertfreerotation') < mib.index('settingsboxselectparent') < mib.index('settingstrackballgizmo') < mib.index('settingschaoticpivotrotation'))
check('gizmos hidden when modal off', 'if (setting_blender_modal_controls)' in mib and 'collapse_map[?"gizmosguides"]' in mib)
check('graph group has live/resolution/thickness', all(x in mib for x in ['settingsgraphlivecurve','settingsgraphcurveresolution','settingsgraphcurvethickness']))
check('motion group freeze+number', 'settingsmotionpathfreezedrag' in mib and 'settingsmotionpathnumberscale' in mib)
check('performance viewport res+idle', 'settingsviewportresolutionscale' in mib and 'settingsidleframecap' in mib)
check('bridge mcp switch+tip', 'settingsmcpbridge' in mib and 'settingsmcpbridgetip' in mib)
check('textboxes on mib tab struct', all(x in tabs for x in ['tbx_box_select_parent','tbx_graph_curve_resolution','tbx_motion_path_number_scale']) and 'tab.mibcontrols.tbx_box_select_parent' in mib)

# ---- No duplicates in old tabs ----
moved = ['settingsinvertfreerotation','settingsboxselectparent','settingschaoticpivotrotation','settingstrackballgizmo',
         'settingsmotionpathfreezedrag','settingsmotionpathnumberscale','settingsblendermodalcontrols','settingsgizmosguides']
check('moved controls gone from Controls tab', all(x not in controls for x in moved))
check('graph+mcp gone from Program tab', all(x not in program for x in ['settingsgraphlivecurve','settingsmcpbridge','settingsgraphpreferences']))
check('perf gone from Interface, UI scale stays in Interface (Brooks)', 'settingsviewportresolutionscale' not in interface and 'settingsidleframecap' not in interface and 'settingsinterfacescale' in interface and 'settingsinterfacescale' not in mib and 'setting_interface_scale' not in mib)
check('restore controls stays in Controls', 'action_restore_controls' in controls)

# ---- Slider wiring ----
check('slider is draw_meter 1-100 default 70 snap 1',
      'draw_meter("settingsboxselectparent", dx, dy, dw, round(setting_box_select_parent * 100), 1, 100, 70, 1,' in mib)
check('action clamps 0.01-1 rounds 1%', 'clamp(round((setting_box_select_parent * add + val / 100) * 100) / 100, 0.01, 1)' in action)
check('startup default 0.7', 'setting_box_select_parent = 0.7' in startup)
check('modal uses slider threshold, no on/off gate',
      'inside / total >= setting_box_select_parent' in modal and 'if (setting_box_select_parent)' not in modal and '>= 0.7' not in modal)

# ---- Saved keys unchanged + migration wiring ----
for key in ['"box_select_parent"','"blender_modal_controls"','"invert_free_rotation"','"chaotic_pivot_rotation"',
            '"trackball_gizmo"','"graph_live_curve"','"graph_curve_resolution"','"mcp_bridge"',
            '"motion_path_freeze_drag"','"motion_path_number_scale"','"viewport_resolution_scale"','"idle_frame_cap"']:
    check('saved key kept '+key, key in save)
check('save writes fraction + slider marker', 'json_save_var("box_select_parent", setting_box_select_parent)' in save and '"box_select_parent_slider"' in save)
check('load migration on->0.7 off->1 marker->clamp',
      'box_select_parent_slider' in load and '? 0.7 : 1' in load and 'clamp(value_get_real(interfacemap[?"box_select_parent"]' in load)

# ---- Labels / stale tip ----
check('renamed label', '"boxselectparent": "Viewport box-selects parent"' in lang)
check('old label gone', 'Box select selects parent object' not in lang)
check('stale B tip fixed', 'B box-selects (Shift+B adds)' not in lang and 'Shift+B box-selects in the viewport (Ctrl adds)' in lang)
check('tab+group labels', all(x in lang for x in ['"mibcontrols": "MI B-CONTROLS"','"blendercontrols": "Blender Controls"','"motionpath": "Motion Path"','"performance": "Performance"','"bridge": "Bridge"','"graphpreferences": "Graph Editor"']))

# ---- Restore defaults covers all extras ----
for var in ['setting_blender_modal_controls = true','setting_invert_free_rotation = true','setting_box_select_parent = 0.7',
            'setting_trackball_gizmo = false','setting_chaotic_pivot_rotation = false','setting_gizmo_move = 0',
            'setting_axis_guides = true','setting_graph_live_curve = true','setting_graph_curve_resolution = 20',
            'setting_graph_curve_thickness = 2','setting_motion_path_freeze_drag = true','setting_motion_path_number_scale = 1',
            'setting_viewport_resolution_scale = 1','setting_idle_frame_cap = false','setting_mcp_bridge = false']:
    check('restore '+var, var in restore)
check('restore asks first', 'question(text_get("questionrestoremibcontrols"))' in restore)

# ---- Collapse defaults ----
check('collapse groups registered', all(x in collapse for x in ['collapse_register("mibblender")','collapse_register("mibmotionpath")','collapse_register("mibperformance")','collapse_register("mibbridge")']))
check('blender/graph/motion open, gizmos/perf/bridge closed',
      'collapse_map[?"mibblender"] = true' in collapse and 'collapse_map[?"graph"] = true' in collapse
      and 'collapse_map[?"gizmosguides"] = true' not in collapse and 'collapse_map[?"mibperformance"] = true' not in collapse)

# ---- Brace balance ----
for name, src in [('mib tab', mib), ('controls', controls), ('program', program), ('interface', interface), ('restore', restore), ('modal', modal)]:
    check(name+' braces balanced', src.count('{') == src.count('}'))

print('ALL PASS' if not fails else f'{len(fails)} FAILURES: {fails}')
raise SystemExit(1 if fails else 0)
