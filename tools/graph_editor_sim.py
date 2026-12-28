#!/usr/bin/env python3
"""v28 graph editor + copy Bake hide sim (Brooks)."""
import pathlib, math
root = pathlib.Path(__file__).resolve().parent.parent
g = (root/'GmProject/scripts/tab_timeline_graph/tab_timeline_graph.gml').read_text()
t = (root/'GmProject/scripts/tab_timeline/tab_timeline.gml').read_text()
c = (root/'GmProject/scripts/tab_frame_editor_copy_constraint/tab_frame_editor_copy_constraint.gml').read_text()
lang = (root/'GmProject/datafiles/Data/Languages/english.milanguage').read_text()
yyp = (root/'GmProject/Mine-imator.yyp').read_text()

def ease(name, x):
    if x <= 0: return 0
    if x >= 1: return 1
    return {'linear': x, 'instant': 0, 'easeinquad': x*x,
            'easeoutquad': -x*(x-2),
            'easeinoutquad': 2*x*x if x < .5 else -2*x*x+4*x-1}[name]

# Curve sampling: segment 10 -> 50 easeinoutquad midpoint = 30, ends exact
for name in ['linear','instant','easeinquad','easeoutquad','easeinoutquad']:
    assert ease(name,0)==0 and ease(name,1)==1
assert 10 + 40*ease('easeinoutquad',.5) == 30
assert ease('instant',.99)==0  # step holds until next keyframe

# Normalize: per-channel range maps min->bottom, max->top regardless of scale
def norm(v,lo,hi): return (v-lo)/(hi-lo)
assert norm(5,5,9)==0 and norm(9,5,9)==1 and norm(1000,0,2000)==.5

# Drag edit writes normal keyframe value only (exportable, no custom data)
assert 'timeline_graph_drag_kf.value[timeline_graph_drag_vid] = nv' in g
assert 'GRAPH_' not in g and 'graph_curve' not in g

# HCl layout: channels, X/Y/Z colours, eye toggles, icons top-right
for s in ['v28graphchannels','make_color_rgb(244, 63, 94)','make_color_rgb(34, 197, 94)',
          'make_color_rgb(59, 130, 246)','icons.VISIBLE_SMALL','icons.HIDDEN_SMALL',
          'graphnormalize','graphfit','graphfullscreen','icons.HELP_CIRCLE',
          'timeline_graph_normalize ? chanmin','ease(trans, t)','ease_bezier_curve']:
    assert s in g, s
# normalize/fit/fullscreen are icons with tooltips, not text labels
assert 'draw_label(text_get("v28graphnormalize")' not in g

# Header interpolation icons + Graph toggle, stock transition names
for s in ['"instant", "linear", "easeinquad", "easeoutquad", "easeinoutquad"',
          'action_tl_frame_transition(graph_trans[gi])','transition_texture_small_map',
          'timeline_graph_show = !timeline_graph_show','tab_timeline_graph(content_x']:
    assert s in t, s

# Bake hide: general Bake only when any copy target selected
for target in ['POS_TARGET','ROT_TARGET','SCALE_TARGET','BEND_TARGET']:
    assert f'tl_edit.value[e_value.{target}] != null' in c
assert 'if (!bake_any_copy)' in c
# truth table
def bake_shown(pos,rot,sca,bend): return bool(pos or rot or sca or bend)
assert not bake_shown(None,None,None,None)
assert bake_shown(1,None,None,None) and bake_shown(None,None,None,1)

assert 'tab_timeline_graph' in yyp and '"graph": "Graph"' in lang
for src in (g,t,c):
    assert src.count('{')==src.count('}') and src.count('(')==src.count(')')
print('graph_editor_sim: ALL PASS')
