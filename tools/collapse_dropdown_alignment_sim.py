#!/usr/bin/env python3
"""Column dropdowns drifted right per header (Brooks v22 screenshot:
Copy position/rotation/scale/bend + Bake each a few px further right).

Root cause: draw_button_collapse indented dx by raw 16, but tab_next
(v9 metrics scaling) undid ui_px(16) -- 13 at Brooks's 80% UI scale --
net +3px per header, accumulating down any column of dropdowns.
tab_collapse_start/end used raw 16 too. Fix: ui_px(16) everywhere.
"""
import pathlib, re, sys
ROOT = pathlib.Path(__file__).resolve().parent.parent
fails = []
def check(name, cond):
    print(("PASS " if cond else "FAIL ") + name)
    if not cond: fails.append(name)

def ui_px(v, s): return max(1, round(v * s))

def column(scale, fixed, rows=5):
    """Outer collapse open, `rows` closed inner dropdown headers.
    Returns dx at each inner header label."""
    dx = 100.0
    indent = ui_px(16, scale) if fixed else 16
    dx += indent; dx -= ui_px(16, scale)      # outer header + tab_next
    dx += indent                              # tab_collapse_start
    xs = []
    for _ in range(rows):
        xs.append(dx)                         # header chevron at dx
        dx += indent; dx -= ui_px(16, scale)  # header indent + tab_next
    dx -= indent                              # tab_collapse_end
    return xs, dx

for s in (0.70, 0.80, 0.85, 1.00, 1.25):
    old, _ = column(s, fixed=False)
    new, end = column(s, fixed=True)
    if s < 1:
        check(f"old drifts right @{s:.0%} (+{old[-1]-old[0]:.0f}px over 5 rows)", old[-1] > old[0])
    if s > 1:
        check(f"old drifts left @{s:.0%} ({old[-1]-old[0]:.0f}px over 5 rows)", old[-1] < old[0])
    check(f"new aligned @{s:.0%}", len(set(new)) == 1)
    check(f"new dx restored after column @{s:.0%}", end == 100.0)

# Nested open dropdown: header, start, controls, end, next header aligned
def nested(scale):
    dx, xs = 100.0, []
    for _ in range(3):
        xs.append(dx)
        dx += ui_px(16, scale); dx -= ui_px(16, scale)  # header+tab_next
        dx += ui_px(16, scale)                          # start
        dx -= ui_px(16, scale)                          # end
    return xs
for s in (0.70, 0.80, 1.00, 1.25):
    check(f"nested open dropdowns aligned @{s:.0%}", len(set(nested(s))) == 1)

# Source: no raw-16 indent left in the three paired scripts
for f in ("draw_button_collapse", "tab_collapse_start", "tab_collapse_end", "tab_next"):
    src = (ROOT / f"GmProject/scripts/{f}/{f}.gml").read_text()
    check(f"{f}: ui_px(16) indent", "ui_px(16)" in src)
    check(f"{f}: no raw dx/dw 16", not re.search(r"d[xw] [+-]= 16\b", src))

print("ALL PASS" if not fails else f"{len(fails)} FAILURES")
sys.exit(1 if fails else 0)
