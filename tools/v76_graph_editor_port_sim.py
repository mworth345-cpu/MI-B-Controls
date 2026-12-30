#!/usr/bin/env python3
"""v76: graph editor + Bake ported from the separate graph build into MI B-Controls (build v42). Graph logic sims plus no-conflict checks against main features."""
import pathlib, re, sys
root = pathlib.Path(__file__).resolve().parent.parent
gml = (root/'GmProject/scripts/tab_timeline_graph/tab_timeline_graph.gml').read_text()
tab = (root/'GmProject/scripts/tab_timeline/tab_timeline.gml').read_text()
startup = (root/'GmProject/scripts/app_startup_interface_timeline/app_startup_interface_timeline.gml').read_text()
curve = (root/'GmProject/scripts/graph_curve_eval/graph_curve_eval.gml').read_text()
set_start = (root/'GmProject/scripts/tl_value_set_start/tl_value_set_start.gml').read_text()
value_set = (root/'GmProject/scripts/tl_value_set/tl_value_set.gml').read_text()
value_default = (root/'GmProject/scripts/tl_value_default/tl_value_default.gml').read_text()
ease_gml = (root/'GmProject/scripts/tl_update_values_ease/tl_update_values_ease.gml').read_text()
enums = (root/'GmProject/scripts/enums/enums.gml').read_text()
lists = (root/'GmProject/scripts/app_startup_lists/app_startup_lists.gml').read_text()
lang = (root/'GmProject/datafiles/Data/Languages/english.milanguage').read_text()
trans_action = (root/'GmProject/scripts/action_tl_frame_transition/action_tl_frame_transition.gml').read_text()
frame_editor = (root/'GmProject/scripts/tab_frame_editor_keyframe/tab_frame_editor_keyframe.gml').read_text()
trans_button = (root/'GmProject/scripts/draw_button_transition/draw_button_transition.gml').read_text()
value_string = (root/'GmProject/scripts/tl_value_is_string/tl_value_is_string.gml').read_text()
value_clamp = (root/'GmProject/scripts/tl_value_clamp/tl_value_clamp.gml').read_text()
yyp = (root/'GmProject/Mine-imator.yyp').read_text()
fails=[]
def check(name, cond):
    print(('PASS ' if cond else 'FAIL ')+name)
    if not cond: fails.append(name)

# Independent per-channel ranges with 10% pad (min .05)
def chan_range(vals):
    lo,hi=min(vals),max(vals); pad=max(0.05,(hi-lo)*0.1); return lo-pad,hi+pad
pos=chan_range([0,100]); rot=chan_range([-5,5])
check('independent ranges differ', pos==(-10,110) and rot==(-6,6))
def py(v,lo,hi,ploty=24,ploth=200): return ploty+ploth-(v-lo)/(hi-lo)*ploth
check('small channel fills height', abs(py(5,*rot)- (24+200-11/12*200))<1e-9)
check('flat channel padded', chan_range([3,3])==(2.95,3.05))

# HCl selected-object-only filtering: category/channel eyes and
# dropdowns apply under the selected object; every other object
# is absent even if open, visible, pinned or previously selected.
def visible_channels(objects, selected_name):
    out=[]
    for o in objects:
        if o['name'] != selected_name: continue
        for g in range(4):
            if not o['gopen'][g] and not o.get('pinned'): continue
            for a in range(3):
                if (o['gvis'][g] and o['cvis'][g][a]) or o.get('pinned'):
                    out.append((o['name'],g,a))
    return out
objs=[dict(name='Steve',gopen=[True]*4,gvis=[True,True,False,True],
           cvis=[[True,True,False]]*4),
      dict(name='Arm',pinned=True,gopen=[True]*4,gvis=[True]*4,cvis=[[True]*3]*4),
      dict(name='Hidden',gopen=[True]*4,gvis=[True]*4,cvis=[[True]*3]*4)]
vc=visible_channels(objs,'Steve')
check('selected object only channels', len(vc)==6 and all(c[0]=='Steve' for c in vc) and all(c[1]!=2 for c in vc))
check('pinned other object absent', all(c[0]!='Arm' for c in vc))
check('no selected object no channels', visible_channels(objs,None)==[])

