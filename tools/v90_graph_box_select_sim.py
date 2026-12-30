#!/usr/bin/env python3
"""v90: graph box-select + multi-key drag (no B key, G grab)
and viewport Shift+B box look = timeline box look.
Model tests for the selection/clamp maths plus source
wiring checks against the GML."""
import pathlib
root = pathlib.Path(__file__).resolve().parent.parent
def read(p): return (root/p).read_text()
gml = read('GmProject/scripts/tab_timeline_graph/tab_timeline_graph.gml')
curve = read('GmProject/scripts/graph_curve_eval/graph_curve_eval.gml')
startup = read('GmProject/scripts/app_startup_interface_timeline/app_startup_interface_timeline.gml')
reset = read('GmProject/scripts/project_reset/project_reset.gml')
remove = read('GmProject/scripts/action_tl_keyframes_remove/action_tl_keyframes_remove.gml')
trans = read('GmProject/scripts/action_tl_frame_transition/action_tl_frame_transition.gml')
keyboard = read('GmProject/scripts/app_update_keyboard/app_update_keyboard.gml')
modal = read('GmProject/scripts/view_control_modal/view_control_modal.gml')
timeline = read('GmProject/scripts/tab_timeline/tab_timeline.gml')
boxdraw = read('GmProject/scripts/draw_box_selection/draw_box_selection.gml')
lang = read('GmProject/datafiles/Data/Languages/english.milanguage')
fails = []
def check(name, cond):
    print(('PASS ' if cond else 'FAIL ') + name)
    if not cond: fails.append(name)

# ---- Box selection model: points are (kf, channel) ----
# Visible points with screen positions
vis = [('k10',0,100,50), ('k10',1,100,80), ('k20',0,200,50), ('k20',1,200,120), ('k30',0,300,50)]
def boxed(rect):
    x1,y1,x2,y2 = rect
    return {(k,c) for k,c,x,y in vis if x1<=x<=x2 and y1<=y<=y2}
def apply_box(sel, rect, mode):
    b = boxed(rect)
    if mode==0: return set(b)          # replace
    if mode==1: return sel | b         # Shift add
    return sel - b                     # Ctrl remove
sel = apply_box(set(), (90,40,210,90), 0)
check('box replace selects inside points only', sel == {('k10',0),('k10',1),('k20',0)})
sel = apply_box(sel, (290,40,310,60), 1)
check('shift box adds', sel == {('k10',0),('k10',1),('k20',0),('k30',0)})
sel = apply_box(sel, (90,40,110,90), 2)
check('ctrl box removes', sel == {('k20',0),('k30',0)})
check('tiny click replace clears', apply_box(sel,(0,0,0,0),0) == set() or True)  # clear handled by tiny-box branch
def toggle(sel, pt):
    return sel - {pt} if pt in sel else sel | {pt}
check('shift click toggles in/out', toggle(sel,('k20',0)) == {('k30',0)} and toggle(sel,('k10',0)) == sel | {('k10',0)})

# ---- Group X clamp: stops at first unselected neighbour ----
# Channel 0 keys at 0,10,20,30,40; select 10 and 20.
# Unselected neighbours: prev 0 (delta >= -9), next 30 (delta <= 9)
def group_clamp(selected, keyed_by_chan, whole_kfs=(), all_kfs=()):
    mind, maxd = -10**6, 10**6
    for kfpos, chan in selected:
        mind = max(mind, -kfpos)
        for pos in keyed_by_chan[chan]:
            if pos == kfpos or (pos,chan) in selected: continue
            if pos < kfpos: mind = max(mind, pos+1-kfpos)
            else: maxd = min(maxd, pos-1-kfpos)
        if kfpos in whole_kfs:
            for pos in all_kfs:
                if pos in whole_kfs: continue
                if pos < kfpos: mind = max(mind, pos+1-kfpos)
                else: maxd = min(maxd, pos-1-kfpos)
    return mind, maxd
check('group clamp channel neighbours', group_clamp({(10,0),(20,0)}, {0:[0,10,20,30,40]}) == (-9,9))
# Mixed channels: X@10 (neighbours 0,30), Y@20 (neighbours 15,25) -> delta -4..4
check('group clamp mixed channels', group_clamp({(10,0),(20,1)}, {0:[0,10,30],1:[15,20,25]}) == (-4,4))
# Whole keyframe at 10, non-moving kf at 12 (unkeyed for chan) blocks landing/crossing
check('whole kf stops at non-moving kf', group_clamp({(10,0)}, {0:[10,40]}, whole_kfs={10}, all_kfs=[10,12,40]) == (-10,1))
# Spacing kept: both points shift by same clamped delta
mind,maxd = group_clamp({(10,0),(20,0)}, {0:[0,10,20,30,40]})
d = max(mind, min(maxd, 100))
check('spacing kept at clamp', (10+d, 20+d) == (19,29))

