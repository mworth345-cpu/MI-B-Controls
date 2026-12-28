#!/usr/bin/env python3
"""v37: graph editor removed (Brooks: very laggy).

Kept: timeline-header interpolation icons (stock/HCl, v35) with
right-click ease-family grid (v34), and motion paths incl. v36
bent-half/stutter fixes. Stock draw_bezier_graph (keyframe ease
preview) is upstream, not the graph editor, and stays.
"""
import pathlib
root = pathlib.Path(__file__).resolve().parent.parent
checks = []
def ck(name, cond): checks.append((name, bool(cond)))

ck("graph script dir gone", not (root/'GmProject/scripts/tab_timeline_graph').exists())
yyp = (root/'GmProject/Mine-imator.yyp').read_text()
ck("yyp registration gone", 'tab_timeline_graph' not in yyp)
ck("stock bezier preview kept", 'draw_bezier_graph' in yyp)

tl = (root/'GmProject/scripts/tab_timeline/tab_timeline.gml').read_text()
ck("no Graph toggle/body swap", 'timeline_graph' not in tl and 'v28graph' not in tl)
ck("interp icons kept", 'transition_texture_small_map[?interp_trans[gi]]' in tl)
ck("left-click set kept", 'action_tl_frame_transition(interp_trans[gi])' in tl)
ck("right-click ease grid kept", 'interp_menu_filter' in tl and 'menu_settings_transitions' in tl)
ck("pop-out button kept", 'tabpopout' in tl)

startup = (root/'GmProject/scripts/app_startup_interface_timeline/app_startup_interface_timeline.gml').read_text()
ck("graph state gone", 'timeline_graph' not in startup)

lang = (root/'GmProject/datafiles/Data/Languages/english.milanguage').read_text()
ck("graph labels gone", '"graph' not in lang)
ck("motion path labels kept", '"motionpathon"' in lang and '"motionpathoriginbenthalf"' in lang)

view = (root/'GmProject/scripts/view_update_surface/view_update_surface.gml').read_text()
ck("v36 bent-half kept", 'function motion_path_origin_point' in view)
ck("v36 capture-once kept", 'var _mp_custom =' in view)

# no dangling refs anywhere in GmProject
dangling = [str(p.relative_to(root)) for p in (root/'GmProject').rglob('*')
            if p.is_file() and p.suffix in ('.gml', '.yy', '.yyp', '.milanguage')
            and ('timeline_graph' in p.read_text(errors='ignore')
                 or 'tab_timeline_graph' in p.read_text(errors='ignore'))]
ck(f"no dangling refs {dangling}", not dangling)

# brace balance on edited GML
for rel in ['GmProject/scripts/tab_timeline/tab_timeline.gml',
            'GmProject/scripts/app_startup_interface_timeline/app_startup_interface_timeline.gml']:
    s = (root/rel).read_text()
    ck(f"braces {rel}", s.count('{') == s.count('}') and s.count('(') == s.count(')'))

bad = [n for n, ok in checks if not ok]
for n, ok in checks: print(('PASS' if ok else 'FAIL'), n)
print('ALL PASS' if not bad else f'FAILURES: {bad}')
raise SystemExit(1 if bad else 0)