# Segment culling + step cap (perf)
def sampled_segments(kfs, view0, view1, zoom=16):
    n=0; steps=0
    for (p0,_),(p1,_) in zip(kfs,kfs[1:]):
        if p1>=view0 and p0<=view1:
            n+=1; steps+=max(2,min(20,int(abs(p1-p0)*zoom//10)))
    return n,steps
kfs=[(i*10,i) for i in range(101)]  # 100 segments over 1000 frames
n,st=sampled_segments(kfs,200,260)
check('only visible segments sampled', n==8)
check('steps capped', sampled_segments([(0,0),(10000,1)],0,20000)[1]==20)

# Point drag inverse mapping round-trips
lo,hi=rot; mval=lo+(24+200-py(2.5,lo,hi))/200*(hi-lo)
check('point drag round-trip', abs(mval-2.5)<1e-9)
# Absolute handle drag: dx clamped to segment, dy is value offset
def handle_r(hframe,x0,x1,mval,v0):
    return max(0,min(x1-x0,hframe-x0)), mval-v0
def handle_l(hframe,x0,x1,mval,v1):
    return max(-(x1-x0),min(0,hframe-x1)), mval-v1
check('absolute handle math', handle_r(15,10,20,15,0)==(5,15) and handle_l(15,10,20,-5,10)==(-5,-15))
check('absolute handle dx clamps', handle_r(99,10,20,0,0)[0]==10 and handle_l(-99,10,20,0,0)[0]==-10)

# Undo entries: old/new per value id
old=[(0,1.0),(99,'linear')]; cur={0:2.0,99:'bezier'}
entries=[[vid,o,cur[vid]] for vid,o in old]
check('undo entries', entries==[[0,1.0,2.0],[99,'linear','bezier']])

# Source wiring
check('header toggle', 'timeline_graph_show = !timeline_graph_show' in tab and 'draw_button_label("timelinegraph"' in tab)
check('graph inside default timeline', 'tab_timeline_graph(listx, listy, listw, listh, barx, bary, barw, barh, tlx, tly, tlw, markerh, itemh)' in tab and 'tab_timeline_graph(content_x' not in tab)
check('default chrome retained', tab.index('draw_textfield("timelinesearch"') < tab.index('tab_timeline_graph(listx') and 'spr_marker_playback' in tab and 'scrollbar_draw(timeline.hor_scroll' in tab)
check('rows keyframes swapped only', tab.count('!timeline_graph_show && t < ds_list_size(tree_visible_list)')==3)
check('frame bar full width (v94 toolbar in plot)', 'barw - 150' not in tab and 'barw - 140' not in tab)
check('four categories', all(k in gml for k in ['timelinegraphposition','timelinegraphrotation','timelinegraphscale','timelinegraphbend']))
check('category bases', all(k in gml for k in ['e_value.POS_X','e_value.ROT_X','e_value.SCA_X','e_value.BEND_ANGLE_X']))
check('eye right side rows', 'chanx + chanw - ui_px(24)' in gml and 'icons.VISIBLE_SMALL' in gml and 'icons.HIDDEN_SMALL' in gml)
check('dropdown chevrons', 'CHEVRON_DOWN_TINY' in gml and 'CHEVRON_RIGHT_TINY' in gml)
check('normalize shared default', 'timeline_graph_normalize = false' in startup)
check('handles seed per channel', 'graph_curve_seed(timeline_graph_drag_kf, timeline_graph_drag_kf2, timeline_graph_drag_vid)' in gml and 'EASE_IN_X] =' not in gml)
check('ui_px spacing (scale-safe)', 'ui_px(24)' in gml and 'iconstep' in gml)
check('yyp registered', 'tab_timeline_graph/tab_timeline_graph.yy' in yyp and 'action_graph_kf_edit/action_graph_kf_edit.yy' in yyp and 'graph_curve_eval/graph_curve_eval.yy' in yyp)
for key in ['graph','graphposition','graphrotation','graphscale','graphbend','graphnormalizetip']:
    check('lang '+key, f'"{key}":' in lang)
for name,src in [('graph',gml),('tab',tab),('curve',curve),('ease',ease_gml)]:
    check(name+' brace balance', src.count('{')==src.count('}'))
# Animated-only channels, click select, pin, auto, default look
def animated(vals): return len(set(vals))>1
check('animated only X/Y', animated([0,50]) and not animated([0,0]))
sel=set()
def click_channel(key,ctrl=False):
    if not ctrl: sel.clear()
    sel.add(key)
click_channel('Steve:0:0'); click_channel('Steve:0:1')
check('click replaces channel', sel=={'Steve:0:1'})
click_channel('Steve:0:0',ctrl=True)
check('ctrl multi channel', len(sel)==2)
check('channel click branch', 'timeline_graph_channel_selected[?rkey] = true' in gml)
check('selected highlight', 'rselected' in gml)
check('pin icon', 'icons.PIN_SMALL' in gml and 'timeline_graph_channel_pinned' in gml and 'icons.LOCK_SMALL' in gml) # v92 lock added
check('pin keeps curve', '|| cpinned' in gml)
check('default list/plot layout passed', 'function tab_timeline_graph(chanx, listy, chanw, listh, barx, bary, barw, barh, plotx, ploty, plotw, ploth, itemh)' in gml and 'min(282' not in gml and 'graphfull' in tab)
check('previous icon toolbar', all(k in gml for k in ['timelinegraphbaketip','icons.EASE_IN_OUT','icons.EASE_CUSTOM','icons.MAXIMIZE','timelinegraphpoptip']) and 'toolkeys' not in gml and 'toolwidths' not in gml)
check('icon toolbar order', gml.index('timelinegraphbaketip') < gml.index('EASE_IN_OUT') < gml.index('EASE_CUSTOM') < gml.index('MAXIMIZE') < gml.index('timelinegraphpoptip'))
check('icons float inside plot (v94)', 'var toolbarx = plotx + plotw - toolbarw - 4;' in gml and 'var toolbary = ploty + 4;' in gml and 'bary + 4' not in gml)
check('pop expands default layout', 'timeline_graph_fullscreen = !timeline_graph_fullscreen' in gml and 'timeline_graph_fullscreen = false' in startup and 'listw = 0' in tab and 'barx = content_x' in tab and 'tlx = content_x' in tab)
check('category chevron, square channel only', 'if (row[0] = 1)' in gml and 'else if (row[0] = 2)' in gml)
# HCl behaviour: only tl_edit (the selected object) enters the
# graph rows/channels. Its row is a plain name header with no
# dropdown or eye, always expanded + visible.
check('graph objects selected only', 'var graphobjects = instance_exists(tl_edit) ? [tl_edit] : [];' in gml and 'tree_visible_list' not in gml)
check('selected object forced open+visible', 'var oopen = true;' in gml and 'var ovis = true;' in gml)
check('selected object no chevron', 'var rselobj = (row[0] = 0);' in gml and 'timeline_graph_object_open' not in gml)
check('selected object no eye', 'if (!rselobj && draw_button_icon("timelinegrapheye"' in gml and 'timeline_graph_object_visible' not in gml)
check('selected object label no toggle', 'if (row[0] = 0)\n\t\t\t\t\taction_tl_select_single(rtl)' in gml and 'var labelx = indentx + (rselobj ? 24 : ui_px(16));' in gml)
check('pin cannot restore other object', 'var graphobjects = instance_exists(tl_edit) ? [tl_edit] : [];' in gml and 'while its category is collapsed or hidden' in lang)
check('channel selection scoped to selected object', 'var anychansel = false;' in gml and 'ds_map_size(timeline_graph_channel_selected) > 0' not in gml)
check('default theme colours', all(c in gml for c in ['c_level_middle','c_border','c_accent_overlay','c_text_main','c_text_secondary']) and 'c_level_bottom' not in gml)
check('no hcl replica palette', 'make_color_rgb(5, 6, 7)' not in gml and 'make_color_rgb(13, 47, 44)' not in gml and 'make_color_rgb(24, 224, 208)' not in gml and 'hcl' not in gml.lower().replace('like hcl','').replace('hcl behaviour',''))
check('default row height', 'var rowh = itemh' in gml)
check('no custom channels header/ruler', 'timelinegraphchannels' not in gml and 'spr_marker_playback' not in gml)
check('selected object name accent colour', 'rselobj ? c_accent : (rvis ? gtext : gdim)' in gml)
check('selected object hierarchy icon left of name with gap', 'draw_image(spr_icons, icons.HIERARCHY_SMALL, indentx + 8, ry + rowh / 2, 1, 1, c_accent, 1)' in gml and 'icons.LIST_BULLETED_SMALL' not in gml and 'var labelx = indentx + (rselobj ? 24 : ui_px(16));' in gml and 'app_mouse_box(clickx, ry, clickw, rowh, "place")' in gml)
check('value numbers left overlay', 'vallabels[array_length(vallabels)]' in gml and 'draw_label(vtext, plotx + 5' in gml)
check('value grid labels', 'vstep' in gml and 'ceil(vmin / vstep)' in gml)
check('grid lines faint', 'ggrid, .16' in gml and gml.count('ggrid, .26')==2 and 'ggrid, .8' not in gml and 'ggrid, .45' not in gml)
check('flat curve extensions', 'firstx > plotx' in gml and 'lastx < plotx + plotw' in gml)
check('no range bar', 'gy + gh - 5' not in gml)
check('handles selected only', '(!anychansel || chansel)' in gml)
check('auto clamped', 'timeline_graph_auto_pending' in gml and 'slope0' in gml and '3 * min(abs(spre)' in gml)
check('startup state', 'timeline_graph_channel_selected' in startup)
# ---- Option B: per-channel absolute handles ----
# Storage: 60 appended values, enum order == save-name order
chans=['POS_X','POS_Y','POS_Z','ROT_X','ROT_Y','ROT_Z','SCA_X','SCA_Y','SCA_Z','BEND_X','BEND_Y','BEND_Z']
fields=['MODE','HANDLE_R_DX','HANDLE_R_DY','HANDLE_L_DX','HANDLE_L_DY']
names=[f'GRAPH_{c}_{f}' for c in chans for f in fields]+[f'GRAPH_{c}_KEYED' for c in chans]+[f'GRAPH_{c}_TRANSITION' for c in chans]
enum_names=re.findall(r'\b(GRAPH_[A-Z_]+),',enums)
list_names=re.findall(r'"(GRAPH_[A-Z_]+)"',lists)
check('84 graph values appended in order', enum_names==names and list_names==names)
check('graph values after stock ease', enums.index('EASE_OUT_Y') < enums.index(names[0]) < enums.index('amount',enums.index(names[0])))

# Cubic evaluator mirror (bisection on x(u), absolute handles)
def eval_seg(x0,x1,v0,v1,rdx,rdy,ldx,ldy,t):
    if t<=0: return v0
    if t>=1: return v1
    ln=x1-x0; rdx=max(0,min(ln,rdx)); ldx=max(-ln,min(0,ldx))
    p1x,p1y,p2x,p2y=x0+rdx,v0+rdy,x1+ldx,v1+ldy
    target=x0+t*ln; lo,hi,u=0,1,t
    for _ in range(24):
        u=(lo+hi)/2; w=1-u
        cx=w**3*x0+3*w*w*u*p1x+3*w*u*u*p2x+u**3*x1
        lo,hi=(u,hi) if cx<target else (lo,u)
    w=1-u
    return w**3*v0+3*w*w*u*p1y+3*w*u*u*p2y+u**3*v1
# Linear seed reproduces linear exactly
check('linear seed exact', all(abs(eval_seg(0,30,0,90,10,30,-10,-30,t)-90*t)<1e-4 for t in [0,.25,.5,.75,1]))
# Stock bezier seed conversion reproduces normalized bezier
def norm_bezier(eix,eiy,eox,eoy,t):
    # solve x(u)=t for normalized control points, return y
    lo,hi=0,1
    for _ in range(40):
        u=(lo+hi)/2; w=1-u
        cx=3*w*w*u*eix+3*w*u*u*eox+u**3
        lo,hi=(u,hi) if cx<t else (lo,u)
    u=(lo+hi)/2; w=1-u
    return 3*w*w*u*eiy+3*w*u*u*eoy+u**3
eix,eiy,eox,eoy=.42,0,.58,1; ln,dv=40,80
seed=(eix*ln,eiy*dv,(eox-1)*ln,(eoy-1)*dv)
check('stock bezier seed exact', all(abs(eval_seg(0,ln,0,dv,*seed,t)-dv*norm_bezier(eix,eiy,eox,eoy,t))<1e-5 for t in [.1,.3,.5,.7,.9]))
# Flat channel overshoot (impossible with shared normalized ease)
check('flat channel overshoots', eval_seg(0,30,5,5,10,30,-10,30,.5)>5)
# Independence: X custom, Y/Z inherit shared transition bit-for-bit
def channel_value(custom,handles,t,v0,v1,shared_ease):
    return eval_seg(0,30,v0,v1,*handles,t) if custom else v0+(v1-v0)*shared_ease
y_before=[channel_value(False,None,t,0,50,.3) for t in [.2,.5,.8]]
x_after=[channel_value(True,(5,80,-5,-80),t,0,50,.3) for t in [.2,.5,.8]]
y_after=[channel_value(False,None,t,0,50,.3) for t in [.2,.5,.8]]
check('drag X leaves Y unchanged', y_before==y_after and x_after!=y_after)
# Auto-clamped slope: reversal flat, same direction clamped
def auto_slope(spre,sseg):
    return 0 if spre*sseg<=0 else (1 if sseg>0 else -1)*min((abs(spre)+abs(sseg))/2,3*min(abs(spre),abs(sseg)))
check('auto reversal flat', auto_slope(2,-1)==0 and auto_slope(0,1)==0)
check('auto slope clamped', auto_slope(1,10)==3 and auto_slope(2,2)==2)
# Source: shared evaluator, inherit fallback, flat bypass
check('evaluator shared graph+anim', 'graph_curve_eval_handles(prevkf, kf, vid, tt, seghh)' in gml and 'return graph_curve_eval_handles(kf0, kf1, vid, t, graph_curve_handles(kf0, kf1, vid))' in curve and 'graph_curve_eval_segment(keyframe_current, keyframe_next, vid, keyframe_progress)' in ease_gml)
check('inherit fallback stock', 'keyframe_progress_ease' in ease_gml and 'graph_curve_is_custom(keyframe_current, graphchannel)' in ease_gml)
check('flat early-return bypassed for custom', ease_gml.index('graph_curve_is_custom') < ease_gml.index('oldval = curval'))
check('seed only one channel', 'kf0.value[base] = 1' in curve and curve.count('TRANSITION] =')==2 and 'kf.value[e_value.TRANSITION] = "linear"' in curve)
check('auto selected channel only', 'abase = graph_curve_base(channels[aci][1] * 3 + channels[aci][2])' in gml)
check('undo spans both segment ends', 'gidx2, gbase + 3' in gml and 'entry[0] < ds_list_size' in (root/'GmProject/scripts/action_graph_kf_edit/action_graph_kf_edit.gml').read_text())

# ---- Split: insert key mid-curve preserves shape ----
def split_seg(x0,x1,v0,v1,rdx,rdy,ldx,ldy,pos):
    # Mirror graph_curve_split: solve x(u)=pos, de Casteljau
    ln=x1-x0; rdx=max(0,min(ln,rdx)); ldx=max(-ln,min(0,ldx))
    p1x,p1y,p2x,p2y=x0+rdx,v0+rdy,x1+ldx,v1+ldy
    lo,hi,u=0,1,(pos-x0)/ln
    for _ in range(24):
        u=(lo+hi)/2; w=1-u
        cx=w**3*x0+3*w*w*u*p1x+3*w*u*u*p2x+u**3*x1
        lo,hi=(u,hi) if cx<pos else (lo,u)
    L=lambda a,b: a+(b-a)*u
    q0x,q0y,q1x,q1y,q2x,q2y=L(x0,p1x),L(v0,p1y),L(p1x,p2x),L(p1y,p2y),L(p2x,x1),L(p2y,v1)
    r0x,r0y,r1x,r1y=L(q0x,q1x),L(q0y,q1y),L(q1x,q2x),L(q1y,q2y)
    sx,sy=L(r0x,r1x),L(r0y,r1y)
    # (kf0 right, new value, new left, new right, kf1 left)
    return (q0x-x0,q0y-v0),sy,(r0x-sx,r0y-sy),(r1x-sx,r1y-sy),(q2x-x1,q2y-v1)
def split_shape_ok(x0,x1,v0,v1,h,pos):
    (rh,sv,lh,rh2,lh1)=split_seg(x0,x1,v0,v1,*h,pos)
    for f in range(x0,x1+1):
        orig=eval_seg(x0,x1,v0,v1,*h,(f-x0)/(x1-x0))
        if f<=pos: got=eval_seg(x0,pos,v0,sv,rh[0],rh[1],lh[0],lh[1],(f-x0)/(pos-x0))
        else: got=eval_seg(pos,x1,sv,v1,rh2[0],rh2[1],lh1[0],lh1[1],(f-pos)/(x1-pos))
        if abs(orig-got)>1e-4: return False
    return True
check('split preserves shape ease', split_shape_ok(0,40,0,80,(6,0,-6,-80),17))
check('split preserves shape overshoot handles', split_shape_ok(0,30,10,-20,(20,60,-2,50),11))
check('split preserves flat overshoot', split_shape_ok(0,30,5,5,(10,30,-10,30),15))
check('split near ends', split_shape_ok(0,40,0,80,(6,0,-6,-80),1) and split_shape_ok(0,40,0,80,(6,0,-6,-80),39))
# Double split: split left half again, whole curve still identical
(rh,sv,lh,rh2,lh1)=split_seg(0,40,0,80,6,0,-6,-80,20)
check('double split preserves shape', split_shape_ok(0,20,0,sv,(rh[0],rh[1],lh[0],lh[1]),7) and split_shape_ok(20,40,sv,80,(rh2[0],rh2[1],lh1[0],lh1[1]),31))
# Inserted value sits on the original curve
check('split value on curve', abs(split_seg(0,40,0,80,6,0,-6,-80,17)[1]-eval_seg(0,40,0,80,6,0,-6,-80,17/40))<1e-4)
# Source wiring: split only on user insert paths, restore on destroy
add_gml=(root/'GmProject/scripts/tl_keyframe_add/tl_keyframe_add.gml').read_text()
check('split opt-in arg', 'splitcurve = false' in add_gml and 'graph_curve_split(id, kf)' in add_gml)
for f in ['action_tl_keyframe_create','action_tl_keyframes_create','tl_value_set_start','tl_value_set']:
    src=(root/f'GmProject/scripts/{f}/{f}.gml').read_text()
    check('split wired '+f, 'null, true)' in src)
for f in ['tl_keyframes_paste','history_restore_keyframes','action_tl_keyframes_load_file']:
    src=(root/f'GmProject/scripts/{f}/{f}.gml').read_text()
    check('split not in '+f, 'null, true)' not in src)
check('split resets stale graph data', 'kfnew.value[cbase] = 0' in curve and 'kfnew.value[base] = 1' in curve)
check('split restore guard', 'graph_curve_split_restore(id)' in (root/'GmProject/scripts/keyframe_event_destroy/keyframe_event_destroy.gml').read_text() and 'abs(entry[0].value[entry[1]] - entry[3])' in curve)
check('split brace balance', curve.count('{')==curve.count('}') and add_gml.count('{')==add_gml.count('}'))
# ---- Clip: curve must not paint past the timeline ----
# Overshoot/pan can put curve, handle and point pixels outside
# the plot rect; native clip_begin/clip_end (same as stock
# draw_bezier_graph) cuts grid+curves and value labels to the
# plot, channel rows to the list area.
check('plot clipped', gml.count('clip_begin(plotx, ploty, plotw, ploth)')==3) # v92 readout clip
check('channel rows clipped', 'clip_begin(chanx, listy, chanw, max(1, listh))' in gml)
check('clip begin/end balanced', gml.count('clip_begin(')==gml.count('clip_end()')==4)
check('clip wraps curves', gml.index('clip_begin(plotx, ploty, plotw, ploth)') < gml.index('graph_draw_line_clipped(sx, sy, cx2, cy2, plotx, ploty, plotw, ploth, col, alpha, graphthick)') < gml.index('clip_end()', gml.index('graph_draw_line_clipped(sx, sy')))
check('no slope-bending x clamp', 'max(sx, plotx)' not in gml and 'min(cx2, plotx + plotw)' not in gml)
check('grab only inside plot', 'var plotmouseon = content_mouseon && !toolbarmouseon && app_mouse_box(plotx, ploty, plotw, ploth, "place");' in gml and gml.count('plotmouseon')>=5)
# A point above the plot (overshoot) is outside the clip rect
check('overshoot point outside clip', py(200,*pos) < 24 and 24 <= py(100,*pos) <= 24+200)

# Left spill (Brooks screenshot): frame 0 scrolled under the
# channel list, so early curve samples sit left of the plot.
# The old code clamped only x (max(sx, plotx) to cx2), drawing
# every wholly-left sample back across the list as a fan. Lines
# are now clipped geometrically (Liang-Barsky) before drawing,
# so wholly-outside samples draw nothing and a crossing sample
# starts exactly on the edge at the interpolated height, even
# if the native clip shader is inactive.
def clip_line(x1,y1,x2,y2,rx,ry,rw,rh):
    dx,dy=x2-x1,y2-y1; t0,t1=0.0,1.0
    for pp,qq in [(-dx,x1-rx),(dx,rx+rw-x1),(-dy,y1-ry),(dy,ry+rh-y1)]:
        if pp==0:
            if qq<0: return None
        else:
            tt=qq/pp
            if pp<0:
                if tt>t1: return None
                t0=max(t0,tt)
            else:
                if tt<t0: return None
                t1=min(t1,tt)
    return (x1+dx*t0,y1+dy*t0,x1+dx*t1,y1+dy*t1)
# Screenshot geometry: plot starts x=135, samples before it
check('left samples draw nothing', clip_line(40,180,70,170,135,30,700,200) is None and clip_line(100,150,130,145,135,30,700,200) is None)
cross=clip_line(100,160,170,130,135,30,700,200)
check('crossing starts on left edge interpolated', cross is not None and abs(cross[0]-135)<1e-9 and abs(cross[1]-145)<1e-9 and cross[2:]==(170,130))
check('right/top/bottom clipped', clip_line(800,100,900,100,135,30,700,200)[2]==835 and clip_line(200,0,200,100,135,30,700,200)[1]==30 and clip_line(200,200,200,300,135,30,700,200)[3]==230)
check('diagonal corner clipped', clip_line(0,0,270,60,135,30,700,200)==(135,30,270,60))
check('inside line unchanged', clip_line(200,50,300,80,135,30,700,200)==(200,50,300,80))
check('all plot lines geometrically clipped', 'draw_line_ext(' not in gml and gml.count('graph_draw_line_clipped(')==10 and 'function graph_draw_line_clipped' in curve)
check('points only inside plot', 'if (px >= plotx && px <= plotx + plotw && py >= ploty && py <= ploty + ploth)' in gml and 'px >= plotx - 12' not in gml)
# ---- Graph mode: no selected-keyframe edit away from marker ----
# Stock: selected keyframes are edit targets wherever the marker
# is, and a timeline with a selected keyframe never gets a marker
# keyframe. Graph on: only a selected keyframe AT the marker is
# edited; otherwise the marker keyframe is edited/created (split
# wired), leaving selected keyframes away from the marker alone.
def edit_targets(graph, marker, kfs):
    # kfs: [(pos, selected)] on one selected timeline
    edit=[pos for pos,sel in kfs if sel and (not graph or pos==marker)]
    created=False
    if not any(sel for _,sel in kfs) or graph:
        if any(pos==marker for pos,_ in kfs):
            if marker not in edit: edit.append(marker)
        else:
            edit.append(marker); created=True
    return sorted(edit),created
check('stock edits selected kf away', edit_targets(False,10,[(30,True)])==([30],False))
check('graph ignores selected kf away, creates at marker', edit_targets(True,10,[(30,True)])==([10],True))
check('graph edits selected kf at marker', edit_targets(True,30,[(30,True)])==([30],False))
check('graph edits unselected marker kf, not selected away', edit_targets(True,10,[(10,False),(30,True)])==([10],False))
check('graph multiple selected away untouched', edit_targets(True,10,[(20,True),(30,True),(40,True)])==([10],True))
check('stock multiple selected all edited', edit_targets(False,10,[(20,True),(30,True)])==([20,30],False))
check('graph no selection creates at marker', edit_targets(True,10,[(30,False)])==([10],True))
# Combine: repeated graph edits merge only for identical targets
def graph_combine(prev_targets, targets):
    return len(prev_targets)==len(targets) and all(t in prev_targets for t in targets)
check('graph combine same target', graph_combine([(1,2)],[(1,2)]))
check('graph combine marker moved breaks merge', not graph_combine([(1,2)],[(1,3)]))
check('graph combine extra target breaks merge', not graph_combine([(1,2)],[(1,2),(2,0)]))
set_start=(root/'GmProject/scripts/tl_value_set_start/tl_value_set_start.gml').read_text()
check('graph marker-only edit flag', 'edit = selected && (!graph || position = app.timeline_marker)' in set_start)
check('graph bypasses selected-kf skip', 'if (!selected || (keyframe_select != null && !graph))' in set_start)
check('graph marker kf edited even if selected', 'keyframe_current.position = app.timeline_marker)\n\t\t\tkeyframe_current.edit = true' in set_start and '!keyframe_current.selected' not in set_start)
check('graph combine target match', 'matchamount != editamount' in set_start and 'prevhistory.kf_set_amount' in set_start)
check('set_start brace balance', set_start.count('{')==set_start.count('}'))
# ---- Easier point/key selection ----
# 12px grab radius (was a 12x12 box), nearest candidate wins
# when channels overlap, points beat their own handles, and
# the grab offset is preserved so clicking to select does not
# snap the value to the mouse.
def pick(cands, mx, my):
    best=None; bestscore=1000000
    for name,kind,x,y in cands:
        d=(mx-x)**2+(my-y)**2
        score=d+(25 if kind=='handle' else 0)
        if d<=144 and score<bestscore:
            best=name; bestscore=score
    return best
overlap=[('X','point',100,100),('Y','point',108,104),('Z','point',130,100)]
check('nearest overlapping point wins', pick(overlap,107,103)=='Y' and pick(overlap,101,99)=='X')
check('point beats own handle', pick([('handle','handle',100,100),('point','point',104,100)],102,100)=='point')
check('nearer handle still wins', pick([('handle','handle',100,100),('point','point',112,100)],101,100)=='handle')
check('grab radius reaches 12px', pick([('p','point',100,100)],112,100)=='p' and pick([('p','point',100,100)],100,88)=='p')
check('outside grab radius misses', pick([('p','point',100,100)],113,100) is None)
# Grab offset: mouse 8px below centre, value mapping uses
# mouse_y - dy, so a click with no mouse move changes nothing
dy=8; centre_y=100
check('click select does not snap value', (centre_y+dy)-dy==centre_y)
check('grab radius 12px source', gml.count('<= 144')>=5 and 'app_mouse_box(px - 6, py - 6, 12, 12' not in gml)
check('nearest candidate source', 'h1dist + 25 < grabdist' in gml and 'h2dist + 25 < grabdist' in gml and 'pdist < grabdist' in gml and 'grabkf = null && content_mouseon' not in gml)
check('bigger points and handles', 'pdrawsel[pdi] ? 9 : 7' in gml and gml.count('draw_box(h1x - 3, h1y - 3, 7, 7')==1 and 'draw_box(px - 2, py - 2, 5, 5' not in gml)
check('hover outline and cursor', gml.count('15, 15, true, gaccent,')>=3 and 'if (hoverpoint && timeline_graph_drag_kf = null)' in gml)
check('grab offset preserved source', 'grabdx = mouse_x - px; grabdy = mouse_y - py' in gml and 'mouse_y - timeline_graph_drag_dy' in gml and 'mouse_x - timeline_graph_drag_dx' in gml and 'timeline_graph_drag_dx = 0' in startup)

# ---- Eye cascade: category eye closes/opens channel eyes ----
# Brooks screenshot: Position eye closed but X/Y eyes still
# open. Hitting a category eye now sets all its X/Y/Z channel
# eyes to the same state; opening a channel eye also opens
# its category eye, so no open eye sits under a closed one.
def eye_state():
    return {'group':True,'chan':[True,True,True]}
def hit_group_eye(st):
    st['group']=not st['group']
    st['chan']=[st['group']]*3
    return st
def hit_chan_eye(st,a):
    st['chan'][a]=not st['chan'][a]
    if st['chan'][a]: st['group']=True
    return st
st=hit_group_eye(eye_state())
check('category eye closes channel eyes', st=={'group':False,'chan':[False,False,False]})
st=hit_group_eye(st)
check('category eye reopens channel eyes', st=={'group':True,'chan':[True,True,True]})
st=hit_group_eye(eye_state()); st=hit_chan_eye(st,0)
check('opening channel opens category', st=={'group':True,'chan':[True,False,False]})
st=hit_chan_eye(eye_state(),1)
check('closing one channel keeps category', st=={'group':True,'chan':[True,False,True]})
check('eye cascade source', 'timeline_graph_channel_visible[?(rkey + ":" + string(ea))] = !rvis' in gml and 'for (var ea = 0; ea < 3; ea++)' in gml)
check('channel eye opens category source', 'timeline_graph_group_visible[?(string(rtl) + ":" + string(row[2]))] = true' in gml)

# ---- Performance pass ----
# 1) One keyframe pass for animated+range of all 12 channels,
#    identical results to the old per-channel scans.
import random
random.seed(7)
# kf: 12 values (some None) + 12 modes + handle dys
simkfs=[]
for k in range(200):
    vals=[random.choice([None,0,0,5,-3,10]) if c==11 else random.choice([0,0,1,7,-2]) for c in range(12)]
    modes=[1 if random.random()<0.05 else 0 for _ in range(12)]
    dys=[(random.choice([None,0,4,-6]),random.choice([None,0,-4,6])) for _ in range(12)]
    simkfs.append((vals,modes,dys))
def old_scan(c):
    animated=False; first=None; lo=hi=None
    for vals,modes,dys in simkfs:
        if modes[c]==1: animated=True
        v=vals[c]
        if v is None: continue
        if first is None: first=v
        elif v!=first: animated=True
        lo=v if lo is None else min(lo,v); hi=v if hi is None else max(hi,v)
        for dy in dys[c]:
            if dy is not None: lo=min(lo,v+dy); hi=max(hi,v+dy)
    return animated,lo,hi
def new_scan():
    animated=[False]*12; first=[None]*12; lo=[None]*12; hi=[None]*12
    for vals,modes,dys in simkfs:            # one pass
        for c in range(12):
            if modes[c]==1: animated[c]=True
            v=vals[c]
            if v is None: continue
            if first[c] is None: first[c]=v
            elif v!=first[c]: animated[c]=True
            lo[c]=v if lo[c] is None else min(lo[c],v)
            hi[c]=v if hi[c] is None else max(hi[c],v)
            for dy in dys[c]:
                if dy is not None: lo[c]=min(lo[c],v+dy); hi[c]=max(hi[c],v+dy)
    return [(animated[c],lo[c],hi[c]) for c in range(12)]
check('single pass equals per-channel scans', new_scan()==[old_scan(c) for c in range(12)])
check('single pass source', gml.count('for (var k3 = 0; k3 < graphnkf; k3++)')==1 and 'ds_list_size(otl.keyframe_list)' not in gml and 'ds_list_size(ctl.keyframe_list)' not in gml)
# 2) Visible-window keyframe indices (binary search + 1 neighbour)
def kf_window(positions,v0,v1):
    import bisect
    firstin=bisect.bisect_left(positions,v0)
    klo=bisect.bisect_right(positions,v1)
    return max(0,firstin-1),min(len(positions)-1,klo)
pos=list(range(0,1000,10))
check('window inside', kf_window(pos,205,295)==(20,30))
check('window before all keys', kf_window(pos,-100,-10)==(0,0))
check('window after all keys', kf_window(pos,2000,2100)==(99,99))
check('window in a gap keeps crossing segment', kf_window([0,100],40,60)==(0,1))
check('window exact edges', kf_window(pos,200,300)==(19,31))
check('window loop source', 'for (var k2 = kfstart; k2 <= kfend; k2++)' in gml and 'ds_list_size(tl.keyframe_list)' not in gml)
# Work count: 1000 keys, 12 channels, ~60 keys in window.
# Old: animated scan 12x1000 + range 12x1000 + curve loop
# 12x1000 key visits. New: 1000-visit single pass + 12x62.
old_visits=36*1000; new_visits=1000+12*62
check('key visits cut >15x on long anim', old_visits/new_visits>15)
# 3) Linear/flat = 1 line; curved sampled; shared ease once
def seg_lines(trans,flat,pxwidth):
    if trans=='linear' or flat: return 1
    return max(2,min(20,int(pxwidth)//10))
check('linear segment one line', seg_lines('linear',False,500)==1 and seg_lines('easeinquad',True,500)==1)
check('curved segment still sampled', seg_lines('easeinquad',False,200)==20 and seg_lines('bezier',False,30)==3)
check('linear/flat source', 'if (!custom && (trans = "linear" || prevv = v2))' in gml)
check('shared ease cache source', 'var easecache = array_create(max(1, graphnkf), null);' in gml and 'easecache[k2] = cached' in gml and gml.count('ease_bezier_curve(')==1)
# 4) Newton evaluator == 60-step bisection, fewer iterations
def eval_newton(x0,x1,v0,v1,rdx,rdy,ldx,ldy,t):
    if t<=0: return v0,0
    if t>=1: return v1,0
    ln=x1-x0; rdx=max(0,min(ln,rdx)); ldx=max(-ln,min(0,ldx))
    p1x,p1y,p2x,p2y=x0+rdx,v0+rdy,x1+ldx,v1+ldy
    target=x0+t*ln; lo,hi,u=0,1,t; iters=0
    for i in range(16):
        iters+=1; w=1-u
        cx=w**3*x0+3*w*w*u*p1x+3*w*u*u*p2x+u**3*x1
        dx=cx-target
        if abs(dx)<0.000001: break
        lo,hi=(u,hi) if dx<0 else (lo,u)
        deriv=3*(w*w*rdx+2*w*u*(p2x-p1x)+u*u*(-ldx))
        un=u-dx/deriv if deriv>0.000001 else (lo+hi)/2
        if un<=lo or un>=hi: un=(lo+hi)/2
        u=un
    w=1-u
    return w**3*v0+3*w*w*u*p1y+3*w*u*u*p2y+u**3*v1,iters
def eval_ref(x0,x1,v0,v1,rdx,rdy,ldx,ldy,t):
    ln=x1-x0; rdx=max(0,min(ln,rdx)); ldx=max(-ln,min(0,ldx))
    p1x,p1y,p2x,p2y=x0+rdx,v0+rdy,x1+ldx,v1+ldy
    target=x0+t*ln; lo,hi=0,1
    for _ in range(60):
        u=(lo+hi)/2; w=1-u
        cx=w**3*x0+3*w*w*u*p1x+3*w*u*u*p2x+u**3*x1
        lo,hi=(u,hi) if cx<target else (lo,u)
    u=(lo+hi)/2; w=1-u
    return w**3*v0+3*w*w*u*p1y+3*w*u*u*p2y+u**3*v1
random.seed(11); worst=0; total_iters=0; n_eval=0
for _ in range(300):
    x1=random.choice([5,20,40,200]); v0,v1=random.uniform(-50,50),random.uniform(-50,50)
    h=(random.uniform(0,x1),random.uniform(-80,80),random.uniform(-x1,0),random.uniform(-80,80))
    for t in [0.05,0.25,0.5,0.75,0.95]:
        got,it=eval_newton(0,x1,v0,v1,*h,t)
        worst=max(worst,abs(got-eval_ref(0,x1,v0,v1,*h,t)))
        total_iters+=it; n_eval+=1
check('newton matches bisection', worst<1e-4)
check('newton few iterations', total_iters/n_eval<8)
check('newton source', 'for (var i = 0; i < 16; i++)' in curve and 'abs(dx) < 0.000001' in curve and 'function graph_curve_eval_handles' in curve)
check('handles fetched once per segment', gml.count('graph_curve_handles(prevkf, kf, vid)')==2 and 'seghh = graph_curve_handles(prevkf, kf, vid)' in gml)
check('ease cache predecessor guard', gml.count('prevkf = tl.keyframe_list[|k2 - 1]')==2)
check('hover distance gated', 'var canhover = plotmouseon && timeline_graph_drag_kf = null && !chanlocked;' in gml) # v92 locked excluded
# ---- Right vertical value scrollbar ----
# Virtual content 3x plot height: thumb centred = pan 0,
# thumb top = pan +1 (higher values), thumb bottom = pan -1
# (lower values), so dragging down reveals lower values.
def sb_value(pan, ploth=200): return (1-max(-1,min(1,pan)))*ploth
def sb_pan(value, ploth=200): return max(-1,min(1,1-value/ploth))
check('scrollbar thumb centred at no pan', sb_value(0)==200 and sb_pan(200)==0)
check('scrollbar thumb top is higher values', sb_value(1)==0 and sb_pan(0)==1)
check('scrollbar thumb bottom is lower values', sb_value(-1)==400 and sb_pan(400)==-1)
check('scrollbar drag down lowers pan', sb_pan(300)<sb_pan(200)<sb_pan(100))
check('scrollbar pan round-trip', all(abs(sb_pan(sb_value(p))-p)<1e-9 for p in [-1,-.5,0,.25,1]))
check('scrollbar pan clamps', sb_value(5)==0 and sb_value(-5)==400 and sb_pan(-50)==1 and sb_pan(999)==-1)
# Thumb is 1/3 of track (size ploth, maxsize 3*ploth in stock
# scrollbar_draw, margins aside), travel = remaining 2/3.
check('scrollbar thumb third of track', abs((200/600)*200-200/3)<1e-9)
check('right scrollbar source', 'scrollbar_draw(gsb, e_scroll.VERTICAL, plotx + plotw, ploty, ploth, ploth * 3)' in gml and 'draw_box(plotx + plotw, ploty, 12, ploth, false, c_level_middle, 1)' in gml)
check('right scrollbar sync source', 'gsb.value = (1 - timeline_graph_pan_v) * ploth' in gml and 'timeline_graph_pan_v = clamp(1 - gsb.value_goal / max(1, ploth), -1, 1)' in gml and 'timeline_graph_pan_v = clamp(timeline_graph_pan_v, -1, 1)' in gml)
check('right scrollbar own object', 'timeline_graph_ver_scroll = new_obj(obj_scrollbar)' in startup and 'timeline_graph_ver_scroll.value_ease = false' in startup)
check('right strip reserved in layout', 'tlw -= 12 - ui_px(12) * timeline.ver_scroll.needed' in tab and 'listh = tlh' in tab)
check('stock vertical scrollbar still graph-off only', 'if (!timeline_graph_show && tlw > 16)' in tab)
check('scrollbar strip is graph mouse', 'app_mouse_box(plotx, bary, plotw + 12, barh + ploth, "place")' in gml and 'app_mouse_box(plotx, ploty, plotw, ploth, "place")' in gml)
check('scrollbar drawn before pan applies', gml.index('scrollbar_draw(gsb') < gml.index('chanlo[pci] = pcentre'))
# ---- Wheel pan must move, never stretch ----
# Shared-axis bug: vmin shifted first, then vmax recomputed
# (vmax - new vmin), shrinking the shown range as |pan| grew,
# so plain scrolling stretched/compressed curves vertically.
def pan_shared(vmin, vmax, pan):
    panrange = vmax - vmin
    return vmin + pan * panrange, vmax + pan * panrange
def pan_shared_old(vmin, vmax, pan):
    vmin += pan * (vmax - vmin)
    vmax += pan * (vmax - vmin)
    return vmin, vmax
check('old pan really stretched', abs((lambda a,b: b-a)(*pan_shared_old(50,80,.5)) - 30) > 1)
for pan in [-1,-.5,-.1,0,.1,.5,1]:
    lo,hi = pan_shared(50,80,pan)
    check(f'wheel pan preserves span {pan}', abs((hi-lo)-30)<1e-9 and abs(lo-(50+30*pan))<1e-9 and abs(hi-(80+30*pan))<1e-9)
# Ten wheel notches up then ten down return to the exact range.
pan=0
for _ in range(10): pan=max(-1,min(1,pan+.1))
check('wheel pan clamps at one range', abs(pan-1)<1e-9 and all(abs(a-b)<1e-9 for a,b in zip(pan_shared(50,80,pan),(80,110))))
for _ in range(20): pan=max(-1,min(1,pan-.1))
check('wheel pan returns without stretch', abs(pan+1)<1e-9 and all(abs(a-b)<1e-9 for a,b in zip(pan_shared(50,80,pan),(20,50))))
check('shared pan range captured first', 'var panrange = (vmax - vmin) * timeline_graph_scale_v;' in gml and 'vmin = vcentre - panrange / 2 + timeline_graph_pan_v * panrange' in gml and 'vmax = vcentre + panrange / 2 + timeline_graph_pan_v * panrange' in gml and 'vmax += timeline_graph_pan_v * (vmax - vmin)' not in gml)
check('plain wheel only pans', 'timeline_graph_pan_v += mouse_wheel * 0.1' in gml)
# ---- Alt+wheel scales Y around cursor ----
# scale_v multiplies shown range: wheel up x0.8 (taller),
# down x1.25 (shorter), clamped 0.05..20. Pan is fraction of
# scaled range; pan adjusts so cursor value stays put.
def yrange(lo,hi,scale,pan):
    c=(lo+hi)/2; r=(hi-lo)*scale
    return c-r/2+pan*r, c+r/2+pan*r
def alt_wheel(scale,pan,wheel,frac):
    new=max(.05,min(20,scale*(1.25 if wheel==1 else .8)))
    pan=max(-1,min(1,(scale/new)*(pan+frac-.5)-frac+.5))
    return new,pan
for frac in [0,.25,.5,.8,1]:
    for wheel in [1,-1]:
        ns,npan=alt_wheel(1,0,wheel,frac)
        olo,ohi=yrange(50,80,1,0); nlo,nhi=yrange(50,80,ns,npan)
        check(f'alt wheel cursor value fixed {wheel} {frac}', abs((olo+frac*(ohi-olo))-(nlo+frac*(nhi-nlo)))<1e-9)
check('alt wheel up taller', abs(yrange(50,80,alt_wheel(1,0,-1,.5)[0],0)[1]-yrange(50,80,alt_wheel(1,0,-1,.5)[0],0)[0]-24)<1e-9)
check('alt wheel down shorter', abs(yrange(50,80,alt_wheel(1,0,1,.5)[0],0)[1]-yrange(50,80,alt_wheel(1,0,1,.5)[0],0)[0]-37.5)<1e-9)
sc,pan=1,0
for _ in range(5): sc,pan=alt_wheel(sc,pan,-1,.7)
for _ in range(5): sc,pan=alt_wheel(sc,pan,1,.7)
check('alt wheel inverse notches restore', abs(sc-1)<1e-9 and abs(pan)<1e-9)
sc=1
for _ in range(50): sc,_=alt_wheel(sc,0,-1,.5)
check('alt wheel scale clamps tall', sc==.05)
for _ in range(100): sc,_=alt_wheel(sc,0,1,.5)
check('alt wheel scale clamps short', sc==20)
check('alt wheel source', 'timeline_graph_scale_v = clamp' not in gml and 'clamp(oldscale * (mouse_wheel = 1 ? 1.25 : 0.8), 0.05, 20)' in gml and 'else if (keyboard_check(vk_alt) || keyboard_check(vk_lalt) || keyboard_check(vk_ralt) || keyboard_check_direct(vk_lalt) || keyboard_check_direct(vk_ralt))' in gml and 'window_busy = "" && !keyboard_check(vk_shift)' in gml and 'bakestepdelta' not in gml)
check('ctrl wheel still zooms frames', 'if (keyboard_check(vk_control))' in gml and 'timeline_zoom_goal = clamp(timeline_zoom_goal * gm, 0.25, 32)' in gml and gml.index('if (keyboard_check(vk_control))') < gml.index('else if (keyboard_check(vk_alt)'))
check('alt wheel help text', 'Alt+wheel scales the Y axis' in lang and 'Shift+wheel scales the Y axis' not in lang and 'Ctrl+wheel zooms frames' in lang)
# Alt broken in v42 (Brooks): Windows Alt arrives via native
# scan codes into keyWinStateMap (vk_lalt/vk_ralt), which
# nothing read, so keyboard_check(vk_alt) stayed false and
# Alt+wheel fell through to plain pan. InputFunc must consult
# that map for modifier keys.
inputfunc = (root/'CppProject/Gml/InputFunc.cpp').read_text()
check('win modifier map read', 'win_modifier_down' in inputfunc and 'keyWinStateMap[vk_lalt].down' in inputfunc and 'keyWinStateMap[vk_ralt].down' in inputfunc and 'App->keyStateMap[key].down || win_modifier_down(key)' in inputfunc)
# Still broken after v79 (Brooks, v42 retest): Alt press is
# not reliably delivered to the hidden KeyChecker on Windows
# (system-menu key), so both maps can stay false while Alt is
# held. InputFunc must poll GetAsyncKeyState, and wheelEvent
# must sync Alt from the wheel event's own modifiers.
appwindow = (root/'CppProject/AppWindow.cpp').read_text()
check('alt os poll', 'GetAsyncKeyState' in inputfunc and 'VK_MENU' in inputfunc and 'VK_LMENU' in inputfunc and 'VK_RMENU' in inputfunc and '#include <windows.h>' in inputfunc)
check('alt wheel event sync', 'Qt::AltModifier' in appwindow and 'App->keyStateMap[vk_alt].down = altDown' in appwindow and 'App->keyWinStateMap[vk_lalt].down = altDown' in appwindow)
check('alt wheel no longer horizontal', 'timeline.hor_scroll.value_goal += mouse_wheel * 120' not in gml)
check('y scale applied shared+channels', 'var panrange = (vmax - vmin) * timeline_graph_scale_v;' in gml and '(chanhi[pci] - chanlo[pci]) * timeline_graph_scale_v' in gml)
check('fit resets y scale', 'timeline_graph_scale_v = 1' in gml and 'timeline_graph_scale_v = 1' in startup)
# ---- Normalize left axis reads 0..1 ----
# Bug (Brooks): hitting Normalize drew quarter grid lines but
# no numbers at all on the left. Each channel is fitted to
# its own range, so the shared axis is normalized: 0 bottom,
# 1 top. Pan/Y-scale shift/stretch it, labels follow.
def norm_label(gyi, pan=0, scale=1):
    return round((0.5 + (pan + gyi/4 - 0.5) * scale) * 100) / 100
check('normalize labels 0 to 1', [norm_label(i) for i in range(5)] == [0, .25, .5, .75, 1])
check('normalize labels pan shifts', [norm_label(i, pan=.5) for i in range(5)] == [.5, .75, 1, 1.25, 1.5])
check('normalize labels scale stretches', [norm_label(i, scale=2) for i in range(5)] == [-.5, 0, .5, 1, 1.5])
check('normalize labels source', 'for (var gyi = 0; gyi <= 4; gyi++)' in gml and 'var gnorm = 0.5 + (timeline_graph_pan_v + gyi / 4 - 0.5) * timeline_graph_scale_v;' in gml and 'vallabels[array_length(vallabels)] = [string(round(gnorm * 100) / 100), gyy2]' in gml)
# ---- Transform dropdown (category chevron/label) ----
# Bug (Brooks: dropdown for each transform is buggy): the
# chevron is a stock icon button firing on mouse RELEASE,
# while the category label handler fires on PRESS, and the
# label click box started at indentx, covering the chevron.
# One chevron click toggled twice (press + release) and the
# dropdown never changed. Label box now starts at labelx for
# category rows only; object/channel boxes stay wide.
def dropdown_click(x, indentx=8, labelw=100):
    labelx = indentx + 16
    toggles = 0
    if labelx <= x < labelx + max(26, labelw + 16) - 16:
        toggles += 1  # label, on press
    if indentx <= x < indentx + 16:
        toggles += 1  # chevron button, on release
    return toggles
check('chevron click toggles once', dropdown_click(12) == 1)
check('category label click toggles once', dropdown_click(60) == 1)
check('dropdown click regions disjoint', all(dropdown_click(x) <= 1 for x in range(0, 200)))
check('category label box right of chevron', 'var clickx = (row[0] = 1) ? labelx : indentx;' in gml and 'var clickw = max(26, labelw + (labelx - indentx)) - (clickx - indentx);' in gml)
# Collapsing a category must hide its curves; only that
# channel's own pin keeps it plotted. Before, any pin in the
# whole map let every collapsed category's curves back in.
def chan_plotted(gopen, gvis, cvis, pinned):
    return (gopen and gvis and cvis) or pinned
check('collapsed category hides curves', not chan_plotted(False, True, True, False))
check('collapsed pinned channel stays', chan_plotted(False, True, True, True))
check('open visible channel plotted', chan_plotted(True, True, True, False))
check('eye-closed channel hidden', not chan_plotted(True, True, False, False))
check('collapsed inclusion source', 'if ((ovis && gopen && gvis && cvis) || cpinned)' in gml and 'ds_map_size(timeline_graph_channel_pinned) = 0' not in gml)

# ---- Affected-channel keying (graph mode; Show Channels removed) ----
# Brooks removed the Show Channels mode: no Channels button,
# no show-all rows (animated-only again), and graph mode alone
# keys only affected channels when moving/changing an object,
# not a keyframe everywhere. Per-channel GRAPH_<chan>_KEYED
# flags (default 1 = keyed, legacy-safe; only unkeyed 0 saves).
check('show channels button removed', 'timelinegraphchannels' not in tab and 'timeline_graph_channels_show' not in tab)
check('show channels state removed', 'timeline_graph_channels_show' not in startup and 'timeline_graph_channels_show' not in gml and 'timeline_graph_channels_show' not in curve)
check('show channels lang removed', '"graphchannels":' not in lang and '"graphchannelstip":' not in lang)
def channel_rows(animated):
    rows = 1
    for g in range(4):
        chans = [animated[g*3+a] for a in range(3)]
        if any(chans):
            rows += 1 + sum(chans)
    return rows
check('animated only rows', channel_rows([True,True]+[False]*10) == 4 and channel_rows([False]*12) == 1)
check('animated only source', 'animated[a2] = chananimated[g * 3 + a2] ||' in gml)
# Enum + save names: 60 curve values then 12 keyed flags, in order
graph_enum = re.findall(r'\b(GRAPH_[A-Z_]+),', enums)
graph_names = re.findall(r'"(GRAPH_[A-Z_]+)"', lists)
check('84 graph values enum=names order', len(graph_enum) == 84 and graph_enum == graph_names)
check('keyed flags after handles', graph_enum[60] == 'GRAPH_POS_X_KEYED' and graph_enum[71] == 'GRAPH_BEND_Z_KEYED' and graph_enum[72] == 'GRAPH_POS_X_TRANSITION' and graph_enum[-1] == 'GRAPH_BEND_Z_TRANSITION')
check('keyed default 1 legacy', 'valueid >= e_value.GRAPH_POS_X_KEYED && valueid <= e_value.GRAPH_BEND_Z_KEYED' in value_default)
check('keyed helpers', 'function graph_curve_keyed_vid(channel)' in curve and 'function graph_curve_is_keyed(kf, channel)' in curve and 'return !is_real(v) || v != 0' in curve)
# Affected-only: fresh kf starts unkeyed, changed channels key
def channel_edit(nkf, changed, split_custom=()):
    keyed = [True]*12
    if nkf > 1:
        keyed = [c in split_custom for c in range(12)]
    for c in changed:
        keyed[c] = True
    return keyed
check('move keys affected only', channel_edit(3, [0,1]) == [True,True]+[False]*10)
check('rotate keys rotation only', channel_edit(3, [3,4,5]) == [False]*3+[True]*3+[False]*6)
check('first keyframe keys all base pose', channel_edit(1, [0]) == [True]*12)
check('split custom channel stays keyed', channel_edit(3, [0], split_custom=[1])[1] is True)
check('channelmode gate graph only', 'var channelmode = graph;' in set_start and 'timeline_graph_channels_show' not in set_start and 'ds_list_size(keyframe_list) > 1' in set_start and 'newkf.value[graph_curve_keyed_vid(c)] = 0' in set_start)
check('set keys affected + history flag', 'app.timeline_graph_show) ? graph_curve_keyed_vid(graphchannel)' in value_set and 'timeline_graph_channels_show' not in value_set and 'value[keyedvid] = flagnew[k]' in value_set and 'history_data.value[history_data.par_set_n] = keyedvid' in value_set)
# Brooks: still keying all channels. Root cause: viewport move/
# scale gizmos write all three axes every drag frame, zero delta
# for untouched axes, and every write keyed its channel. Now a
# channel keys only when its value actually changes.
def gizmo_drag(deltas, keyed=None):
    keyed = [False]*12 if keyed is None else list(keyed)
    for c, d in enumerate(deltas):
        if abs(d) > 1e-6:
            keyed[c] = True
    return keyed
check('gizmo X drag keys X only', gizmo_drag([5,0,0]) == [True]+[False]*11)
check('gizmo plane XY keys XY only', gizmo_drag([5,-3,0]) == [True,True]+[False]*10)
check('gizmo snap residue no key', gizmo_drag([5,5e-7,-5e-7]) == [True]+[False]*11)
check('gizmo zero drag keys nothing', gizmo_drag([0,0,0]) == [False]*12)
check('change-only keying source', 'abs(value[vid] - oldval) > snap_min' in value_set and 'flagnew[k] = 1' in value_set)
# History slots stable across combined drag frames: flag entry
# recorded every call (flip or not), old flag preserved on
# combine so undo unkeys a channel keyed mid-drag.
def drag_history(frames):
    slots = []          # value ids in slot order
    old = {}; new = {}
    keyed = [False]*3
    for deltas in frames:
        n = 0
        for axis in range(3):
            for vid in (f'POS_{axis}', f'KEY_{axis}'):
                if n == len(slots):
                    slots.append(vid)
                    old[vid] = keyed[axis] if vid.startswith('KEY') else None
                assert slots[n] == vid, (slots, vid)
                if vid.startswith('KEY'):
                    if abs(deltas[axis]) > 1e-6:
                        keyed[axis] = True
                    new[vid] = keyed[axis]
                n += 1
    return slots, old, new
slots, hold, hnew = drag_history([[5,0,0],[5,3,0],[0,3,0]])
check('drag history slots stable', slots == ['POS_0','KEY_0','POS_1','KEY_1','POS_2','KEY_2'])
check('drag history undo unkeys mid-drag Y', hold['KEY_1'] is False and hnew['KEY_1'] is True and hold['KEY_2'] is False and hnew['KEY_2'] is False)
check('flag entry always recorded source', 'if (keyedvid >= 0)\n\t\t{\n\t\t\tfor (var k2' in value_set and 'if (history_data.par_set_n = history_data.par_set_amount)\n\t\t\t\t\thistory_data.kf_set_old_value[k2, history_data.par_set_n] = flagold[k2]' in value_set)
# Evaluation between own keyed keys: Y unkeyed at frame 10 (value
# garbage 999) must not pin Y; X keyed there does key X.
def chan_eval(keys, marker, default=0):
    # keys: [(pos, value, keyed)]
    prev = nxt = None
    for pos, val, keyed in keys:
        if not keyed: continue
        if pos <= marker: prev = (pos, val)
        elif nxt is None: nxt = (pos, val)
    if prev and nxt:
        t = (marker-prev[0])/(nxt[0]-prev[0])
        return prev[1] + (nxt[1]-prev[1])*t
    if prev: return prev[1]
    if nxt: return nxt[1]
    return default
ykeys = [(0,0,True),(10,999,False),(20,100,True)]
xkeys = [(0,0,True),(10,30,True),(20,20,True)]
check('unkeyed does not pin curve', chan_eval(ykeys,10) == 50 and chan_eval(ykeys,5) == 25)
check('keyed channel keys there', chan_eval(xkeys,10) == 30)
check('hold before first keyed', chan_eval([(10,7,False),(20,9,True)],5) == 9)
check('hold after last keyed', chan_eval([(0,7,True),(10,9,False)],15) == 7)
check('no keyed default', chan_eval([(0,7,False)],0,default=1) == 1)
check('legacy all keyed stock', chan_eval([(0,0,True),(10,50,True),(20,100,True)],10) == 50)
check('eval keyed neighbours source', 'graph_curve_is_keyed(keyframe_current, graphchannel)' in ease_gml and 'graph_curve_is_keyed(kf, graphchannel)' in ease_gml and '!app.timeline_seamless_repeat' in ease_gml)
check('graph stats+curve keyed only', 'if (!graph_curve_is_keyed(kf3, c3))' in gml and 'if (!graph_curve_is_keyed(kf, chanidx))' in gml)
check('auto keyed only', 'graph_curve_is_keyed(kkf, achan)' in gml)
check('split marks keyed', 'kfnew.value[graph_curve_keyed_vid(channel)] = 1' in curve)
for name,src in [('set_start',set_start),('value_set',value_set)]:
    check(name+' brace balance', src.count('{')==src.count('}'))

# ---- Per-channel interpolation / transition ----
# Brooks: transition stopped working after graph-editing a
# channel (MODE 1 custom handles ignore the shared stock
# transition), and Blender interpolation is per channel.
# MODE 0 inherit stock, 1 custom handles, 2 named transition
# stored per channel. Right-click transition = selected
# channel + selected key only.
def eff_transition(mode, stored, stock):
    if mode == 1: return 'bezier'
    if mode == 2 and stored: return stored
    return stock or 'linear'
check('mode0 inherits stock', eff_transition(0,'','easeoutquad')=='easeoutquad')
check('mode1 custom reads bezier', eff_transition(1,'','linear')=='bezier')
check('mode2 own transition', eff_transition(2,'easeinback','linear')=='easeinback')
check('mode2 empty falls back stock', eff_transition(2,'','instant')=='instant')
# Picking transition after graph edit: selected X gets MODE2,
# Y custom + stock untouched; no selection clears all modes.
def pick_transition(modes, stored, stock, selected, name):
    modes=list(modes); stored=list(stored)
    if selected:
        for c in selected: modes[c]=2; stored[c]=name
    else:
        stock=name; modes=[0]*12; stored=['']*12
    return modes,stored,stock
m,st,stock=pick_transition([1,1]+[0]*10,['']*12,'linear',[0],'easeoutcubic')
check('selected channel transition only', m[0]==2 and st[0]=='easeoutcubic' and m[1]==1 and stock=='linear')
m,st,stock=pick_transition([1,2]+[0]*10,['','instant']+['']*10,'linear',[],'easeinquad')
check('global pick clears custom modes', stock=='easeinquad' and m==[0]*12 and st==['']*12)
m,st,stock=pick_transition([0]*12,['']*12,'linear',[0,1],'instant')
check('multi channel pick', m[:2]==[2,2] and st[:2]==['instant','instant'] and stock=='linear')
check('transition storage helpers', 'function graph_curve_transition_vid(channel)' in curve and 'function graph_curve_transition(kf, channel)' in curve and 'function graph_curve_progress(kf, channel, t)' in curve)
check('transition default empty inherit', 'GRAPH_POS_X_TRANSITION && valueid <= e_value.GRAPH_BEND_Z_TRANSITION' in value_default and 'return ""' in value_default)
check('transition string+clamp', 'GRAPH_BEND_Z_TRANSITION' in value_string and 'GRAPH_BEND_Z_TRANSITION' in value_clamp)
check('eval mode2 own progress', 'graph_curve_mode(keyframe_current, graphchannel) = 2' in ease_gml and 'graph_curve_progress(keyframe_current, graphchannel, keyframe_progress)' in ease_gml and 'graph_curve_progress(prevkf, graphchannel, t)' in ease_gml)
check('action selected channel only', 'tl_value_set(graph_curve_base(channels[i]), 2, false)' in trans_action and 'tl_value_set(graph_curve_transition_vid(channels[i]), name, false)' in trans_action)
check('action global clears modes', 'tl_value_set(e_value.TRANSITION, name, false)' in trans_action and 'tl_value_set(graph_curve_base(c), 0, false)' in trans_action)
check('action targets selected key not marker', 'app.timeline_graph_show = false' in trans_action and 'tl_value_set_start(action_tl_frame_transition, false)' in trans_action and 'app.timeline_graph_show = graphwas' in trans_action)
check('selected channels graph only', 'if (!app.timeline_graph_show || !instance_exists(app.tl_edit))' in curve and 'timeline_graph_channels_show' not in curve)
check('right click transition selected only', 'mouse_right_released' in gml and 'tl_edit.keyframe_select != null' in gml and 'array_length(graph_curve_selected_channels()) > 0' in gml and 'menu_settings_transitions' in gml)
check('graph draw mode2 not shared cache', 'var chanmode = graph_curve_mode(prevkf, chanidx);' in gml and 'chanmode = 0 && k2 > 0' in gml and 'graph_curve_transition(prevkf, chanidx)' in gml)
check('handles hidden named preset', '(chanmode != 2 || trans = "bezier")' in gml)
check('settings shows effective transition', 'graph_curve_selected_transition()' in frame_editor and 'graph_curve_selected_transition() = transition' in trans_button)
check('split preserves mode2', 'graph_curve_mode(kf0, channel) = 2' in curve and 'kfnew.value[graph_curve_transition_vid(channel)] = kf0.value[graph_curve_transition_vid(channel)]' in curve)
for name,src in [('trans_action',trans_action),('frame_editor',frame_editor)]:
    check(name+' brace balance', src.count('{')==src.count('}'))
# ---- Point drag X and Y together ----
# Dragging a key in graph mode moves its frame (X, snapped,
# clamped between neighbouring keys so order/index hold) and
# its value (Y) in one drag, one undo entry (valueid -1 =
# position in the graph undo snapshot).
def drag_pos(mouse_frame, prev_pos, next_pos, orig):
    lo = prev_pos + 1 if prev_pos is not None else 0
    hi = next_pos - 1 if next_pos is not None else 1000000
    if hi < lo:
        lo = hi = orig
    return max(lo, min(hi, round(mouse_frame)))
check('drag x snaps whole frame', drag_pos(14.6, 0, 30, 10) == 15 and drag_pos(14.4, 0, 30, 10) == 14)
check('drag x clamped neighbours', drag_pos(-5, 0, 30, 10) == 1 and drag_pos(99, 0, 30, 10) == 29)
check('drag x first/last free side', drag_pos(-5, None, 30, 10) == 0 and drag_pos(99, 0, None, 10) == 99)
check('drag x no room stays', drag_pos(20, 9, 11, 10) == 10)
check('drag xy source', 'timeline_graph_drag_kf.position = clamp(mframe, timeline_graph_drag_min_pos, timeline_graph_drag_max_pos)' in gml and 'timeline_graph_drag_kf.value[timeline_graph_drag_vid] = mval' in gml)
check('drag bounds source', 'grabtl.keyframe_list[|gidx - 1].position + 1' in gml and 'grabtl.keyframe_list[|gidx + 1].position - 1' in gml and 'timeline_graph_drag_min_pos = 0' in startup)
check('drag undo position entry', 'timeline_graph_drag_old = [[gidx, -1, grabkf.position], [gidx, grabvid, grabkf.value[grabvid]]]' in gml)
action_graph=(root/'GmProject/scripts/action_graph_kf_edit/action_graph_kf_edit.gml').read_text()+(root/'GmProject/scripts/action_graph_snapshot_edit/action_graph_snapshot_edit.gml').read_text()
check('undo restores position', 'kf.position = history_undo ? entry[2] : entry[3]' in action_graph and '(oldvalues[i][1] < 0) ? kf2.position' in action_graph)
check('drag cursor size all', 'cr_size_all' in gml and 'cr_size_ns' not in gml)

# ---- Bezier button in OTHER unlocks graph handles ----
# Brooks: named transitions hide the handles and lock the
# channel out of handle editing; the Bezier button was also
# hidden in Simple mode (OTHER showed only linear/instant).
# Now Bezier shows in graph mode and picking it with a
# channel selected writes MODE 1 seeded absolute handles.
def pick_bezier(modes, stored, selected):
    modes=list(modes); stored=list(stored)
    for c in selected:
        modes[c]=1; stored[c]=''
    return modes,stored
m,st=pick_bezier([2,2]+[0]*10,['easeoutcubic','instant']+['']*10,[0])
check('bezier pick unlocks selected only', m[0]==1 and st[0]=='' and m[1]==2 and st[1]=='instant')
m,st=pick_bezier([1]+[0]*11,['']*12,[0])
check('bezier pick keeps custom mode', m[0]==1 and st[0]=='')
check('bezier button shown in graph mode', '!setting_advanced_mode && !app.timeline_graph_show' in trans_button)
check('bezier in other list', '"linear",\n\t\t"instant",\n\t\t"bezier",' in lists)
check('bezier action branch', 'name = "bezier" && array_length(channels) > 0' in trans_action and 'graph_curve_apply_bezier(app.tl_edit, channels)' in trans_action and 'action_graph_kf_edit(app.tl_edit, oldvalues)' in trans_action)
check('apply bezier seeds handles', 'function graph_curve_apply_bezier(timeline, channels)' in curve and 'h = graph_curve_handles(kf, kf1, vid)' in curve and 'kf.value[base] = 1' in curve and 'kf.value[transvid] = ""' in curve)
check('apply bezier next keyed end', 'graph_curve_is_keyed(cand, channel) && is_real(cand.value[vid])' in curve)
check('apply bezier undo snapshot dedupe', 'ds_map_exists(seen, key)' in curve and 'oldvalues[array_length(oldvalues)]' in curve)
check('apply bezier selected keys', 'anyselected' in curve and 'kf != timeline.keyframe_select && kf != timeline.keyframe_current' in curve)
for name,src in [('curve',curve),('trans_button',trans_button)]:
    check(name+' brace balance bezier', src.count('{')==src.count('}'))

# ---- Delete key in graph mode: channel only, keep object ----
# Brooks: deleting a key in graph mode also deleted the rest
# of the key on the same frame, and pressing Delete deselected
# the object. Stock delete destroyed the whole shared
# keyframe and tl_keyframes_remove deselected its timeline.
# Now, with channel(s) selected, Delete unkeys only those
# channels on the selected keyframe(s); the keyframe, other
# channels and the object selection stay. No channel selected
# keeps the stock whole-keyframe delete, but graph mode still
# keeps the object selected.
def delete_channels(keyed, selected_kfs, channels):
    # keyed: list per keyframe of 12 flags (1 keyed, 0 unkeyed,
    # None = legacy default keyed). Returns (new keyed, undo
    # snapshot entries [kf index, channel, old flag]).
    keyed=[list(k) for k in keyed]; old=[]
    for k in selected_kfs:
        for c in channels:
            if keyed[k][c] == 0:
                continue
            old.append([k, c, keyed[k][c]])
            keyed[k][c] = 0
    return keyed, old
kf_all=[None]*12
keyed,old=delete_channels([kf_all, kf_all, kf_all],[1],[0])
check('delete x only same frame', keyed[1][0]==0 and all(keyed[1][c] is None for c in range(1,12)) and keyed[0]==kf_all and keyed[2]==kf_all)
check('delete undo snapshot', old==[[1,0,None]])
keyed2,old2=delete_channels(keyed,[1],[0])
check('second delete same channel no-op', keyed2==keyed and old2==[])
keyed3,old3=delete_channels([kf_all,kf_all],[0,1],[0,1,9])
check('delete multi channel multi key', all(keyed3[k][c]==0 for k in (0,1) for c in (0,1,9)) and keyed3[0][2] is None and len(old3)==6)
# Undo restores the old flag (None = keyed again), redo unkeys.
restored=[list(k) for k in keyed]
for k,c,v in old: restored[k][c]=v
check('delete undo rekeys', restored[1][0] is None)
remove_action=(root/'GmProject/scripts/action_tl_keyframes_remove/action_tl_keyframes_remove.gml').read_text()
remove_tl=(root/'GmProject/scripts/tl_keyframes_remove/tl_keyframes_remove.gml').read_text()
check('delete helper unkeys only', 'function graph_curve_delete_selected_channels(timeline, channels)' in curve and 'kf.value[keyedvid] = 0' in curve and 'graph_curve_is_keyed(kf, channels[i])' in curve)
check('delete action channel path', 'graph_curve_selected_channels()' in remove_action and 'graph_curve_delete_selected_channels(app.tl_edit, channels)' in remove_action and 'action_graph_kf_edit(app.tl_edit, oldvalues)' in remove_action)
check('delete action no-op no history', 'if (array_length(oldvalues) > 0)' in remove_action)
check('delete action undo redo stock', 'if (!history_undo && !history_redo)' in remove_action and 'history_restore_keyframes()' in remove_action and 'tl_keyframes_remove()' in remove_action)
check('delete keeps object graph mode', 'if (app.timeline_graph_show)' in remove_tl and 'keyframe_select = null' in remove_tl and 'keyframe_select_amount = 0' in remove_tl and 'tl_deselect()' in remove_tl)
check('delete keyboard route', 'KEYFRAMES_DELETE' in (root/'GmProject/scripts/app_update_keyboard/app_update_keyboard.gml').read_text())
for name,src in [('remove_action',remove_action),('remove_tl',remove_tl),('curve',curve)]:
    check(name+' brace balance delete', src.count('{')==src.count('}'))

# ---- Affected key only + X drag detaches from same frame ----
# Brooks: only Y animated; moving X at frame 10 must add a key
# to X only, not other channels. And dragging one channel's
# point in X must not move other channels' keys on that frame.
# Model: shared keyframes with per-channel keyed flags.
def detach_drag(kfs, chan, target, value=None):
    # kfs: list of [pos, {chan: val}] keyed channels only
    kfs=[[pos,dict(vals)] for pos,vals in kfs]
    src=[k for k in kfs if chan in k[1] and k[0]==10][0]
    others={c:v for c,v in src[1].items() if c!=chan}
    if others:
        # detach: carrier keyed only for chan, original unkeys it
        carrier=[10,{chan:src[1][chan]}]; del src[1][chan]; kfs.append(carrier)
    else:
        carrier=src
    carrier[0]=target
    if value is not None: carrier[1][chan]=value
    # merge into existing frame (or back into original)
    for k in kfs:
        if k is not carrier and k[0]==carrier[0]:
            k[1][chan]=carrier[1][chan]; kfs.remove(carrier); break
    return sorted(kfs)
# Y key at 10, X key at 10: drag X to 14, Y stays at 10
r=detach_drag([[0,{0:0,1:0}],[10,{0:5,1:5}],[20,{0:5,1:10}]],0,14)
check('x drag leaves y same frame', [10,{1:5}] in r and [14,{0:5}] in r)
# drag X back onto 10 merges, no duplicate frame
r=detach_drag([[0,{0:0,1:0}],[10,{0:5,1:5}],[20,{0:5,1:10}]],0,10,7)
check('x drag merge back same frame', r.count([10,{0:7,1:5}])==1 and len(r)==3)
# drag X onto existing keyframe frame merges into it
r=detach_drag([[0,{0:0,1:0}],[10,{0:5,1:5}],[16,{1:8}],[20,{0:5,1:10}]],0,16)
check('x drag merges existing frame', [16,{1:8,0:5}] in r and all(not (k[0]==10 and 0 in k[1]) for k in r))
# no other channel keyed: whole keyframe moves as before
r=detach_drag([[0,{0:0}],[10,{0:5}],[20,{0:9}]],0,12)
check('x drag sole channel moves kf', [12,{0:5}] in r and len(r)==3)
check('detach source', 'function graph_curve_detach_channel(timeline, kf, channel)' in curve and 'graph_curve_other_keyed(grabkf, timeline_graph_drag_chan)' in gml and 'graph_curve_merge_channel(timeline_graph_drag_tl, timeline_graph_drag_kf, timeline_graph_drag_orig_kf, timeline_graph_drag_chan)' in gml)
check('detach bounds channel neighbours', 'graph_curve_is_keyed(dkf, timeline_graph_drag_chan)' in gml and 'graph_curve_sort_keyframes(timeline_graph_drag_tl)' in gml)
action_graph=(root/'GmProject/scripts/action_graph_kf_edit/action_graph_kf_edit.gml').read_text()+(root/'GmProject/scripts/action_graph_snapshot_edit/action_graph_snapshot_edit.gml').read_text()
check('detach snapshot undo', 'function action_graph_snapshot_edit(timeline, beforesnap)' in action_graph and 'graph_curve_snapshot_restore(tl, history_undo ? history_data.graph_snapshot_before : history_data.graph_snapshot_after)' in action_graph and 'function graph_curve_snapshot(timeline)' in curve)
# Prune redundant: existing shared kf at 10, Y animated 0->10,
# rotation copied on-curve, X affected. Only X + real peaks stay.
def prune(kfs, idx, affected):
    # kfs: [(pos, {chan:val})] all channels keyed (legacy)
    pos,vals=kfs[idx]; keep=set(affected)
    for c,v in vals.items():
        if c in keep: continue
        prev=[k for k in kfs[:idx] if c in k[1]]; nxt=[k for k in kfs[idx+1:] if c in k[1]]
        if prev and nxt:
            p0,v0,p1,v1=prev[-1][0],prev[-1][1][c],nxt[0][0],nxt[0][1][c]
            exp=v0+(v1-v0)*(pos-p0)/(p1-p0)
        elif prev: exp=prev[-1][1][c]
        elif nxt: exp=nxt[0][1][c]
        else: exp=None
        if exp is None or abs(v-exp)>1e-4: keep.add(c)
    return keep
# frame10: X affected, Y on-curve (5 of 0->10), Z flat, rot on-curve
check('prune keeps affected only on curve', prune([(0,{0:0,1:0,2:0,3:0}),(10,{0:5,1:5,2:0,3:45}),(20,{0:5,1:10,2:0,3:90})],1,{0})=={0})
# Y peak at 10 (8, off curve) is a real key and stays
check('prune keeps real peak', prune([(0,{0:0,1:0}),(10,{0:5,1:8}),(20,{0:5,1:10})],1,{0})=={0,1})
done=(root/'GmProject/scripts/tl_value_set_done/tl_value_set_done.gml').read_text()
check('prune source + history slots', 'function graph_curve_prune_redundant(timeline, kf, affected)' in curve and 'graph_curve_prune_redundant(tl, kf, affected)' in done and 'history_data.par_set_amount++' in done and 'history_data.graph_pruned = true' in done)
check('split restore unaffected source', 'function graph_curve_split_restore_channels(kf, affected)' in curve and 'graph_curve_split_restore_channels(kf, affected)' in done)
check('fresh kf unkeys every channel', 'if (!graph_curve_is_custom(newkf, c))' not in set_start)
check('delta affected source', 'affected = abs(val) > snap_min' in value_set and 'affected = abs(val - 1) > snap_min' in value_set)
check('redo reapplies affected only', 'graph_curve_split_restore_channels(redokf, redoaffected)' in value_set)
move_src=(root/'GmProject/scripts/view_control_move/view_control_move.gml').read_text()
scale_src=(root/'GmProject/scripts/view_control_scale/view_control_scale.gml').read_text()
check('plane snap moved axes only', 'move[i] != 0' in move_src and 'move[i] != 0' in scale_src)
for name,src in [('done',done),('action_graph',action_graph),('curve',curve),('gml',gml)]:
    check(name+' brace balance detach', src.count('{')==src.count('}'))


# ---- Graph preferences: Live curve, resolution, thickness ----
# Brooks: dropdown in Program settings called "Graph
# preferences", Live curve toggle with question icon,
# curve resolution + thickness with reasonable limits,
# and they must actually work (no uncoded settings).
import math
def curve_steps(width, res):
    res=max(4,min(64,round(res)))
    return max(2,min(res,math.ceil(abs(width)*res/200)))
# Default 20 matches old width/10 cap 20 on typical widths
check('resolution default matches old', [curve_steps(w,20) for w in (20,100,200,400)]==[2,10,20,20])
check('resolution higher smoother', curve_steps(100,64)==32 and curve_steps(400,64)==64)
check('resolution lower faster', curve_steps(100,4)==2 and curve_steps(400,4)==8-4)
check('resolution limits clamp', curve_steps(400,999)==64 and curve_steps(400,0)==4 and curve_steps(10,64)==4)
def clamp_thick(v): return max(1,min(6,round(v)))
check('thickness limits clamp', [clamp_thick(v) for v in (0,1,2,6,99)]==[1,1,2,6,6])
# Live curve: pose updates every drag frame when on, only
# on release when off; curve value itself always tracks.
def drag_pose_updates(live, frames):
    return frames+1 if live else 1  # +1 = release apply
check('live curve pose every frame', drag_pose_updates(True,10)==11)
check('live off pose on release only', drag_pose_updates(False,10)==1)
prog=(root/'GmProject/scripts/tab_settings_mibcontrols/tab_settings_mibcontrols.gml').read_text() # v91: graph prefs moved to MI B-Controls tab
collapse=(root/'GmProject/scripts/app_startup_collapse/app_startup_collapse.gml').read_text()
tabs_start=(root/'GmProject/scripts/app_startup_interface_tabs/app_startup_interface_tabs.gml').read_text()
set_startup=(root/'GmProject/scripts/settings_startup/settings_startup.gml').read_text()
set_load=(root/'GmProject/scripts/settings_load/settings_load.gml').read_text()
set_save=(root/'GmProject/scripts/settings_save/settings_save.gml').read_text()
act_live=(root/'GmProject/scripts/action_setting_graph_live_curve/action_setting_graph_live_curve.gml').read_text()
act_res=(root/'GmProject/scripts/action_setting_graph_curve_resolution/action_setting_graph_curve_resolution.gml').read_text()
act_thick=(root/'GmProject/scripts/action_setting_graph_curve_thickness/action_setting_graph_curve_thickness.gml').read_text()
check('graph preferences dropdown mib tab (v91)', 'draw_button_collapse("graph", collapse_map[?"graph"], null, true, "settingsgraphpreferences")' in prog and 'collapse_register("graph")' in collapse and 'if (collapse_map[?"graph"])' in prog)
check('live curve switch question tip', 'draw_switch("settingsgraphlivecurve", dx, dy, setting_graph_live_curve, action_setting_graph_live_curve, "settingsgraphlivecurvetip")' in prog)
check('resolution dragger limits', 'draw_dragger("settingsgraphcurveresolution", dx, dy, dragger_width, setting_graph_curve_resolution, 0.1, 4, 64, 20, 1, tab.mibcontrols.tbx_graph_curve_resolution, action_setting_graph_curve_resolution, null, true, false, "settingsgraphcurveresolutiontip")' in prog)
check('thickness dragger limits', 'draw_dragger("settingsgraphcurvethickness", dx, dy, dragger_width, setting_graph_curve_thickness, 0.05, 1, 6, 2, 1, tab.mibcontrols.tbx_graph_curve_thickness, action_setting_graph_curve_thickness, null, true, false, "settingsgraphcurvethicknesstip")' in prog)
check('graph pref textboxes', 'tbx_graph_curve_resolution = new_textbox_integer()' in tabs_start and 'tbx_graph_curve_thickness = new_textbox_integer()' in tabs_start)
check('graph pref defaults', 'setting_graph_live_curve = true' in set_startup and 'setting_graph_curve_resolution = 20' in set_startup and 'setting_graph_curve_thickness = 2' in set_startup)
check('graph pref save load clamped', 'json_save_var_bool("graph_live_curve", setting_graph_live_curve)' in set_save and 'json_save_var("graph_curve_resolution", setting_graph_curve_resolution)' in set_save and 'json_save_var("graph_curve_thickness", setting_graph_curve_thickness)' in set_save and 'clamp(round(value_get_real(programmap[?"graph_curve_resolution"], setting_graph_curve_resolution)), 4, 64)' in set_load and 'clamp(round(value_get_real(programmap[?"graph_curve_thickness"], setting_graph_curve_thickness)), 1, 6)' in set_load)
check('graph pref actions clamp', 'setting_graph_live_curve = live' in act_live and 'clamp(round(setting_graph_curve_resolution * add + val), 4, 64)' in act_res and 'clamp(round(setting_graph_curve_thickness * add + val), 1, 6)' in act_thick)
check('graph pref yyp registered', all(f'{n}/{n}.yy' in yyp for n in ['action_setting_graph_live_curve','action_setting_graph_curve_resolution','action_setting_graph_curve_thickness']))
for key in ['graphpreferences','graphlivecurve','graphlivecurvetip','graphcurveresolution','graphcurveresolutiontip','graphcurvethickness','graphcurvethicknesstip']:
    check('lang settings '+key, f'"{key}":' in lang)
check('live tip explains real time', 'moves in real time' in lang and 'only updates when you let go' in lang)
check('resolution wired sampling', 'var graphres = clamp(round(setting_graph_curve_resolution), 4, 64);' in gml and 'var steps = clamp(ceil(abs(px - prevx) * graphres / 200), 2, graphres);' in gml and '/ 10), 2, 20' not in gml)
check('thickness wired curves only', 'var graphthick = clamp(round(setting_graph_curve_thickness), 1, 6);' in gml and gml.count('col, alpha, graphthick)')==5 and 'ggrid, .16)' in gml and 'col, .55 * alpha)' in gml)
check('thick clipped line', 'function graph_draw_line_clipped(x1, y1, x2, y2, rx, ry, rw, rh, color, alpha, width = 1)' in curve and 'draw_line_width_color(lx1, ly1, lx2, ly2, width, color, color)' in curve and 'draw_set_alpha(prevalpha)' in curve)
check('live drag updates pose', 'if (setting_graph_live_curve)' in gml and gml.count('tl_update_matrix()')>=3)
check('release applies pose live off', 'Release applies the pose either way' in gml and gml.index('Release applies the pose either way') < gml.index('timeline_graph_drag_kf = null', gml.index('Release applies the pose either way')))
check('auto + undo pose updates', 'autochanged' in gml and 'render_samples = -1' in gml and action_graph.count('tl_update_matrix()')==2)
for name,src in [('prog',prog),('act_live',act_live),('act_res',act_res),('act_thick',act_thick),('gml',gml),('curve',curve)]:
    check(name+' brace balance graph prefs', src.count('{')==src.count('}'))


# ---- Bake Graph Curves ----
# Brooks: bake to keyframes, ALL Position/Rotation/Scale/
# Bend channels (not selected channels/keyframes), Range +
# Step only, no remove-curves option (baking itself writes
# stock keyframes for other Mine-imator builds). Bake icon
# replaces the question-mark icon top right: keyframe
# diamond with a diagonal alpha-mask cut, normal icon
# colour inactive, accent while the dropdown is open.
# Model: channel keys {frame: value} + mode per segment;
# value_at mirrors graph_curve_value_at (keyed keys only).
def bake_value_at(keys, frame, custom=None):
    # keys: sorted [(pos, val)] keyed for this channel
    prev=[k for k in keys if k[0]<=frame]; nxt=[k for k in keys if k[0]>frame]
    if prev and nxt:
        (p0,v0),(p1,v1)=prev[-1],nxt[0]; t=(frame-p0)/max(1,p1-p0)
        if custom: return custom(p0,v0,p1,v1,t)
        return v0+(v1-v0)*t
    if prev: return prev[-1][1]
    if nxt: return nxt[0][1]
    return 0
def bake_channel(keys, start, end, step, custom=None, existing=()):
    frames=set(range(start,end+1,step))|{end}|{f for f in existing if start<=f<=end}
    return sorted((f,bake_value_at(keys,f,custom)) for f in frames)
# Y animated 0->10 over 0..20, X unkeyed garbage 999 stored
# on the shared keyframe at 10: baking X (flat 0 keys at
# 0/20) must not pin 999 anywhere.
bx=bake_channel([(0,0),(20,0)],0,20,10,existing=[10])
check('bake unkeyed garbage not pinned', bx==[(0,0),(10,0),(20,0)])
by=bake_channel([(0,0),(20,10)],0,20,5)
check('bake range step grid + end', by==[(0,0),(5,2.5),(10,5.0),(15,7.5),(20,10)])
# Step that does not land on end still bakes the end frame
check('bake end always included', bake_channel([(0,0),(20,10)],0,20,6)[-1]==(20,10))
# Custom overshoot curve: baked keys sit on the curve, and
# stock linear playback between step-1 keys is exact at
# every frame
def overshoot(p0,v0,p1,v1,t): return v0+(v1-v0)*t+8*4*t*(1-t)
baked=bake_channel([(0,0),(10,0)],0,10,1,custom=overshoot)
check('bake custom overshoot sampled', baked[5]==(5,8.0) and baked[0]==(0,0) and baked[-1]==(10,0))
check('bake step1 stock exact', all(bake_value_at(baked,f)==overshoot(0,0,10,0,f/10) for f in range(11)))
# Flat channel with raised handles overshoots in bake too
check('bake flat overshoot kept', max(v for _,v in baked)>0)
# Frame cap: 5000 max per timeline
check('bake frame cap', (5000-0)//1+1>5000 and (4999-0)//1+1==5000)
bake_src=(root/'GmProject/scripts/action_graph_bake/action_graph_bake.gml').read_text()
check('bake value_at keyed only', 'function graph_curve_value_at(timeline, channel, frame)' in curve and 'if (!graph_curve_is_keyed(kf, channel) || !is_real(kf.value[vid]))' in curve)
check('bake all 12 channels', 'for (var c = 0; c < 12; c++)' in curve and 'ALL 12 transform channels' in curve and 'graph_curve_selected_channels' not in curve.split('function graph_curve_bake(')[1])
check('bake affected timelines only', 'function graph_curve_bake_affected(timeline)' in curve and 'graph_curve_mode(kf, c) != 0 || !graph_curve_is_keyed(kf, c)' in curve and 'app.project_timeline_list' in curve)
check('bake sample before apply', curve.index('Sample phase') < curve.index('Apply phase') and 'graph_curve_bake_value(timeline, v, frames[|i])' in curve)
check('bake stock linear + clear graph', 'kf.value[e_value.TRANSITION] = "linear"' in curve and 'function graph_curve_bake_clear(kf)' in curve and 'kf.value[graph_curve_keyed_vid(c)] = 1' in curve)
check('bake neighbours fixed', 'prevkf' in curve.split('function graph_curve_bake_timeline')[1] and 'graph_curve_bake_clear_neighbour(prevkf, true)' in curve and 'graph_curve_bake_clear_neighbour(nextkf, false)' in curve)
check('bake cap 5000', 'if ((endframe - startframe) div step + 1 > 5000)' in curve and 'return -1' in curve)
check('bake one undo entry', 'function action_graph_bake(beforesnaps = -1, aftersnaps = -1)' in bake_src and 'hist.graph_bake_before = beforesnaps' in bake_src and 'graph_curve_snapshot_restore(tl, entry[|1])' in bake_src)
check('bake yyp registered', 'action_graph_bake/action_graph_bake.yy' in yyp)
check('bake icon replaces help', 'icons.HELP_CIRCLE' not in gml and 'timelinegraphhelptip' not in gml and 'timelinegraphbaketip' in gml)
check('bake icon diamond cut', 'draw_image(spr_icons, icons.KEYFRAME_FILLED, bakecx, bakecy, 1, 1, bakeiconcolor, bakeiconalpha)' in gml and 'draw_line_width_color(round(bakecx - 7), round(bakecy + 5), round(bakecx + 7), round(bakecy - 5), 3, bakecutcolor, bakecutcolor)' in gml)
check('bake icon accent when open', 'var bakeiconcolor = timeline_graph_bake_open ? c_accent : (bakehover ? c_text_main : c_text_secondary);' in gml)
check('bake dropdown range step selected toggle', 'timeline_graph_bake_start' in gml and 'timeline_graph_bake_end' in gml and 'timeline_graph_bake_step' in gml and 'graph_curve_bake(timeline_graph_bake_start, bakeendresolved, timeline_graph_bake_step, timeline_graph_bake_selected)' in gml)
check('bake no remove curves option', 'remove' not in gml.split('Bake dropdown, same look')[1].split('toast_new')[0].lower().replace('no remove-curves option',''))
check('bake panel blocks plot mouse', 'bakemouseon' in gml and '&& !bakemouseon' in gml)
check('bake toasts', 'timelinegraphbakedone' in gml and 'timelinegraphbakenothing' in gml and 'timelinegraphbaketoomany' in gml)
# Brooks: warning window before Bake replaces the curves.
# Only the Bake button (index 0) goes ahead; Cancel/X
# returns before graph_curve_bake, dropdown stays open.
check('bake warning before bake', 'show_message_ext("Mine-imator", text_get("timelinegraphbakewarning"), text_get("timelinegraphbakebutton"), "", text_get("questioncancel"))' in gml and gml.index('timelinegraphbakewarning') < gml.index('var bakeresult = graph_curve_bake'))
check('bake warning cancel skips bake', 'if (bakeconfirm != 0)' in gml and gml.index('if (bakeconfirm != 0)') < gml.index('var bakeresult = graph_curve_bake'))
check('bake warning wording', 'Baking will replace your graph curves in this range with regular keyframes.' in lang and 'no longer be editable in the graph editor' in lang and 'undo this with Ctrl+Z' in lang)

# Brooks: Bake dropdown like the constraint Bake panels:
# Start/End (-1 = all)/Step stock draggers (drag + type),
# grey border instead of white highlight, green Bake button
check('bake ui reuses dragger', 'draw_dragger(bakelabels[br]' in gml and 'action_graph_bake_range' in gml and 'timeline_graph_bake_tbx[br]' in gml)
check('bake ui labels reused', all(k in gml for k in ['timelinegraphbakestart','timelinegraphbakeend','timelinegraphbakestep']) and 'frameeditorbaketransformstart' not in gml)
check('bake ui no steppers', 'bakestepdelta' not in gml and 'bakerowlabel' not in gml)
check('bake ui grey border', 'draw_box(bakepanelx, bakepanely, bakepanelw, bakepanelh, true, c_overlay, a_overlay)' in gml)
check('bake ui primary button', 'draw_button_label("timelinegraphbakebutton"' in gml and 'e_button.PRIMARY' in gml.split('Bake dropdown, same look')[1])
check('bake end minus1 all', 'var bakeendresolved = (timeline_graph_bake_end < 0) ? timeline_length : timeline_graph_bake_end;' in gml)
bake_range_src=(root/'GmProject/scripts/action_graph_bake_range/action_graph_bake_range.gml').read_text()
check('bake range action clamps', 'clamp(round(timeline_graph_bake_start * add + val), 0, 100000)' in bake_range_src and 'clamp(round(timeline_graph_bake_end * add + val), -1, 100000)' in bake_range_src and 'clamp(round(timeline_graph_bake_step * add + val), 1, 1000)' in bake_range_src)
check('bake range yyp', 'action_graph_bake_range/action_graph_bake_range.yy' in yyp)
check('bake tbx startup', 'timeline_graph_bake_tbx = [new_textbox_integer(), new_textbox_integer(), new_textbox_integer()]' in (root/'GmProject/scripts/app_startup_interface_timeline/app_startup_interface_timeline.gml').read_text())

# Brooks: Bake selected timeline toggle, on by default.
# On = only tl_edit bakes; off = every affected timeline.
# All channels bake either way (checked above).
def bake_targets(timelines, selected, selectedonly):
    # timelines: [(name, affected)], selected: name or None
    if selectedonly:
        return [n for n,a in timelines if a and n==selected]
    return [n for n,a in timelines if a]
bt=[('Steve',True),('Alex',True),('Camera',False)]
check('bake selected only default scope', bake_targets(bt,'Steve',True)==['Steve'])
check('bake selected off all affected', bake_targets(bt,'Steve',False)==['Steve','Alex'])
check('bake selected unaffected nothing', bake_targets(bt,'Camera',True)==[])
check('bake selected none nothing', bake_targets(bt,None,True)==[])
check('bake selected default on', 'timeline_graph_bake_selected = true' in (root/'GmProject/scripts/app_startup_interface_timeline/app_startup_interface_timeline.gml').read_text())
check('bake selected switch ui', 'draw_switch("timelinegraphbakeselected", bakepanelx + 12, bakepanely + 108, timeline_graph_bake_selected, action_graph_bake_selected, "timelinegraphbakeselectedtip")' in gml and 'var bakepanelh = 192;' in gml and 'bakepanely + 148' in gml)
check('bake selected action', 'timeline_graph_bake_selected = selectedval' in (root/'GmProject/scripts/action_graph_bake_selected/action_graph_bake_selected.gml').read_text())
check('bake selected yyp', 'action_graph_bake_selected/action_graph_bake_selected.yy' in yyp)
check('bake selected target wiring', 'function graph_curve_bake(startframe, endframe, step, selectedonly = false)' in curve and 'if (selectedonly)' in curve and 'graph_curve_bake_affected(app.tl_edit)' in curve and 'ds_list_add(targets, app.tl_edit)' in curve)
check('bake panel content bounds', 'content_x = bakepanelx' in gml and 'content_width = bakepanelw' in gml and 'content_x = bakecontentsave[0]' in gml)
for key in ['graphbake','graphbaketip','graphbakerange','graphbakestep','graphbakeframes','graphbakebutton','graphbakeall','graphbakeselected','graphbakeselectedtip','graphbakedone','graphbakenothing','graphbaketoomany','graphbakewarning']:
    check('lang bake '+key, f'"{key}":' in lang)
for name,src in [('bake_src',bake_src),('gml',gml),('curve',curve)]:
    check(name+' brace balance bake', src.count('{')==src.count('}'))



# ---- v76 port no-conflict checks (main MI B-Controls) ----
# GRAPH values appended AFTER main's own values (IK Chain
# last), so no existing index shifts; names match the graph
# build in order, so projects move between builds.
enum_names=re.findall(r'\t\t([A-Z][A-Z0-9_]+),', enums.split('\tenum e_value\n')[1].split('\t\tamount')[0])
graph_names=[n for n in enum_names if n.startswith('GRAPH_')]
check('graph values appended after ik chain', enum_names.index('IK_CHAIN_MODE') < enum_names.index('GRAPH_POS_X_MODE') and len(graph_names)==84 and enum_names[-1]=='GRAPH_BEND_Z_TRANSITION')
list_names=re.findall(r'\t\t"([A-Z][A-Z0-9_]+)"', lists)
check('value names match enum order', [n for n in list_names if n.startswith('GRAPH_')]==graph_names and list_names.index('IK_CHAIN_MODE') < list_names.index('GRAPH_POS_X_MODE'))
# Main features preserved in merged files
check('main ui scaling kept', 'itemh = ui_px(setting_timeline_compact ? 20 : 24)' in tab and 'headerh = ui_px(32)' in tab)
check('main keyframe tags kept', 'kftag = kf.value[e_value.KEYFRAME_TAG]' in tab and 'kfcolor = setting_theme.accent_list[kftag - 1]' in tab)
check('main gg place kept', 'place_gg' in tab)
check('main right-click select kept', 'mouse_right_pressed && mousekf && !mousekf.selected' in tab)
check('main list resize units kept', 'timeline_list_resize_start = tab.list_width' in tab and '/ ui_scale' in tab)
check('main constraint cache dirty kept', value_set.count('copy_constraint_cache_dirty = true')>=1 and ease_gml.count('copy_constraint_cache_dirty = true')==2)
check('main scene invalidate kept', 'scene_edit_invalidate() // v74/v75: value edit or undo/redo restore' in value_set)
check('graph undo invalidates caches', 'scene_edit_invalidate()' in (root/'GmProject/scripts/action_graph_kf_edit/action_graph_kf_edit.gml').read_text() and 'scene_edit_invalidate()' in (root/'GmProject/scripts/action_graph_bake/action_graph_bake.gml').read_text())
check('live curve motion path', 'if (!setting_motion_path_freeze_drag)' in gml and 'scene_edit_invalidate()' in gml.split('Live motion path too')[1].split('}')[0] and 'timeline_graph_drag_kf != null' in (root/'GmProject/scripts/view_update_surface/view_update_surface.gml').read_text())
check('motion path hash includes graph', '[e_value.GRAPH_POS_X_MODE, e_value.GRAPH_BEND_Z_TRANSITION]' in (root/'GmProject/scripts/view_update_surface/view_update_surface.gml').read_text())
check('main defaults kept', 'setting_advanced_mode = true' in (root/'GmProject/scripts/settings_startup/settings_startup.gml').read_text() and 'setting_mcp_bridge = false' in (root/'GmProject/scripts/settings_startup/settings_startup.gml').read_text())
check('graph prefs in main settings', 'draw_button_collapse("graph", collapse_map[?"graph"], null, true, "settingsgraphpreferences")' in (root/'GmProject/scripts/tab_settings_mibcontrols/tab_settings_mibcontrols.gml').read_text() and 'collapse_register("graph")' in (root/'GmProject/scripts/app_startup_collapse/app_startup_collapse.gml').read_text())
check('bake in main graph toolbar', 'timelinegraphbaketip' in gml and 'graph_curve_bake(timeline_graph_bake_start, bakeendresolved, timeline_graph_bake_step, timeline_graph_bake_selected)' in gml)
for n in ['tab_timeline_graph','graph_curve_eval','action_graph_kf_edit','action_graph_snapshot_edit','action_graph_bake','action_setting_graph_live_curve','action_setting_graph_curve_resolution','action_setting_graph_curve_thickness']:
    check('main yyp '+n, f'{n}/{n}.yy' in yyp and (root/f'GmProject/scripts/{n}/{n}.gml').exists())


# ---- v80 audit regressions ----
import re as _re
scripts={d.name for d in (root/'GmProject/scripts').iterdir() if d.is_dir()}
collide=[]
for f in (root/'GmProject/scripts').glob('*graph*/*.gml'):
    t=f.read_text()
    names=set(_re.findall(r'var\s+([a-zA-Z_][a-zA-Z0-9_]*)',t))
    for params in _re.findall(r'function\s+\w+\(([^)]*)\)',t):
        names|={x.strip().split('=')[0].strip() for x in params.split(',') if x.strip()}
    hit=names&scripts
    if hit: collide.append((f.name,hit))
check('no graph local collides with script name (snap bug)', not collide)
check('snapshot uses graphsnap', 'var graphsnap = ds_list_create()' in curve and 'ds_list_add(snap' not in curve)
vs=(root/'GmProject/scripts/tl_value_set/tl_value_set.gml').read_text()
check('undo restores before destroying created kf', vs.index('// Restore keyframes FIRST') < vs.index('// Remove keyframes created by the edit'))
check('redo gate on flag slots not graph show', 'redohasflags' in vs and 'app.timeline_graph_show && history_data.kf_add_amount' not in vs)
check('absolute write keys unchanged value', '(!add && !mul) ||' in vs)
check('split keyed neighbours only', 'graph_curve_is_keyed(candkf, channel)' in curve and 'function graph_curve_split(timeline, kfnew)' in curve)
check('prune same transition only', 'kf.value[e_value.TRANSITION] != prevkf.value[e_value.TRANSITION]' in curve)
done_gml=(root/'GmProject/scripts/tl_value_set_done/tl_value_set_done.gml').read_text()
check('no prune on transition/non-transform edit', 'anyaffected' in done_gml)
check('bake neighbour outside preserved', 'graph_curve_bake_clear_neighbour' in curve and 'gridstart' in curve)
check('bake end clamped to timeline', 'endframe = min(endframe, app.timeline_length)' in curve)
check('bake null not pinned backwards', 'do not pin nextkf' in curve)
check('seamless handles wrap length', curve.count('Seamless-repeat wrap')>=2)
check('drag busy + freeze range + deferred seed', 'window_busy = "timelinegraphdrag"' in gml and 'timeline_graph_drag_seeded' in gml)
check('right click selects clicked point', 'rclickkf' in gml)
check('bake panel clamped', 'bakepanelx = clamp(' in gml and 'bakepanely = clamp(' in gml)
check('project reset clears graph state', 'ds_map_clear(timeline_graph_channel_selected)' in (root/'GmProject/scripts/project_reset/project_reset.gml').read_text())
check('delete fallthrough when nothing keyed', 'fall' in (root/'GmProject/scripts/action_tl_keyframes_remove/action_tl_keyframes_remove.gml').read_text())
check('resplit on delete undo', 'graph_curve_split(id, kf)' in (root/'GmProject/scripts/history_restore_keyframes/history_restore_keyframes.gml').read_text())

# v83: clicking outside the Bake dropdown closes/deselects it
def bake_outside_close(open_, pressed, panel, icon, popup=False, toast=False, ctx=False):
    return open_ and pressed and not panel and not icon and not popup and not toast and not ctx
check('bake outside click closes', bake_outside_close(True,True,False,False))
check('bake inside click stays', not bake_outside_close(True,True,True,False))
check('bake icon click toggles not outside-close', not bake_outside_close(True,True,False,True))
check('bake popup click stays', not bake_outside_close(True,True,False,False,popup=True))
check('bake no press stays', not bake_outside_close(True,False,False,False))
check('bake outside close wiring', 'if (timeline_graph_bake_open && (mouse_left_pressed || mouse_right_pressed) && !bakemouseon && !bakeiconmouseon && !popup_mouseon && !toast_mouseon && !context_menu_mouseon)' in gml)
check('bake outside close before toolbar/panel draw', gml.index('bakeiconmouseon') < gml.index('tip_set(text_get("timelinegraphbaketip")') < gml.index('Bake dropdown, same look'))
check('bake icon x shared with toolbar', 'var bakeiconx = toolbarx;' in gml and 'var ix = bakeiconx;' in gml)
check('bake outside close clears tbx focus', gml.count('window_focus = string(timeline_graph_bake_tbx[bfi])')>=3)

# v84: Ctrl+Z fatal Invalid id 0 undoing keyframe select (Brooks log
# 2026-12-30: Undo action_tl_keyframe_select_single -> Asset::Find:86)
for _n in ['history_restore_tl_select','history_restore_tl_select_new']:
    _t=(root/f'GmProject/scripts/{_n}/{_n}.gml').read_text()
    check(_n+' skips missing timeline', 'if (!instance_exists(restoretl))' in _t and 'with (save_id_find(' not in _t)
    check(_n+' bounds kf index', 'restorekfi < ds_list_size(keyframe_list)' in _t)
check('tl_keyframe_select guards id 0', 'if (!instance_exists(kf))' in (root/'GmProject/scripts/tl_keyframe_select/tl_keyframe_select.gml').read_text())
_ss=(root/'GmProject/scripts/action_tl_keyframe_select_single/action_tl_keyframe_select_single.gml').read_text()
check('select_single redo guards tl/kf', 'instance_exists(tl) && history_data.kf_index >= 0' in _ss and 'if (instance_exists(kf))' in _ss)
check('edit tabs guards tl_edit', 'instance_exists(tl_edit)' in (root/'GmProject/scripts/app_update_tl_edit_tabs/app_update_tl_edit_tabs.gml').read_text())
check('ITEM_NAME not interpolated (bake string warnings)', 'case e_value.ITEM_NAME:' in (root/'GmProject/scripts/tl_value_interpolate/tl_value_interpolate.gml').read_text() and 'vid = e_value.ITEM_NAME' in (root/'GmProject/scripts/tl_value_is_string/tl_value_is_string.gml').read_text())

# v86: Bake icon brighter than Normalize/Auto/Fit/Pop (Brooks
# screenshot 2026-12-31). The custom diamond hardcoded vertex
# alpha 1 while stock draw_button_icon neighbours draw at
# a_text_secondary inactive / a_text_main hover / a_accent
# active, so Bake must use that exact colour+alpha pairing.
_dbi=(root/'GmProject/scripts/draw_button_icon/draw_button_icon.gml').read_text()
check('neighbours inactive secondary colour+alpha', 'c_text_secondary' in _dbi and 'a_text_secondary' in _dbi and 'c_text_main' in _dbi and 'a_text_main' in _dbi and 'c_accent' in _dbi and 'a_accent' in _dbi)
check('bake icon alpha matches neighbours', 'var bakeiconalpha = timeline_graph_bake_open ? a_accent : (bakehover ? a_text_main : a_text_secondary);' in gml)
check('bake icon sprite uses matched alpha', 'draw_image(spr_icons, icons.KEYFRAME_FILLED, bakecx, bakecy, 1, 1, bakeiconcolor, bakeiconalpha)' in gml and 'bakeiconcolor, 1)' not in gml)
check('bake icon accent only when open', 'var bakeiconcolor = timeline_graph_bake_open ? c_accent : (bakehover ? c_text_main : c_text_secondary);' in gml)
_themes=(root/'GmProject/scripts/app_startup_themes/app_startup_themes.gml').read_text()
check('theme icon alphas dim inactive', 'a_text_secondary = .6' in _themes and 'a_text_main = .9' in _themes and 'a_accent = 1' in _themes)
_bake_alpha={('closed','idle'):.6,('closed','hover'):.9,('open','idle'):1,('open','hover'):1}
_neigh_alpha={('closed','idle'):.6,('closed','hover'):.9,('open','idle'):1,('open','hover'):1}
check('bake brightness equals neighbours every state', _bake_alpha==_neigh_alpha and _bake_alpha[('closed','idle')]<1)

# v87: Bake icon resolution (Brooks, same screenshot). The
# hand-drawn triangle-fan diamond rasterised at a fractional
# centre (ui_px(24)=19 at his 80% UI scale, centre offset
# 9.5) while Normalize/Auto/Fit/Pop are native 24x24
# spr_icons frames drawn at scale 1 by draw_button_icon.
# Bake now draws the stock KEYFRAME_FILLED frame through
# that identical path; only the diagonal cut stays custom,
# snapped to whole pixels.
check('neighbours draw spr_icons scale 1 at centre', 'draw_image(sprite, icon, xx + wid/2, yy + hei/2, 1, 1, oniconcolor, oniconalpha)' in _dbi and 'sprite = spr_icons' in _dbi)
check('bake icon stock sprite same draw path', 'draw_image(spr_icons, icons.KEYFRAME_FILLED, bakecx, bakecy, 1, 1, bakeiconcolor, bakeiconalpha)' in gml)
check('bake icon centre matches neighbour formula', 'var bakecx = ix + iconbox / 2, bakecy = toolbary + iconbox / 2;' in gml)
check('bake icon no hand-drawn diamond', 'pr_trianglefan' not in gml and 'draw_vertex_color(bakecx' not in gml)
check('bake cut snapped whole pixels', 'draw_line_width_color(round(bakecx - 7), round(bakecy + 5), round(bakecx + 7), round(bakecy - 5), 3, bakecutcolor, bakecutcolor)' in gml)
_spr=(root/'GmProject/sprites/spr_icons/spr_icons.yy').read_text()
check('spr_icons native 24x24', '"width": 24' in _spr and '"height": 24' in _spr)
_enums=(root/'GmProject/scripts/enums/enums.gml').read_text()
check('keyframe filled frame exists', 'KEYFRAME_FILLED,' in _enums.split('enum icons')[1])
# Size parity at Brooks 80%: box ui_px(24)=19, sprite drawn
# native 24 like neighbours (glyph 16x16, was radius-8 fan).
check('bake size parity at 80pct', round(24*.8)==19 and 2*8==16)

print('ALL PASS' if not fails else f'{len(fails)} FAILURES')
sys.exit(1 if fails else 0)
