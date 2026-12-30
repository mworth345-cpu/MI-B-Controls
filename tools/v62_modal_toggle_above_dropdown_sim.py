#!/usr/bin/env python3
"""v62: Blender modal toggle above gizmos/guides dropdown.
v91: both moved to the MI B-Controls tab; toggle is the gate at
the top of the Blender Controls group, gizmos group follows."""
import pathlib
R = pathlib.Path(__file__).resolve().parent.parent
tab = (R / "GmProject/scripts/tab_settings_mibcontrols/tab_settings_mibcontrols.gml").read_text()
ok = []
def chk(n, c): ok.append(bool(c)); print(("PASS " if c else "FAIL ") + n)

toggle = 'draw_switch("settingsblendermodalcontrols"'
chk("toggle drawn exactly once", tab.count(toggle) == 1)
chk("toggle is first control in Blender Controls group",
    tab.index('"settingsblendercontrols"') < tab.index(toggle) < tab.index('settingsinvertfreerotation'))
chk("gizmos dropdown after Blender group, hidden when modal off",
    tab.index(toggle) < tab.index('draw_button_collapse("gizmosguides"')
    and 'if (setting_blender_modal_controls)' in tab)
chk("restore defaults below dropdown",
    tab.index('draw_button_collapse("gizmosguides"') < tab.index("settingsmibcontrolsrestoredefaults"))
chk("brace balance", tab.count("{") == tab.count("}"))
print("ALL PASS" if all(ok) else "FAILURES")
raise SystemExit(0 if all(ok) else 1)
