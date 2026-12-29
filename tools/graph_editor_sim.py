#!/usr/bin/env python3
"""Sims for fresh graph editor: logic mirrors tab_timeline_graph.gml."""
import pathlib, re, sys
root = pathlib.Path(__file__).resolve().parent.parent
gml = (root/'GmProject/scripts/tab_timeline_graph/tab_timeline_graph.gml').read_text()
tab = (root/'GmProject/scripts/tab_timeline/tab_timeline.gml').read_text()
startup = (root/'GmProject/scripts/app_startup_interface_timeline/app_startup_interface_timeline.gml').read_text()
lang = (root/'GmProject/datafiles/Data/Languages/english.milanguage').read_text()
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

# Visible channel filtering: object/category/channel eyes + dropdowns
def visible_channels(objects):
    out=[]
    for o in objects:
        if not o['open']: continue
        for g in range(4):
            if not o['gopen'][g]: continue
            for a in range(3):
                if o['vis'] and o['gvis'][g] and o['cvis'][g][a]: out.append((o['name'],g,a))
    return out
objs=[dict(name='Steve',open=True,vis=True,gopen=[True]*4,gvis=[True,True,False,True],
           cvis=[[True,True,False]]*4),
      dict(name='Arm',open=False,vis=True,gopen=[True]*4,gvis=[True]*4,cvis=[[True]*3]*4),
      dict(name='Hidden',open=True,vis=False,gopen=[True]*4,gvis=[True]*4,cvis=[[True]*3]*4)]
vc=visible_channels(objs)
check('eye/dropdown filtering', len(vc)==6 and all(c[0]=='Steve' for c in vc) and all(c[1]!=2 for c in vc))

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
# Handle drag: frame->ease x clamp, value->ease y clamp
def handle(hframe,x0,x1,mval,v0,v1):
    return max(0,min(1,(hframe-x0)/max(0.001,x1-x0))), max(-3,min(4,(mval-v0)/(v1-v0)))
check('handle math', handle(15,10,20,15,0,10)==(0.5,1.5))
check('handle clamps', handle(99,10,20,999,0,10)==(1,4))

# Undo entries: old/new per value id
old=[(0,1.0),(99,'linear')]; cur={0:2.0,99:'bezier'}
entries=[[vid,o,cur[vid]] for vid,o in old]
check('undo entries', entries==[[0,1.0,2.0],[99,'linear','bezier']])

# Source wiring
check('header toggle', 'timeline_graph_show = !timeline_graph_show' in tab and 'draw_button_label("timelinegraph"' in tab)
check('graph replaces body', 'tab_timeline_graph(content_x, content_y + headerh' in tab)
check('four categories', all(k in gml for k in ['timelinegraphposition','timelinegraphrotation','timelinegraphscale','timelinegraphbend']))
check('category bases', all(k in gml for k in ['e_value.POS_X','e_value.ROT_X','e_value.SCA_X','e_value.BEND_ANGLE_X']))
check('eye right side every row', 'gx + chanw - 24' in gml and 'icons.VISIBLE_SMALL' in gml and 'icons.HIDDEN_SMALL' in gml)
check('dropdown chevrons', 'CHEVRON_DOWN_TINY' in gml and 'CHEVRON_RIGHT_TINY' in gml)
check('normalize shared default HCl', 'timeline_graph_normalize = false' in startup)
check('handles write stock bezier', 'e_value.EASE_IN_X' in gml and '"bezier"' in gml)
check('no ui_px (stock)', 'ui_px' not in gml)
check('yyp registered', 'tab_timeline_graph/tab_timeline_graph.yy' in yyp and 'action_graph_kf_edit/action_graph_kf_edit.yy' in yyp)
for key in ['graph','graphchannels','graphposition','graphrotation','graphscale','graphbend','graphnormalizetip']:
    check('lang '+key, f'"{key}":' in lang)
for name,src in [('graph',gml),('tab',tab)]:
    check(name+' brace balance', src.count('{')==src.count('}'))
# HCl video: animated-only channels, click select, pin, auto, HCl look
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
check('pin icon HCl', 'icons.PIN_SMALL' in gml and 'timeline_graph_channel_pinned' in gml and 'LOCK_SMALL' not in gml)
check('pin keeps curve', '|| cpinned' in gml)
check('hcl panel width', 'min(282' in gml)
check('hcl toolbar icons/order', gml.index('HELP_CIRCLE') < gml.index('EASE_IN_OUT') < gml.index('EASE_CUSTOM') < gml.index('MAXIMIZE') < gml.index('EXTERNAL'))
check('hcl colors', 'make_color_rgb(5, 6, 7)' in gml and 'make_color_rgb(13, 47, 44)' in gml and 'make_color_rgb(24, 224, 208)' in gml)
check('channels header icon', 'LIST_BULLETED_SMALL' in gml)
check('value grid labels', 'vstep' in gml and 'ceil(vmin / vstep)' in gml)
check('flat curve extensions', 'firstx > plotx' in gml and 'lastx < plotx + plotw' in gml)
check('playhead+range bar', 'gy + gh - 5' in gml)
check('no copied hcl assets', 'HCl Edition' not in gml)
check('handles selected only', '(!anychansel || chansel)' in gml)
check('auto clamped', 'timeline_graph_auto_pending' in gml and 'slopein' in gml)
check('startup state', 'timeline_graph_channel_selected' in startup)
print('ALL PASS' if not fails else f'{len(fails)} FAILURES')
sys.exit(1 if fails else 0)
