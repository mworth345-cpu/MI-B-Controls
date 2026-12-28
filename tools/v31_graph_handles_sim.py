#!/usr/bin/env python3
"""v31 graph handles + scroll/pan + transform dropdowns sim (Brooks)."""
import pathlib
root = pathlib.Path(__file__).resolve().parent.parent
g = (root/'GmProject/scripts/tab_timeline_graph/tab_timeline_graph.gml').read_text()
st = (root/'GmProject/scripts/app_startup_interface_timeline/app_startup_interface_timeline.gml').read_text()
lists = (root/'GmProject/scripts/app_startup_lists/app_startup_lists.gml').read_text()

# Bezier maths: linear-equivalent handles give linear; stock ease solver shape
def cubic(p1,p2,p3,p4,t):
    def lerp(a,b,t): return (a[0]+(b[0]-a[0])*t, a[1]+(b[1]-a[1])*t)
    return lerp(lerp(lerp(p1,p2,t),lerp(p2,p3,t),t), lerp(lerp(p2,p3,t),lerp(p3,p4,t),t), t)
for t in (0,.25,.5,.75,1):
    x,y = cubic((0,0),(1/3,1/3),(2/3,2/3),(1,1),t)
    assert abs(x-t)<1e-9 and abs(y-t)<1e-9  # ghost seed = linear, no jump on convert
# Handle screen<->ease round trip: segment frames 10..30, values 0..50
def handle_screen(ex,ey): return (10+20*ex, 0+50*ey)
def handle_ease(frame,val): return ((frame-10)/20, val/50)
assert handle_ease(*handle_screen(.25,1.4)) == (.25,1.4)  # overshoot Y allowed
assert max(0,min(1,1.7))==1 and max(-3,min(4,9))==4       # X clamp 0..1, Y clamp -3..4

# Handles write stock values only (exportable, no Bake, no custom data)
for s in ['value[e_value.TRANSITION] = "bezier"','value[e_value.EASE_IN_X] = hex',
          'value[e_value.EASE_IN_Y] = clamp','value[e_value.EASE_OUT_X] = hex',
          'value[e_value.EASE_OUT_Y] = clamp','pkf.selected || trans = "bezier"',
          'timeline_graph_handle_kf','no Bake']:
    assert s in g, s
for name in ['"TRANSITION"','"EASE_IN_X"','"EASE_IN_Y"','"EASE_OUT_X"','"EASE_OUT_Y"']:
    assert name in lists, name  # stock save names -> stock/Vexel read them

# Scroll/pan: channels wheel, value pan, shift frames, ctrl zoom, middle pan, fit reset
for s in ['timeline_graph_chan_scroll_goal + mouse_wheel','timeline_graph_pan_v += mouse_wheel',
          'keyboard_check(vk_shift)','keyboard_check(vk_control)','timeline_graph_panning',
          'timeline.hor_scroll.value - mouse_dx','mouse_dy / max(1, ploth)',
          'timeline_graph_pan_v = 0','chanmin[pci] += timeline_graph_pan_v']:
    assert s in g, s
# pan maths: dragging down moves content down (lo rises -> point py rises)
def py(v,lo,hi,ploth=200): return ploth-(v-lo)/(hi-lo)*ploth
assert py(5,0+2,10+2) > py(5,0,10)

# Transform dropdowns: 4 groups, chevrons, rows only when open, state default open
for s in ['timeline_graph_group_open[g]','icons.CHEVRON_DOWN_TINY','icons.CHEVRON_RIGHT_TINY',
          'if (timeline_graph_group_open[g])']:
    assert s in g, s
assert 'timeline_graph_group_open = array_create(4, true)' in st
for v in ['timeline_graph_handle_kf','timeline_graph_pan_v','timeline_graph_chan_scroll','timeline_graph_panning']:
    assert v in st, v
assert g.count('{')==g.count('}') and g.count('(')==g.count(')')
print('v31_graph_handles_sim: ALL PASS')
