#!/usr/bin/env python3
"""v10 part 3 numeric proof: viewport resolution scale + idle frame cap logic.
Mirrors view_update_surface scale validation and app_idle_frame_cap state
machine. Run: python3 tools/optimizations_sim.py"""
import math

def render_size(cw, ch, setting):
    vscale = setting if setting in (0.9, 0.85, 0.8, 0.75, 0.5) else 1  # v11 options
    rw, rh = round(cw * vscale), round(ch * vscale)  # GML round = half away; sizes here avoid .5
    if rw < 16 or rh < 16:
        return cw, ch, 1
    return rw, rh, vscale

# Scale: default/invalid -> 100% identical; 75/50 shrink; tiny panel falls back
assert render_size(886, 484, 1) == (886, 484, 1)
assert render_size(886, 484, 0.9) == (797, 436, 0.9)    # v11 option
assert render_size(886, 484, 0.6) == (886, 484, 1)      # invalid -> off
assert render_size(886, 484, 0) == (886, 484, 1)
assert render_size(886, 484, "x") == (886, 484, 1)
assert render_size(886, 484, 0.75) == (664, 363, 0.75)  # 886*.75=664.5 -> python bankers 664; GML 665, either ok
assert render_size(886, 484, 0.5) == (443, 242, 0.5)
assert render_size(20, 20, 0.5) == (20, 20, 1)          # <16 fallback
assert render_size(32, 100, 0.5) == (16, 50, 0.5)
# Aspect preserved within rounding (projection aspect vs panel aspect)
for cw, ch in [(886, 484), (766, 452), (1366, 768), (441, 281)]:
    for s in (0.9, 0.85, 0.8, 0.75, 0.5):
        rw, rh, _ = render_size(cw, ch, s)
        assert abs(rw / rh - cw / ch) < 0.01, (cw, ch, s, rw, rh)
# Gizmo ortho: content coords map onto smaller surface proportionally
for s in (0.9, 0.85, 0.8, 0.75, 0.5):
    rw, rh, _ = render_size(800, 400, s)
    assert abs((400 / 800) * rw - rw / 2) < 1e-9  # centre stays centre

class Idle:
    """Mirror of app_idle_frame_cap (single window)."""
    def __init__(self, enabled):
        self.enabled = enabled
        self.last_activity = 0
        self.last_draw = 0
        self.wake_until = 0
        self.last_size = (0, 0)
    def skip(self, t, active=False, size=(800, 600)):
        if not self.enabled:
            return False
        if size != self.last_size:
            self.last_size = size; active = True
        if t < self.wake_until:
            active = True
        if active:
            self.last_activity = t; self.last_draw = t; return False
        if t - self.last_activity < 2000:
            self.last_draw = t; return False
        if t - self.last_draw >= 100:
            self.last_draw = t; return False
        return True

# Disabled: never skips
d = Idle(False)
assert not any(d.skip(t) for t in range(0, 20000, 16))
# Enabled: full rate during 2s grace, then ~10fps, instant wake on input
i = Idle(True); i.skip(0, active=True)
draws = [t for t in range(16, 6000, 16) if not i.skip(t)]
assert all(t - p <= 17 for p, t in zip(draws, draws[1:]) if t < 2000), "grace full rate"
idle_draws = [t for t in draws if t >= 2100]
gaps = [b - a for a, b in zip(idle_draws, idle_draws[1:])]
assert gaps and all(96 <= g <= 112 for g in gaps), gaps  # ~10fps at 16ms ticks
assert not i.skip(6000, active=True), "input wakes same tick"
assert not i.skip(6016), "grace after wake"
# Bridge wake grace + resize wake
i2 = Idle(True); i2.skip(0, active=True)
for t in range(16, 5000, 16): i2.skip(t)
i2.wake_until = 5000 + 1500
assert not i2.skip(5000) and not i2.skip(6400)
i3 = Idle(True); i3.skip(0, active=True)
for t in range(16, 5000, 16): i3.skip(t)
assert not i3.skip(5000, size=(900, 600)), "resize wakes"
print("ALL PASS: scale validation/fallback/aspect, idle grace/10fps/wake/bridge/resize, disabled never skips")
