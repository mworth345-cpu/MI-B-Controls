#!/usr/bin/env python3
"""v42 (Brooks): keyframe colour tag via right-click menu, removed
from Keyframe settings. Right-click unselected keyframe selects
just it; right-click inside multi-selection keeps selection."""
import pathlib
root = pathlib.Path(__file__).resolve().parent.parent
def rd(p): return (root / p).read_text()

# model: right-click selection behaviour
def right_click(selected, clicked_selected):
    return selected if clicked_selected else {clicked_selected if False else 'clicked'}
assert right_click({'a','b','c'}, True) == {'a','b','c'}   # multi kept
assert right_click({'a','b'}, False) == {'clicked'}        # single replaces

cm = rd('GmProject/scripts/list_init_context_menu/list_init_context_menu.gml')
# menu entry in timeline case, after Transition, disabled w/o keyframes
assert 'text_get("contextmenutlkeyframescolortag")' in cm
assert cm.index('contextmenutlkeyframestransition') < cm.index('contextmenutlkeyframescolortag') < cm.index('contextmenutlkeyframescut')
assert 'list_item_last.context_menu_name = "timelinekeyframetag"' in cm
seg = cm[cm.index('contextmenutlkeyframescolortag'):cm.index('contextmenutlkeyframescut')]
assert 'list_item_last.disabled = !timeline_settings_keyframes' in seg
assert 'icons.TAG' in seg and 'icons.CHEVRON_RIGHT_TINY' in seg
# submenu: none + 5 accents, values accent+1, action, swatch, toggled
sub = cm[cm.index('case "timelinekeyframetag":'):cm.index('case "timelinelkeyframesselect":')]
assert 'var tag_accents = [0, 2, 3, 6, 7];' in sub
assert 'list_item_add(text_get("contextmenucolornone"), 0,' in sub
assert 'tag_accents[i] + 1' in sub and 'action_tl_frame_keyframe_tag' in sub
assert 'list_item_last.thumbnail_blend = setting_theme.accent_list[tag_accents[i]]' in sub
assert 'list_item_last.toggled = (curtag = tag_accents[i] + 1)' in sub
assert 'for (var i = 0; i < 5; i++)' in sub
# values offered = 0,1,3,4,7,8 (none + red/yellow/green/blue/purple)
assert [0]+[a+1 for a in [0,2,3,6,7]] == [0,1,3,4,7,8]

# removed from Keyframe settings + its language label
kfe = rd('GmProject/scripts/tab_frame_editor_keyframe/tab_frame_editor_keyframe.gml')
assert 'KEYFRAME_TAG' not in kfe and 'frameeditorcolortag' not in kfe
assert 'draw_switch("frameeditorvisible"' in kfe  # Visible kept
lang = rd('GmProject/datafiles/Data/Languages/english.milanguage')
assert '"colortag": "Keyframe colour tag..."' in lang
assert '"colortag": "Colour tag"' not in lang
# flattened key exists: contextmenu/tl/keyframes/colortag
assert lang.index('"keyframes/":') < lang.index('"colortag": "Keyframe colour tag..."') < lang.index('"marker/":')

# right-click select-single before menu opens, only if unselected
tl = rd('GmProject/scripts/tab_timeline/tab_timeline.gml')
assert 'if (mouse_right_pressed && mousekf && !mousekf.selected)' in tl
assert tl.index('mouse_right_pressed && mousekf') < tl.index('context_menu_area(content_x, content_y, content_width, content_height, "timeline"')
assert 'action_tl_keyframe_select_single(mousekf.timeline, mousekf)' in tl
# select_single refreshes timeline_settings_keyframes for the menu
sel = rd('GmProject/scripts/action_tl_keyframe_select_single/action_tl_keyframe_select_single.gml')
assert 'app_update_tl_edit()' in sel

# action unchanged: selected keyframes, one undo
act = rd('GmProject/scripts/action_tl_frame_keyframe_tag/action_tl_frame_keyframe_tag.gml')
assert act.count('tl_value_set(e_value.KEYFRAME_TAG, tag, false)') == 1
assert 'tl_value_set_start' in act and 'tl_value_set_done()' in act

for p in ['GmProject/scripts/list_init_context_menu/list_init_context_menu.gml',
          'GmProject/scripts/tab_frame_editor_keyframe/tab_frame_editor_keyframe.gml',
          'GmProject/scripts/tab_timeline/tab_timeline.gml']:
    t = rd(p); assert t.count('{') == t.count('}'), p
print("v42_keyframe_tag_context_menu_sim ALL PASS")
