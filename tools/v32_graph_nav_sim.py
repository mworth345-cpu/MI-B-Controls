#!/usr/bin/env python3
"""v32: graph navigation mirrors timeline navigation + channels scrolling."""
import pathlib, re, sys
root = pathlib.Path(__file__).resolve().parent.parent
g = (root/"GmProject/scripts/tab_timeline_graph/tab_timeline_graph.gml").read_text()
t = (root/"GmProject/scripts/tab_timeline/tab_timeline.gml").read_text()
s = (root/"GmProject/scripts/app_startup_interface_timeline/app_startup_interface_timeline.gml").read_text()
fails=[]
def chk(name,cond):
    print(("PASS " if cond else "FAIL ")+name)
    if not cond: fails.append(name)

# Middle-drag: same busy state, anywhere in graph body, guards like mouseintl
chk("middle start whole graph body", 'mouse_middle_pressed && graphmouseon' in g and 'app_mouse_box(plotx, ploty, plotw, ploth' not in g.split("mouse_middle_pressed")[1][:120])
chk("same timelinedrag state", 'window_busy = "timelinedrag"' in g and 'window_focus = "timeline"' in g)
chk("popup/toast/context guard", all(x in g for x in ["!popup_mouseon","!toast_mouseon","!context_menu_mouseon"]))
chk("hor follows dx 1:1 like timeline", "timeline.hor_scroll.value = max(0, timeline.hor_scroll.value - mouse_dx)" in g and "timeline.hor_scroll.value = max(0, timeline.hor_scroll.value - mouse_dx)" in t)
chk("snap on release like timeline", "snap(timeline.hor_scroll.value, timeline.hor_scroll.snap_value)" in g)
chk("goal synced during drag", "timeline.hor_scroll.value_goal = timeline.hor_scroll.value" in g)
chk("busy cleared on release", 'window_busy = ""' in g and "timeline_graph_panning = false" in g)
chk("size_all cursor", "mouse_cursor = cr_size_all" in g)

# Pan maths model: drag right/down -> content follows
hor, pan_v, vrange, ploth = 200.0, 0.0, 80.0, 200.0
for dx,dy in [(30,10),(-50,-20),(500,0)]:
    hor=max(0,hor-dx); pan_v+=dy/ploth*vrange
chk("pan model clamp+follow", hor==0 and abs(pan_v-(-4.0))<1e-9)

# Wheel: shift step + ctrl zoom formula identical to timeline
chk("shift wheel scrollbar step", "mouse_wheel * 120" in g and "(mouse_wheel * timeline.hor_scroll.snap_value) * 4" in g)
chk("ctrl zoom goal-only timeline clamp", "max((timeline_length * timeline_zoom_goal), (timeline_marker * timeline_zoom_goal))" in g and "timeline.hor_scroll.value_goal = min(" in g)
def zoom_goal(hor,mouse_off,zoom,goal,length,marker):
    return min(max(length*goal,marker*goal), round(hor+((mouse_off+hor)/zoom-(mouse_off+hor)/goal)*goal))
# frame under cursor preserved when unclamped
hg=zoom_goal(100,150,2,4,1000,0); chk("zoom anchors cursor frame", abs((150+100)/2-(150+hg)/4)<0.26)
chk("zoom clamped past end", zoom_goal(0,10,1,2,50,0)<=100)

# Channels scrolling: wheel goal+smoothing, middle-drag, scrollbar scrub
chk("channels wheel goal", "timeline_graph_chan_scroll_goal + mouse_wheel * ui_px(48)" in g)
chk("channels smooth", "* 0.35" in g and "timeline_graph_chan_scroll_goal - timeline_graph_chan_scroll" in g)
chk("middle over channels scrolls list", "timeline_graph_pan_channels = mouseinchannels" in g and "timeline_graph_chan_scroll - mouse_dy" in g)
chk("scrollbar strip scrub", "chanw - ui_px(12)" in g)
chk("startup vars", "timeline_graph_chan_scroll_goal = 0" in s and "timeline_graph_pan_channels = false" in s)
chk("fit resets goal", g.count("timeline_graph_chan_scroll_goal = 0")>=1)
# smoothing converges, clamp model
scroll,goal=0.0,120.0
for _ in range(60): scroll+=(goal-scroll)*0.35
chk("smoothing converges", abs(goal-scroll)<0.5)
chk("brace balance", g.count("{")==g.count("}"))
print("ALL PASS" if not fails else f"FAILURES {fails}")
sys.exit(1 if fails else 0)
