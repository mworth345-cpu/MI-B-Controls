#!/usr/bin/env python3
"""v96: Bake icon crispness (Brooks test94: diamond/line not crisp).
Pixel model at 80%/100% + source wiring checks."""
import pathlib, math
root = pathlib.Path(__file__).resolve().parent.parent
gml = (root/'GmProject/scripts/tab_timeline_graph/tab_timeline_graph.gml').read_text()
fails = []
def check(name, cond):
    print(('PASS ' if cond else 'FAIL ') + name)
    if not cond: fails.append(name)

# Why it was soft: iconbox 19 at 80% -> centre offset 9.5 (half
# pixel), sprite texels between screen pixels; cut was a width-3
# rotated rectangle (draw_line_width_color builds a rotated quad,
# diagonal edges anti-alias) with endpoints rounded separately
# from that fractional centre, opaque ends over transparent toolbar.
for ui, box in ((0.8, 19), (1.0, 24), (1.25, 30)):
    check(f'iconbox ui={ui}', round(24*ui) == box)
check('old centre half-pixel at 80%', (19/2) % 1 == 0.5)
check('old centre whole at 100%', (24/2) % 1 == 0)

# Fix model: snapped centre, stepped 2x2 whole-pixel squares
# dx -4..4, dy=round(-dx*5/7), only inside diamond radius 8.
def rnd(v): return math.floor(v+0.5)
for ui in (0.8, 1.0):
    box = round(24*ui)
    for ix, ty in ((100, 50), (101, 51)):  # even/odd toolbar origin
        cx, cy = rnd(ix+box/2), rnd(ty+box/2)
        check(f'snapped centre integer ui={ui} ix={ix}', cx == int(cx) and cy == int(cy))
        check(f'snap shift <=0.5px ui={ui} ix={ix}',
              abs(cx-(ix+box/2)) <= 0.5 and abs(cy-(ty+box/2)) <= 0.5)
squares = [(dx, rnd(-dx*5/7)) for dx in range(-4, 5)]
check('cut steps', squares == [(-4,3),(-3,2),(-2,1),(-1,1),(0,0),(1,-1),(2,-1),(3,-2),(4,-3)])
# every square pixel inside/edge of radius-8 diamond: square spans
# dx-1..dx, dy-1..dy relative centre; worst corner |x|+|y| <= 8
check('cut squares inside diamond', all(
    max(abs(dx-1)+abs(dy-1), abs(dx)+abs(dy)) <= 8 for dx, dy in squares))
check('cut does not reach outside glyph', all(abs(dx)+1 <= 5 for dx, dy in squares))
# old endpoints (+-7,-+5) were outside diamond: |7|+|5|=12 > 8
check('old cut ends outside diamond', 7+5 > 8)
# band thickness: 2px squares stepped 1px in x, slope 5/7
check('cut band about 2-3px', 2 <= 2+5/7 <= 3)

# Source wiring
check('centre snapped', 'var bakecx = round(ix + iconbox / 2), bakecy = round(toolbary + iconbox / 2);' in gml)
check('stock sprite scale 1 kept', 'draw_image(spr_icons, icons.KEYFRAME_FILLED, bakecx, bakecy, 1, 1, bakeiconcolor, bakeiconalpha)' in gml)
check('stepped cut loop', 'for (var bakedx = -4; bakedx <= 4; bakedx++)' in gml
      and 'var bakedy = round(-bakedx * 5 / 7);' in gml
      and 'draw_box(bakecx + bakedx - 1, bakecy + bakedy - 1, 2, 2, false, bakecutcolor, 1)' in gml)
check('no rotated-rectangle cut', 'draw_line_width_color(round(bakecx' not in gml)
check('colour states kept', 'var bakeiconcolor = timeline_graph_bake_open ? c_accent : (bakehover ? c_text_main : c_text_secondary);' in gml
      and 'var bakeiconalpha = timeline_graph_bake_open ? a_accent : (bakehover ? a_text_main : a_text_secondary);' in gml)
check('cut colour matches hover/open overlay', 'merge_color(c_level_middle, c_accent_overlay, a_accent_overlay)' in gml
      and 'merge_color(c_level_middle, c_overlay, a_overlay)' in gml)
check('toolbar floating kept', 'var toolbarx = plotx + plotw - toolbarw - 4' in gml and 'draw_box(toolbarx' not in gml)
check('brace balance', gml.count('{') == gml.count('}'))

print('ALL PASS' if not fails else f'{len(fails)} FAIL: {fails}')
raise SystemExit(1 if fails else 0)