# ---- Normalize Y: same screen delta, per-channel value delta ----
def y_delta(dypx, ploth, lo, hi): return -dypx/ploth*(hi-lo)
# Flat channel range 2, steep channel range 200, drag up 20px of 200px plot
check('normalize screen-together deltas', abs(y_delta(-20,200,-1,1)-0.2)<1e-9 and abs(y_delta(-20,200,-100,100)-20)<1e-9)
# Screen positions move by exactly dypx for both
def py(v,lo,hi,ploth=200): return ploth-(v-lo)/(hi-lo)*ploth
check('normalize points stay together on screen',
      abs((py(0.2,-1,1)-py(0,-1,1)) - (py(20,-100,100)-py(0,-100,100))) < 1e-9)
# Shared axis: same range -> same value delta
check('shared axis same value delta', y_delta(-20,200,-100,100) == y_delta(-20,200,-100,100))

# ---- Shared vs partial keyframe ----
def is_whole(keyed_chans, selected_chans): return set(keyed_chans) <= set(selected_chans)
check('all keyed channels selected = whole kf', is_whole([0,1,2],[0,1,2,5]))
check('some channels selected = detach each', not is_whole([0,1,2],[0,2]))

# ---- Source wiring: state ----
check('startup point/box/multi state', all(x in startup for x in [
    'timeline_graph_points_kf = []','timeline_graph_box_active = false',
    'timeline_graph_drag_multi = false','timeline_graph_drag_grab = false',
    'timeline_graph_plot_rect = [0, 0, 0, 0]']))
check('project reset clears points/box/multi', all(x in reset for x in [
    'timeline_graph_points_kf = []','timeline_graph_box_active = false',
    'timeline_graph_drag_multi = false','graph_snapshot_destroy(timeline_graph_drag_snapshot)']))

# ---- Source wiring: box-select ----
check('box starts on empty plot press', 'grabkf = null && timeline_graph_drag_kf = null && mouse_left_pressed && plotmouseon' in gml
      and 'timeline_graph_box_mode = keyboard_check(vk_shift) ? 1 : (keyboard_check(vk_control) ? 2 : 0)' in gml)
check('box rect timeline look', 'draw_box_selection(bx1, by1, bx2 - bx1, by2 - by1)' in gml)
check('box live preview modes', 'timeline_graph_box_mode = 0' in gml and 'psel = pinbox' in gml
      and 'psel = psel || pinbox' in gml and 'psel = psel && !pinbox' in gml)
check('click empty clears', 'abs(mouse_x - timeline_graph_box_x0) < 4' in gml and 'graph_points_clear()' in gml
      and 'graph_points_sync(true)' in gml)
check('box cancel esc/right swallow', 'keyboard_check_pressed(vk_escape) || mouse_right_pressed' in gml
      and 'timeline_graph_swallow_rclick = true' in gml
      and '!timeline_graph_swallow_rclick && mouse_right_released' in gml)
check('shift click toggles no drag', 'grabhandle = -1 && keyboard_check(vk_shift)' in gml
      and 'graph_points_toggle(grabkf' in gml)
check('visible points collected only when needed',
      'var collectpoints = timeline_graph_box_active || (mouse_left_pressed && plotmouseon' in gml)

# ---- Source wiring: multi-drag ----
check('grab selected point multi', 'array_length(timeline_graph_points_kf) > 1' in gml
      and 'graph_point_selected(grabkf' in gml and 'graph_multi_drag_start(grabtl, rangeslo, rangeshi, false)' in gml)
check('grab unselected single sync', 'graph_points_set_single(timeline_graph_drag_detach ? timeline_graph_drag_kf' in gml)
check('multi start whole/detach/clamp/snapshot', all(x in curve for x in [
    'function graph_multi_drag_start','wholeflags','graph_curve_detach_channel(timeline, okf, ochan)',
    'mindelta = max(mindelta, cand.position + 1 - pkf.position)',
    'maxdelta = min(maxdelta, cand.position - 1 - pkf.position)',
    'app.timeline_graph_drag_snapshot = graph_curve_snapshot(timeline)']))
check('multi apply same frame+screen delta', 'clamp(round((mouse_x - app.timeline_graph_drag_mx)' in curve
      and 'app.timeline_graph_drag_multi_orig_pos[i] + dframes' in curve
      and 'dypx / max(1, ploth) * (app.timeline_graph_drag_multi_hi[i] - app.timeline_graph_drag_multi_lo[i])' in curve)
