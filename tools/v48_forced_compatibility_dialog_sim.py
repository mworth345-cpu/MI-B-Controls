#!/usr/bin/env python3
"""v48: forced-compatibility warning is Brooks's exact text with
OK / Cancel buttons; Cancel cancels the import.

v47 showed a non-blocking toast and always opened the file.
Brooks asked for the exact wording below and an OK button or a
Cancel button which cancels the import. project_load_start now
shows show_message_ext("Mine-imator", text, "OK", "", "Cancel");
any result other than OK (Cancel, X, Esc) destroys the map and
returns null, which every caller already treats as "do not
load" -- and project_reset only runs after a successful
project_load_start, so cancelling leaves the current project
untouched. show_message_ext (C++) now skips empty button labels
(so the dialog shows exactly OK + Cancel) and returns the
pressed button's index explicitly, X/Esc acting as button3;
existing 3-button callers (Save/Don't save/Cancel) keep 0/1/2.
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
G = ROOT / "GmProject" / "scripts"

EXACT = ("This file was made with a newer version of Mine-imator. "
         "Forced compatibility is enabled .( some things may break.)")

# --- model: dialog result -> import proceeds? ---
def proceeds(fmt, res):
    if fmt > 34:                      # newer: dialog shown
        return res == 0               # only OK proceeds
    return True                       # ours/older: no dialog

assert proceeds(35, 0) and proceeds(45, 0)          # OK opens HCl/Vexel
assert not proceeds(35, 2) and not proceeds(45, 2)  # Cancel aborts
assert not proceeds(35, -1)                          # X/Esc aborts
assert proceeds(34, 2) and proceeds(33, 2)           # no dialog, opens

# --- exact wording in the language file, no placeholders ---
lang = json.loads((ROOT / "GmProject/datafiles/Data/Languages/english.milanguage").read_text())
assert lang["alert/"]["forcedcompatibility"] == EXACT
assert lang["question/"]["cancel"] == "Cancel"

# --- GML gate ---
src = (G / "project_load_start/project_load_start.gml").read_text()
block = src[src.index("if (load_format > project_format)"):
            src.index("else if (load_format < e_project.FORMAT_110_PRE_1)")]
assert 'show_message_ext("Mine-imator", text_get("alertforcedcompatibility"), "OK", "", text_get("questioncancel"))' in block
assert "toast_new" not in block                       # toast replaced
assert "if (res != 0)" in block
cancel = block[block.index("if (res != 0)"):]
assert "ds_map_destroy(map)" in cancel and "return null" in cancel
assert src.count("{") == src.count("}")

# --- every caller aborts on null; reset happens only after load ---
for name in ("project_load", "asset_load", "particles_load",
             "action_tl_keyframes_load_file",
             "action_project_render_import", "action_reset_render_settings"):
    s = (G / f"{name}/{name}.gml").read_text()
    i = s.index("project_load_start(fn)")
    assert "= null)" in s[i:i + 200], name
proj = (G / "project_load/project_load.gml").read_text()
assert proj.index("project_load_start(fn)") < proj.index("project_reset()")

# --- C++ dialog: empty label skipped, explicit index, X = button3 ---
cpp = (ROOT / "CppProject/Gml/UtilFunc.cpp").read_text()
fn = cpp[cpp.index("IntType show_message_ext"):cpp.index("struct QMessageBoxNoEsc")]
assert "button1.IsEmpty() ? nullptr" in fn
assert "button2.IsEmpty() ? nullptr" in fn
assert "button3.IsEmpty() ? nullptr" in fn
assert "msg.clickedButton() == btn1" in fn and "return 0;" in fn
assert "msg.clickedButton() == btn2" in fn and "return 1;" in fn
assert fn.rstrip().endswith("return 2;\n\t}")          # X/Esc -> button3
assert "return msg.result();" not in fn
assert fn.count("{") == fn.count("}")

# existing 3-button callers still get 0/1/else
for name in ("action_toolbar_open", "action_toolbar_new",
             "app_event_game_end", "action_setting_home_screen"):
    s = (G / f"{name}/{name}.gml").read_text()
    assert 'text_get("questionsave")' in s and "res == 0" in s, name

# GML fallback contract documented
util = (G / "util_cpp/util_cpp.gml").read_text()
assert 'button2 = "" gives a two-button dialog' in util

print("v48 forced compatibility dialog sim: ALL PASS")
