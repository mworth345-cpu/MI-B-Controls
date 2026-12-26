#!/usr/bin/env python3
"""Deterministic UI layout simulation for Mine-imator v8.

Mirrors panel_area_draw's layout engine exactly (integer logical pixels).
Logical window size = physical / UI scale (truncated, as C++
window_get_width() = AppWin->width() / App->scale).

Proves for 1366x768 at 70/75/80/90/100/125%:
  * panel + view rects exactly partition the panel area
    (pairwise non-overlapping, union area == area, all in-window)
  * popups clamped inside the window
  * the pre-v8 surface bug: surface/ortho were PHYSICAL while GML drew
    LOGICAL coords, so at scale<100% everything right of x=1366 logical
    (the right panels) was clipped before present, and present then
    shrank the remainder, leaving a stale strip.
"""
import math

PHYS_W, PHYS_H = 1366, 768
TOOLBAR, SHORTCUTS = 28, 28

def clamp(v, lo, hi): return max(lo, min(hi, v))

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

def layout(W, H, sizes, tabs):
    """sizes/tabs keyed left,left_secondary,right_secondary,right,top,bottom.
    Returns dict of rects (x,y,w,h) incl. 'view'. Mirrors GML engine."""
    ax, ay = 0, TOOLBAR
    aw, ah = W, H - TOOLBAR - SHORTCUTS
    side = {k: (clamp(sizes[k], 200, 640) if tabs[k] else 0)
            for k in ("left", "left_secondary", "right_secondary", "right")}
    budget_w = max(0, aw - min(320, math.floor(aw * 0.25)))
    side = allocate(side, budget_w,
                    ["right", "right_secondary", "left", "left_secondary"])
    vert = {"top": clamp(sizes["top"], 50, 480) if tabs["top"] else 0,
            "bottom": clamp(sizes["bottom"], 32, 640) if tabs["bottom"] else 0}
    budget_h = max(0, ah - min(200, math.floor(ah * 0.3)))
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

def popup_rect(W, H, pw, ph, offx=0, offy=0):
    bw = min(pw, max(0, W - 16)); bh = min(ph, max(0, H - 16))
    offx = clamp(offx, -max(0, (W - bw) // 2), max(0, (W - bw) // 2))
    offy = clamp(offy, -max(0, (H - bh) // 2), max(0, (H - bh) // 2))
    x = clamp(math.floor(offx) + W // 2 - bw // 2, 0, max(0, W - bw))
    y = clamp(math.floor(offy) + H // 2 - bh // 2, 0, max(0, H - bh))
    return (x, y, bw, bh)

def overlaps(a, b):
    return (a[0] < b[0] + b[2] and b[0] < a[0] + a[2] and
            a[1] < b[1] + b[3] and b[1] < a[1] + a[3] and
            a[2] > 0 and a[3] > 0 and b[2] > 0 and b[3] > 0)

def check(W, H, sizes, tabs, label):
    area, rects = layout(W, H, sizes, tabs)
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
    return rects

DEFAULT_SIZES = dict(left=300, left_secondary=300, right_secondary=300,
                     right=300, top=205, bottom=300)
# Default tab placement: right=Project+Steve/Transform, right_secondary=
# Preferences(settings)+frame editor, bottom=timeline; left/top empty.
DEFAULT_TABS = dict(left=False, left_secondary=False, right_secondary=True,
                    right=True, top=False, bottom=True)
ALL_TABS = {k: True for k in DEFAULT_SIZES}

print("Pre-v8 surface bug (physical ortho, logical draw, present x scale):")
for pct in (70, 75, 80, 90, 100, 125):
    s = pct / 100
    lw, lh = int(PHYS_W / s), int(PHYS_H / s)
    clipped_x = max(0, lw - PHYS_W); clipped_y = max(0, lh - PHYS_H)
    presented_w = min(lw, PHYS_W) * s
    print(f"  {pct:>3}% logical {lw}x{lh}: right {clipped_x}px + bottom {clipped_y}px "
          f"clipped in surface, presented width {presented_w:.0f}/{PHYS_W}px"
          + ("  <- right panels cut + stale strip" if clipped_x else ""))

print("\nv8 layout (default tabs, saved sizes 300/300/300):")
for pct in (70, 75, 80, 90, 100, 125):
    s = pct / 100
    W, H = int(PHYS_W / s), int(PHYS_H / s)
    r = check(W, H, DEFAULT_SIZES, DEFAULT_TABS, f"default {pct}%")
    p = popup_rect(W, H, 550, 600, offx=9999, offy=9999)
    assert p[0] + p[2] <= W and p[1] + p[3] <= H
    print(f"  {pct:>3}% logical {W}x{H}: right={r['right']} right_secondary={r['right_secondary']} "
          f"bottom={r['bottom']} view={r['view']} popup550x600={p}  OK partition")

print("\nv8 layout (ALL six panels open, saved sizes 300, top 205):")
for pct in (70, 75, 80, 90, 100, 125):
    s = pct / 100
    W, H = int(PHYS_W / s), int(PHYS_H / s)
    r = check(W, H, DEFAULT_SIZES, ALL_TABS, f"all {pct}%")
    print(f"  {pct:>3}% logical {W}x{H}: L={r['left'][2]} L2={r['left_secondary'][2]} "
          f"R2={r['right_secondary'][2]} R={r['right'][2]} top={r['top'][3]} "
          f"bottom={r['bottom'][3]} view={r['view'][2]}x{r['view'][3]}  OK partition")

print("\nv8 stress (huge saved sizes 900, tiny window, zero sizes):")
for W, H, sz in [(1093, 614, dict.fromkeys(DEFAULT_SIZES, 900)),
                 (800, 500, DEFAULT_SIZES),
                 (1366, 768, dict.fromkeys(DEFAULT_SIZES, 0)),
                 (640, 480, DEFAULT_SIZES)]:
    r = check(W, H, sz, ALL_TABS, f"stress {W}x{H}")
    print(f"  {W}x{H} sizes={list(sz.values())[0]}: view={r['view']}  OK partition")

print("\nALL CHECKS PASSED: rects partition the area, no overlap, in-window.")
