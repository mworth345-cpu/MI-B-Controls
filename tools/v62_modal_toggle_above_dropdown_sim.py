#!/usr/bin/env python3
"""v62: Blender modal toggle directly above gizmos/guides dropdown."""
import pathlib
R = pathlib.Path(__file__).resolve().parent.parent
tab = (R / "GmProject/scripts/tab_settings_controls/tab_settings_controls.gml").read_text()
ok = []
def chk(n, c): ok.append(bool(c)); print(("PASS " if c else "FAIL ") + n)

toggle = 'draw_switch("settingsblendermodalcontrols"'
dropdown_guard = "\tif (setting_blender_modal_controls)\n\t{\n\t\ttab_control_switch()\n\t\tdraw_button_collapse(\"gizmosguides\""
chk("toggle drawn exactly once", tab.count(toggle) == 1)
chk("toggle after motion path number scale",
    tab.index('draw_dragger("settingsmotionpathnumberscale"') < tab.index(toggle))
chk("toggle directly above dropdown guard",
    tab.index(toggle) < tab.index(dropdown_guard)
    and tab[tab.index(toggle):tab.index(dropdown_guard)].count("tab_next()") == 1
    and "draw_switch" not in tab[tab.index(toggle) + len(toggle):tab.index(dropdown_guard)]
    and "draw_dragger" not in tab[tab.index(toggle):tab.index(dropdown_guard)])
chk("dropdown still hidden when modal controls off", dropdown_guard in tab)
chk("restore controls still below dropdown",
    tab.index('draw_button_collapse("gizmosguides"') < tab.index("settingscontrolsrestoredefaults"))
chk("brace balance", tab.count("{") == tab.count("}"))
print("ALL PASS" if all(ok) else "FAILURES")
raise SystemExit(0 if all(ok) else 1)
