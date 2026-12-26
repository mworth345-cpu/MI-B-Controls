#!/usr/bin/env python3
"""Deterministic UI layout simulation for Mine-imator v9 metrics scaling.

v9 abandons surface scaling (v4-v8): the window surface, ortho,
window_get_width/height and mouse are ALWAYS physical pixels - one
coordinate space at every UI scale. The scale factor multiplies the
UI metrics themselves (ui_px() in app_startup_fonts.gml): panel
widths, row heights, font sizes, padding, header/timeline heights.
Fonts re-rasterise at the scaled point size, so text is crisp native
text, never a resampled bitmap.

Mirrors panel_area_draw's layout engine exactly (integer physical
pixels, desired panel size = clamp(ui_px(saved), ui_px(min),
ui_px(max)), saved sizes in 100% units).

Proves for 1366x768 at 70/80/90/100/125% (plus 75/110):
  * panel + view rects exactly partition the panel area
    (pairwise non-overlapping, union area == area, all in-window)
  * surface == window == mouse space (no dead strip, nothing
    off-screen: the v8 90% failure cannot occur by construction)
  * popups clamped inside the window
  * metrics at 80%: 300px panel -> 240, toolbar 28 -> 22,
    rows 24/20 -> 19/16, font 9pt -> 7.2pt, timeline header 32 -> 26
"""
import math

PHYS_W, PHYS_H = 1366, 768

def clamp(v, lo, hi): return max(lo, min(hi, v))

def ui_px(v, s):
    """Mirror GML ui_px(): round half up, min 1 for positive metrics."""
    if v <= 0: return 0
    return max(1, math.floor(v * s + 0.5))

def allocate(desired, budget, order):
    """desired: dict name->px. Proportional shrink + remainder, exact total."""
    alloc = dict(desired)
    total = sum(desired.values())
    if total > budget and total > 0:
        for k in desired:
            alloc[k] = math.floor(desired[k] * budget / total)
        rem = budget - sum(alloc.values())
        i = 0
        while rem > 0:
            k = order[i % len(order)]
            if alloc[k] < desired[k]:
                alloc[k] += 1; rem -= 1
            i += 1
            if i > 10000: break
    return alloc

def layout(s, sizes, tabs, W=PHYS_W, H=PHYS_H):
    """sizes are SAVED 100%-unit panel sizes; s is the UI scale.
    Returns (area, rects) in physical pixels. Mirrors GML engine."""
    toolbar = ui_px(28, s)
    ax, ay = 0, toolbar
    aw, ah = W, H - toolbar - ui_px(28, s)  # shortcut bar
    side = {k: (clamp(ui_px(sizes[k], s), ui_px(200, s), ui_px(640, s)) if tabs[k] else 0)
            for k in ("left", "left_secondary", "right_secondary", "right")}
    budget_w = max(0, aw - min(ui_px(320, s), math.floor(aw * 0.25)))
    side = allocate(side, budget_w,
                    ["right", "right_secondary", "left", "left_secondary"])
    vert = {"top": clamp(ui_px(sizes["top"], s), ui_px(50, s), ui_px(480, s)) if tabs["top"] else 0,
            "bottom": clamp(ui_px(sizes["bottom"], s), ui_px(32, s), ui_px(640, s)) if tabs["bottom"] else 0}
    budget_h = max(0, ah - min(ui_px(200, s), math.floor(ah * 0.3)))
    vert = allocate(vert, budget_h, ["bottom", "top"])
    L, L2, R2, R = side["left"], side["left_secondary"], side["right_secondary"], side["right"]
    T, B = vert["top"], vert["bottom"]
    mid_w = aw - L - R
    rects = {
        "left":            (ax, ay, L, ah),
        "left_secondary":  (ax + L, ay + T, L2, ah - T - B),
        "right_secondary": (ax + aw - R - R2, ay + T, R2, ah - T - B),
        "right":           (ax + aw - R, ay, R, ah),
        "top":             (ax + L, ay, mid_w, T),
        "bottom":          (ax + L, ay + ah - B, mid_w, B),
        "view":            (ax + L + L2, ay + T, aw - L - L2 - R2 - R, ah - T - B),
    }
    return (ax, ay, aw, ah), rects

