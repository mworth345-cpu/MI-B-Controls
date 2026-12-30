#!/usr/bin/env python3
"""v45 (Brooks): "make this a toggle in setting for the path freeze".
The v44 freeze-while-dragging is now Settings -> Controls ->
"Freeze motion path while dragging", default ON (v44 behaviour,
smooth dragging, path updates on release). OFF = never defer, the
path resamples live every drag frame (the v44 FPS cost) for a
live-updating path. Persisted like other settings; absent in old
saves -> default true.
"""
import pathlib
root = pathlib.Path(__file__).resolve().parent.parent
def rd(p): return (root / p).read_text()

# ---- model: defer decision mirrors the GML, now with the toggle ----
def defer(freeze=True, modal=False, gg=False, cursor=False, busy="",
          cache_tl=True, points=121):
    interacting = (modal or gg or cursor or busy == "rendercontrol"
                   or busy == "timelinemovekeyframes"
                   or busy[-4:] == "drag")
    return freeze and interacting and cache_tl and points > 0

# ON (default): exactly the v44 behaviour for every interaction
for kw in (dict(busy="rendercontrol"), dict(modal=True), dict(gg=True),
           dict(cursor=True), dict(busy="benddrag"),
           dict(busy="timelinemovekeyframes")):
    assert defer(freeze=True, **kw), kw
# OFF: never defers, whatever the interaction -> live resample
for kw in (dict(busy="rendercontrol"), dict(modal=True), dict(gg=True),
           dict(cursor=True), dict(busy="benddrag"),
           dict(busy="timelinemovekeyframes")):
    assert not defer(freeze=False, **kw), kw
# idle never defers either way; no cache still samples immediately
assert not defer(freeze=True) and not defer(freeze=False)
assert not defer(freeze=True, modal=True, points=0)
assert not defer(freeze=True, busy="rendercontrol", cache_tl=False)

# ---- source checks ----
view = rd("GmProject/scripts/view_update_surface/view_update_surface.gml")
# toggle is the first term of the defer expression
assert "var _mp_defer = setting_motion_path_freeze_drag && (view_control_modal" in view
assert view.count("setting_motion_path_freeze_drag") == 1  # only the gate
# v44 structure intact: gate before signature, v41 clear before gate
gate = view.index("if (!_mp_defer && tl_edit != null")
assert gate < view.index("var _sig =")
assert view.index("timeline_length <= 0") < gate
assert view.count("{") == view.count("}")

startup = rd("GmProject/scripts/settings_startup/settings_startup.gml")
assert "setting_motion_path_freeze_drag = true" in startup  # default ON

save = rd("GmProject/scripts/settings_save/settings_save.gml")
assert 'json_save_var_bool("motion_path_freeze_drag", setting_motion_path_freeze_drag)' in save
load = rd("GmProject/scripts/settings_load/settings_load.gml")
assert 'setting_motion_path_freeze_drag = value_get_real(interfacemap[?"motion_path_freeze_drag"], setting_motion_path_freeze_drag)' in load

action = rd("GmProject/scripts/action_setting_motion_path_freeze_drag/action_setting_motion_path_freeze_drag.gml")
assert "function action_setting_motion_path_freeze_drag(yes)" in action
assert "setting_motion_path_freeze_drag = yes" in action
assert action.count("{") == action.count("}")
yy = rd("GmProject/scripts/action_setting_motion_path_freeze_drag/action_setting_motion_path_freeze_drag.yy")
assert '"name": "action_setting_motion_path_freeze_drag"' in yy
yyp = rd("GmProject/Mine-imator.yyp")
assert yyp.count('"name":"action_setting_motion_path_freeze_drag"') == 1

ui = rd("GmProject/scripts/tab_settings_mibcontrols/tab_settings_mibcontrols.gml")
assert 'draw_switch("settingsmotionpathfreezedrag", dx, dy, setting_motion_path_freeze_drag, action_setting_motion_path_freeze_drag, "settingsmotionpathfreezedragtip")' in ui
# sits right after the trackball switch in Settings -> Controls
assert ui.index("settingstrackballgizmo") < ui.index("settingsmotionpathfreezedrag")
assert ui.count("{") == ui.count("}")

lang = rd("GmProject/datafiles/Data/Languages/english.milanguage")
# keys nest under "settings/" and flatten to settings<name>
assert '"motionpathfreezedrag": "Freeze motion path while dragging"' in lang
assert '"motionpathfreezedragtip":' in lang
settings_at = lang.rindex('"settings/": {', 0, lang.index('"motionpathfreezedrag"'))
assert settings_at < lang.index('"motionpathfreezedrag"')

print("v45 motion path freeze toggle sim: ALL PASS")
