#!/usr/bin/env python3
"""v47: forced compatibility for newer project formats (Brooks).

Stock project_load_start refused any format > project_format (34)
with a modal "made using a newer version" error, so HCl (35) and
Vexel (45) projects would not open at all. Now they open anyway
after an OK/Cancel warning dialog (v48; OK proceeds, Cancel
aborts the import): unknown value names are already ignored by
project_load_values, and every load_format check in the JSON load
path is a >= / < threshold, so a newer file takes the newest
known path. Saving still writes format 34, dropping newer data.
"""
import json
import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parent.parent
G = ROOT / "GmProject" / "scripts"

PROJECT_FORMAT = 34          # e_project.FORMAT_200_PRE_5 (macros.gml)
FORMAT_110_PRE_1 = 24        # oldest JSON format accepted

# --- model: old gate vs new gate ---
def load(fmt, forced):
    """Returns (opens, warned)."""
    if fmt > PROJECT_FORMAT:
        return (True, True) if forced else (False, False)
    if fmt < FORMAT_110_PRE_1:
        return (False, False)          # too old: still refused
    return (True, False)

assert load(34, forced=False) == (True, False)    # ours: opens, no warning
assert load(35, forced=False) == (False, False)   # HCl before: refused
assert load(45, forced=False) == (False, False)   # Vexel before: refused
assert load(35, forced=True) == (True, True)      # HCl now: opens + warning
assert load(45, forced=True) == (True, True)      # Vexel now: opens + warning
assert load(99, forced=True) == (True, True)      # any future format too
assert load(33, forced=True) == (True, False)     # older JSON: no warning
assert load(23, forced=True) == (False, False)    # pre-JSON: still refused

# --- source: the gate in project_load_start ---
src = (G / "project_load_start/project_load_start.gml").read_text()
assert "if (load_format > project_format)" in src
assert 'error("erroropenprojectnewer")' not in src       # modal refusal gone
newer_block = src[src.index("if (load_format > project_format)"):
                  src.index("else if (load_format < e_project.FORMAT_110_PRE_1)")]
# v48: OK proceeds, Cancel aborts (return null, map destroyed)
assert 'show_message_ext("Mine-imator", text_get("alertforcedcompatibility"), "OK", "", text_get("questioncancel"))' in newer_block
assert "if (res != 0)" in newer_block
assert "return null" in newer_block and "ds_map_destroy(map)" in newer_block
# too-old refusal untouched, map still returned for newer files
assert 'error("errorfilecorrupted")' in src
assert src.rstrip().endswith("return map\n}")
assert src.count("{") == src.count("}")

# load_format keeps the file's real format (not clamped), so every
# >= threshold in the load path takes the newest known branch
assert "load_format = map[?\"format\"];" in src
assert not re.search(r"load_format\s*=\s*project_format", src)

# --- why forcing is safe enough: unknown values are ignored ---
vals = (G / "project_load_values/project_load_values.gml").read_text()
assert "ds_list_find_index(value_name_list" in vals
assert "if (index >= 0)" in vals          # unknown names skipped, no crash

# no JSON load-path script equality-checks a format newer than the
# legacy range (a == 34-style check would misfire on 35/45)
for path in G.glob("project_load*/project_load*.gml"):
    if "legacy" in path.parent.name:
        continue
    for m in re.finditer(r"load_format\s*=\s*e_project\.(\w+)", path.read_text()):
        assert m.group(1) in ("FORMAT_110_PRE_1",), (path, m.group(1))

# --- language: key exists under alert/ and flattens to the used key ---
lang = json.loads((ROOT / "GmProject/datafiles/Data/Languages/english.milanguage").read_text())
text = lang["alert/"]["forcedcompatibility"]
assert "newer version of Mine-imator" in text
assert "Forced compatibility is enabled" in text
assert text == "This file was made with a newer version of Mine-imator. Forced compatibility is enabled .( some things may break.)"
# flatten rule (alert/ + forcedcompatibility -> alertforcedcompatibility)
# matches existing pairs, e.g. alert/newassets -> alertnewassets
assert "newassets" in lang["alert/"]

# --- saving still writes our format (warning's "lost when saving") ---
save = (G / "project_save_start/project_save_start.gml").read_text()
assert 'json_save_var("format", project_format)' in save
macros = (G / "macros/macros.gml").read_text()
assert re.search(r"#macro project_format\s+e_project\.FORMAT_200_PRE_5", macros)

print("v47 forced compatibility sim: ALL PASS")