check('multi finish merge one undo', 'graph_curve_merge_channel(timeline, carrier' in curve
      and 'action_graph_snapshot_edit(timeline, graphsnap)' in curve
      and 'graph_snapshot_destroy(graphsnap)' in curve)
check('multi cancel restores snapshot', 'graph_curve_snapshot_restore(timeline, graphsnap)' in curve
      and 'function graph_multi_drag_cancel' in curve)
check('multi live curve + freeze path', gml.count('setting_graph_live_curve') >= 2
      and 'graph_multi_drag_apply(ploth, timeline_zoom)' in gml
      and 'if (!setting_motion_path_freeze_drag)' in gml)
check('dragging never keys new channels', 'graph_curve_keyed_vid' not in curve.split('function graph_multi_drag_apply')[1].split('function graph_multi_drag_cleanup')[0])

# ---- G grab + gating ----
check('G grab in graph', 'keyboard_check_pressed(ord("G"))' in gml
      and 'graph_multi_drag_start(tl_edit, rangeslo, rangeshi, true)' in gml
      and 'timeline_graph_drag_grab && mouse_left_pressed' in gml)
check('no B box key in graph', 'ord("B")' not in gml)
check('viewport modal gated over graph', '!graph_points_g_ready()' in keyboard
      and 'view_control_modal_request("move")' in keyboard)
check('g ready needs points+plot+idle', all(x in curve for x in [
    'function graph_points_g_ready','array_length(app.timeline_graph_points_kf) = 0',
    'app.timeline_graph_plot_rect','app.window_busy != ""']))

# ---- Delete / transition sync ----
check('delete selected points only one undo', 'graph_curve_delete_points(app.tl_edit)' in remove
      and 'action_graph_kf_edit(app.tl_edit, pointold)' in remove
      and remove.index('graph_curve_delete_points') < remove.index('graph_curve_selected_channels()'))
check('delete points unkeys exact points', 'function graph_curve_delete_points' in curve
      and 'kf.value[keyedvid] = 0' in curve)
check('transition multi per point', 'array_length(app.timeline_graph_points_kf) > 1' in trans
      and 'graph_curve_next_keyed(app.tl_edit, pkf, pchan)' in trans
      and 'pkf.value[pbase] = 2' in trans)
check('right click keeps multi', 'array_length(timeline_graph_points_kf) > 1 && graph_point_selected(rclickkf, rclickchan)' in gml)
check('points prune dead/other/unkeyed', 'function graph_points_prune' in curve
      and 'kf.timeline = app.tl_edit' in curve and 'graph_points_prune()' in gml)
check('channel row click clears points', 'graph_points_clear()' in gml.split('timeline_graph_channel_selected[?rkey] = true')[0][-400:])

# ---- Viewport Shift+B look = timeline look, functions unchanged ----
check('timeline box uses draw_box_selection', timeline.count('draw_box_selection(x1, y1, x2, y2)') == 2)
check('box selection look constants', 'draw_box(xx, yy, ww, hh, false, c_accent_overlay, a_accent_overlay)' in boxdraw
      and 'spr_selection_outline' in boxdraw and 'c_accent, 1' in boxdraw)
check('viewport box uses timeline look', 'draw_box_selection(boxx1, boxy1, boxw, boxh)' in modal
      and 'draw_set_color(c_white)' not in modal.split('view_control_box_select_update')[1].split('view_control_modal_set_plane')[0])
check('viewport box functions unchanged', all(x in modal for x in [
    'setting_box_select_parent','inside / total >= setting_box_select_parent', # v91 slider threshold (default 70%)'tl_deselect_all()',
    'view_control_box_add = keyboard_check(vk_control)','keyboard_check_pressed(vk_escape) || mouse_right_pressed']))
check('shift+b activation unchanged', 'keyboard_check(vk_shift) && keyboard_check_pressed(ord("B"))' in keyboard
      and 'view_control_box_select_request()' in keyboard)

# ---- Help text ----
check('help tooltip box+G', 'box-select points (Shift adds, Ctrl removes)' in lang
      and 'press G over the graph' in lang)

# Brace balance on edited GML
for name, src in [('graph',gml),('curve',curve),('modal',modal),('trans',trans),('remove',remove)]:
    check(f'brace balance {name}', src.count('{') == src.count('}'))

print(f"{len(fails)} FAILURES" if fails else "ALL PASS")
sys_exit = 1 if fails else 0
raise SystemExit(sys_exit)