def popup_rect(s, pw, ph, offx=0, offy=0, W=PHYS_W, H=PHYS_H):
    """pw/ph are 100% popup metrics; box is ui_px-scaled, clamped in-window."""
    bw = min(ui_px(pw, s), max(0, W - ui_px(16, s)))
    bh = clamp(ui_px(ph, s), 0, max(0, H - ui_px(16, s)))
    offx = clamp(offx, -max(0, (W - bw) / 2), max(0, (W - bw) / 2))
    offy = clamp(offy, -max(0, (H - bh) / 2), max(0, (H - bh) / 2))
    x = clamp(math.floor(offx) + W // 2 - bw // 2, 0, max(0, W - bw))
    y = clamp(math.floor(offy) + H // 2 - bh // 2, 0, max(0, H - bh))
    return (x, y, bw, bh)

def overlaps(a, b):
    return (a[0] < b[0] + b[2] and b[0] < a[0] + a[2] and
            a[1] < b[1] + b[3] and b[1] < a[1] + a[3] and
            a[2] > 0 and a[3] > 0 and b[2] > 0 and b[3] > 0)

def check(s, sizes, tabs, label, W=PHYS_W, H=PHYS_H):
    area, rects = layout(s, sizes, tabs, W, H)
    names = list(rects)
    for i, n in enumerate(names):
        x, y, w, h = rects[n]
        assert w >= 0 and h >= 0, (label, n, rects[n])
        assert x >= area[0] and y >= area[1], (label, n, rects[n], area)
        assert x + w <= area[0] + area[2] and y + h <= area[1] + area[3], (label, n, rects[n], area)
        for m in names[i + 1:]:
            assert not overlaps(rects[n], rects[m]), (label, n, m, rects[n], rects[m])
    union = sum(w * h for _, _, w, h in rects.values())
    assert union == area[2] * area[3], (label, union, area)
    # One coordinate space: toolbar + area + shortcut bar == physical
    # height exactly, area width == physical width. No dead strip.
    assert area[1] + area[3] + ui_px(28, s) == H, (label, area)
    assert area[2] == W, (label, area)
    return rects

DEFAULT_SIZES = dict(left=300, left_secondary=300, right_secondary=300,
                     right=300, top=205, bottom=300)
DEFAULT_TABS = dict(left=False, left_secondary=False, right_secondary=True,
                    right=True, top=False, bottom=True)
ALL_TABS = {k: True for k in DEFAULT_SIZES}
SCALES = (70, 75, 80, 90, 100, 110, 125)

print("v9 metrics scaling: surface/window/mouse always 1366x768 physical.")
print("Metrics per scale (panel 300, toolbar 28, rows 24/20 compact,")
print("font 9pt, timeline header 32, tab header 24, padding 12):")
for pct in SCALES:
    s = pct / 100
    print(f"  {pct:>3}% panel={ui_px(300,s)} toolbar={ui_px(28,s)} "
          f"rows={ui_px(24,s)}/{ui_px(20,s)} font={9*s:.2f}pt "
          f"tl_header={ui_px(32,s)} tab={ui_px(24,s)} pad={ui_px(12,s)} "
          f"label_h={max(6, math.floor(9*s+0.5))}")

print("\nv9 layout (default tabs, saved sizes 300/300/300):")
for pct in SCALES:
    s = pct / 100
    r = check(s, DEFAULT_SIZES, DEFAULT_TABS, f"default {pct}%")
    p = popup_rect(s, 550, 600, offx=9999, offy=9999)
    assert p[0] + p[2] <= PHYS_W and p[1] + p[3] <= PHYS_H
    print(f"  {pct:>3}% right={r['right']} right_secondary={r['right_secondary']} "
          f"bottom={r['bottom']} view={r['view']} popup550x600={p}  OK partition")

print("\nv9 layout (ALL six panels open, saved sizes 300, top 205):")
for pct in SCALES:
    s = pct / 100
    r = check(s, DEFAULT_SIZES, ALL_TABS, f"all {pct}%")
    print(f"  {pct:>3}% L={r['left'][2]} L2={r['left_secondary'][2]} "
          f"R2={r['right_secondary'][2]} R={r['right'][2]} top={r['top'][3]} "
          f"bottom={r['bottom'][3]} view={r['view'][2]}x{r['view'][3]}  OK partition")

print("\nv9 stress (huge saved sizes 900, tiny window, zero sizes):")
for s, W, H, sz in [(1.25, 1366, 768, dict.fromkeys(DEFAULT_SIZES, 900)),
                    (0.8, 800, 500, DEFAULT_SIZES),
                    (0.7, 1366, 768, dict.fromkeys(DEFAULT_SIZES, 0)),
                    (1.25, 640, 480, DEFAULT_SIZES),
                    (0.8, 1366, 768, dict.fromkeys(DEFAULT_SIZES, 640))]:
    r = check(s, sz, ALL_TABS, f"stress {s} {W}x{H}", W, H)
    print(f"  {int(s*100)}% {W}x{H} sizes={list(sz.values())[0]}: view={r['view']}  OK partition")

# 80% target numbers Brooks will see (default layout)
r = check(0.8, DEFAULT_SIZES, DEFAULT_TABS, "80% target")
assert r['right'][2] == 240 and r['right_secondary'][2] == 240
assert r['bottom'][3] == 240
assert r['view'][2] == 1366 - 480
print(f"\n80% target: panels 240+240, bottom 240, viewport {r['view'][2]}x{r['view'][3]} "
      f"(100% viewport {check(1.0, DEFAULT_SIZES, DEFAULT_TABS, '100%')['view'][2]} wide)")

print("\nALL CHECKS PASSED: rects partition the physical area, no overlap,")
print("in-window, no dead strip at any scale 70-125%.")
