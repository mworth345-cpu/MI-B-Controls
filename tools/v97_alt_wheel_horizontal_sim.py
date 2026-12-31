#!/usr/bin/env python3
"""v97: Alt+wheel notch arrives horizontal on Brooks's setup.
AppWindow::wheelEvent must accept horizontal/pixel deltas,
graph checks Alt before Ctrl (AltGr). Model + wiring."""
import pathlib
root = pathlib.Path(__file__).resolve().parent.parent
def read(p): return (root/p).read_text()
win = read('CppProject/AppWindow.cpp')
gml = read('GmProject/scripts/tab_timeline_graph/tab_timeline_graph.gml')
view = read('GmProject/scripts/view_update/view_update.gml')
inp = read('CppProject/Gml/InputFunc.cpp')
fails = []
def check(name, cond):
    print(('PASS ' if cond else 'FAIL ') + name)
    if not cond: fails.append(name)

# ---- Mapping model mirrors wheelEvent priority ----
def wheel(angle_x=0, angle_y=0, pixel_x=0, pixel_y=0, pending=0):
    if angle_y: return 1 if angle_y > 0 else -1
    if angle_x: return 1 if angle_x < 0 else -1
    if pixel_y: return 1 if pixel_y > 0 else -1
    if pixel_x: return 1 if pixel_x < 0 else -1
    return pending  # zero event leaves pending notch alone

# plain/Ctrl/Shift vertical unchanged: up=+1 down=-1
check('vertical up', wheel(angle_y=120) == 1)
check('vertical down', wheel(angle_y=-120) == -1)
# Alt horizontal: up->left x<0 = up, down->right x>0 = down
check('horizontal up (left)', wheel(angle_x=-120) == 1)
check('horizontal down (right)', wheel(angle_x=120) == -1)
# pixel fallback (touchpad)
check('pixel vertical up', wheel(pixel_y=40) == 1)
check('pixel vertical down', wheel(pixel_y=-40) == -1)
check('pixel horizontal up', wheel(pixel_x=-40) == 1)
check('pixel horizontal down', wheel(pixel_x=40) == -1)
# both deltas: vertical wins, single notch, no double
check('both: vertical wins', wheel(angle_x=120, angle_y=120) == 1)
check('both opposite: vertical wins', wheel(angle_x=-120, angle_y=-120) == -1)
check('angle beats pixel', wheel(angle_x=120, pixel_y=40) == -1)
# zero event does not clear a pending notch
check('zero keeps pending', wheel(pending=1) == 1 and wheel(pending=-1) == -1)
check('zero alone stays zero', wheel() == 0)
# app mouse_wheel = down-up: up notch -> -1 (graph taller), down -> +1
for notch, app in ((1, -1), (-1, 1)):
    check(f'app sign notch={notch}', (1 if notch < 0 else 0) - (1 if notch > 0 else 0) == app)

# ---- Wiring: C++ reads all four deltas, never zeroes ----
check('angle y read', 'event->angleDelta().y() != 0' in win)
check('angle x read inverted', 'event->angleDelta().x() < 0' in win)
check('pixel y read', 'event->pixelDelta().y() != 0' in win)
check('pixel x read inverted', 'event->pixelDelta().x() < 0' in win)
wheel_body = win[win.index('void AppWindow::wheelEvent'):]
check('no zeroing else branch', 'mouseWheel = 0' not in wheel_body)
check('vertical priority order',
      wheel_body.index('angleDelta().y()') < wheel_body.index('angleDelta().x()')
      < wheel_body.index('pixelDelta().y()') < wheel_body.index('pixelDelta().x()'))
check('v82 alt sync kept', 'Qt::AltModifier' in wheel_body and 'vk_lalt' in wheel_body)
check('v82 OS poll kept', 'GetAsyncKeyState' in inp and 'VK_MENU' in inp)

# ---- Graph: Alt before Ctrl, Shift gate, plain pan kept ----
nav = gml[gml.index('Navigation: Ctrl+wheel'):]
check('alt before ctrl', nav.index('keyboard_check(vk_alt)') < nav.index('else if (keyboard_check(vk_control))'))
check('shift gate kept', '!keyboard_check(vk_shift)' in nav)
check('plain pan kept', 'timeline_graph_pan_v += mouse_wheel * 0.1' in nav)
check('channel scroll kept', 'timeline_graph_chan_scroll_goal + mouse_wheel * 48' in nav)
check('y scale factors kept', 'mouse_wheel = 1 ? 1.25 : 0.8' in nav)
check('brace balance', gml.count('{') == gml.count('}'))

# ---- Viewport: plain wheel zoom path untouched ----
check('viewport zoom kept', 'cam_work_zoom_goal' in view and 'mouse_wheel <> 0' in view)

print('ALL PASS' if not fails else f'{len(fails)} FAIL: {fails}')
raise SystemExit(1 if fails else 0)
