#!/usr/bin/env python3
"""v94: graph toolbar floats inside plot top-right, transparent;
Pop/expand icon is four diagonal arrows out (Brooks option 1).
Geometry model + source wiring checks."""
import pathlib
root = pathlib.Path(__file__).resolve().parent.parent
def read(p): return (root/p).read_text()
gml = read('GmProject/scripts/tab_timeline_graph/tab_timeline_graph.gml')
tl = read('GmProject/scripts/tab_timeline/tab_timeline.gml')
fails = []
def check(name, cond):
    print(('PASS ' if cond else 'FAIL ') + name)
    if not cond: fails.append(name)

# ---- Geometry model: inside plot, clear of scrollbar ----
def toolbar(plotx, ploty, plotw, ui=0.8):
    iconbox = round(24*ui); step = iconbox+2; w = step*5-2
    return plotx+plotw-w-4, ploty+4, w, iconbox
for ui in (0.8, 1.0, 1.25):
    x,y,w,h = toolbar(300,200,600,ui)
    check(f'icons inside plot ui={ui}', x>=300 and y==204 and x+w==896)
    check(f'icons clear scrollbar ui={ui}', x+w < 300+600)  # strip at plotx+plotw
    check(f'below ruler ui={ui}', y>200)
x,y,w,h = toolbar(0,0,800,1.0)  # Pop expanded: wider plot, still top-right
check('pop expanded stays top-right', x+w==796 and y==4)
check('geometry wiring', 'var toolbarx = plotx + plotw - toolbarw - 4' in gml
      and 'var toolbary = ploty + 4' in gml
      and 'var toolbarw = iconstep * 5 - 2' in gml)
check('no frame-bar toolbar coords', 'bary + 4' not in gml)
check('frame ruler full width again', 'barw - 150' not in tl and 'barw - 140' not in tl)
check('toolbar drawn after curves/value numbers',
      gml.index('Icon toolbar inside the top-right') > gml.index('Value numbers down the left'))
check('no black bar behind row', 'draw_box(toolbarx' not in gml)

# ---- Mouse: icon wins over plot grab/box/rclick/pan ----
check('plot mouse excludes toolbar',
      'var plotmouseon = content_mouseon && !toolbarmouseon' in gml)
check('box/grab use plotmouseon', 'mouse_left_pressed && plotmouseon' in gml)
check('rclick menu excludes toolbar', '!toolbarmouseon && app_mouse_box(plotx, ploty, plotw, ploth' in gml)
check('middle pan excludes toolbar', 'mouse_middle_pressed && graphmouseon && !toolbarmouseon' in gml)

# ---- Bake dropdown from new position, outside-click kept ----
check('bake panel below icons', 'var bakepanely = clamp(toolbary + iconbox + 4' in gml
      and 'var bakepanelx = clamp(plotx + plotw - bakepanelw' in gml)
check('bake icon at toolbar start', 'var bakeiconx = toolbarx' in gml)
check('outside-click close kept', 'timeline_graph_bake_open && (mouse_left_pressed || mouse_right_pressed) && !bakemouseon && !bakeiconmouseon' in gml)
check('bake toggle kept', 'timeline_graph_bake_open = !timeline_graph_bake_open' in gml)

# ---- Tooltips kept (v92) ----
for tip in ('timelinegraphbaketip','timelinegraphnormalizetip','timelinegraphautotip',
            'timelinegraphfittip','timelinegraphpoptip'):
    check(f'tooltip {tip}', tip in gml)

# ---- Pop icon: four diagonal arrows, function/colour/crisp ----
check('pop function unchanged', 'timeline_graph_fullscreen = !timeline_graph_fullscreen' in gml)
check('old external icon gone from graph', 'icons.EXTERNAL' not in gml)
check('four quadrants', 'for (var popq = 0; popq < 4; popq++)' in gml
      and 'var popsx = (popq = 1 || popq = 2) ? 1 : -1' in gml
      and 'var popsy = (popq >= 2) ? 1 : -1' in gml)
# arrow model: tips at (+-7,+-7), wings back toward centre axes
tips = [(sx*7, sy*7) for sx in (-1,1) for sy in (-1,1)]
check('arrow tips diagonal out', all(abs(a)==7 and abs(b)==7 for a,b in tips) and len(set(tips))==4)
check('arrow shaft+head lines', 'draw_line_width_color(popcx + popsx * 3' in gml
      and 'draw_line_width_color(poptx, popty, poptx - popsx * 4, popty, 2' in gml
      and 'draw_line_width_color(poptx, popty, poptx, popty - popsy * 4, 2' in gml)
check('whole-pixel snapped centre', 'var popcx = round(ix + iconbox / 2), popcy = round(toolbary + iconbox / 2)' in gml)
check('colour states mirror neighbours',
      'var popcolor = timeline_graph_fullscreen ? c_accent : (pophover ? c_text_main : c_text_secondary)' in gml
      and 'var popalpha = timeline_graph_fullscreen ? a_accent : (pophover ? a_text_main : a_text_secondary)' in gml)
check('alpha applied + restored', 'draw_set_alpha(popalphasave * popalpha)' in gml
      and 'draw_set_alpha(popalphasave)' in gml)
check('soft hover/active overlay only',
      'draw_box(ix, toolbary, iconbox, iconbox, false, c_accent_overlay, a_accent_overlay)' in gml
      and 'draw_box(ix, toolbary, iconbox, iconbox, false, c_overlay, a_overlay)' in gml)
check('neighbours unchanged icons', 'icons.EASE_IN_OUT' in gml and 'icons.EASE_CUSTOM' in gml
      and 'icons.MAXIMIZE' in gml and 'icons.KEYFRAME_FILLED' in gml)
check('brace balance', gml.count('{')==gml.count('}'))

print('ALL PASS' if not fails else f'{len(fails)} FAIL: {fails}')
raise SystemExit(1 if fails else 0)
