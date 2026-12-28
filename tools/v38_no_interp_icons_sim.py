#!/usr/bin/env python3
"""v38: timeline interpolation icons removed entirely.

Brooks: "You can also remove these their jus buggy and I have lost
hope for them" (after scrapping the laggy graph editor in v37).
Kept: motion paths incl. v36 bent-half/stutter fixes, and the stock
transitions menu (keyframe editor dropdown / context menu) --
menu_transitions reverted to stock unconditional sections.
"""
import pathlib
root = pathlib.Path(__file__).resolve().parent.parent
checks = []
def ck(name, cond): checks.append((name, bool(cond)))

tl = (root/'GmProject/scripts/tab_timeline/tab_timeline.gml').read_text()
ck("no interp icons in header", 'timelineinterp' not in tl and 'interp_trans' not in tl)
ck("header buttons kept", 'timelinenextkeyframe' in tl and 'timelineintervals' in tl)
ck("stock transitions menu still reachable", 'menu_settings_transitions' in tl)

menu = (root/'GmProject/scripts/menu_transitions/menu_transitions.gml').read_text()
ck("menu filter gone", 'interp_menu_filter' not in menu and '_filter' not in menu)
for sec in ['transitionmenuother', 'transitionmenueasein',
            'transitionmenueaseout', 'transitionmenueaseinout']:
    ck(f"stock section {sec}", sec in menu)

view = (root/'GmProject/scripts/view_update_surface/view_update_surface.gml').read_text()
ck("motion path kept", 'function motion_path_origin_point' in view)
lang = (root/'GmProject/datafiles/Data/Languages/english.milanguage').read_text()
ck("motion path labels kept", '"motionpathon"' in lang)

# no dangling refs anywhere in GmProject
dangling = [str(p.relative_to(root)) for p in (root/'GmProject').rglob('*')
            if p.is_file() and p.suffix in ('.gml', '.yy', '.yyp', '.milanguage')
            and ('timelineinterp' in p.read_text(errors='ignore')
                 or 'interp_menu_filter' in p.read_text(errors='ignore'))]
ck(f"no dangling refs {dangling}", not dangling)

for rel in ['GmProject/scripts/tab_timeline/tab_timeline.gml',
            'GmProject/scripts/menu_transitions/menu_transitions.gml']:
    s = (root/rel).read_text()
    ck(f"braces {rel}", s.count('{') == s.count('}') and s.count('(') == s.count(')'))

bad = [n for n, ok in checks if not ok]
for n, ok in checks:
    print(('PASS' if ok else 'FAIL'), n)
print('ALL PASS' if not bad else f'FAILURES: {bad}')
raise SystemExit(1 if bad else 0)
