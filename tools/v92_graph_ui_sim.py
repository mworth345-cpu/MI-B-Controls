#!/usr/bin/env python3
"""v92: graph UI - drag readout, darker colour squares drawn
after curves, per-channel lock, plain toolbar tooltips.
Model maths + source wiring checks."""
import pathlib
root = pathlib.Path(__file__).resolve().parent.parent
def read(p): return (root/p).read_text()
gml = read('GmProject/scripts/tab_timeline_graph/tab_timeline_graph.gml')
curve = read('GmProject/scripts/graph_curve_eval/graph_curve_eval.gml')
startup = read('GmProject/scripts/app_startup_interface_timeline/app_startup_interface_timeline.gml')
reset = read('GmProject/scripts/project_reset/project_reset.gml')
trans = read('GmProject/scripts/action_tl_frame_transition/action_tl_frame_transition.gml')
lang = read('GmProject/datafiles/Data/Languages/english.milanguage')
fails = []
def check(name, cond):
    print(('PASS ' if cond else 'FAIL ') + name)
    if not cond: fails.append(name)

# ---- Readout decimals by range (real value, not normalized) ----
def decimals(r): return 0 if r>=100 else 1 if r>=10 else 2 if r>=1 else 3
check('readout decimals wide range', decimals(500)==0 and decimals(50)==1)
check('readout decimals narrow range', decimals(5)==2 and decimals(0.5)==3)
check('readout uses real drag value', 'var rdvalue = timeline_graph_drag_kf.value[timeline_graph_drag_vid]' in gml)
check('readout multi count', '"  +" + string(array_length(timeline_graph_drag_multi_kf) - 1) + " more"' in gml)
check('readout handle values', 'timeline_graph_drag_v0 + timeline_graph_drag_kf.value[rdbase + 2]' in gml
      and 'timeline_graph_drag_v1 + timeline_graph_drag_kf2.value[rdbase2 + 4]' in gml)
# flip/clamp model
def place(px,py,w,plotx=0,ploty=0,plotw=400,ploth=200,h=18):
    x = px+12 if px+12+w<=plotx+plotw else px-12-w
    y = py-h-8 if py-h-8>=ploty else py+12
    return max(plotx+2,min(x,max(plotx+2,plotx+plotw-w-2))), max(ploty+2,min(y,max(ploty+2,ploty+ploth-h-2)))
check('readout right of point normally', place(100,100,120)==(112,74))
check('readout flips at right edge', place(390,100,120)[0]==390-12-120)
check('readout flips below at top', place(100,10,120)[1]==22)
check('readout clamped inside plot', place(399,199,500)[0]==2)
check('readout flip wiring', 'rdpx + 12 + rdw <= plotx + plotw' in gml and 'clamp(rdx, plotx + 2' in gml)
check('readout only while dragging', 'if (timeline_graph_drag_kf != null && instance_exists(timeline_graph_drag_kf)' in gml)

# ---- Darker tint squares, drawn after curves ----
def dark(rgb): return tuple(round(c*0.55) for c in rgb)
check('dark tint X red', dark((230,60,60))==(126,33,33) or dark((230,60,60))[0] in (126,127))
check('dark tint darker than curve', all(d<c for d,c in zip(dark((60,200,90)),(60,200,90))))
check('axisdark merge .45 black', gml.count('merge_color(axiscolors[')==3 and 'c_black, .45' in gml)
check('row square dark + border', 'draw_box(indentx, ry + 7, 8, 8, false, axisdark[row[3]]' in gml
      and 'draw_box(indentx, ry + 7, 8, 8, true, gtext' in gml)
check('point squares dark tint', 'pdrawcol[array_length(pdrawcol)] = axisdark[axis]' in gml)
check('points drawn after curves', gml.index('Point squares last') > gml.index('Curves run flat'))
check('point size past thickness', 'clamp(max(pdrawsel[pdi] ? 9 : 7, graphthick + 5), 7, 13)' in gml)
check('selected row accent bar + bold', 'draw_box(chanx, ry, 3, rowh, false, gaccent, 1)' in gml
      and '(row[0] = 0 || rselected) ? font_label' in gml)

# ---- Lock exclusions ----
check('lock map session startup', 'timeline_graph_channel_locked = ds_map_create()' in startup)
check('lock cleared on project reset', 'ds_map_clear(timeline_graph_channel_locked)' in reset)
check('lock helper', 'function graph_channel_locked(timeline, channel)' in curve)
check('lock button stock icons + tips', 'icons.LOCK_SMALL' in gml and 'icons.UNLOCK_SMALL' in gml
      and 'timelinegraphlocktip' in gml and 'ui_px(60)' in gml)
check('locking drops selected points', 'graph_points_prune() // locking drops' in gml)
check('box skips locked', 'collectpoints && !chanlocked' in gml)
check('grab/rclick skip locked', 'timeline_graph_drag_kf = null && !chanlocked' in gml)
check('handle grab skips locked', 'var canhover = plotmouseon && timeline_graph_drag_kf = null && !chanlocked' in gml)
check('prune drops locked', '!graph_channel_locked(app.tl_edit, chan)' in curve)
check('toggle refuses locked add', 'graph_channel_locked(app.tl_edit, channel) && graph_point_index' in curve)
check('delete points skips locked', 'graph_channel_locked(timeline, chan)' in curve)
check('selected channels filter locked', '!graph_channel_locked(app.tl_edit, g * 3 + a)' in curve)
check('transition multi skips locked', 'graph_channel_locked(app.tl_edit, pchan)' in trans)
check('auto skips locked', 'graph_channel_locked(channels[aci][0]' in gml)
check('multi/G prune locked first', 'graph_points_prune() // locked points never join' in curve)
check('locked dimmed', 'alpha *= .65' in gml)
# lock model: selected set minus locked
sel={(10,0),(10,1),(20,1)}; locked={1}
check('lock model excludes channel', {(k,c) for k,c in sel if c not in locked}=={(10,0)})

# ---- Tooltips plain wording, existing tip system ----
for key,txt in [('graphnormalizetip','Normalize - show every curve between -1 and 1'),
                ('graphautotip','Auto - smooth curves'),
                ('graphfittip','Fit - frame all curves'),
                ('graphpoptip','Pop - expand graph, hide channels'),
                ('graphbaketip','Bake - open the dropdown'),
                ('graphlocktip','Lock channel'),('graphunlocktip','Unlock channel')]:
    check('tip '+key, f'"{key}": "{txt}' in lang)
check('toolbar tip wiring kept', all(k in gml for k in
      ['timelinegraphnormalizetip','timelinegraphautotip','timelinegraphfittip','timelinegraphpoptip','timelinegraphbaketip']))
check('no em dashes in new tips', '—' not in lang[lang.index('graphnormalizetip'):lang.index('graphbakerange')])
check('brace balance graph', gml.count('{')==gml.count('}'))
check('brace balance curve', curve.count('{')==curve.count('}'))

print('ALL PASS' if not fails else f'{len(fails)} FAILURES')
raise SystemExit(1 if fails else 0)
